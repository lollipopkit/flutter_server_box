//! `.fsba` archive and local development directory loading, manifest
//! validation, and package digest computation.

use std::collections::{BTreeMap, BTreeSet};
use std::io::Read;
use std::path::Path;

use flate2::read::GzDecoder;
use serde::{Deserialize, Serialize};
use tar::Archive;
use thiserror::Error;

use crate::sign;

pub const MAX_PACKAGE_BYTES: usize = 20 << 20;
const MAX_UNPACKED_BYTES: u64 = 20 << 20;
const HEADER_ALLOWANCE: u64 = 4 << 20;
const MAX_FILES: usize = 2000;
const MAX_PATH_BYTES: usize = 200;
const MAX_MANIFEST_BYTES: usize = 64 << 10;

/// Allowlisted permissions matching Monitor's `.fsba` API 2 contract.
pub const KNOWN_PERMISSIONS: &[&str] = &[
    "notifications",
    "background",
    "status",
    "process",
    "root",
    "providers",
    "network",
    "metrics",
];

/// Allowlisted host card slots a plugin's `ui.card` can blend into.
///
/// `"card"` (or omitted) renders a standalone server-detail card; the named
/// host slots (`compute`, `storage`, `network`, `hardware`, `system`) embed the
/// plugin directly inside the corresponding native detail card.
pub const KNOWN_CARD_SLOTS: &[&str] = &[
    "card",
    "compute",
    "storage",
    "network",
    "hardware",
    "system",
];

/// Allowlisted host runtimes a `.fsba` package may target.
pub const KNOWN_HOSTS: &[&str] = &["app", "monitor"];

/// Validates an optional `hosts` allowlist (empty preserves backward
/// compatibility for manifests that predate the field).
pub fn validate_hosts(hosts: &[String]) -> Result<(), String> {
    if hosts.len() > KNOWN_HOSTS.len() {
        return Err("invalid hosts".into());
    }
    let mut seen = BTreeSet::new();
    for host in hosts {
        if !KNOWN_HOSTS.contains(&host.as_str()) {
            return Err(format!("unknown host `{host}`"));
        }
        if !seen.insert(host.as_str()) {
            return Err(format!("duplicate host `{host}`"));
        }
    }
    Ok(())
}

/// Returns whether a package declaring `hosts` and `kind` may run on `host`.
///
/// Empty/omitted `hosts` falls back to backward-compatible inference:
/// `"monitor"` accepts legacy `web` and `wasm` packages, while `"app"` accepts
/// legacy `wasm` packages.
pub fn supports_host(hosts: &[String], kind: &str, host: &str) -> bool {
    if !hosts.is_empty() {
        return hosts.iter().any(|h| h == host);
    }
    match host {
        "monitor" => true,
        "app" => kind == "wasm",
        _ => false,
    }
}

/// Supported package manifest compatible with Monitor's `.fsba` format.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Manifest {
    pub publisher: String,
    pub name: String,
    pub version: String,
    pub api: u32,
    pub kind: String,
    pub title: serde_json::Value,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub description: Option<serde_json::Value>,
    #[serde(default)]
    pub glyph: String,
    #[serde(default)]
    pub tone: String,
    #[serde(default)]
    pub permissions: Vec<String>,
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub keywords: Vec<String>,
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub os: Vec<String>,
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub hosts: Vec<String>,
    #[serde(default, rename = "cardSlot", skip_serializing_if = "Option::is_none")]
    pub card_slot: Option<String>,
}

impl Manifest {
    pub fn id(&self) -> String {
        format!("{}.{}", self.publisher, self.name)
    }

    pub fn supports_host(&self, host: &str) -> bool {
        supports_host(&self.hosts, &self.kind, host)
    }

    pub fn title_for(&self, locale: &str) -> String {
        localized_text(&self.title, locale).unwrap_or_else(|| self.id())
    }

    pub fn description_for(&self, locale: &str) -> Option<String> {
        self.description.as_ref().and_then(|v| localized_text(v, locale))
    }

    pub fn validate(&self, first_party_signer: Option<&str>) -> Result<(), PackageError> {
        if !valid_segment(&self.publisher, 2, 24) || !valid_segment(&self.name, 1, 24) {
            return Err(PackageError::InvalidManifest("invalid publisher or name".into()));
        }
        if self.publisher == "serverbox" && first_party_signer.is_none() {
            return Err(PackageError::ReservedPublisher);
        }
        if self.version.trim().is_empty() || self.version.len() > 64 {
            return Err(PackageError::InvalidManifest("invalid version".into()));
        }
        if self.kind != "wasm" {
            return Err(PackageError::UnsupportedKind(self.kind.clone()));
        }
        if self.api != 2 {
            return Err(PackageError::UnsupportedApi(self.api));
        }
        if !valid_localized(&self.title, 64) {
            return Err(PackageError::InvalidManifest("invalid title".into()));
        }
        if self.description.as_ref().is_some_and(|d| !valid_localized(d, 600)) {
            return Err(PackageError::InvalidManifest("invalid description".into()));
        }
        if !self.glyph.is_empty()
            && (self.glyph.len() > 64
                || !self
                    .glyph
                    .bytes()
                    .all(|b| b.is_ascii_lowercase() || b.is_ascii_digit() || b == b'_'))
        {
            return Err(PackageError::InvalidManifest("invalid glyph".into()));
        }
        if !self.tone.is_empty()
            && (self.tone.len() > 32
                || !self
                    .tone
                    .bytes()
                    .all(|b| b.is_ascii_lowercase() || b.is_ascii_digit() || b == b'_'))
        {
            return Err(PackageError::InvalidManifest("invalid tone".into()));
        }
        if self.keywords.len() > 16 || !self.keywords.iter().all(|k| short_text(k, 32)) {
            return Err(PackageError::InvalidManifest("invalid keywords".into()));
        }
        if self.os.len() > 16
            || !self.os.iter().all(|o| {
                (1..=32).contains(&o.len())
                    && o.bytes()
                        .all(|b| b.is_ascii_lowercase() || b.is_ascii_digit() || b"._-".contains(&b))
            })
        {
            return Err(PackageError::InvalidManifest("invalid os".into()));
        }
        if let Some(slot) = self.card_slot.as_deref()
            && !KNOWN_CARD_SLOTS.contains(&slot)
        {
            return Err(PackageError::InvalidManifest("invalid cardSlot".into()));
        }
        validate_hosts(&self.hosts).map_err(PackageError::InvalidManifest)?;
        if !self.supports_host("app") {
            return Err(PackageError::UnsupportedHost("app"));
        }
        let mut seen = BTreeSet::new();
        for perm in &self.permissions {
            if !KNOWN_PERMISSIONS.contains(&perm.as_str()) {
                return Err(PackageError::InvalidManifest(format!("unknown permission `{perm}`")));
            }
            if !seen.insert(perm.as_str()) {
                return Err(PackageError::InvalidManifest(format!("duplicate permission `{perm}`")));
            }
        }
        Ok(())
    }
}

fn short_text(text: &str, max: usize) -> bool {
    (1..=max).contains(&text.chars().count()) && !text.chars().any(char::is_control)
}

fn valid_localized(text: &serde_json::Value, max: usize) -> bool {
    match text {
        serde_json::Value::String(t) => short_text(t, max),
        serde_json::Value::Object(map) => {
            !map.is_empty()
                && map.len() <= 32
                && map
                    .iter()
                    .all(|(loc, t)| short_text(loc, 16) && t.as_str().is_some_and(|s| short_text(s, max)))
        }
        _ => false,
    }
}

fn valid_segment(s: &str, min_len: usize, max_len: usize) -> bool {
    let bytes = s.as_bytes();
    if bytes.len() < min_len || bytes.len() > max_len {
        return false;
    }
    if !bytes[0].is_ascii_lowercase() {
        return false;
    }
    bytes.iter().all(|b| b.is_ascii_lowercase() || b.is_ascii_digit() || *b == b'_')
}

fn localized_text(v: &serde_json::Value, locale: &str) -> Option<String> {
    if let Some(s) = v.as_str() {
        return (!s.is_empty()).then(|| s.to_string());
    }
    let obj = v.as_object()?;
    fn non_empty(v: &serde_json::Value) -> Option<&str> {
        v.as_str().filter(|s| !s.is_empty())
    }
    let norm = locale.trim().replace('_', "-").to_ascii_lowercase();
    if !norm.is_empty() {
        if let Some(s) = obj
            .iter()
            .find(|(k, _)| k.replace('_', "-").to_ascii_lowercase() == norm)
            .and_then(|(_, v)| non_empty(v))
        {
            return Some(s.to_string());
        }
        // Map Traditional Chinese regional/script tags to the `zh-TW` key used by manifests.
        if (norm == "zh-hk" || norm == "zh-mo" || norm.starts_with("zh-hant"))
            && let Some(s) = obj
                .iter()
                .find(|(k, _)| k.replace('_', "-").eq_ignore_ascii_case("zh-tw"))
                .and_then(|(_, v)| non_empty(v))
        {
            return Some(s.to_string());
        }
        if let Some((lang, _)) = norm.split_once('-')
            && let Some(s) = obj
                .iter()
                .find(|(k, _)| k.eq_ignore_ascii_case(lang))
                .and_then(|(_, v)| non_empty(v))
        {
            return Some(s.to_string());
        }
    }
    obj.get("en")
        .and_then(non_empty)
        .or_else(|| obj.values().find_map(non_empty))
        .map(str::to_string)
}

#[derive(Debug, Error)]
pub enum PackageError {
    #[error("package exceeds size limit")]
    TooLarge,
    #[error("invalid archive: {0}")]
    InvalidArchive(String),
    #[error("unsafe entry path: {0}")]
    UnsafePath(String),
    #[error("duplicate archive entry: {0}")]
    DuplicateEntry(String),
    #[error("missing required file: {0}")]
    MissingFile(&'static str),
    #[error("invalid manifest: {0}")]
    InvalidManifest(String),
    #[error("unsupported package kind: {0}")]
    UnsupportedKind(String),
    #[error("package does not support host `{0}`")]
    UnsupportedHost(&'static str),
    #[error("unsupported API version: {0}")]
    UnsupportedApi(u32),
    #[error("bad package signature")]
    BadSignature,
    #[error("reserved publisher `serverbox` requires first-party signature")]
    ReservedPublisher,
    #[error("io error: {0}")]
    Io(#[from] std::io::Error),
}

/// Unpacked and validated plugin package ready for compilation.
#[derive(Debug, Clone)]
pub struct LoadedPackage {
    pub manifest: Manifest,
    pub wasm_bytes: Vec<u8>,
    /// BLAKE3 hex digest of `wasm_bytes`, used for cache addressing.
    pub wasm_digest: String,
    /// Combined BLAKE3 hex digest of `manifest.json` + `backend.wasm`, used for
    /// dev-directory hot-reload change detection.
    pub content_digest: String,
    /// Verified first-party Ed25519 key id, if present.
    pub signer: Option<String>,
    /// Whether the package also ships a static web bundle (`ui/index.html`).
    pub has_web_ui: bool,
}

fn combined_digest(manifest_raw: &[u8], wasm_bytes: &[u8]) -> String {
    let mut hasher = blake3::Hasher::new();
    hasher.update(&(manifest_raw.len() as u64).to_le_bytes());
    hasher.update(manifest_raw);
    hasher.update(&(wasm_bytes.len() as u64).to_le_bytes());
    hasher.update(wasm_bytes);
    hasher.finalize().to_hex().to_string()
}

/// Reads and validates a `.fsba` (gzipped tar) package from raw bytes.
pub fn load_fsba(bytes: &[u8]) -> Result<LoadedPackage, PackageError> {
    if bytes.len() > MAX_PACKAGE_BYTES {
        return Err(PackageError::TooLarge);
    }
    // Bound the decompressed stream BEFORE tar parses PAX/GNU headers so a
    // compressed tar header bomb cannot OOM the process.
    let stream_limit = MAX_UNPACKED_BYTES + HEADER_ALLOWANCE;
    let decoder = GzDecoder::new(bytes).take(stream_limit + 1);
    let mut archive = Archive::new(decoder);
    let mut files = BTreeMap::new();
    let mut total_unpacked: u64 = 0;
    let mut entries_seen: usize = 0;

    let entries = archive.entries().map_err(|e| PackageError::InvalidArchive(e.to_string()))?;
    for entry in entries {
        let mut entry = entry.map_err(|e| PackageError::InvalidArchive(e.to_string()))?;
        entries_seen += 1;
        if entries_seen > MAX_FILES {
            return Err(PackageError::TooLarge);
        }
        let etype = entry.header().entry_type();
        if etype.is_dir() {
            continue;
        }
        if !etype.is_file() {
            return Err(PackageError::InvalidArchive("non-regular entry".into()));
        }
        let raw_path = entry.path().map_err(|e| PackageError::InvalidArchive(e.to_string()))?;
        let norm = normalize_entry_path(&raw_path)?;
        if files.contains_key(&norm) {
            return Err(PackageError::DuplicateEntry(norm));
        }
        let size = entry.size();
        total_unpacked = total_unpacked.saturating_add(size);
        if total_unpacked > MAX_UNPACKED_BYTES {
            return Err(PackageError::TooLarge);
        }
        let mut buf = Vec::with_capacity(size.min(1 << 20) as usize);
        entry
            .by_ref()
            .take(size.saturating_add(1))
            .read_to_end(&mut buf)
            .map_err(|e| PackageError::InvalidArchive(e.to_string()))?;
        if buf.len() as u64 != size {
            return Err(PackageError::TooLarge);
        }
        files.insert(norm, buf);
    }
    if archive.into_inner().limit() == 0 {
        return Err(PackageError::TooLarge);
    }

    let signer_id = sign::signer(&files).map_err(|_| PackageError::BadSignature)?;
    let manifest_raw = files.get("manifest.json").ok_or(PackageError::MissingFile("manifest.json"))?.clone();
    if manifest_raw.len() > MAX_MANIFEST_BYTES {
        return Err(PackageError::InvalidManifest("manifest too large".into()));
    }
    let manifest: Manifest =
        serde_json::from_slice(&manifest_raw).map_err(|e| PackageError::InvalidManifest(e.to_string()))?;
    manifest.validate(signer_id)?;

    let wasm_bytes = files.remove("backend.wasm").ok_or(PackageError::MissingFile("backend.wasm"))?;
    let wasm_digest = blake3::hash(&wasm_bytes).to_hex().to_string();
    let content_digest = combined_digest(&manifest_raw, &wasm_bytes);
    let has_web_ui = files.contains_key("ui/index.html");

    Ok(LoadedPackage {
        manifest,
        wasm_bytes,
        wasm_digest,
        content_digest,
        signer: signer_id.map(str::to_string),
        has_web_ui,
    })
}

/// Loads an unpacked plugin directly from a local development directory
/// containing `manifest.json` and `backend.wasm`.
pub fn load_dev_dir(dir: &Path) -> Result<LoadedPackage, PackageError> {
    let manifest_path = dir.join("manifest.json");
    if !manifest_path.is_file() {
        return Err(PackageError::MissingFile("manifest.json"));
    }
    let manifest_raw = std::fs::read(&manifest_path)?;
    if manifest_raw.len() > MAX_MANIFEST_BYTES {
        return Err(PackageError::InvalidManifest("manifest too large".into()));
    }
    let manifest: Manifest =
        serde_json::from_slice(&manifest_raw).map_err(|e| PackageError::InvalidManifest(e.to_string()))?;
    manifest.validate(None)?;

    let wasm_path = dir.join("backend.wasm");
    if !wasm_path.is_file() {
        return Err(PackageError::MissingFile("backend.wasm"));
    }
    let wasm_bytes = std::fs::read(&wasm_path)?;
    if wasm_bytes.len() > MAX_PACKAGE_BYTES {
        return Err(PackageError::TooLarge);
    }
    let wasm_digest = blake3::hash(&wasm_bytes).to_hex().to_string();
    let content_digest = combined_digest(&manifest_raw, &wasm_bytes);
    let has_web_ui = dir.join("ui/index.html").is_file();

    Ok(LoadedPackage {
        manifest,
        wasm_bytes,
        wasm_digest,
        content_digest,
        signer: None,
        has_web_ui,
    })
}

fn normalize_entry_path(p: &Path) -> Result<String, PackageError> {
    let raw = p.to_str().ok_or_else(|| PackageError::UnsafePath(p.display().to_string()))?;
    let stripped = raw.strip_prefix("./").unwrap_or(raw);
    if stripped.is_empty()
        || stripped.len() > MAX_PATH_BYTES
        || stripped.starts_with('/')
        || stripped.contains('\\')
        || !stripped
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || matches!(b, b'.' | b'_' | b'-' | b'/'))
        || stripped
            .split('/')
            .any(|seg| seg.is_empty() || seg == "." || seg == ".." || seg.starts_with('.'))
    {
        return Err(PackageError::UnsafePath(raw.to_string()));
    }
    Ok(stripped.to_string())
}

#[cfg(test)]
mod tests {
    use super::*;
    use flate2::Compression;
    use flate2::write::GzEncoder;

    fn make_fsba(entries: &[(&str, &[u8])]) -> Vec<u8> {
        let mut gz = GzEncoder::new(Vec::new(), Compression::fast());
        {
            let mut tar = tar::Builder::new(&mut gz);
            for (path, data) in entries {
                let mut hdr = tar::Header::new_gnu();
                hdr.set_size(data.len() as u64);
                hdr.set_mode(0o644);
                hdr.set_cksum();
                tar.append_data(&mut hdr, path, *data).unwrap();
            }
            tar.finish().unwrap();
        }
        gz.finish().unwrap()
    }

    #[test]
    fn loads_valid_fsba_and_rejects_traversal_and_duplicates() {
        let manifest = r#"{"publisher":"acme","name":"demo","version":"1.0.0","api":2,"kind":"wasm","title":{"en":"Demo","zh-CN":"演示"},"permissions":["status"]}"#.as_bytes();
        let pkg = make_fsba(&[("manifest.json", manifest), ("backend.wasm", b"\0asm\x01\0\0\0")]);
        let loaded = load_fsba(&pkg).unwrap();
        assert_eq!(loaded.manifest.id(), "acme.demo");
        assert_eq!(loaded.manifest.title_for("zh-CN"), "演示");
        assert_eq!(loaded.manifest.title_for("fr"), "Demo");
        assert!(!loaded.has_web_ui);

        let dup = make_fsba(&[("manifest.json", manifest), ("manifest.json", manifest)]);
        assert!(matches!(load_fsba(&dup), Err(PackageError::DuplicateEntry(_))));

        let mut gz = GzEncoder::new(Vec::new(), Compression::fast());
        {
            let mut tar = tar::Builder::new(&mut gz);
            let mut hdr = tar::Header::new_gnu();
            let raw_name = b"../escape.txt";
            hdr.as_gnu_mut().unwrap().name[..raw_name.len()].copy_from_slice(raw_name);
            hdr.set_size(1);
            hdr.set_mode(0o644);
            hdr.set_cksum();
            tar.append(&hdr, &b"x"[..]).unwrap();
            tar.finish().unwrap();
        }
        let bad_path = gz.finish().unwrap();
        assert!(matches!(load_fsba(&bad_path), Err(PackageError::UnsafePath(_))));
    }

    #[test]
    fn rejects_unsigned_serverbox_and_unknown_permissions() {
        let spoof = br#"{"publisher":"serverbox","name":"spoof","version":"1.0.0","api":2,"kind":"wasm","title":"Spoof"}"#;
        let pkg = make_fsba(&[("manifest.json", spoof), ("backend.wasm", b"\0asm\x01\0\0\0")]);
        assert!(matches!(load_fsba(&pkg), Err(PackageError::ReservedPublisher)));

        let bad_perm = br#"{"publisher":"acme","name":"demo","version":"1.0.0","api":2,"kind":"wasm","title":"Demo","permissions":["godmode"]}"#;
        let pkg2 = make_fsba(&[("manifest.json", bad_perm), ("backend.wasm", b"\0asm\x01\0\0\0")]);
        assert!(matches!(load_fsba(&pkg2), Err(PackageError::InvalidManifest(_))));
    }

    #[test]
    fn validates_known_and_unknown_card_slots() {
        for slot in KNOWN_CARD_SLOTS {
            let manifest = format!(
                r#"{{"publisher":"acme","name":"demo","version":"1.0.0","api":2,"kind":"wasm","title":"Demo","cardSlot":"{slot}"}}"#
            );
            let pkg = make_fsba(&[
                ("manifest.json", manifest.as_bytes()),
                ("backend.wasm", b"\0asm\x01\0\0\0"),
            ]);
            let loaded = load_fsba(&pkg).unwrap();
            assert_eq!(loaded.manifest.card_slot.as_deref(), Some(*slot));
        }

        let bad_slot = br#"{"publisher":"acme","name":"demo","version":"1.0.0","api":2,"kind":"wasm","title":"Demo","cardSlot":"sidebar"}"#;
        let pkg = make_fsba(&[("manifest.json", bad_slot), ("backend.wasm", b"\0asm\x01\0\0\0")]);
        assert!(matches!(load_fsba(&pkg), Err(PackageError::InvalidManifest(_))));
    }

    #[test]
    fn validates_hosts_and_rejects_monitor_only_packages() {
        for hosts in [r#"[]"#, r#"["app"]"#, r#"["app","monitor"]"#] {
            let manifest = format!(
                r#"{{"publisher":"acme","name":"demo","version":"1.0.0","api":2,"kind":"wasm","title":"Demo","hosts":{hosts}}}"#
            );
            let pkg = make_fsba(&[
                ("manifest.json", manifest.as_bytes()),
                ("backend.wasm", b"\0asm\x01\0\0\0"),
            ]);
            assert!(load_fsba(&pkg).is_ok(), "hosts={hosts}");
        }

        let monitor_only = br#"{"publisher":"acme","name":"demo","version":"1.0.0","api":2,"kind":"wasm","title":"Demo","hosts":["monitor"]}"#;
        let pkg = make_fsba(&[("manifest.json", monitor_only), ("backend.wasm", b"\0asm\x01\0\0\0")]);
        assert!(matches!(load_fsba(&pkg), Err(PackageError::UnsupportedHost("app"))));

        for bad in [
            br#"{"publisher":"acme","name":"demo","version":"1.0.0","api":2,"kind":"wasm","title":"Demo","hosts":["cli"]}"#.as_slice(),
            br#"{"publisher":"acme","name":"demo","version":"1.0.0","api":2,"kind":"wasm","title":"Demo","hosts":["app","app"]}"#.as_slice(),
        ] {
            let pkg = make_fsba(&[("manifest.json", bad), ("backend.wasm", b"\0asm\x01\0\0\0")]);
            assert!(matches!(load_fsba(&pkg), Err(PackageError::InvalidManifest(_))));
        }

        assert!(supports_host(&[], "web", "monitor"));
        assert!(!supports_host(&[], "web", "app"));
        assert!(supports_host(&[], "wasm", "app"));
        assert!(supports_host(&[], "wasm", "monitor"));
    }
}
