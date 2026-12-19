//! The desk app packages this agent offers to install (`store/desk/*.fsba`):
//! the ones it ships, so an agent with no network offers them, and each
//! repository of the store's, read with the web apps' catalog
//! (`stacks::catalog`) and kept in `<stacks>/.desk-catalog/` so an agent
//! that cannot reach them keeps what it last read. One id, one package: the
//! newer of the store's and the shipped one by version (the store's when
//! they are the same or either is not a version), so an agent upgraded
//! before the store is, or offline with an older cache, offers what it
//! ships.
//!
//! Every package is read as an upload is (`api::apps::read_package`:
//! checks and signature); installing one is uploading it, so it waits for
//! approval like any other.

use std::collections::{BTreeMap, BTreeSet};
use std::path::{Path, PathBuf};
use std::sync::{Arc, LazyLock, RwLock};

use serde::Serialize;
use sha2::{Digest, Sha256};

use crate::api::apps::{Package, read_package};
use crate::utils::lock::RwLockExt;

/// Primary CDN index for first-party Wasm plugins (`.fsba`), shared with the
/// Flutter App.
pub const PLUGIN_CATALOG_URL: &str = "https://serverbox.lollipopkit.com/plugins/index.json";
/// Fallback GitHub Releases index when the primary CDN endpoint is unreachable.
pub const PLUGIN_CATALOG_FALLBACK_URL: &str = "https://github.com/lollipopkit/flutter_server_box/releases/download/plugins-latest/index.json";
pub const MAX_PLUGIN_INDEX_BYTES: usize = 2 * 1024 * 1024;
pub const MAX_PLUGIN_PACKAGE_BYTES: usize = 8 * 1024 * 1024;
pub const MAX_PLUGIN_CATALOG_TOTAL_BYTES: usize = 64 * 1024 * 1024;
const MAX_PLUGIN_INDEX_ENTRIES: usize = 200;

/// One validated plugin entry parsed from a static `index.json` catalog.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PluginIndexEntry {
    pub id: String,
    pub version: String,
    pub download_url: String,
    pub sha256: Option<String>,
    pub signed_by: Option<String>,
}

/// Parses a static plugin catalog JSON index (`{"plugins": [...]}` /
/// `{"apps": [...]}` / `[...]`), resolving relative `.fsba` URLs against
/// [base_url] and rejecting malformed IDs, invalid SHA-256 digests, and
/// `https -> http` download downgrades.
///
/// An explicitly empty array yields `Ok(vec![])`; a non-empty array whose rows
/// all fail validation yields `Err(...)` so callers can fail over to a healthy
/// fallback mirror instead of clearing their cache.
pub fn parse_plugin_index(bytes: &[u8], base_url: &url::Url) -> Result<Vec<PluginIndexEntry>, String> {
    let val: serde_json::Value = serde_json::from_slice(bytes).map_err(|e| format!("invalid catalog json: {e}"))?;
    let items = match &val {
        serde_json::Value::Array(arr) => arr,
        serde_json::Value::Object(map) => map
            .get("plugins")
            .or_else(|| map.get("apps"))
            .and_then(|v| v.as_array())
            .ok_or_else(|| "catalog json missing plugins array".to_string())?,
        _ => return Err("invalid catalog json shape".to_string()),
    };
    let mut out = Vec::new();
    let mut seen = BTreeSet::new();
    let mut valid_seen = 0usize;
    for item in items {
        if out.len() >= MAX_PLUGIN_INDEX_ENTRIES {
            break;
        }
        let Some(obj) = item.as_object() else { continue };
        let Some(id) = obj.get("id").and_then(|v| v.as_str()).map(str::trim) else { continue };
        if !crate::core::app_id::valid(id) {
            continue;
        }
        let Some(version) = obj.get("version").and_then(|v| v.as_str()).map(str::trim).filter(|s| !s.is_empty()) else {
            continue;
        };
        let manifest_obj = obj.get("manifest").and_then(|v| v.as_object());
        let raw_hosts = obj
            .get("hosts")
            .filter(|v| !v.is_null())
            .or_else(|| manifest_obj.and_then(|m| m.get("hosts")).filter(|v| !v.is_null()));
        let hosts = match raw_hosts {
            None | Some(serde_json::Value::Null) => Vec::new(),
            Some(serde_json::Value::Array(arr)) => {
                let Some(parsed) = arr.iter().map(|v| v.as_str().map(str::to_string)).collect::<Option<Vec<_>>>() else {
                    continue;
                };
                if sbm_app_runtime::package::validate_hosts(&parsed).is_err() {
                    continue;
                }
                parsed
            }
            Some(_) => continue,
        };
        let kind = obj
            .get("kind")
            .or_else(|| manifest_obj.and_then(|m| m.get("kind")))
            .and_then(|v| v.as_str())
            .map(str::trim)
            .filter(|s| !s.is_empty())
            .unwrap_or("wasm");
        let sha256 = match obj.get("sha256") {
            None | Some(serde_json::Value::Null) => None,
            Some(serde_json::Value::String(raw)) => {
                let norm = raw.trim().to_ascii_lowercase();
                if norm.len() != 64 || !norm.bytes().all(|b| b.is_ascii_hexdigit()) {
                    continue;
                }
                Some(norm)
            }
            Some(_) => continue,
        };
        let signed_by = obj
            .get("signedBy")
            .and_then(|v| v.as_str())
            .or_else(|| obj.get("signed_by").and_then(|v| v.as_str()))
            .map(str::trim)
            .filter(|s| !s.is_empty())
            .map(str::to_string);
        let raw_url = obj
            .get("url")
            .and_then(|v| v.as_str())
            .map(str::trim)
            .filter(|s| !s.is_empty())
            .or_else(|| obj.get("downloadUrl").and_then(|v| v.as_str()).map(str::trim).filter(|s| !s.is_empty()));
        let fallback_rel = format!("{id}.fsba");
        let Ok(resolved) = base_url.join(raw_url.unwrap_or(&fallback_rel)) else { continue };
        if !matches!(resolved.scheme(), "http" | "https") || resolved.host_str().is_none() {
            continue;
        }
        if base_url.scheme() == "https" && resolved.scheme() != "https" {
            continue;
        }
        valid_seen += 1;
        if !sbm_app_runtime::package::supports_host(&hosts, kind, "monitor") {
            continue;
        }
        if seen.insert(id.to_string()) {
            out.push(PluginIndexEntry {
                id: id.to_string(),
                version: version.to_string(),
                download_url: resolved.to_string(),
                sha256,
                signed_by,
            });
        }
    }
    if !items.is_empty() && valid_seen == 0 {
        return Err("catalog contains no valid plugin entries".to_string());
    }
    Ok(out)
}

/// Returns true when [bytes]'s lowercase SHA-256 hex equals [expected].
pub fn verify_sha256(bytes: &[u8], expected: &str) -> bool {
    hex::encode(Sha256::digest(bytes)).eq_ignore_ascii_case(expected)
}

macro_rules! desk {
    ($($id:literal),+ $(,)?) => {
        &[$(($id, include_bytes!(concat!("../../../store/desk/", $id, ".fsba")))),+]
    };
}

/// The shipped packages, by app id. A test holds this list equal to
/// `store/desk/`.
const BUNDLED: &[(&str, &[u8])] = desk!["serverbox.agent_tools", "serverbox.cleanup", "serverbox.inference", "serverbox.kernel", "serverbox.proxy", "serverbox.tailscale", "serverbox.ubuntu_pro"];

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum Source {
    Bundled,
    Store,
}

/// A package on offer.
pub struct Offered {
    pub bytes: Vec<u8>,
    pub package: Package,
    pub source: Source,
    /// The repository's address, for a store package.
    pub repo: Option<String>,
}

static SHIPPED: LazyLock<BTreeMap<String, Arc<Offered>>> = LazyLock::new(|| {
    BUNDLED
        .iter()
        .filter_map(|(id, bytes)| match read_package(bytes) {
            Ok(package) if package.manifest.id() == *id => {
                Some((id.to_string(), Arc::new(Offered { bytes: bytes.to_vec(), package, source: Source::Bundled, repo: None })))
            }
            Ok(p) => {
                tracing::error!("shipped desk app {id} names {}", p.manifest.id());
                None
            }
            Err(e) => {
                tracing::error!("shipped desk app {id}: {}", e.error);
                None
            }
        })
        .collect()
});

/// A repository's address and its `(path, bytes)` files, or `Err` when it
/// could not be read.
pub type RepoFiles = (String, Result<Vec<(String, Vec<u8>)>, ()>);

/// Local directories scanned for built `.fsba` plugin bundles in priority
/// order (highest first): `SBM_PLUGINS_DIR`, `<exe_dir>/plugins`, and (in
/// non-test debug builds only) `assets/plugins`.
fn local_bundled_dirs() -> Vec<PathBuf> {
    let mut dirs = Vec::new();
    if let Ok(raw) = std::env::var("SBM_PLUGINS_DIR") {
        let p = PathBuf::from(raw.trim());
        if p.is_dir() {
            dirs.push(p);
        }
    }
    if let Ok(exe) = std::env::current_exe()
        && let Some(parent) = exe.parent()
    {
        let beside = parent.join("plugins");
        if beside.is_dir() && !dirs.contains(&beside) {
            dirs.push(beside);
        }
    }
    #[cfg(all(debug_assertions, not(test)))]
    {
        let dev_assets = Path::new(env!("CARGO_MANIFEST_DIR")).join("../assets/plugins");
        if dev_assets.is_dir() && !dirs.contains(&dev_assets) {
            dirs.push(dev_assets);
        }
    }
    dirs
}

/// Picks `override_pkg` over `existing` when `override_pkg` has the same or
/// newer semver version (so local `SBM_PLUGINS_DIR` rebuilds override shipped
/// packages without allowing an older local bundle to downgrade a newer one).
fn prefer_override(existing: Option<&Arc<Offered>>, override_pkg: Arc<Offered>) -> Arc<Offered> {
    let Some(cur) = existing else {
        return override_pkg;
    };
    let version = |o: &Offered| semver::Version::parse(&o.package.manifest.version).ok();
    match (version(cur), version(&override_pkg)) {
        (Some(cv), Some(ov)) if ov < cv => cur.clone(),
        _ => override_pkg,
    }
}

fn read_local_bundled_dir(dir: &Path, out: &mut BTreeMap<String, Arc<Offered>>) {
    let Ok(entries) = std::fs::read_dir(dir) else { return };
    for entry in entries.flatten() {
        let path = entry.path();
        let Some(id) = path
            .file_name()
            .and_then(|n| n.to_str())
            .and_then(|n| n.strip_suffix(".fsba"))
            .map(str::to_owned)
        else {
            continue;
        };
        if id.starts_with("example.") {
            continue;
        }
        match std::fs::read(&path)
            .map_err(|e| e.to_string())
            .and_then(|b| read_package(&b).map(|p| (b, p)).map_err(|e| e.error.to_string()))
        {
            Ok((bytes, package)) if package.manifest.id() == id => {
                let candidate = Arc::new(Offered { bytes, package, source: Source::Bundled, repo: None });
                let picked = prefer_override(out.get(&id), candidate);
                out.insert(id, picked);
            }
            Ok(_) => tracing::warn!("bundled plugins: {} does not match {id}", path.display()),
            Err(e) => tracing::warn!("bundled plugins: {}: {e}", path.display()),
        }
    }
}

pub struct DeskCatalog {
    cache: PathBuf,
    bundled: BTreeMap<String, Arc<Offered>>,
    store: RwLock<BTreeMap<String, Arc<Offered>>>,
}

impl DeskCatalog {
    /// The store's packages as cached in [cache], merged with shipped and local
    /// bundled `.fsba` packages.
    pub fn new(cache: PathBuf) -> Self {
        let store = read_cache(&cache);
        let mut bundled = SHIPPED.clone();
        // Iterate lowest-to-highest priority so higher-priority local dirs
        // (e.g. `SBM_PLUGINS_DIR`) override same-version shipped packages.
        for dir in local_bundled_dirs().into_iter().rev() {
            read_local_bundled_dir(&dir, &mut bundled);
        }
        Self { cache, bundled, store: RwLock::new(store) }
    }

    pub fn get(&self, id: &str) -> Option<Arc<Offered>> {
        newer(self.store.read_locked().get(id), self.bundled.get(id))
    }

    /// The package offered to replace an installed copy of [id] signed by
    /// [installed_signer] (`None` when not installed or unsigned): the newer
    /// of the packages that copy accepts, else [`Self::get`]'s, which a
    /// replacement then refuses as a publisher change.
    pub fn resolve(&self, id: &str, installed_signer: Option<&str>) -> Option<Arc<Offered>> {
        let store = self.store.read_locked();
        let (s, b) = (store.get(id), self.bundled.get(id));
        let accepted = |o: &&Arc<Offered>| replaces(installed_signer, o.package.signed_by);
        newer(s.filter(accepted), b.filter(accepted)).or_else(|| newer(s, b))
    }

    /// Every id on offer, sorted.
    pub fn ids(&self) -> Vec<String> {
        let store = self.store.read_locked();
        let mut ids: Vec<String> = store.keys().chain(self.bundled.keys()).cloned().collect();
        ids.sort();
        ids.dedup();
        ids
    }

    pub fn bundled(&self, id: &str) -> Option<Arc<Offered>> {
        self.bundled.get(id).cloned()
    }

    /// Returns cached raw `.fsba` bytes for [id] if the cached store package
    /// already matches [expected_sha256], avoiding redundant downloads.
    pub fn cached_bytes_if_sha(&self, id: &str, expected_sha256: &str) -> Option<Vec<u8>> {
        let store = self.store.read_locked();
        store
            .get(id)
            .filter(|o| o.package.sha256.eq_ignore_ascii_case(expected_sha256))
            .map(|o| o.bytes.clone())
    }

    /// Returns cached raw `.fsba` bytes for [id] if present in the store cache
    /// from [repo].
    pub fn cached_bytes_from_repo(&self, id: &str, repo: &str) -> Option<Vec<u8>> {
        self.store
            .read_locked()
            .get(id)
            .filter(|o| o.repo.as_deref() == Some(repo))
            .map(|o| o.bytes.clone())
    }

    /// The repositories' packages as just read: [read] each repository's
    /// address and its files, or `Err` for one that could not be read, whose
    /// packages stay as they were.
    pub fn replace(&self, read: &[RepoFiles]) {
        let previous = self.store.read_locked().clone();
        let mut next: BTreeMap<String, Arc<Offered>> = BTreeMap::new();
        for (address, files) in read {
            match files {
                Ok(files) => {
                    for (id, offered) in packages_in(address, files) {
                        // First repository wins unless it was unsigned and a
                        // later repository provides a first-party signed package.
                        match next.get(&id) {
                            None => {
                                next.insert(id, offered);
                            }
                            Some(cur) if cur.package.signed_by.is_none() && offered.package.signed_by.is_some() => {
                                next.insert(id, offered);
                            }
                            Some(_) => {}
                        }
                    }
                }
                Err(()) => {
                    for (id, o) in previous.iter().filter(|(_, o)| o.repo.as_deref() == Some(address)) {
                        match next.get(id) {
                            None => {
                                next.insert(id.clone(), o.clone());
                            }
                            Some(cur) if cur.package.signed_by.is_none() && o.package.signed_by.is_some() => {
                                next.insert(id.clone(), o.clone());
                            }
                            Some(_) => {}
                        }
                    }
                }
            }
        }
        if let Err(e) = write_cache(&self.cache, &next) {
            tracing::warn!("desk app catalog: keeping it in {}: {e}", self.cache.display());
        }
        *self.store.write_locked() = next;
    }
}

/// Whether [o] is a trusted local bundled first-party package (signed with a
/// first-party key).
fn is_first_party_bundled(o: &Offered) -> bool {
    o.source == Source::Bundled && o.package.signed_by.is_some()
}

/// Whether a package signed by [signer] may replace an installed copy signed
/// by [installed_signer]: a signed copy only by the same key.
pub fn replaces(installed_signer: Option<&str>, signer: Option<&str>) -> bool {
    installed_signer.is_none_or(|key| signer == Some(key))
}

/// The store's package, unless the shipped one is a newer version or an
/// unsigned remote store package would shadow a trusted bundled first-party
/// package.
fn newer(store: Option<&Arc<Offered>>, shipped: Option<&Arc<Offered>>) -> Option<Arc<Offered>> {
    match (store, shipped) {
        (Some(s), Some(b)) => {
            if is_first_party_bundled(b) && s.package.signed_by.is_none() {
                return Some(b.clone());
            }
            let version = |o: &Offered| semver::Version::parse(&o.package.manifest.version).ok();
            match (version(s), version(b)) {
                (Some(sv), Some(bv)) if bv > sv => Some(b.clone()),
                _ => Some(s.clone()),
            }
        }
        (s, b) => s.or(b).cloned(),
    }
}

/// A repository's `desk/<id>.fsba` files, each read whole; one that is
/// wrong is left out and said so.
fn packages_in(address: &str, files: &[(String, Vec<u8>)]) -> BTreeMap<String, Arc<Offered>> {
    let mut out = BTreeMap::new();
    for (path, bytes) in files {
        let Some(id) = path.strip_prefix("desk/").and_then(|n| n.strip_suffix(".fsba")).filter(|n| !n.contains('/')) else { continue };
        match read_package(bytes) {
            Ok(package) if package.manifest.id() == id => {
                out.insert(id.to_string(), Arc::new(Offered { bytes: bytes.clone(), package, source: Source::Store, repo: Some(address.to_string()) }));
            }
            Ok(p) => tracing::warn!("desk app catalog: {path} names {}", p.manifest.id()),
            Err(e) => tracing::warn!("desk app catalog: {path}: {}", e.error),
        }
    }
    out
}

const SOURCE_SUFFIX: &str = ".source";

fn read_cache(cache: &Path) -> BTreeMap<String, Arc<Offered>> {
    let mut out = BTreeMap::new();
    let Ok(entries) = std::fs::read_dir(cache) else { return out };
    for entry in entries.flatten() {
        let path = entry.path();
        let Some(id) = path.file_name().and_then(|n| n.to_str()).and_then(|n| n.strip_suffix(".fsba")).map(str::to_owned) else { continue };
        let repo = std::fs::read_to_string(cache.join(format!("{id}{SOURCE_SUFFIX}"))).ok().map(|s| s.trim().to_string());
        match std::fs::read(&path).map_err(|e| e.to_string()).and_then(|b| read_package(&b).map(|p| (b, p)).map_err(|e| e.error.to_string())) {
            Ok((bytes, package)) if package.manifest.id() == id => {
                out.insert(id, Arc::new(Offered { bytes, package, source: Source::Store, repo }));
            }
            Ok(_) => tracing::warn!("desk app catalog: {} is not {id}", path.display()),
            Err(e) => tracing::warn!("desk app catalog: {}: {e}", path.display()),
        }
    }
    out
}

/// [entries] into [cache], each written aside and renamed; the packages no
/// longer offered removed.
fn write_cache(cache: &Path, entries: &BTreeMap<String, Arc<Offered>>) -> std::io::Result<()> {
    std::fs::create_dir_all(cache)?;
    for (id, o) in entries {
        let staged = cache.join(format!(".{id}.part"));
        std::fs::write(&staged, &o.bytes)?;
        std::fs::rename(&staged, cache.join(format!("{id}.fsba")))?;
        std::fs::write(cache.join(format!("{id}{SOURCE_SUFFIX}")), o.repo.as_deref().unwrap_or_default())?;
    }
    for entry in std::fs::read_dir(cache)?.flatten() {
        let name = entry.file_name().to_string_lossy().into_owned();
        let id = name.strip_suffix(".fsba").or_else(|| name.strip_suffix(SOURCE_SUFFIX)).unwrap_or(&name);
        if !entries.contains_key(id) {
            let _ = std::fs::remove_file(entry.path());
        }
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    fn offered(version: &str, source: Source) -> Arc<Offered> {
        let (_, bytes) = BUNDLED.iter().find(|(id, _)| *id == "serverbox.cleanup").unwrap();
        let mut package = read_package(bytes).unwrap();
        package.manifest.version = version.into();
        Arc::new(Offered { bytes: bytes.to_vec(), package, source, repo: None })
    }

    #[test]
    fn the_newer_of_the_store_and_the_shipped_package_is_offered() {
        let pick = |s: &str, b: &str| newer(Some(&offered(s, Source::Store)), Some(&offered(b, Source::Bundled))).unwrap().source;
        assert_eq!(pick("1.0.0", "1.1.0"), Source::Bundled);
        assert_eq!(pick("1.2.0", "1.1.0"), Source::Store);
        assert_eq!(pick("1.1.0", "1.1.0"), Source::Store);
        assert_eq!(pick("x", "1.1.0"), Source::Store);
        assert_eq!(newer(None, Some(&offered("1.0.0", Source::Bundled))).unwrap().source, Source::Bundled);
    }

    #[test]
    fn unsigned_store_package_cannot_shadow_first_party_bundled() {
        let make = |version: &str, source: Source, signed_by: Option<&'static str>| {
            let (_, bytes) = BUNDLED.iter().find(|(id, _)| *id == "serverbox.cleanup").unwrap();
            let mut package = read_package(bytes).unwrap();
            package.manifest.publisher = "serverbox".into();
            package.manifest.version = version.into();
            package.signed_by = signed_by;
            Arc::new(Offered { bytes: bytes.to_vec(), package, source, repo: None })
        };
        let bundled = make("0.1.0", Source::Bundled, Some("serverbox-2026"));
        let unsigned_store = make("9.9.9", Source::Store, None);
        let signed_store = make("0.2.0", Source::Store, Some("serverbox-2026"));

        assert_eq!(newer(Some(&unsigned_store), Some(&bundled)).unwrap().source, Source::Bundled);
        assert_eq!(newer(Some(&signed_store), Some(&bundled)).unwrap().source, Source::Store);
    }

    #[test]
    fn the_installed_signer_decides_between_signed_store_and_unsigned_bundled() {
        let make = |version: &str, source: Source, signed_by: Option<&'static str>| {
            let mut package = offered(version, source).package.clone();
            package.signed_by = signed_by;
            Arc::new(Offered { bytes: Vec::new(), package, source, repo: None })
        };
        let catalog = |store: Arc<Offered>, bundled: Arc<Offered>| DeskCatalog {
            cache: PathBuf::new(),
            bundled: BTreeMap::from([("serverbox.cleanup".to_string(), bundled)]),
            store: RwLock::new(BTreeMap::from([("serverbox.cleanup".to_string(), store)])),
        };
        let pick = |c: &DeskCatalog, signer: Option<&str>| {
            let o = c.resolve("serverbox.cleanup", signer).unwrap();
            (o.source, o.package.manifest.version.clone())
        };
        let id = "serverbox.cleanup";

        // A newer unsigned bundled package wins unless a signed copy is installed.
        let c = catalog(make("1.0.0", Source::Store, Some("serverbox-2026")), make("2.0.0", Source::Bundled, None));
        assert_eq!(c.get(id).unwrap().source, Source::Bundled);
        assert_eq!(pick(&c, None), (Source::Bundled, "2.0.0".into()));
        assert_eq!(pick(&c, Some("serverbox-2026")), (Source::Store, "1.0.0".into()));
        // Nothing the installed key accepts: the newest, refused on install.
        assert_eq!(pick(&c, Some("other-key")), (Source::Bundled, "2.0.0".into()));

        // A newer signed store package wins either way.
        let c = catalog(make("3.0.0", Source::Store, Some("serverbox-2026")), make("2.0.0", Source::Bundled, None));
        assert_eq!(pick(&c, None), (Source::Store, "3.0.0".into()));
        assert_eq!(pick(&c, Some("serverbox-2026")), (Source::Store, "3.0.0".into()));

        assert!(replaces(None, None) && replaces(None, Some("k")) && replaces(Some("k"), Some("k")));
        assert!(!replaces(Some("k"), None) && !replaces(Some("k"), Some("j")));
    }

    #[test]
    fn parse_plugin_index_validates_entries_and_blocks_downgrades() {
        let base = url::Url::parse("https://serverbox.lollipopkit.com/plugins/index.json").unwrap();
        let sha = "a".repeat(64);
        let raw = serde_json::json!({
            "schema": 1,
            "plugins": [
                {
                    "id": "serverbox.gpu",
                    "version": "0.2.0",
                    "url": null,
                    "downloadUrl": "serverbox.gpu-0.2.0.fsba",
                    "sha256": sha,
                    "signedBy": "serverbox-2026",
                },
                {
                    "id": "../bad",
                    "version": "1.0.0",
                    "url": "bad.fsba",
                },
                {
                    "id": "acme.downgrade",
                    "version": "1.0.0",
                    "url": "http://evil.example/a.fsba",
                },
                {
                    "id": "acme.badsha",
                    "version": "1.0.0",
                    "url": "badsha.fsba",
                    "sha256": "not-hex",
                },
                {
                    "id": "serverbox.gpu",
                    "version": "0.9.9",
                    "url": "dup.fsba",
                }
            ]
        });
        let entries = parse_plugin_index(raw.to_string().as_bytes(), &base).unwrap();
        assert_eq!(entries.len(), 1);
        assert_eq!(entries[0].id, "serverbox.gpu");
        assert_eq!(entries[0].version, "0.2.0");
        assert_eq!(entries[0].download_url, "https://serverbox.lollipopkit.com/plugins/serverbox.gpu-0.2.0.fsba");
        assert_eq!(entries[0].sha256.as_deref(), Some(sha.as_str()));
        assert_eq!(entries[0].signed_by.as_deref(), Some("serverbox-2026"));

        // Explicitly empty array is accepted, whereas a non-empty array with
        // all invalid entries returns Err so callers fail over to a fallback.
        assert!(parse_plugin_index(br#"{"plugins":[]}"#, &base).unwrap().is_empty());
        assert!(parse_plugin_index(br#"{"plugins":[{"id":"../bad","version":"1.0.0"}]}"#, &base).is_err());

        // Entries targeting only `app` are skipped without failing the index,
        // while unknown or malformed `hosts` entries are rejected.
        let hosts_raw = serde_json::json!({
            "plugins": [
                {"id": "acme.app_only", "version": "1.0.0", "hosts": ["app"]},
                {"id": "acme.dual", "version": "1.0.0", "hosts": null, "manifest": {"hosts": ["app", "monitor"]}},
                {"id": "acme.empty_kind", "version": "1.0.0", "kind": "  "},
                {"id": "acme.bad_host", "version": "1.0.0", "hosts": ["cli"]},
            ]
        });
        let host_entries = parse_plugin_index(hosts_raw.to_string().as_bytes(), &base).unwrap();
        assert_eq!(host_entries.iter().map(|e| e.id.as_str()).collect::<Vec<_>>(), vec!["acme.dual", "acme.empty_kind"]);
        assert!(parse_plugin_index(br#"{"plugins":[{"id":"acme.app_only","version":"1.0.0","hosts":["app"]}]}"#, &base).unwrap().is_empty());
        assert!(parse_plugin_index(br#"{"plugins":[{"id":"acme.bad","version":"1.0.0","hosts":["cli"]}]}"#, &base).is_err());
    }

    #[test]
    fn prefer_override_replaces_same_or_older_but_does_not_downgrade() {
        let existing = offered("1.2.0", Source::Bundled);
        let same = offered("1.2.0", Source::Store);
        let newer_v = offered("1.3.0", Source::Store);
        let older = offered("1.1.0", Source::Store);
        assert_eq!(prefer_override(Some(&existing), same).source, Source::Store);
        assert_eq!(prefer_override(Some(&existing), newer_v).source, Source::Store);
        assert_eq!(prefer_override(Some(&existing), older).source, Source::Bundled);
    }

    #[test]
    fn every_shipped_package_is_store_desk_and_reads_signed() {
        let dir = Path::new(env!("CARGO_MANIFEST_DIR")).join("../store/desk");
        let mut files: Vec<String> = std::fs::read_dir(&dir)
            .unwrap()
            .flatten()
            .filter_map(|e| e.file_name().to_str().and_then(|n| n.strip_suffix(".fsba")).map(str::to_owned))
            .collect();
        files.sort();
        let listed: Vec<&str> = BUNDLED.iter().map(|(id, _)| *id).collect();
        assert_eq!(files, listed, "BUNDLED lists store/desk/");
        for (id, _) in BUNDLED {
            let o = SHIPPED.get(*id).unwrap_or_else(|| panic!("{id} reads"));
            assert_eq!(o.package.signed_by, Some("serverbox-2026"), "{id} is signed");
        }
    }
}
