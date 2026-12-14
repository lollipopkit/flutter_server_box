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

use std::collections::BTreeMap;
use std::path::{Path, PathBuf};
use std::sync::{Arc, LazyLock, RwLock};

use serde::Serialize;

use crate::api::apps::{Package, read_package};
use crate::utils::lock::RwLockExt;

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

    pub fn bundled(&self, id: &str) -> Option<Arc<Offered>> {
        self.bundled.get(id).cloned()
    }

    /// Every package on offer, by id.
    pub fn all(&self) -> Vec<Arc<Offered>> {
        let store = self.store.read_locked();
        let mut ids: Vec<&String> = store.keys().chain(self.bundled.keys()).collect();
        ids.sort();
        ids.dedup();
        ids.into_iter().filter_map(|id| newer(store.get(id), self.bundled.get(id))).collect()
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
                        // The first repository listing an id has it.
                        next.entry(id).or_insert(offered);
                    }
                }
                Err(()) => {
                    for (id, o) in previous.iter().filter(|(_, o)| o.repo.as_deref() == Some(address)) {
                        next.entry(id.clone()).or_insert_with(|| o.clone());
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

/// Whether [o] is a trusted local bundled first-party package (either signed
/// with a first-party key or a locally bundled `lk.*` plugin).
fn is_first_party_bundled(o: &Offered) -> bool {
    o.source == Source::Bundled
        && (o.package.signed_by.is_some() || o.package.manifest.publisher == "lk")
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
            package.manifest.publisher = "lk".into();
            package.manifest.version = version.into();
            package.signed_by = signed_by;
            Arc::new(Offered { bytes: bytes.to_vec(), package, source, repo: None })
        };
        let bundled = make("0.1.0", Source::Bundled, None);
        let unsigned_store = make("9.9.9", Source::Store, None);
        let signed_store = make("0.2.0", Source::Store, Some("serverbox-2026"));

        assert_eq!(newer(Some(&unsigned_store), Some(&bundled)).unwrap().source, Source::Bundled);
        assert_eq!(newer(Some(&signed_store), Some(&bundled)).unwrap().source, Source::Store);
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
