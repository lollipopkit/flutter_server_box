//! Ergonomic key-value and bucket helpers built on top of `sbm:app/store`.
//!
//! The WIT interface exposes a single orthogonal primitive set taking an
//! explicit `bucket` name (`get`, `set`, `delete`, `clear-bucket`,
//! `list-entries`, `usage`). Plugins that only need plain key-value storage
//! can bind [`define_store!`] and call `kv::get(key)` / `kv::set_json(key, &v)`
//! against [`DEFAULT_BUCKET`], or scope into named namespaces via
//! `kv::bucket("cache").set_json_ttl(...)`.

use std::marker::PhantomData;

use serde::Serialize;
use serde::de::DeserializeOwned;

/// Default bucket name used by top-level key-value helpers (`get`, `set`, ...).
pub const DEFAULT_BUCKET: &str = "default";

/// Single entry returned by `list_entries`.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct StoreEntry {
    pub key: String,
    pub value: Vec<u8>,
    pub updated_at_ms: u64,
    pub expires_at_ms: Option<u64>,
}

/// Current usage and quota for this plugin's isolated store.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct StoreUsage {
    pub used_bytes: u64,
    pub max_bytes: u64,
}

/// Low-level store adapter implemented by [`define_store!`] against a plugin's
/// generated `sbm::app::store` WIT bindings (or an in-memory backend in tests).
pub trait StoreBackend: Copy {
    type Error;

    fn get(bucket: &str, key: &str) -> Result<Option<Vec<u8>>, Self::Error>;
    fn set(
        bucket: &str,
        key: &str,
        value: &[u8],
        ttl_secs: Option<u32>,
    ) -> Result<(), Self::Error>;
    fn delete(bucket: &str, key: &str) -> Result<(), Self::Error>;
    fn clear_bucket(bucket: &str) -> Result<u64, Self::Error>;
    fn list_entries(
        bucket: &str,
        prefix: Option<&str>,
        limit: u32,
    ) -> Result<Vec<StoreEntry>, Self::Error>;
    fn usage() -> Result<StoreUsage, Self::Error>;
    fn internal_error(message: String) -> Self::Error;
}

/// Scoped handle to a single bucket inside this plugin's isolated store.
#[derive(Debug, Clone, Copy)]
pub struct Bucket<'a, B: StoreBackend> {
    name: &'a str,
    _backend: PhantomData<B>,
}

impl<'a, B: StoreBackend> Bucket<'a, B> {
    pub const fn new(name: &'a str) -> Self {
        Self { name, _backend: PhantomData }
    }

    pub const fn name(&self) -> &'a str {
        self.name
    }

    pub fn get(&self, key: &str) -> Result<Option<Vec<u8>>, B::Error> {
        B::get(self.name, key)
    }

    pub fn get_string(&self, key: &str) -> Result<Option<String>, B::Error> {
        match B::get(self.name, key)? {
            Some(bytes) => String::from_utf8(bytes)
                .map(Some)
                .map_err(|e| B::internal_error(format!("store utf8 decode: {e}"))),
            None => Ok(None),
        }
    }

    pub fn get_json<T: DeserializeOwned>(&self, key: &str) -> Result<Option<T>, B::Error> {
        match B::get(self.name, key)? {
            Some(bytes) => serde_json::from_slice(&bytes)
                .map(Some)
                .map_err(|e| B::internal_error(format!("store json decode: {e}"))),
            None => Ok(None),
        }
    }

    pub fn set(&self, key: &str, value: &[u8]) -> Result<(), B::Error> {
        B::set(self.name, key, value, None)
    }

    pub fn set_ttl(&self, key: &str, value: &[u8], ttl_secs: u32) -> Result<(), B::Error> {
        B::set(self.name, key, value, Some(ttl_secs))
    }

    pub fn set_string(&self, key: &str, value: &str) -> Result<(), B::Error> {
        B::set(self.name, key, value.as_bytes(), None)
    }

    pub fn set_string_ttl(
        &self,
        key: &str,
        value: &str,
        ttl_secs: u32,
    ) -> Result<(), B::Error> {
        B::set(self.name, key, value.as_bytes(), Some(ttl_secs))
    }

    pub fn set_json<T: Serialize>(&self, key: &str, value: &T) -> Result<(), B::Error> {
        let bytes = serde_json::to_vec(value)
            .map_err(|e| B::internal_error(format!("store json encode: {e}")))?;
        B::set(self.name, key, &bytes, None)
    }

    pub fn set_json_ttl<T: Serialize>(
        &self,
        key: &str,
        value: &T,
        ttl_secs: u32,
    ) -> Result<(), B::Error> {
        let bytes = serde_json::to_vec(value)
            .map_err(|e| B::internal_error(format!("store json encode: {e}")))?;
        B::set(self.name, key, &bytes, Some(ttl_secs))
    }

    pub fn delete(&self, key: &str) -> Result<(), B::Error> {
        B::delete(self.name, key)
    }

    pub fn clear(&self) -> Result<u64, B::Error> {
        B::clear_bucket(self.name)
    }

    pub fn list_entries(
        &self,
        prefix: Option<&str>,
        limit: u32,
    ) -> Result<Vec<StoreEntry>, B::Error> {
        B::list_entries(self.name, prefix, limit)
    }
}

/// Generates a typed store helper module bound to a plugin's `wit_bindgen`
/// `sbm::app::store` module and `sbm::app::types::Error` type.
///
/// # Example
/// ```ignore
/// sbm_plugin_sdk::define_store!(mod kv, super::sbm::app::store, super::sbm::app::types::Error);
///
/// kv::set_json("runs", &runs)?;
/// let runs: Vec<Run> = kv::get_json("runs")?.unwrap_or_default();
/// kv::bucket("cache").set_json_ttl("reading", &reading, 7200)?;
/// ```
#[macro_export]
macro_rules! define_store {
    (mod $mod_name:ident, $wit_store:path, $wit_error:path) => {
        $crate::__define_store_inner!(, pub(super), $mod_name, $wit_store, $wit_error);
    };
    (pub(crate) mod $mod_name:ident, $wit_store:path, $wit_error:path) => {
        $crate::__define_store_inner!(pub(crate), pub(crate), $mod_name, $wit_store, $wit_error);
    };
    ($vis:vis mod $mod_name:ident, $wit_store:path, $wit_error:path) => {
        $crate::__define_store_inner!($vis, pub, $mod_name, $wit_store, $wit_error);
    };
}

#[doc(hidden)]
#[macro_export]
macro_rules! __define_store_inner {
    ($mod_vis:vis, $item_vis:vis, $mod_name:ident, $wit_store:path, $wit_error:path) => {
        #[allow(dead_code, unreachable_pub)]
        $mod_vis mod $mod_name {
            use $wit_error as WitError;
            use $wit_store as wit_store;
            use $crate::store::{Bucket, DEFAULT_BUCKET, StoreBackend, StoreEntry, StoreUsage};

            #[derive(Debug, Clone, Copy)]
            $item_vis struct WitStoreBackend;

            impl StoreBackend for WitStoreBackend {
                type Error = WitError;

                fn get(bucket: &str, key: &str) -> Result<Option<Vec<u8>>, Self::Error> {
                    wit_store::get(bucket, key)
                }

                fn set(
                    bucket: &str,
                    key: &str,
                    value: &[u8],
                    ttl_secs: Option<u32>,
                ) -> Result<(), Self::Error> {
                    wit_store::set(bucket, key, value, ttl_secs)
                }

                fn delete(bucket: &str, key: &str) -> Result<(), Self::Error> {
                    wit_store::delete(bucket, key)
                }

                fn clear_bucket(bucket: &str) -> Result<u64, Self::Error> {
                    wit_store::clear_bucket(bucket)
                }

                fn list_entries(
                    bucket: &str,
                    prefix: Option<&str>,
                    limit: u32,
                ) -> Result<Vec<StoreEntry>, Self::Error> {
                    Ok(wit_store::list_entries(bucket, prefix, limit)?
                        .into_iter()
                        .map(|e| StoreEntry {
                            key: e.key,
                            value: e.value,
                            updated_at_ms: e.updated_at_ms,
                            expires_at_ms: e.expires_at_ms,
                        })
                        .collect())
                }

                fn usage() -> Result<StoreUsage, Self::Error> {
                    let u = wit_store::usage()?;
                    Ok(StoreUsage { used_bytes: u.used_bytes, max_bytes: u.max_bytes })
                }

                fn internal_error(message: String) -> Self::Error {
                    WitError::Internal(message)
                }
            }

            $item_vis const fn bucket<'a>(name: &'a str) -> Bucket<'a, WitStoreBackend> {
                Bucket::new(name)
            }

            $item_vis fn get(key: &str) -> Result<Option<Vec<u8>>, WitError> {
                bucket(DEFAULT_BUCKET).get(key)
            }

            $item_vis fn get_string(key: &str) -> Result<Option<String>, WitError> {
                bucket(DEFAULT_BUCKET).get_string(key)
            }

            $item_vis fn get_json<T: $crate::__serde::de::DeserializeOwned>(
                key: &str,
            ) -> Result<Option<T>, WitError> {
                bucket(DEFAULT_BUCKET).get_json(key)
            }

            $item_vis fn set(key: &str, value: &[u8]) -> Result<(), WitError> {
                bucket(DEFAULT_BUCKET).set(key, value)
            }

            $item_vis fn set_ttl(key: &str, value: &[u8], ttl_secs: u32) -> Result<(), WitError> {
                bucket(DEFAULT_BUCKET).set_ttl(key, value, ttl_secs)
            }

            $item_vis fn set_string(key: &str, value: &str) -> Result<(), WitError> {
                bucket(DEFAULT_BUCKET).set_string(key, value)
            }

            $item_vis fn set_string_ttl(
                key: &str,
                value: &str,
                ttl_secs: u32,
            ) -> Result<(), WitError> {
                bucket(DEFAULT_BUCKET).set_string_ttl(key, value, ttl_secs)
            }

            $item_vis fn set_json<T: $crate::__serde::Serialize>(
                key: &str,
                value: &T,
            ) -> Result<(), WitError> {
                bucket(DEFAULT_BUCKET).set_json(key, value)
            }

            $item_vis fn set_json_ttl<T: $crate::__serde::Serialize>(
                key: &str,
                value: &T,
                ttl_secs: u32,
            ) -> Result<(), WitError> {
                bucket(DEFAULT_BUCKET).set_json_ttl(key, value, ttl_secs)
            }

            $item_vis fn delete(key: &str) -> Result<(), WitError> {
                bucket(DEFAULT_BUCKET).delete(key)
            }

            $item_vis fn clear() -> Result<u64, WitError> {
                bucket(DEFAULT_BUCKET).clear()
            }

            $item_vis fn list_entries(
                prefix: Option<&str>,
                limit: u32,
            ) -> Result<Vec<StoreEntry>, WitError> {
                bucket(DEFAULT_BUCKET).list_entries(prefix, limit)
            }

            $item_vis fn usage() -> Result<StoreUsage, WitError> {
                WitStoreBackend::usage()
            }
        }
    };
}

#[cfg(test)]
mod tests {
    use std::cell::RefCell;
    use std::collections::BTreeMap;

    use serde::{Deserialize, Serialize};

    #[derive(Debug, Clone, PartialEq, Eq)]
    enum FakeErr {
        Internal(String),
    }

    struct FakeStoreEntry {
        key: String,
        value: Vec<u8>,
        updated_at_ms: u64,
        expires_at_ms: Option<u64>,
    }

    struct FakeStoreUsage {
        used_bytes: u64,
        max_bytes: u64,
    }

    type MemStore = BTreeMap<(String, String), (Vec<u8>, Option<u32>)>;

    thread_local! {
        static MEM: RefCell<MemStore> = const { RefCell::new(BTreeMap::new()) };
    }

    mod fake_wit {
        use super::*;

        pub fn get(bucket: &str, key: &str) -> Result<Option<Vec<u8>>, FakeErr> {
            Ok(MEM.with(|m| m.borrow().get(&(bucket.into(), key.into())).map(|v| v.0.clone())))
        }

        pub fn set(
            bucket: &str,
            key: &str,
            value: &[u8],
            ttl_secs: Option<u32>,
        ) -> Result<(), FakeErr> {
            MEM.with(|m| {
                m.borrow_mut().insert((bucket.into(), key.into()), (value.to_vec(), ttl_secs));
            });
            Ok(())
        }

        pub fn delete(bucket: &str, key: &str) -> Result<(), FakeErr> {
            MEM.with(|m| {
                m.borrow_mut().remove(&(bucket.into(), key.into()));
            });
            Ok(())
        }

        pub fn clear_bucket(bucket: &str) -> Result<u64, FakeErr> {
            Ok(MEM.with(|m| {
                let mut map = m.borrow_mut();
                let before = map.len();
                map.retain(|(b, _), _| b != bucket);
                (before - map.len()) as u64
            }))
        }

        pub fn list_entries(
            bucket: &str,
            prefix: Option<&str>,
            limit: u32,
        ) -> Result<Vec<FakeStoreEntry>, FakeErr> {
            Ok(MEM.with(|m| {
                m.borrow()
                    .iter()
                    .filter(|((b, k), _)| b == bucket && prefix.is_none_or(|p| k.starts_with(p)))
                    .take(limit as usize)
                    .map(|((_, k), (v, _))| FakeStoreEntry {
                        key: k.clone(),
                        value: v.clone(),
                        updated_at_ms: 1,
                        expires_at_ms: None,
                    })
                    .collect()
            }))
        }

        pub fn usage() -> Result<FakeStoreUsage, FakeErr> {
            let used = MEM.with(|m| m.borrow().values().map(|(v, _)| v.len() as u64).sum());
            Ok(FakeStoreUsage { used_bytes: used, max_bytes: 1024 })
        }
    }

    define_store!(mod kv, super::fake_wit, super::FakeErr);

    mod vis_check {
        #[derive(Debug, Clone, PartialEq, Eq)]
        pub enum PubErr {
            Internal(String),
        }

        pub mod pub_wit {
            use super::PubErr;

            pub struct Entry {
                pub key: String,
                pub value: Vec<u8>,
                pub updated_at_ms: u64,
                pub expires_at_ms: Option<u64>,
            }

            pub struct Usage {
                pub used_bytes: u64,
                pub max_bytes: u64,
            }

            pub fn get(_b: &str, _k: &str) -> Result<Option<Vec<u8>>, PubErr> {
                Ok(None)
            }
            pub fn set(_b: &str, _k: &str, _v: &[u8], _t: Option<u32>) -> Result<(), PubErr> {
                Ok(())
            }
            pub fn delete(_b: &str, _k: &str) -> Result<(), PubErr> {
                Ok(())
            }
            pub fn clear_bucket(_b: &str) -> Result<u64, PubErr> {
                Ok(0)
            }
            pub fn list_entries(_b: &str, _p: Option<&str>, _l: u32) -> Result<Vec<Entry>, PubErr> {
                Ok(vec![])
            }
            pub fn usage() -> Result<Usage, PubErr> {
                Ok(Usage { used_bytes: 0, max_bytes: 0 })
            }
        }

        define_store!(pub(super) mod super_kv, super::pub_wit, super::PubErr);
        define_store!(pub(crate) mod crate_kv, super::pub_wit, super::PubErr);
    }

    #[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
    struct Sample {
        id: u32,
        name: String,
    }

    #[test]
    fn default_and_named_buckets_are_isolated() {
        assert_eq!(vis_check::super_kv::get("x").unwrap(), None);
        assert_eq!(vis_check::crate_kv::get("x").unwrap(), None);
        MEM.with(|m| m.borrow_mut().clear());

        let item = Sample { id: 7, name: "alpha".into() };
        kv::set_json("item", &item).unwrap();
        assert_eq!(kv::get_json::<Sample>("item").unwrap(), Some(item));
        assert_eq!(kv::bucket("cache").get("item").unwrap(), None);

        kv::bucket("cache").set_string_ttl("token", "abc", 60).unwrap();
        assert_eq!(kv::bucket("cache").get_string("token").unwrap().as_deref(), Some("abc"));
        assert_eq!(kv::bucket("cache").clear().unwrap(), 1);
        assert_eq!(kv::bucket("cache").get("token").unwrap(), None);
        assert!(kv::get("item").unwrap().is_some());

        let entries = kv::list_entries(Some("it"), 10).unwrap();
        assert_eq!(entries.len(), 1);
        assert_eq!(entries[0].key, "item");

        let u = kv::usage().unwrap();
        assert!(u.used_bytes > 0);
        assert_eq!(u.max_bytes, 1024);

        kv::delete("item").unwrap();
        assert_eq!(kv::get("item").unwrap(), None);
    }
}
