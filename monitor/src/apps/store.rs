//! Isolated per-plugin SQLite store (`apps/stores/<plugin_id>/store.db`).
//!
//! Each installed plugin gets its own independent SQLite database outside the
//! Monitor's core database and outside the plugin's shell-accessible `data-dir`.
//! Plugins may persist arbitrary bucket/key blobs (with optional TTL) and
//! arbitrary named numeric time-series. Every plugin store enforces a hard
//! byte quota (`PRAGMA max_page_count` on every pooled connection, bounded WAL,
//! and serialized write-side accounting) and strict timeouts on both reads and
//! writes.

use std::collections::HashMap;
use std::path::{Path, PathBuf};
use std::sync::Arc;
use std::time::{Duration, SystemTime, UNIX_EPOCH};

use futures::TryStreamExt;
use sbm_app_runtime::metrics::{MetricSample, MetricValue, SeriesPoint};
use sbm_app_runtime::runtime::{AppError, STORE_READ_TIMEOUT, STORE_WRITE_TIMEOUT, StoreEntry, StoreUsage};
use sqlx::SqlitePool;
use sqlx::sqlite::{SqliteConnectOptions, SqliteJournalMode, SqlitePoolOptions, SqliteSynchronous};
use tokio::sync::{Mutex, RwLock};
use tracing::warn;

/// Default hard byte quota per plugin store (16 MiB).
pub const DEFAULT_MAX_STORE_BYTES: u64 = 16 * 1024 * 1024;
/// Default per-operation SQLite busy timeout (must stay well below R/W timeouts).
pub const DEFAULT_BUSY_TIMEOUT: Duration = Duration::from_millis(500);
/// Maintenance timeout used by periodic cleanup/vacuum passes.
const CLEANUP_TIMEOUT: Duration = Duration::from_secs(30);
const PAGE_SIZE: u64 = 4096;
const MIN_MAX_PAGES: u64 = 16;
const MAX_BUCKET_BYTES: usize = 128;
const MAX_KEY_BYTES: usize = 256;
const MAX_SERIES_BYTES: usize = 128;
const MAX_VALUE_BYTES: usize = 2 * 1024 * 1024;
const MAX_LIST_LIMIT: u32 = 256;
const MAX_LIST_TOTAL_BYTES: usize = 4 * 1024 * 1024;
const MAX_LABELS: usize = 16;
const MAX_LABEL_KEY_BYTES: usize = 64;
const MAX_LABEL_VAL_BYTES: usize = 128;
const MAX_APPEND_BATCH: usize = 512;
pub const DEFAULT_MAX_POINTS: usize = 300;
const MAX_QUERY_POINTS: usize = 300;

/// Namespace for plugin-owned arbitrary series (`sbm:app/store`).
const NS_STORE: &str = "store";
/// Namespace for host-persisted metrics (`sbm:app/metrics`, requires `metrics` perm).
const NS_METRICS: &str = "metrics";

/// Configuration governing every per-plugin store managed by [`PluginStoreManager`].
#[derive(Debug, Clone, Copy)]
pub struct PluginStoreConfig {
    pub max_bytes: u64,
    pub read_timeout: Duration,
    pub write_timeout: Duration,
    pub busy_timeout: Duration,
}

impl Default for PluginStoreConfig {
    fn default() -> Self {
        Self {
            max_bytes: DEFAULT_MAX_STORE_BYTES,
            read_timeout: STORE_READ_TIMEOUT,
            write_timeout: STORE_WRITE_TIMEOUT,
            busy_timeout: DEFAULT_BUSY_TIMEOUT,
        }
    }
}

struct PluginSlot {
    /// Serializes open, schema init, and removal for this plugin.
    open_lock: Mutex<()>,
    /// Serializes writes so quota accounting + insert are free of TOCTOU races.
    write_lock: Mutex<()>,
    /// Upper bound of logical bytes across `kv_entries` + `series_points`,
    /// maintained under `write_lock`; `None` forces a recompute on next write.
    /// Writers take it before touching the database and restore it only after
    /// commit, so a write cancelled mid-flight leaves it `None`, never stale-low.
    logical_bytes: std::sync::Mutex<Option<u64>>,
    store: RwLock<Option<Arc<PluginStore>>>,
}

impl PluginSlot {
    fn new() -> Self {
        Self {
            open_lock: Mutex::new(()),
            write_lock: Mutex::new(()),
            logical_bytes: std::sync::Mutex::new(None),
            store: RwLock::new(None),
        }
    }

    /// Takes the cached bound, leaving `None` until the write commits.
    fn take_cached_logical(&self) -> Option<u64> {
        self.logical_bytes.lock().unwrap_or_else(|e| e.into_inner()).take()
    }

    fn set_cached_logical(&self, value: Option<u64>) {
        *self.logical_bytes.lock().unwrap_or_else(|e| e.into_inner()) = value;
    }
}

struct PluginStore {
    pool: SqlitePool,
}

/// Manages isolated SQLite databases (`<root>/<plugin_id>/store.db`) across all
/// installed plugins.
pub struct PluginStoreManager {
    root: PathBuf,
    config: PluginStoreConfig,
    slots: RwLock<HashMap<String, Arc<PluginSlot>>>,
}

impl PluginStoreManager {
    pub fn new(root: PathBuf) -> Self {
        Self::with_config(root, PluginStoreConfig::default())
    }

    pub fn with_config(root: PathBuf, config: PluginStoreConfig) -> Self {
        Self {
            root,
            config,
            slots: RwLock::new(HashMap::new()),
        }
    }

    pub fn config(&self) -> PluginStoreConfig {
        self.config
    }

    /// Directory containing `<plugin_id>/store.db`.
    pub fn store_dir(&self, plugin_id: &str) -> Result<PathBuf, AppError> {
        validate_plugin_id(plugin_id)?;
        Ok(self.root.join(plugin_id))
    }

    async fn existing_slot(&self, plugin_id: &str) -> Option<Arc<PluginSlot>> {
        self.slots.read().await.get(plugin_id).cloned()
    }

    async fn get_or_insert_slot(&self, plugin_id: &str) -> Result<Arc<PluginSlot>, AppError> {
        validate_plugin_id(plugin_id)?;
        if let Some(slot) = self.slots.read().await.get(plugin_id) {
            return Ok(slot.clone());
        }
        let mut map = self.slots.write().await;
        Ok(map
            .entry(plugin_id.to_string())
            .or_insert_with(|| Arc::new(PluginSlot::new()))
            .clone())
    }

    /// Opens an existing plugin store without inserting into `self.slots` when
    /// no database exists on disk (prevents unbounded map growth on probed IDs).
    async fn open_existing(&self, plugin_id: &str) -> Result<Option<(Arc<PluginSlot>, Arc<PluginStore>)>, AppError> {
        validate_plugin_id(plugin_id)?;
        if let Some(slot) = self.existing_slot(plugin_id).await {
            let cached = slot.store.read().await.clone();
            if let Some(store) = cached {
                return Ok(Some((slot, store)));
            }
        }
        let db_path = self.root.join(plugin_id).join("store.db");
        if !tokio::fs::try_exists(&db_path).await.unwrap_or(false) {
            return Ok(None);
        }
        let slot = self.get_or_insert_slot(plugin_id).await?;
        let store = self.open_or_create_slot(plugin_id, &slot, false).await?;
        Ok(store.map(|s| (slot, s)))
    }

    async fn open_or_create(&self, plugin_id: &str) -> Result<(Arc<PluginSlot>, Arc<PluginStore>), AppError> {
        let slot = self.get_or_insert_slot(plugin_id).await?;
        let cached = slot.store.read().await.clone();
        if let Some(store) = cached {
            return Ok((slot, store));
        }
        let store = self
            .open_or_create_slot(plugin_id, &slot, true)
            .await?
            .ok_or_else(|| AppError::Internal("storeOpenFailed".into()))?;
        Ok((slot, store))
    }

    async fn open_or_create_slot(
        &self,
        plugin_id: &str,
        slot: &Arc<PluginSlot>,
        create: bool,
    ) -> Result<Option<Arc<PluginStore>>, AppError> {
        let _guard = slot.open_lock.lock().await;
        if let Some(store) = slot.store.read().await.clone() {
            return Ok(Some(store));
        }
        let dir = self.root.join(plugin_id);
        let db_path = dir.join("store.db");
        if !create && !tokio::fs::try_exists(&db_path).await.unwrap_or(false) {
            return Ok(None);
        }
        if create {
            tokio::fs::create_dir_all(&dir)
                .await
                .map_err(|e| AppError::Internal(format!("store dir: {e}")))?;
            #[cfg(unix)]
            {
                use std::os::unix::fs::PermissionsExt;
                let _ = tokio::fs::set_permissions(&dir, std::fs::Permissions::from_mode(0o700)).await;
            }
        }

        let effective_busy = [self.config.read_timeout, self.config.write_timeout]
            .into_iter()
            .filter(|d| !d.is_zero())
            .fold(self.config.busy_timeout, Duration::min);
        let acquire_timeout = self.config.read_timeout.max(self.config.write_timeout);
        let max_pages = (self.config.max_bytes / PAGE_SIZE).max(MIN_MAX_PAGES);
        let journal_limit = (self.config.max_bytes / 4).max(256 * 1024);

        // Apply `max_page_count`, `journal_size_limit`, and `wal_autocheckpoint`
        // at connection-option level so EVERY pooled or reopened connection
        // enforces the per-plugin hard cap (SQLite `max_page_count` is per-conn).
        let options = SqliteConnectOptions::new()
            .filename(&db_path)
            .create_if_missing(create)
            .journal_mode(SqliteJournalMode::Wal)
            .synchronous(SqliteSynchronous::Normal)
            .busy_timeout(effective_busy)
            .pragma("page_size", PAGE_SIZE.to_string())
            .pragma("max_page_count", max_pages.to_string())
            .pragma("journal_size_limit", journal_limit.to_string())
            .pragma("wal_autocheckpoint", "64")
            .pragma("temp_store", "MEMORY")
            .pragma("foreign_keys", "ON");

        let pool = SqlitePoolOptions::new()
            .max_connections(2)
            .acquire_timeout(acquire_timeout)
            .idle_timeout(Some(Duration::from_secs(300)))
            .connect_with(options)
            .await
            .map_err(|e| map_sqlx_error("store open", e))?;

        init_schema(&pool).await?;

        #[cfg(unix)]
        {
            use std::os::unix::fs::PermissionsExt;
            let _ = tokio::fs::set_permissions(&db_path, std::fs::Permissions::from_mode(0o600)).await;
        }

        let store = Arc::new(PluginStore { pool });
        *slot.store.write().await = Some(store.clone());
        Ok(Some(store))
    }

    /// Reads `[bucket]/[key]` from `[plugin_id]`'s store under `read_timeout`.
    pub async fn get(&self, plugin_id: &str, bucket: &str, key: &str) -> Result<Option<Vec<u8>>, AppError> {
        validate_plugin_id(plugin_id)?;
        validate_ident("bucket", bucket, MAX_BUCKET_BYTES)?;
        validate_ident("key", key, MAX_KEY_BYTES)?;
        let now_ms = now_epoch_ms().min(i64::MAX as u64) as i64;
        self.run_read(async {
            let Some((_, store)) = self.open_existing(plugin_id).await? else {
                return Ok(None);
            };
            let row: Option<(Vec<u8>, Option<i64>)> = sqlx::query_as(
                "SELECT value, expires_at_ms FROM kv_entries WHERE bucket = ? AND key = ?",
            )
            .bind(bucket)
            .bind(key)
            .fetch_optional(&store.pool)
            .await
            .map_err(|e| map_sqlx_error("store get", e))?;
            match row {
                Some((_, Some(exp))) if exp <= now_ms => Ok(None),
                Some((val, _)) => Ok(Some(val)),
                None => Ok(None),
            }
        })
        .await
    }

    /// Writes `[bucket]/[key]` in `[plugin_id]`'s store under `write_timeout`
    /// and enforces the per-plugin byte quota atomically.
    pub async fn set(
        &self,
        plugin_id: &str,
        bucket: &str,
        key: &str,
        value: &[u8],
        ttl_secs: Option<u32>,
    ) -> Result<(), AppError> {
        validate_plugin_id(plugin_id)?;
        validate_ident("bucket", bucket, MAX_BUCKET_BYTES)?;
        validate_ident("key", key, MAX_KEY_BYTES)?;
        if value.len() > MAX_VALUE_BYTES {
            return Err(AppError::ResourceExhausted("storageFull".into()));
        }
        let now_ms = now_epoch_ms();
        let expires_at_ms = ttl_secs.map(|s| {
            now_ms
                .saturating_add(u64::from(s).saturating_mul(1000))
                .min(i64::MAX as u64) as i64
        });
        let updated_at_ms = now_ms.min(i64::MAX as u64) as i64;
        let max_bytes = self.config.max_bytes;

        self.run_write(async {
            let (slot, store) = self.open_or_create(plugin_id).await?;
            let _wguard = slot.write_lock.lock().await;
            let cached = slot.take_cached_logical();
            let mut tx = store.pool.begin().await.map_err(|e| map_sqlx_error("store tx", e))?;

            // Purge expired KV entries first so expired data does not consume quota.
            let purged = sqlx::query(
                "DELETE FROM kv_entries WHERE expires_at_ms IS NOT NULL AND expires_at_ms <= ?",
            )
            .bind(updated_at_ms)
            .execute(&mut *tx)
            .await
            .map(|r| r.rows_affected())
            .unwrap_or(0);

            // Exact UTF-8 byte accounting for overwrite delta and total quota.
            // Never write uncommitted figures back to `slot`'s cache before commit.
            let existing_entry_bytes: i64 = sqlx::query_scalar(
                "SELECT COALESCE(LENGTH(CAST(bucket AS BLOB)) + LENGTH(CAST(key AS BLOB)) + LENGTH(value), 0)
                 FROM kv_entries WHERE bucket = ? AND key = ?",
            )
            .bind(bucket)
            .bind(key)
            .fetch_optional(&mut *tx)
            .await
            .map_err(|e| map_sqlx_error("store quota", e))?
            .unwrap_or(0);
            let incoming_entry_bytes = (bucket.len() + key.len() + value.len()) as u64;
            let cached = if purged == 0 { cached } else { None };
            let projected_logical = project_logical(
                cached,
                &mut tx,
                existing_entry_bytes.max(0) as u64,
                incoming_entry_bytes,
                max_bytes,
            )
            .await?;
            if projected_logical > max_bytes {
                return Err(AppError::ResourceExhausted("storageFull".into()));
            }
            let live_pages = live_page_bytes_conn(&mut tx).await?;
            let net_growth = incoming_entry_bytes.saturating_sub(existing_entry_bytes.max(0) as u64);
            if live_pages.saturating_add(net_growth) > max_bytes {
                return Err(AppError::ResourceExhausted("storageFull".into()));
            }

            sqlx::query(
                "INSERT INTO kv_entries (bucket, key, value, updated_at_ms, expires_at_ms)
                 VALUES (?, ?, ?, ?, ?)
                 ON CONFLICT(bucket, key) DO UPDATE SET
                   value = excluded.value,
                   updated_at_ms = excluded.updated_at_ms,
                   expires_at_ms = excluded.expires_at_ms",
            )
            .bind(bucket)
            .bind(key)
            .bind(value)
            .bind(updated_at_ms)
            .bind(expires_at_ms)
            .execute(&mut *tx)
            .await
            .map_err(|e| map_sqlx_error("store set", e))?;

            tx.commit().await.map_err(|e| map_sqlx_error("store commit", e))?;
            slot.set_cached_logical(Some(projected_logical));
            Ok(())
        })
        .await
    }

    /// Deletes `[bucket]/[key]` from `[plugin_id]`'s store under `write_timeout`.
    pub async fn delete(&self, plugin_id: &str, bucket: &str, key: &str) -> Result<(), AppError> {
        validate_plugin_id(plugin_id)?;
        validate_ident("bucket", bucket, MAX_BUCKET_BYTES)?;
        validate_ident("key", key, MAX_KEY_BYTES)?;
        self.run_write(async {
            let Some((slot, store)) = self.open_existing(plugin_id).await? else {
                return Ok(());
            };
            let _wguard = slot.write_lock.lock().await;
            slot.set_cached_logical(None);
            sqlx::query("DELETE FROM kv_entries WHERE bucket = ? AND key = ?")
                .bind(bucket)
                .bind(key)
                .execute(&store.pool)
                .await
                .map_err(|e| map_sqlx_error("store delete", e))?;
            Ok(())
        })
        .await
    }

    /// Deletes every key in `[bucket]`, returning the number of rows removed.
    pub async fn clear_bucket(&self, plugin_id: &str, bucket: &str) -> Result<u64, AppError> {
        validate_plugin_id(plugin_id)?;
        validate_ident("bucket", bucket, MAX_BUCKET_BYTES)?;
        self.run_write(async {
            let Some((slot, store)) = self.open_existing(plugin_id).await? else {
                return Ok(0);
            };
            let _wguard = slot.write_lock.lock().await;
            slot.set_cached_logical(None);
            let res = sqlx::query("DELETE FROM kv_entries WHERE bucket = ?")
                .bind(bucket)
                .execute(&store.pool)
                .await
                .map_err(|e| map_sqlx_error("store clear_bucket", e))?;
            Ok(res.rows_affected())
        })
        .await
    }

    /// Lists non-expired entries in `[bucket]` matching optional exact
    /// case-sensitive `[prefix]` under `read_timeout`, streaming rows so total
    /// memory never exceeds `MAX_LIST_TOTAL_BYTES`.
    pub async fn list(
        &self,
        plugin_id: &str,
        bucket: &str,
        prefix: Option<&str>,
        limit: u32,
    ) -> Result<Vec<StoreEntry>, AppError> {
        validate_plugin_id(plugin_id)?;
        validate_ident("bucket", bucket, MAX_BUCKET_BYTES)?;
        if let Some(p) = prefix
            && (p.len() > MAX_KEY_BYTES || p.chars().any(char::is_control))
        {
            return Err(AppError::InvalidArgument("invalidPrefix".into()));
        }
        let capped_limit = if limit == 0 {
            MAX_LIST_LIMIT
        } else {
            limit.min(MAX_LIST_LIMIT)
        } as i64;
        let now_ms = now_epoch_ms().min(i64::MAX as u64) as i64;

        self.run_read(async {
            let Some((_, store)) = self.open_existing(plugin_id).await? else {
                return Ok(Vec::new());
            };
            let mut out = Vec::new();
            let mut total_bytes = 0usize;

            let mut collect_row = |(key, value, updated_at_ms, expires_at_ms): (
                String,
                Vec<u8>,
                i64,
                Option<i64>,
            )|
             -> bool {
                total_bytes = total_bytes.saturating_add(key.len() + value.len());
                if total_bytes > MAX_LIST_TOTAL_BYTES && !out.is_empty() {
                    return false;
                }
                out.push(StoreEntry {
                    key,
                    value,
                    updated_at_ms: updated_at_ms.max(0) as u64,
                    expires_at_ms: expires_at_ms.map(|v| v.max(0) as u64),
                });
                true
            };

            match prefix {
                Some(p) if !p.is_empty() => match prefix_upper_bound(p) {
                    Some(upper) => {
                        let mut stream = sqlx::query_as::<_, (String, Vec<u8>, i64, Option<i64>)>(
                            "SELECT key, value, updated_at_ms, expires_at_ms
                             FROM kv_entries
                             WHERE bucket = ?
                               AND key >= ? AND key < ?
                               AND (expires_at_ms IS NULL OR expires_at_ms > ?)
                             ORDER BY key ASC
                             LIMIT ?",
                        )
                        .bind(bucket)
                        .bind(p)
                        .bind(upper)
                        .bind(now_ms)
                        .bind(capped_limit)
                        .fetch(&store.pool);
                        while let Some(row) = stream
                            .try_next()
                            .await
                            .map_err(|e| map_sqlx_error("store list", e))?
                        {
                            if !collect_row(row) {
                                break;
                            }
                        }
                    }
                    None => {
                        let mut stream = sqlx::query_as::<_, (String, Vec<u8>, i64, Option<i64>)>(
                            "SELECT key, value, updated_at_ms, expires_at_ms
                             FROM kv_entries
                             WHERE bucket = ?
                               AND key >= ?
                               AND (expires_at_ms IS NULL OR expires_at_ms > ?)
                             ORDER BY key ASC
                             LIMIT ?",
                        )
                        .bind(bucket)
                        .bind(p)
                        .bind(now_ms)
                        .bind(capped_limit)
                        .fetch(&store.pool);
                        while let Some(row) = stream
                            .try_next()
                            .await
                            .map_err(|e| map_sqlx_error("store list", e))?
                        {
                            if !collect_row(row) {
                                break;
                            }
                        }
                    }
                },
                _ => {
                    let mut stream = sqlx::query_as::<_, (String, Vec<u8>, i64, Option<i64>)>(
                        "SELECT key, value, updated_at_ms, expires_at_ms
                         FROM kv_entries
                         WHERE bucket = ?
                           AND (expires_at_ms IS NULL OR expires_at_ms > ?)
                         ORDER BY key ASC
                         LIMIT ?",
                    )
                    .bind(bucket)
                    .bind(now_ms)
                    .bind(capped_limit)
                    .fetch(&store.pool);
                    while let Some(row) = stream
                        .try_next()
                        .await
                        .map_err(|e| map_sqlx_error("store list", e))?
                    {
                        if !collect_row(row) {
                            break;
                        }
                    }
                }
            }
            Ok(out)
        })
        .await
    }

    /// Appends numeric points to an arbitrary plugin-owned `[series]` (`NS_STORE`)
    /// under `write_timeout`.
    pub async fn append_series(
        &self,
        plugin_id: &str,
        series: &str,
        labels: &[(String, String)],
        points: &[SeriesPoint],
    ) -> Result<(), AppError> {
        validate_plugin_id(plugin_id)?;
        validate_ident("series", series, MAX_SERIES_BYTES)?;
        validate_labels(labels)?;
        if points.is_empty() {
            return Ok(());
        }
        if points.len() > MAX_APPEND_BATCH {
            return Err(AppError::InvalidArgument("batchTooLarge".into()));
        }
        let now_ms = now_epoch_ms();
        let mut rows = Vec::with_capacity(points.len());
        let labels_json = canonical_labels_json(labels);
        for p in points {
            if !p.value.is_finite() {
                return Err(AppError::InvalidArgument("nonFiniteValue".into()));
            }
            let ts = if p.ts_ms == 0 { now_ms } else { p.ts_ms };
            rows.push((
                series.to_string(),
                labels_json.clone(),
                ts.min(i64::MAX as u64) as i64,
                p.value,
            ));
        }

        self.run_write(async { self.insert_series_rows(plugin_id, NS_STORE, &rows).await })
            .await
    }

    /// Persists numeric samples published through `sbm:app/metrics::publish`
    /// into `[plugin_id]`'s isolated `NS_METRICS` namespace under `write_timeout`.
    pub async fn append_metric_samples(
        &self,
        plugin_id: &str,
        samples: &[MetricSample],
    ) -> Result<usize, AppError> {
        validate_plugin_id(plugin_id)?;
        let mut rows = Vec::with_capacity(samples.len());
        for s in samples {
            let Some(num) = numeric_metric_value(&s.value) else {
                continue;
            };
            if !num.is_finite() {
                continue;
            }
            if validate_ident("series", &s.key, MAX_SERIES_BYTES).is_err() {
                continue;
            }
            let labels_json = canonical_labels_json(&s.labels);
            let ts_ms = s.ts_ms.min(i64::MAX as u64) as i64;
            rows.push((s.key.clone(), labels_json, ts_ms, num));
        }
        if rows.is_empty() {
            return Ok(0);
        }
        let count = rows.len();
        self.run_write(async { self.insert_series_rows(plugin_id, NS_METRICS, &rows).await })
            .await?;
        Ok(count)
    }

    async fn insert_series_rows(
        &self,
        plugin_id: &str,
        namespace: &str,
        rows: &[(String, String, i64, f64)],
    ) -> Result<(), AppError> {
        let (slot, store) = self.open_or_create(plugin_id).await?;
        let _wguard = slot.write_lock.lock().await;
        let cached = slot.take_cached_logical();
        let max_bytes = self.config.max_bytes;

        // Upserts may overwrite existing points, so this is an upper bound.
        let est_incoming: u64 = rows
            .iter()
            .map(|(s, l, _, _)| (namespace.len() + s.len() + l.len() + 24) as u64)
            .sum();
        let (live, mut projected) = {
            let mut conn = store
                .pool
                .acquire()
                .await
                .map_err(|e| map_sqlx_error("store acquire", e))?;
            let live = live_page_bytes_conn(&mut conn).await?;
            let projected = project_logical(cached, &mut conn, 0, est_incoming, max_bytes).await?;
            (live, projected)
        };
        if projected > max_bytes || live.saturating_add(est_incoming) > max_bytes {
            trim_oldest_series(&store.pool, namespace).await?;
            projected = logical_used_bytes(&store.pool)
                .await?
                .saturating_add(est_incoming);
            if projected > max_bytes {
                return Err(AppError::ResourceExhausted("storageFull".into()));
            }
        }

        match write_series_tx(&store.pool, namespace, rows).await {
            Ok(()) => {
                slot.set_cached_logical(Some(projected));
                Ok(())
            }
            Err(AppError::ResourceExhausted(ref msg)) if msg == "storageFull" => {
                // Retry once after evicting the oldest series points + reclaiming pages.
                let removed = trim_oldest_series(&store.pool, namespace).await?;
                if removed == 0 {
                    return Err(AppError::ResourceExhausted("storageFull".into()));
                }
                write_series_tx(&store.pool, namespace, rows).await
            }
            Err(e) => Err(e),
        }
    }

    /// Queries plugin-owned `[series]` (`NS_STORE`) within `[from_ms, to_ms]`
    /// downsampled to at most `[max_points]` under `read_timeout`.
    pub async fn query_series(
        &self,
        plugin_id: &str,
        series: &str,
        labels: &[(String, String)],
        from_ms: u64,
        to_ms: u64,
        max_points: usize,
    ) -> Result<Vec<SeriesPoint>, AppError> {
        self.query_series_ns(plugin_id, NS_STORE, series, labels, from_ms, to_ms, max_points)
            .await
    }

    /// Queries host-persisted metric `[series]` (`NS_METRICS`) for the trailing
    /// `[window_secs]` ending at now (`window_secs == 0` queries from the
    /// actual earliest persisted timestamp rather than Unix epoch 0).
    pub async fn query_metric_series_window(
        &self,
        plugin_id: &str,
        series: &str,
        labels: &[(String, String)],
        window_secs: u32,
        max_points: usize,
    ) -> Result<Vec<SeriesPoint>, AppError> {
        validate_plugin_id(plugin_id)?;
        validate_ident("series", series, MAX_SERIES_BYTES)?;
        validate_labels(labels)?;
        let now_ms = now_epoch_ms();
        let labels_json = canonical_labels_json(labels);
        let cap = if max_points == 0 {
            DEFAULT_MAX_POINTS
        } else {
            max_points.min(MAX_QUERY_POINTS)
        };

        self.run_read(async {
            let Some((_, store)) = self.open_existing(plugin_id).await? else {
                return Ok(Vec::new());
            };
            let from_ms = if window_secs == 0 {
                let min_ts: Option<i64> = sqlx::query_scalar(
                    "SELECT MIN(ts_ms) FROM series_points
                     WHERE namespace = ? AND series = ? AND labels_json = ?",
                )
                .bind(NS_METRICS)
                .bind(series)
                .bind(&labels_json)
                .fetch_one(&store.pool)
                .await
                .map_err(|e| map_sqlx_error("store min_ts", e))?;
                match min_ts {
                    Some(ts) => ts.max(0) as u64,
                    None => return Ok(Vec::new()),
                }
            } else {
                now_ms.saturating_sub(u64::from(window_secs).saturating_mul(1000))
            };
            query_series_on_pool(
                &store.pool,
                NS_METRICS,
                series,
                &labels_json,
                from_ms,
                now_ms.max(from_ms.saturating_add(1)),
                cap,
            )
            .await
        })
        .await
    }

    #[allow(clippy::too_many_arguments)]
    async fn query_series_ns(
        &self,
        plugin_id: &str,
        namespace: &str,
        series: &str,
        labels: &[(String, String)],
        from_ms: u64,
        to_ms: u64,
        max_points: usize,
    ) -> Result<Vec<SeriesPoint>, AppError> {
        validate_plugin_id(plugin_id)?;
        validate_ident("series", series, MAX_SERIES_BYTES)?;
        validate_labels(labels)?;
        if to_ms < from_ms {
            return Ok(Vec::new());
        }
        let cap = if max_points == 0 {
            DEFAULT_MAX_POINTS
        } else {
            max_points.min(MAX_QUERY_POINTS)
        };
        let labels_json = canonical_labels_json(labels);
        self.run_read(async {
            let Some((_, store)) = self.open_existing(plugin_id).await? else {
                return Ok(Vec::new());
            };
            query_series_on_pool(&store.pool, namespace, series, &labels_json, from_ms, to_ms, cap)
                .await
        })
        .await
    }

    /// Deletes all plugin-owned points stored under `[series]` (`NS_STORE`).
    pub async fn delete_series(&self, plugin_id: &str, series: &str) -> Result<u64, AppError> {
        validate_plugin_id(plugin_id)?;
        validate_ident("series", series, MAX_SERIES_BYTES)?;
        self.run_write(async {
            let Some((slot, store)) = self.open_existing(plugin_id).await? else {
                return Ok(0);
            };
            let _wguard = slot.write_lock.lock().await;
            slot.set_cached_logical(None);
            let res = sqlx::query("DELETE FROM series_points WHERE namespace = ? AND series = ?")
                .bind(NS_STORE)
                .bind(series)
                .execute(&store.pool)
                .await
                .map_err(|e| map_sqlx_error("store delete_series", e))?;
            Ok(res.rows_affected())
        })
        .await
    }

    /// Deletes all host-persisted metric points (`NS_METRICS`) for `[plugin_id]`,
    /// leaving plugin-owned `NS_STORE` series and `kv_entries` untouched.
    pub async fn delete_metric_series(&self, plugin_id: &str) -> Result<u64, AppError> {
        validate_plugin_id(plugin_id)?;
        self.run_write(async {
            let Some((slot, store)) = self.open_existing(plugin_id).await? else {
                return Ok(0);
            };
            let _wguard = slot.write_lock.lock().await;
            slot.set_cached_logical(None);
            let res = sqlx::query("DELETE FROM series_points WHERE namespace = ?")
                .bind(NS_METRICS)
                .execute(&store.pool)
                .await
                .map_err(|e| map_sqlx_error("store delete_metric_series", e))?;
            Ok(res.rows_affected())
        })
        .await
    }

    /// Returns current storage usage and configured hard byte quota.
    pub async fn usage(&self, plugin_id: &str) -> Result<StoreUsage, AppError> {
        validate_plugin_id(plugin_id)?;
        let max_bytes = self.config.max_bytes;
        self.run_read(async {
            let Some((_, store)) = self.open_existing(plugin_id).await? else {
                return Ok(StoreUsage {
                    used_bytes: 0,
                    max_bytes,
                });
            };
            let live = live_page_bytes(&store.pool).await?;
            let logical = logical_used_bytes(&store.pool).await?;
            Ok(StoreUsage {
                used_bytes: live.max(logical),
                max_bytes,
            })
        })
        .await
    }

    /// Closes `[plugin_id]`'s SQLite pool, deletes its isolated store folder,
    /// and evicts its slot from `self.slots`.
    pub async fn remove_plugin(&self, plugin_id: &str) {
        if validate_plugin_id(plugin_id).is_err() {
            return;
        }
        let slot = self.existing_slot(plugin_id).await;
        if let Some(slot) = slot {
            let _oguard = slot.open_lock.lock().await;
            let _wguard = slot.write_lock.lock().await;
            slot.set_cached_logical(None);
            let existing = slot.store.write().await.take();
            if let Some(store) = existing {
                store.pool.close().await;
            }
            let dir = self.root.join(plugin_id);
            if tokio::fs::try_exists(&dir).await.unwrap_or(false)
                && let Err(e) = tokio::fs::remove_dir_all(&dir).await
            {
                warn!("plugin store {plugin_id}: removing {}: {e}", dir.display());
            }
            let mut map = self.slots.write().await;
            if let Some(current) = map.get(plugin_id)
                && Arc::ptr_eq(current, &slot)
            {
                map.remove(plugin_id);
            }
        } else {
            let dir = self.root.join(plugin_id);
            if tokio::fs::try_exists(&dir).await.unwrap_or(false)
                && let Err(e) = tokio::fs::remove_dir_all(&dir).await
            {
                warn!("plugin store {plugin_id}: removing {}: {e}", dir.display());
            }
        }
    }

    /// Periodic maintenance across all per-plugin stores: removes expired KV
    /// entries, trims series older than `retention_days` (when > 0), and
    /// reclaims free pages under a dedicated 30s maintenance timeout.
    pub async fn cleanup_all(&self, retention_days: u32) {
        let mut rd = match tokio::fs::read_dir(&self.root).await {
            Ok(rd) => rd,
            Err(_) => return,
        };
        let now_ms = now_epoch_ms().min(i64::MAX as u64) as i64;
        let cutoff_ms = if retention_days > 0 {
            Some(now_ms.saturating_sub(i64::from(retention_days) * 86_400 * 1000))
        } else {
            None
        };
        while let Ok(Some(entry)) = rd.next_entry().await {
            let path = entry.path();
            if !path.is_dir() || !tokio::fs::try_exists(path.join("store.db")).await.unwrap_or(false) {
                continue;
            }
            let Some(plugin_id) = path.file_name().and_then(|n| n.to_str()) else {
                continue;
            };
            if validate_plugin_id(plugin_id).is_err() {
                continue;
            }
            let res = tokio::time::timeout(CLEANUP_TIMEOUT, async {
                let Some((slot, store)) = self.open_existing(plugin_id).await? else {
                    return Ok::<(), AppError>(());
                };
                let _wguard = slot.write_lock.lock().await;
                slot.set_cached_logical(None);
                sqlx::query(
                    "DELETE FROM kv_entries WHERE expires_at_ms IS NOT NULL AND expires_at_ms <= ?",
                )
                .bind(now_ms)
                .execute(&store.pool)
                .await
                .map_err(|e| map_sqlx_error("cleanup kv", e))?;
                if let Some(cutoff) = cutoff_ms {
                    sqlx::query("DELETE FROM series_points WHERE ts_ms < ?")
                        .bind(cutoff)
                        .execute(&store.pool)
                        .await
                        .map_err(|e| map_sqlx_error("cleanup series", e))?;
                }
                let _ = sqlx::query("PRAGMA incremental_vacuum").execute(&store.pool).await;
                let _ = sqlx::query("PRAGMA wal_checkpoint(TRUNCATE)")
                    .execute(&store.pool)
                    .await;
                Ok(())
            })
            .await;
            match res {
                Ok(Ok(())) => {}
                Ok(Err(e)) => warn!(app = %plugin_id, "plugin store cleanup failed: {e:?}"),
                Err(_) => warn!(app = %plugin_id, "plugin store cleanup timed out"),
            }
        }
    }

    async fn run_read<T>(&self, fut: impl std::future::Future<Output = Result<T, AppError>>) -> Result<T, AppError> {
        if self.config.read_timeout.is_zero() {
            return Err(AppError::DeadlineExceeded);
        }
        tokio::time::timeout(self.config.read_timeout, fut)
            .await
            .map_err(|_| AppError::DeadlineExceeded)?
    }

    async fn run_write<T>(&self, fut: impl std::future::Future<Output = Result<T, AppError>>) -> Result<T, AppError> {
        if self.config.write_timeout.is_zero() {
            return Err(AppError::DeadlineExceeded);
        }
        tokio::time::timeout(self.config.write_timeout, fut)
            .await
            .map_err(|_| AppError::DeadlineExceeded)?
    }

    /// Root path of all plugin stores (for tests/diagnostics).
    pub fn root(&self) -> &Path {
        &self.root
    }
}

async fn init_schema(pool: &SqlitePool) -> Result<(), AppError> {
    let mut conn = pool.acquire().await.map_err(|e| map_sqlx_error("store acquire", e))?;
    let page_count: i64 = sqlx::query_scalar("PRAGMA page_count")
        .fetch_one(&mut *conn)
        .await
        .map_err(|e| map_sqlx_error("store pragma", e))?;
    if page_count == 0 {
        let _ = sqlx::query("PRAGMA auto_vacuum = INCREMENTAL")
            .execute(&mut *conn)
            .await;
    }

    sqlx::query(
        "CREATE TABLE IF NOT EXISTS kv_entries (
            bucket        TEXT NOT NULL,
            key           TEXT NOT NULL,
            value         BLOB NOT NULL,
            updated_at_ms INTEGER NOT NULL,
            expires_at_ms INTEGER,
            PRIMARY KEY (bucket, key)
        )",
    )
    .execute(&mut *conn)
    .await
    .map_err(|e| map_sqlx_error("store schema kv", e))?;

    sqlx::query(
        "CREATE INDEX IF NOT EXISTS idx_kv_expires
         ON kv_entries (expires_at_ms) WHERE expires_at_ms IS NOT NULL",
    )
    .execute(&mut *conn)
    .await
    .map_err(|e| map_sqlx_error("store schema kv_idx", e))?;

    sqlx::query(
        "CREATE TABLE IF NOT EXISTS series_points (
            namespace   TEXT NOT NULL,
            series      TEXT NOT NULL,
            labels_json TEXT NOT NULL,
            ts_ms       INTEGER NOT NULL,
            value       REAL NOT NULL,
            PRIMARY KEY (namespace, series, labels_json, ts_ms)
        )",
    )
    .execute(&mut *conn)
    .await
    .map_err(|e| map_sqlx_error("store schema series", e))?;

    sqlx::query("CREATE INDEX IF NOT EXISTS idx_series_ts ON series_points (namespace, ts_ms)")
        .execute(&mut *conn)
        .await
        .map_err(|e| map_sqlx_error("store schema series_idx", e))?;

    Ok(())
}

async fn query_series_on_pool(
    pool: &SqlitePool,
    namespace: &str,
    series: &str,
    labels_json: &str,
    from_ms: u64,
    to_ms: u64,
    cap: usize,
) -> Result<Vec<SeriesPoint>, AppError> {
    let from_i = from_ms.min(i64::MAX as u64) as i64;
    let to_i = to_ms.min(i64::MAX as u64) as i64;
    let span_ms = to_ms.saturating_sub(from_ms);
    let bucket_ms = (span_ms / cap as u64).saturating_add(1).min(i64::MAX as u64) as i64;

    // Align buckets on a fixed epoch grid (`ts_ms / bucket_ms`) so multiple
    // series queried for the same window produce identical timestamps and
    // never fracture multi-series charts into staggered null gaps.
    let mut rows: Vec<(i64, f64)> = if span_ms > cap as u64 {
        sqlx::query_as(
            "SELECT ((ts_ms / ?) * ?) AS bucket_ts, AVG(value) AS value
             FROM series_points
             WHERE namespace = ? AND series = ? AND labels_json = ? AND ts_ms >= ? AND ts_ms <= ?
             GROUP BY (ts_ms / ?)
             ORDER BY bucket_ts DESC
             LIMIT ?",
        )
        .bind(bucket_ms)
        .bind(bucket_ms)
        .bind(namespace)
        .bind(series)
        .bind(labels_json)
        .bind(from_i)
        .bind(to_i)
        .bind(bucket_ms)
        .bind(cap as i64)
        .fetch_all(pool)
        .await
        .map_err(|e| map_sqlx_error("store query_series", e))?
    } else {
        sqlx::query_as(
            "SELECT ts_ms, value
             FROM series_points
             WHERE namespace = ? AND series = ? AND labels_json = ? AND ts_ms >= ? AND ts_ms <= ?
             ORDER BY ts_ms DESC
             LIMIT ?",
        )
        .bind(namespace)
        .bind(series)
        .bind(labels_json)
        .bind(from_i)
        .bind(to_i)
        .bind(cap as i64)
        .fetch_all(pool)
        .await
        .map_err(|e| map_sqlx_error("store query_series", e))?
    };

    rows.reverse();
    Ok(rows
        .into_iter()
        .filter(|(_, v)| v.is_finite())
        .map(|(ts, value)| SeriesPoint {
            ts_ms: ts.max(0) as u64,
            value,
        })
        .collect())
}

async fn write_series_tx(
    pool: &SqlitePool,
    namespace: &str,
    rows: &[(String, String, i64, f64)],
) -> Result<(), AppError> {
    let mut tx = pool.begin().await.map_err(|e| map_sqlx_error("store tx", e))?;
    for (series, labels_json, ts_ms, value) in rows {
        sqlx::query(
            "INSERT INTO series_points (namespace, series, labels_json, ts_ms, value)
             VALUES (?, ?, ?, ?, ?)
             ON CONFLICT(namespace, series, labels_json, ts_ms)
             DO UPDATE SET value = excluded.value",
        )
        .bind(namespace)
        .bind(series)
        .bind(labels_json)
        .bind(ts_ms)
        .bind(value)
        .execute(&mut *tx)
        .await
        .map_err(|e| map_sqlx_error("store series insert", e))?;
    }
    tx.commit().await.map_err(|e| map_sqlx_error("store tx commit", e))
}

async fn trim_oldest_series(pool: &SqlitePool, namespace: &str) -> Result<u64, AppError> {
    let deleted = sqlx::query(
        "DELETE FROM series_points WHERE rowid IN (
            SELECT rowid FROM series_points WHERE namespace = ? ORDER BY ts_ms ASC
            LIMIT (SELECT MAX(COUNT(*) / 6, 1) FROM series_points WHERE namespace = ?)
        )",
    )
    .bind(namespace)
    .bind(namespace)
    .execute(pool)
    .await
    .map_err(|e| map_sqlx_error("store trim series", e))?
    .rows_affected();
    if deleted > 0 {
        let _ = sqlx::query("PRAGMA incremental_vacuum").execute(pool).await;
    }
    Ok(deleted)
}

async fn live_page_bytes(pool: &SqlitePool) -> Result<u64, AppError> {
    let mut conn = pool.acquire().await.map_err(|e| map_sqlx_error("store acquire", e))?;
    live_page_bytes_conn(&mut conn).await
}

async fn live_page_bytes_conn(conn: &mut sqlx::SqliteConnection) -> Result<u64, AppError> {
    let page_count: i64 = sqlx::query_scalar("PRAGMA page_count")
        .fetch_one(&mut *conn)
        .await
        .map_err(|e| map_sqlx_error("store page_count", e))?;
    let freelist: i64 = sqlx::query_scalar("PRAGMA freelist_count")
        .fetch_one(&mut *conn)
        .await
        .map_err(|e| map_sqlx_error("store freelist_count", e))?;
    let page_size: i64 = sqlx::query_scalar("PRAGMA page_size")
        .fetch_one(&mut *conn)
        .await
        .map_err(|e| map_sqlx_error("store page_size", e))?;
    Ok((page_count - freelist).max(0) as u64 * page_size.max(0) as u64)
}

async fn logical_used_bytes(pool: &SqlitePool) -> Result<u64, AppError> {
    let mut conn = pool.acquire().await.map_err(|e| map_sqlx_error("store acquire", e))?;
    logical_used_bytes_conn(&mut conn).await
}

/// Projects logical bytes after a write that replaces `removed` bytes with
/// `incoming` bytes. Trusts the `cached` upper bound while the projection fits
/// `max_bytes`, and recomputes the exact figure before reporting an overflow.
async fn project_logical(
    cached: Option<u64>,
    conn: &mut sqlx::SqliteConnection,
    removed: u64,
    incoming: u64,
    max_bytes: u64,
) -> Result<u64, AppError> {
    let project = |base: u64| base.saturating_sub(removed).saturating_add(incoming);
    if let Some(bound) = cached
        && project(bound) <= max_bytes
    {
        return Ok(project(bound));
    }
    Ok(project(logical_used_bytes_conn(conn).await?))
}

async fn logical_used_bytes_conn(conn: &mut sqlx::SqliteConnection) -> Result<u64, AppError> {
    let kv_bytes: i64 = sqlx::query_scalar(
        "SELECT COALESCE(SUM(LENGTH(CAST(bucket AS BLOB)) + LENGTH(CAST(key AS BLOB)) + LENGTH(value)), 0)
         FROM kv_entries",
    )
    .fetch_one(&mut *conn)
    .await
    .map_err(|e| map_sqlx_error("store kv_bytes", e))?;
    let series_bytes: i64 = sqlx::query_scalar(
        "SELECT COALESCE(SUM(LENGTH(CAST(namespace AS BLOB)) + LENGTH(CAST(series AS BLOB)) + LENGTH(CAST(labels_json AS BLOB)) + 24), 0)
         FROM series_points",
    )
    .fetch_one(&mut *conn)
    .await
    .map_err(|e| map_sqlx_error("store series_bytes", e))?;
    Ok(kv_bytes.max(0) as u64 + series_bytes.max(0) as u64)
}

fn map_sqlx_error(ctx: &str, err: sqlx::Error) -> AppError {
    if let sqlx::Error::Database(ref db_err) = err {
        let code = db_err.code().unwrap_or_default();
        let msg = db_err.message().to_ascii_lowercase();
        if code == "13" || msg.contains("database or disk is full") {
            return AppError::ResourceExhausted("storageFull".into());
        }
        if code == "5" || code == "6" || msg.contains("database is locked") || msg.contains("busy") {
            return AppError::DeadlineExceeded;
        }
    }
    if matches!(err, sqlx::Error::PoolTimedOut) {
        return AppError::DeadlineExceeded;
    }
    AppError::Internal(format!("{ctx}: {err}"))
}

fn validate_plugin_id(id: &str) -> Result<(), AppError> {
    let ok = !id.is_empty()
        && id.len() <= 64
        && !id.contains("..")
        && id
            .bytes()
            .all(|b| b.is_ascii_lowercase() || b.is_ascii_digit() || matches!(b, b'.' | b'_' | b'-'))
        && id.as_bytes().first().is_some_and(|b| b.is_ascii_alphanumeric())
        && id
            .as_bytes()
            .last()
            .is_some_and(|b| b.is_ascii_alphanumeric() || *b == b'_');
    if ok {
        Ok(())
    } else {
        Err(AppError::InvalidArgument("invalidPluginId".into()))
    }
}

fn validate_ident(name: &str, value: &str, max_bytes: usize) -> Result<(), AppError> {
    if value.is_empty() || value.len() > max_bytes || value.chars().any(char::is_control) {
        return Err(AppError::InvalidArgument(format!("invalid_{name}")));
    }
    Ok(())
}

fn validate_labels(labels: &[(String, String)]) -> Result<(), AppError> {
    if labels.len() > MAX_LABELS {
        return Err(AppError::InvalidArgument("tooManyLabels".into()));
    }
    let mut seen = std::collections::BTreeSet::new();
    for (k, v) in labels {
        validate_ident("label_key", k, MAX_LABEL_KEY_BYTES)?;
        if !seen.insert(k.as_str()) {
            return Err(AppError::InvalidArgument("duplicateLabelKey".into()));
        }
        if v.len() > MAX_LABEL_VAL_BYTES || v.chars().any(char::is_control) {
            return Err(AppError::InvalidArgument("invalid_label_value".into()));
        }
    }
    Ok(())
}

/// Computes the tight UTF-8 binary upper bound for exact case-sensitive prefix
/// range scans (`key >= prefix AND key < upper`), utilizing the primary key
/// B-tree index without SQLite's case-insensitive `LIKE`.
fn prefix_upper_bound(prefix: &str) -> Option<String> {
    let mut chars: Vec<char> = prefix.chars().collect();
    while let Some(last) = chars.pop() {
        let code = u32::from(last);
        let next = if code == 0xD7FF {
            Some(0xE000)
        } else if code < 0x10_FFFF {
            Some(code + 1)
        } else {
            None
        };
        if let Some(n) = next
            && let Some(ch) = char::from_u32(n)
        {
            chars.push(ch);
            return Some(chars.into_iter().collect());
        }
    }
    None
}

/// Extracts `<publisher>.<name>` from a plugin metric key (`plugin.<publisher>.<name>.<metric>`).
pub fn extract_plugin_id(metric_key: &str) -> Option<&str> {
    let rest = metric_key.strip_prefix("plugin.")?;
    let first_dot = rest.find('.')?;
    let after_first = &rest[first_dot + 1..];
    let second_dot = after_first.find('.')?;
    let plugin_id = &rest[..first_dot + 1 + second_dot];
    if first_dot == 0 || second_dot == 0 {
        return None;
    }
    Some(plugin_id)
}

/// Canonical JSON encoding of a sorted, deduplicated label list.
pub fn canonical_labels_json(labels: &[(String, String)]) -> String {
    if labels.is_empty() {
        return "[]".to_string();
    }
    let mut sorted = labels.to_vec();
    sorted.sort();
    sorted.dedup();
    serde_json::to_string(&sorted).unwrap_or_else(|_| "[]".to_string())
}

fn numeric_metric_value(value: &MetricValue) -> Option<f64> {
    match value {
        MetricValue::Gauge(v) | MetricValue::Ratio(v) => Some(*v),
        MetricValue::Counter(v) => Some(*v as f64),
        MetricValue::Text(_) | MetricValue::State(_) => None,
    }
}

/// Merges historical SQLite points with newer live in-memory points without
/// duplicating timestamps, while capping the output to `[max_points]` without
/// truncating the oldest historical endpoint.
pub fn merge_series(
    mut historical: Vec<SeriesPoint>,
    live: Vec<SeriesPoint>,
    max_points: usize,
) -> Vec<SeriesPoint> {
    let cap = max_points.max(1);
    if historical.is_empty() {
        return downsample_slice(&live, cap);
    }
    let last_hist_ts = historical.last().map(|p| p.ts_ms).unwrap_or(0);
    for p in live {
        if p.ts_ms > last_hist_ts {
            historical.push(p);
        }
    }
    if historical.len() <= cap {
        return historical;
    }
    downsample_slice(&historical, cap)
}

fn downsample_slice(points: &[SeriesPoint], max_points: usize) -> Vec<SeriesPoint> {
    if points.len() <= max_points || max_points == 0 {
        return points.to_vec();
    }
    if max_points == 1 {
        return vec![points[points.len() - 1]];
    }
    let mut out = Vec::with_capacity(max_points);
    let last_idx = points.len() - 1;
    let denom = (max_points - 1) as f64;
    for i in 0..max_points {
        let idx = ((i as f64 * last_idx as f64) / denom).round() as usize;
        out.push(points[idx.min(last_idx)]);
    }
    out
}

fn now_epoch_ms() -> u64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_millis() as u64)
        .unwrap_or(0)
}

#[cfg(test)]
mod tests {
    use super::*;
    use sqlx::Connection;

    fn temp_root(tag: &str) -> PathBuf {
        let dir = std::env::temp_dir().join(format!(
            "sbm-plugin-store-{tag}-{}-{}",
            std::process::id(),
            now_epoch_ms()
        ));
        let _ = std::fs::remove_dir_all(&dir);
        dir
    }

    #[tokio::test]
    async fn isolates_plugins_supports_arbitrary_kv_ttl_and_series_downsampling() {
        let root = temp_root("crud");
        let mgr = PluginStoreManager::new(root.clone());

        // Arbitrary buckets & keys per plugin (no fixed table names required).
        mgr.set("serverbox.gpu", "profiles", "rtx4090", br#"{"tdp":450}"#, None)
            .await
            .unwrap();
        mgr.set("serverbox.gpu", "cache", "ephemeral", b"gone", Some(0))
            .await
            .unwrap();
        mgr.set("serverbox.battery", "profiles", "rtx4090", b"isolated", None)
            .await
            .unwrap();

        assert_eq!(
            mgr.get("serverbox.gpu", "profiles", "rtx4090").await.unwrap().as_deref(),
            Some(&br#"{"tdp":450}"#[..])
        );
        assert_eq!(
            mgr.get("serverbox.battery", "profiles", "rtx4090").await.unwrap().as_deref(),
            Some(&b"isolated"[..])
        );
        // TTL=0 expires immediately.
        assert_eq!(mgr.get("serverbox.gpu", "cache", "ephemeral").await.unwrap(), None);

        // Separate SQLite files exist per plugin.
        assert!(root.join("serverbox.gpu/store.db").exists());
        assert!(root.join("serverbox.battery/store.db").exists());

        // Case-sensitive binary prefix scan (no LIKE wildcard or case bleed).
        mgr.set("serverbox.gpu", "logs", "100%_ok", b"a", None).await.unwrap();
        mgr.set("serverbox.gpu", "logs", "1000_no", b"b", None).await.unwrap();
        mgr.set("serverbox.gpu", "logs", "Foo_upper", b"c", None).await.unwrap();
        mgr.set("serverbox.gpu", "logs", "foo_lower", b"d", None).await.unwrap();
        let listed = mgr.list("serverbox.gpu", "logs", Some("100%_"), 10).await.unwrap();
        assert_eq!(listed.len(), 1);
        assert_eq!(listed[0].key, "100%_ok");
        let case_listed = mgr.list("serverbox.gpu", "logs", Some("Foo"), 10).await.unwrap();
        assert_eq!(case_listed.len(), 1);
        assert_eq!(case_listed[0].key, "Foo_upper");

        // Store series (`NS_STORE`) and metric series (`NS_METRICS`) are strictly isolated.
        let base_ms: u64 = 1_700_000_000_000;
        let pts: Vec<SeriesPoint> = (0..500u64)
            .map(|i| SeriesPoint {
                ts_ms: base_ms + i * 60_000,
                value: 20.0 + (i % 50) as f64,
            })
            .collect();
        mgr.append_series("serverbox.gpu", "plugin.serverbox.gpu.spoof", &[("gpu".into(), "0".into())], &pts)
            .await
            .unwrap();
        let spoof_metric = mgr
            .query_metric_series_window(
                "serverbox.gpu",
                "plugin.serverbox.gpu.spoof",
                &[("gpu".into(), "0".into())],
                0,
                60,
            )
            .await
            .unwrap();
        assert!(spoof_metric.is_empty(), "store::append_series must never leak into metric series");

        let downsampled = mgr
            .query_series(
                "serverbox.gpu",
                "plugin.serverbox.gpu.spoof",
                &[("gpu".into(), "0".into())],
                base_ms,
                base_ms + 500 * 60_000,
                60,
            )
            .await
            .unwrap();
        assert!(downsampled.len() <= 60);
        assert!(downsampled.len() >= 40);

        // Non-existent plugin queries must not pollute `self.slots`.
        assert_eq!(mgr.get("acme.missing", "b", "k").await.unwrap(), None);
        assert!(!mgr.slots.read().await.contains_key("acme.missing"));

        // Removing serverbox.gpu deletes its store & slot without affecting serverbox.battery.
        mgr.remove_plugin("serverbox.gpu").await;
        assert!(!root.join("serverbox.gpu").exists());
        assert!(!mgr.slots.read().await.contains_key("serverbox.gpu"));
        assert_eq!(
            mgr.get("serverbox.battery", "profiles", "rtx4090").await.unwrap().as_deref(),
            Some(&b"isolated"[..])
        );

        let _ = std::fs::remove_dir_all(&root);
    }

    #[tokio::test]
    async fn enforces_per_plugin_size_quota() {
        let root = temp_root("quota");
        let cfg = PluginStoreConfig {
            max_bytes: 64 * 1024,
            ..Default::default()
        };
        let mgr = PluginStoreManager::with_config(root.clone(), cfg);

        // Small write fits; overwriting same key near quota succeeds without double-counting.
        mgr.set("acme.alpha", "blobs", "small", &vec![1u8; 4096], None)
            .await
            .unwrap();
        mgr.set("acme.alpha", "blobs", "small", &vec![3u8; 4096], None)
            .await
            .unwrap();

        // Oversized write exceeding the 64 KiB quota is rejected with storageFull.
        let err = mgr
            .set("acme.alpha", "blobs", "huge", &vec![2u8; 56 * 1024], None)
            .await
            .unwrap_err();
        assert!(matches!(err, AppError::ResourceExhausted(ref s) if s == "storageFull"));

        let usage = mgr.usage("acme.alpha").await.unwrap();
        assert_eq!(usage.max_bytes, 64 * 1024);
        assert!(usage.used_bytes > 0 && usage.used_bytes <= usage.max_bytes);

        let _ = std::fs::remove_dir_all(&root);
    }

    #[tokio::test]
    async fn upsert_inflated_cache_does_not_reject_fitting_writes() {
        let root = temp_root("quota-drift");
        let cfg = PluginStoreConfig {
            max_bytes: 64 * 1024,
            ..Default::default()
        };
        let mgr = PluginStoreManager::with_config(root.clone(), cfg);
        mgr.set("acme.alpha", "b", "base", &vec![1u8; 8 * 1024], None)
            .await
            .unwrap();
        // Re-upserting the same 100 points keeps the real size flat while the
        // cached upper bound grows by ~3.2 KB per batch (~56 KB after 15).
        let pts: Vec<SeriesPoint> = (1..=100)
            .map(|ts| SeriesPoint {
                ts_ms: ts,
                value: 1.0,
            })
            .collect();
        for _ in 0..15 {
            mgr.append_series("acme.alpha", "s", &[], &pts).await.unwrap();
        }
        mgr.set("acme.alpha", "b", "more", &vec![2u8; 16 * 1024], None)
            .await
            .unwrap();
        let usage = mgr.usage("acme.alpha").await.unwrap();
        assert!(usage.used_bytes <= usage.max_bytes);

        let _ = std::fs::remove_dir_all(&root);
    }

    #[tokio::test]
    async fn enforces_read_and_write_timeouts() {
        let root = temp_root("timeout");
        // Initialize the database with generous default timeouts so slow CI
        // filesystems (e.g. Windows) do not trip the tight deadline during setup.
        let setup_mgr = PluginStoreManager::with_config(
            root.clone(),
            PluginStoreConfig {
                max_bytes: 1024 * 1024,
                ..Default::default()
            },
        );
        setup_mgr.set("acme.slow", "b", "k", b"v1", None).await.unwrap();
        drop(setup_mgr);

        let cfg = PluginStoreConfig {
            max_bytes: 1024 * 1024,
            read_timeout: Duration::from_millis(300),
            write_timeout: Duration::from_millis(300),
            busy_timeout: Duration::from_millis(50),
        };
        let mgr = PluginStoreManager::with_config(root.clone(), cfg);
        assert_eq!(
            mgr.get("acme.slow", "b", "k").await.unwrap().as_deref(),
            Some(&b"v1"[..])
        );

        // Hold an EXCLUSIVE lock on acme.slow's SQLite file from an external connection.
        let db_path = root.join("acme.slow/store.db");
        let mut blocker = sqlx::SqliteConnection::connect_with(
            &SqliteConnectOptions::new().filename(&db_path),
        )
        .await
        .unwrap();
        sqlx::query("BEGIN EXCLUSIVE").execute(&mut blocker).await.unwrap();

        // Write must fail quickly with DeadlineExceeded (within write_timeout).
        let t0 = std::time::Instant::now();
        let write_err = mgr.set("acme.slow", "b", "k2", b"v2", None).await.unwrap_err();
        assert!(matches!(write_err, AppError::DeadlineExceeded));
        assert!(t0.elapsed() < Duration::from_secs(2));

        // Verify a zero read_timeout fails immediately with DeadlineExceeded.
        let zero_read = PluginStoreManager::with_config(
            root.clone(),
            PluginStoreConfig {
                read_timeout: Duration::ZERO,
                ..cfg
            },
        );
        let read_err = zero_read.get("acme.slow", "b", "k").await.unwrap_err();
        assert!(matches!(read_err, AppError::DeadlineExceeded));

        sqlx::query("ROLLBACK").execute(&mut blocker).await.unwrap();
        drop(blocker);
        let _ = std::fs::remove_dir_all(&root);
    }
}
