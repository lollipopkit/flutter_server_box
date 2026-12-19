//! Shared per-target metric data plane (`sbm:app/metrics`) with bounded
//! ring-buffer time series and strict namespace/permission isolation.
//!
//! Both ServerBox App (`sbm_ffi`) and ServerBox Monitor (`Apps`) share this
//! store so host core telemetry (`core.*`) and plugin metrics (`plugin.<id>.*`)
//! flow through one typed, zero-FFI-hop data plane.

use std::collections::{BTreeMap, HashMap, VecDeque};
use std::sync::RwLock;
use std::time::{SystemTime, UNIX_EPOCH};

use serde::{Deserialize, Serialize};

use crate::runtime::AppError;

pub const MAX_SERIES_POINTS: usize = 300;
pub const MAX_PUBLISH_BATCH: usize = 128;
pub const MAX_CORE_PUBLISH_BATCH: usize = 512;
pub const MAX_SERIES_PER_PLUGIN: usize = 128;
pub const MAX_CORE_SERIES_PER_TARGET: usize = 512;
pub const MAX_TARGETS: usize = 128;
pub const MAX_LABELS_PER_SAMPLE: usize = 8;
pub const MAX_KEY_LEN: usize = 128;
pub const MAX_LABEL_LEN: usize = 64;
pub const MAX_TEXT_LEN: usize = 256;
pub const MAX_UNIT_LEN: usize = 32;
pub const MAX_QUERY_RESULTS: usize = 512;

/// Typed value of a metric sample.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(tag = "kind", content = "value", rename_all = "camelCase")]
pub enum MetricValue {
    Gauge(f64),
    Counter(u64),
    Ratio(f64),
    Text(String),
    State(String),
}

impl MetricValue {
    pub fn as_f64(&self) -> Option<f64> {
        match *self {
            Self::Gauge(v) | Self::Ratio(v) => Some(v),
            Self::Counter(v) => Some(v as f64),
            Self::Text(_) | Self::State(_) => None,
        }
    }
}

/// A single metric reading at a point in time.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct MetricSample {
    pub key: String,
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub labels: Vec<(String, String)>,
    pub value: MetricValue,
    pub ts_ms: u64,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub unit: Option<String>,
}

/// One point in a numeric metric's time-series ring buffer.
#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct SeriesPoint {
    pub ts_ms: u64,
    pub value: f64,
}

#[derive(Debug, Clone, PartialEq, Eq, Hash, PartialOrd, Ord)]
struct SeriesId {
    key: String,
    labels: Vec<(String, String)>,
}

struct StoredSeries {
    owner: String,
    latest: MetricSample,
    points: VecDeque<SeriesPoint>,
}

#[derive(Default)]
struct TargetBucket {
    revision: u64,
    last_updated_ms: u64,
    series: BTreeMap<SeriesId, StoredSeries>,
    owner_counts: HashMap<String, usize>,
}

#[derive(Default)]
struct MetricState {
    targets: HashMap<String, TargetBucket>,
    /// Monotonic invalidation counters bumped on `remove_target` so in-flight
    /// plugin calls from a replaced/deleted host cannot resurrect stale samples.
    target_epochs: HashMap<String, u64>,
    /// Monotonic invalidation counters bumped on `remove_plugin` so in-flight
    /// calls/jobs from a disabled/removed plugin cannot recreate cleared series.
    plugin_epochs: HashMap<String, u64>,
}

/// Thread-safe bounded metric store partitioned by target server ID.
#[derive(Default)]
pub struct MetricStore {
    state: RwLock<MetricState>,
}

fn now_ms() -> u64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_millis() as u64)
        .unwrap_or(0)
}

fn valid_metric_key(key: &str) -> bool {
    if key.is_empty() || key.len() > MAX_KEY_LEN {
        return false;
    }
    if key.starts_with('.') || key.ends_with('.') || key.contains("..") {
        return false;
    }
    key.bytes()
        .all(|b| b.is_ascii_lowercase() || b.is_ascii_digit() || matches!(b, b'.' | b'_' | b'-'))
}

fn canonicalize_labels(labels: Vec<(String, String)>) -> Result<Vec<(String, String)>, AppError> {
    if labels.len() > MAX_LABELS_PER_SAMPLE {
        return Err(AppError::InvalidArgument(format!(
            "too many labels (max {MAX_LABELS_PER_SAMPLE})"
        )));
    }
    let mut out = labels;
    for (k, v) in &out {
        if k.is_empty() || k.len() > MAX_LABEL_LEN || v.len() > MAX_LABEL_LEN {
            return Err(AppError::InvalidArgument("invalid label length".into()));
        }
        if !k
            .bytes()
            .all(|b| b.is_ascii_lowercase() || b.is_ascii_digit() || matches!(b, b'_' | b'-'))
        {
            return Err(AppError::InvalidArgument(format!("invalid label key: {k}")));
        }
    }
    out.sort_by(|a, b| a.0.cmp(&b.0));
    for pair in out.windows(2) {
        if pair[0].0 == pair[1].0 {
            return Err(AppError::InvalidArgument(format!(
                "duplicate label key: {}",
                pair[0].0
            )));
        }
    }
    Ok(out)
}

fn validate_sample(
    mut sample: MetricSample,
    required_prefix: &str,
    default_ts_ms: u64,
) -> Result<MetricSample, AppError> {
    if !valid_metric_key(&sample.key) {
        return Err(AppError::InvalidArgument(format!(
            "invalid metric key: {}",
            sample.key
        )));
    }
    if !sample.key.starts_with(required_prefix) {
        return Err(AppError::PermissionDenied(format!(
            "metric key `{}` outside `{required_prefix}*`",
            sample.key
        )));
    }
    sample.labels = canonicalize_labels(sample.labels)?;
    if let Some(ref u) = sample.unit
        && u.len() > MAX_UNIT_LEN
    {
        return Err(AppError::InvalidArgument("metric unit too long".into()));
    }
    match &sample.value {
        MetricValue::Gauge(v) => {
            if !v.is_finite() {
                return Err(AppError::InvalidArgument("gauge value must be finite".into()));
            }
        }
        MetricValue::Ratio(v) => {
            if !v.is_finite() || !(0.0..=1.0).contains(v) {
                return Err(AppError::InvalidArgument(
                    "ratio value must be finite and within 0.0..=1.0".into(),
                ));
            }
        }
        MetricValue::Text(s) | MetricValue::State(s) => {
            if s.len() > MAX_TEXT_LEN {
                return Err(AppError::InvalidArgument("metric text value too long".into()));
            }
        }
        MetricValue::Counter(_) => {}
    }
    if sample.ts_ms == 0 {
        sample.ts_ms = default_ts_ms;
    }
    Ok(sample)
}

impl MetricStore {
    pub fn new() -> Self {
        Self::default()
    }

    /// Publishes host-owned core metrics (`core.*`) for [target_id] and returns
    /// the target's updated monotonic revision.
    pub fn publish_core(&self, target_id: &str, samples: Vec<MetricSample>) -> Result<u64, AppError> {
        if target_id.is_empty() {
            return Err(AppError::FailedPrecondition("noTarget".into()));
        }
        if samples.len() > MAX_CORE_PUBLISH_BATCH {
            return Err(AppError::InvalidArgument(format!(
                "batch exceeds max {MAX_CORE_PUBLISH_BATCH}"
            )));
        }
        self.publish_inner(target_id, "core", "core.", MAX_CORE_SERIES_PER_TARGET, samples, None)
            .map(|(rev, _)| rev)
    }

    /// Publishes plugin-owned metrics (`plugin.<plugin_id>.*`) for [target_id]
    /// and returns the target's updated monotonic revision.
    pub fn publish_plugin(
        &self,
        target_id: &str,
        plugin_id: &str,
        samples: Vec<MetricSample>,
    ) -> Result<u64, AppError> {
        self.publish_plugin_with_accepted(target_id, plugin_id, samples)
            .map(|(rev, _)| rev)
    }

    /// Same as [`publish_plugin`], also returning the validated, normalized,
    /// timestamp-stamped samples accepted into the store (for optional durable
    /// persistence hooks such as Monitor SQLite).
    pub fn publish_plugin_with_accepted(
        &self,
        target_id: &str,
        plugin_id: &str,
        samples: Vec<MetricSample>,
    ) -> Result<(u64, Vec<MetricSample>), AppError> {
        if target_id.is_empty() {
            return Err(AppError::FailedPrecondition("noTarget".into()));
        }
        if plugin_id.is_empty() {
            return Err(AppError::PermissionDenied("unknownPlugin".into()));
        }
        if samples.len() > MAX_PUBLISH_BATCH {
            return Err(AppError::InvalidArgument(format!(
                "batch exceeds max {MAX_PUBLISH_BATCH}"
            )));
        }
        let prefix = format!("plugin.{plugin_id}.");
        self.publish_inner(target_id, plugin_id, &prefix, MAX_SERIES_PER_PLUGIN, samples, None)
    }

    /// Publishes plugin-owned metrics (`plugin.<plugin_id>.*`) for [target_id]
    /// only if neither [target_id] nor [plugin_id] has been invalidated since
    /// `(expected_target_epoch, expected_plugin_epoch)` were captured.
    pub fn publish_plugin_checked(
        &self,
        target_id: &str,
        plugin_id: &str,
        expected_target_epoch: u64,
        expected_plugin_epoch: u64,
        samples: Vec<MetricSample>,
    ) -> Result<u64, AppError> {
        self.publish_plugin_checked_with_accepted(
            target_id,
            plugin_id,
            expected_target_epoch,
            expected_plugin_epoch,
            samples,
        )
        .map(|(rev, _)| rev)
    }

    /// Same as [`publish_plugin_checked`], also returning the validated,
    /// timestamp-stamped samples accepted into the store.
    pub fn publish_plugin_checked_with_accepted(
        &self,
        target_id: &str,
        plugin_id: &str,
        expected_target_epoch: u64,
        expected_plugin_epoch: u64,
        samples: Vec<MetricSample>,
    ) -> Result<(u64, Vec<MetricSample>), AppError> {
        if target_id.is_empty() {
            return Err(AppError::FailedPrecondition("noTarget".into()));
        }
        if plugin_id.is_empty() {
            return Err(AppError::PermissionDenied("unknownPlugin".into()));
        }
        if samples.len() > MAX_PUBLISH_BATCH {
            return Err(AppError::InvalidArgument(format!(
                "batch exceeds max {MAX_PUBLISH_BATCH}"
            )));
        }
        let prefix = format!("plugin.{plugin_id}.");
        self.publish_inner(
            target_id,
            plugin_id,
            &prefix,
            MAX_SERIES_PER_PLUGIN,
            samples,
            Some((expected_target_epoch, expected_plugin_epoch)),
        )
    }

    fn publish_inner(
        &self,
        target_id: &str,
        owner: &str,
        required_prefix: &str,
        series_limit: usize,
        samples: Vec<MetricSample>,
        expected_epochs: Option<(u64, u64)>,
    ) -> Result<(u64, Vec<MetricSample>), AppError> {
        if samples.is_empty() {
            return Ok((self.revision(target_id), Vec::new()));
        }
        let ts_now = now_ms();
        let validated: Vec<MetricSample> = samples
            .into_iter()
            .map(|s| validate_sample(s, required_prefix, ts_now))
            .collect::<Result<_, _>>()?;

        let mut guard = self.state.write().unwrap_or_else(|e| e.into_inner());
        if let Some((exp_target, exp_plugin)) = expected_epochs {
            let cur_target = guard.target_epochs.get(target_id).copied().unwrap_or(0);
            let cur_plugin = guard.plugin_epochs.get(owner).copied().unwrap_or(0);
            if cur_target != exp_target || cur_plugin != exp_plugin {
                return Err(AppError::Cancelled);
            }
        }
        let targets = &mut guard.targets;
        if !targets.contains_key(target_id) && targets.len() >= MAX_TARGETS
            && let Some(oldest_key) = targets
                .iter()
                .min_by_key(|(_, b)| b.last_updated_ms)
                .map(|(k, _)| k.clone())
        {
            targets.remove(&oldest_key);
        }
        let bucket = targets.entry(target_id.to_string()).or_default();

        // Count unique new series introduced by this batch. A single batch
        // exceeding `series_limit` on its own is rejected atomically; when an
        // otherwise valid batch pushes the owner past `series_limit`, evict
        // that owner's stalest series (LRU by latest.ts_ms) so transient
        // mounts/devices never permanently stall future publishes.
        let mut batch_ids = std::collections::HashSet::new();
        let mut new_ids = std::collections::HashSet::new();
        for sample in &validated {
            let sid = SeriesId {
                key: sample.key.clone(),
                labels: sample.labels.clone(),
            };
            batch_ids.insert(sid.clone());
            if !bucket.series.contains_key(&sid) {
                new_ids.insert(sid);
            }
        }
        if batch_ids.len() > series_limit {
            return Err(AppError::Unavailable("seriesLimitExceeded".into()));
        }

        let current_count = *bucket.owner_counts.get(owner).unwrap_or(&0);
        let projected = current_count + new_ids.len();
        if projected > series_limit {
            let need_evict = projected - series_limit;
            let mut candidates: Vec<(u64, SeriesId)> = bucket
                .series
                .iter()
                .filter(|(sid, s)| s.owner == owner && !batch_ids.contains(*sid))
                .map(|(sid, s)| (s.latest.ts_ms, sid.clone()))
                .collect();
            if candidates.len() < need_evict {
                return Err(AppError::Unavailable("seriesLimitExceeded".into()));
            }
            candidates.sort_by(|a, b| a.0.cmp(&b.0).then_with(|| a.1.cmp(&b.1)));
            for (_, sid) in candidates.into_iter().take(need_evict) {
                if bucket.series.remove(&sid).is_some()
                    && let Some(cnt) = bucket.owner_counts.get_mut(owner)
                {
                    *cnt = cnt.saturating_sub(1);
                }
            }
        }

        for sample in &validated {
            let sid = SeriesId {
                key: sample.key.clone(),
                labels: sample.labels.clone(),
            };
            let numeric = sample.value.as_f64();
            let ts = sample.ts_ms;
            if let Some(existing) = bucket.series.get_mut(&sid) {
                existing.latest = sample.clone();
                if let Some(val) = numeric {
                    if existing.points.len() >= MAX_SERIES_POINTS {
                        existing.points.pop_front();
                    }
                    existing.points.push_back(SeriesPoint { ts_ms: ts, value: val });
                }
            } else {
                let mut points = VecDeque::new();
                if let Some(val) = numeric {
                    points.push_back(SeriesPoint { ts_ms: ts, value: val });
                }
                bucket.series.insert(
                    sid,
                    StoredSeries {
                        owner: owner.to_string(),
                        latest: sample.clone(),
                        points,
                    },
                );
                *bucket.owner_counts.entry(owner.to_string()).or_insert(0) += 1;
            }
        }

        bucket.revision = bucket.revision.wrapping_add(1);
        bucket.last_updated_ms = ts_now;
        Ok((bucket.revision, validated))
    }

    /// Queries latest samples for a plugin caller with namespace enforcement.
    pub fn query_latest_for_plugin(
        &self,
        target_id: &str,
        prefix: &str,
        plugin_id: &str,
        has_status_permission: bool,
    ) -> Result<Vec<MetricSample>, AppError> {
        if target_id.is_empty() {
            return Ok(Vec::new());
        }
        let own_prefix = format!("plugin.{plugin_id}.");
        if !has_status_permission
            && !prefix.is_empty()
            && !prefix.starts_with(&own_prefix)
            && !own_prefix.starts_with(prefix)
        {
            return Err(AppError::PermissionDenied("status".into()));
        }
        let guard = self.state.read().unwrap_or_else(|e| e.into_inner());
        let Some(bucket) = guard.targets.get(target_id) else {
            return Ok(Vec::new());
        };
        let mut out = Vec::new();
        let start = SeriesId {
            key: if has_status_permission || prefix.starts_with(&own_prefix) {
                prefix.to_string()
            } else {
                own_prefix.clone()
            },
            labels: Vec::new(),
        };
        for (sid, stored) in bucket.series.range(start..) {
            if !sid.key.starts_with(prefix) {
                break;
            }
            if !has_status_permission && !sid.key.starts_with(&own_prefix) {
                break;
            }
            out.push(stored.latest.clone());
            if out.len() >= MAX_QUERY_RESULTS {
                break;
            }
        }
        Ok(out)
    }

    /// Queries time-series points for a plugin caller with namespace enforcement.
    pub fn query_series_for_plugin(
        &self,
        target_id: &str,
        key: &str,
        label_filter: Vec<(String, String)>,
        window_secs: u32,
        plugin_id: &str,
        has_status_permission: bool,
    ) -> Result<Vec<SeriesPoint>, AppError> {
        if target_id.is_empty() {
            return Ok(Vec::new());
        }
        let own_prefix = format!("plugin.{plugin_id}.");
        if !has_status_permission && !key.starts_with(&own_prefix) {
            return Err(AppError::PermissionDenied("status".into()));
        }
        let labels = canonicalize_labels(label_filter)?;
        Ok(self.query_series_exact(target_id, key, labels, window_secs).1)
    }

    /// Trusted host query returning `(revision, samples)` atomically under a
    /// single read lock so callers never observe torn revision/sample pairs.
    pub fn host_query_latest_with_revision(
        &self,
        target_id: &str,
        prefix: &str,
    ) -> (u64, Vec<MetricSample>) {
        if target_id.is_empty() {
            return (0, Vec::new());
        }
        let guard = self.state.read().unwrap_or_else(|e| e.into_inner());
        let Some(bucket) = guard.targets.get(target_id) else {
            return (0, Vec::new());
        };
        let start = SeriesId {
            key: prefix.to_string(),
            labels: Vec::new(),
        };
        let samples = bucket
            .series
            .range(start..)
            .take_while(|(sid, _)| sid.key.starts_with(prefix))
            .take(MAX_QUERY_RESULTS)
            .map(|(_, s)| s.latest.clone())
            .collect();
        (bucket.revision, samples)
    }

    /// Trusted host query for latest samples matching [prefix].
    pub fn host_query_latest(&self, target_id: &str, prefix: &str) -> Vec<MetricSample> {
        self.host_query_latest_with_revision(target_id, prefix).1
    }

    /// Trusted host query returning `(revision, points)` atomically under a
    /// single read lock and validating label keys/count strictly.
    pub fn host_query_series_with_revision(
        &self,
        target_id: &str,
        key: &str,
        label_filter: Vec<(String, String)>,
        window_secs: u32,
    ) -> Result<(u64, Vec<SeriesPoint>), AppError> {
        if !valid_metric_key(key) {
            return Err(AppError::InvalidArgument(format!("invalid metric key: {key}")));
        }
        let labels = canonicalize_labels(label_filter)?;
        if target_id.is_empty() {
            return Ok((0, Vec::new()));
        }
        Ok(self.query_series_exact(target_id, key, labels, window_secs))
    }

    /// Trusted host query for time-series points of exact `(key, labels)`.
    pub fn host_query_series(
        &self,
        target_id: &str,
        key: &str,
        label_filter: Vec<(String, String)>,
        window_secs: u32,
    ) -> Vec<SeriesPoint> {
        self.host_query_series_with_revision(target_id, key, label_filter, window_secs)
            .map(|(_, pts)| pts)
            .unwrap_or_default()
    }

    fn query_series_exact(
        &self,
        target_id: &str,
        key: &str,
        labels: Vec<(String, String)>,
        window_secs: u32,
    ) -> (u64, Vec<SeriesPoint>) {
        let guard = self.state.read().unwrap_or_else(|e| e.into_inner());
        let Some(bucket) = guard.targets.get(target_id) else {
            return (0, Vec::new());
        };
        let rev = bucket.revision;
        let sid = SeriesId {
            key: key.to_string(),
            labels,
        };
        let Some(stored) = bucket.series.get(&sid) else {
            return (rev, Vec::new());
        };
        if window_secs == 0 {
            return (rev, stored.points.iter().copied().collect());
        }
        let cutoff = now_ms().saturating_sub(u64::from(window_secs) * 1000);
        let pts = stored
            .points
            .iter()
            .copied()
            .filter(|p| p.ts_ms >= cutoff)
            .collect();
        (rev, pts)
    }

    /// Monotonic revision counter bumped on every publish for [target_id].
    pub fn revision(&self, target_id: &str) -> u64 {
        let guard = self.state.read().unwrap_or_else(|e| e.into_inner());
        guard.targets.get(target_id).map_or(0, |b| b.revision)
    }

    /// Monotonic invalidation epoch for [target_id], bumped by [`remove_target`].
    pub fn target_epoch(&self, target_id: &str) -> u64 {
        let guard = self.state.read().unwrap_or_else(|e| e.into_inner());
        guard.target_epochs.get(target_id).copied().unwrap_or(0)
    }

    /// Monotonic invalidation epoch for [plugin_id], bumped by [`remove_plugin`].
    pub fn plugin_epoch(&self, plugin_id: &str) -> u64 {
        let guard = self.state.read().unwrap_or_else(|e| e.into_inner());
        guard.plugin_epochs.get(plugin_id).copied().unwrap_or(0)
    }

    /// Removes all stored metrics for [target_id] and bumps its invalidation epoch.
    pub fn remove_target(&self, target_id: &str) {
        let mut guard = self.state.write().unwrap_or_else(|e| e.into_inner());
        guard.targets.remove(target_id);
        let ep = guard.target_epochs.entry(target_id.to_string()).or_insert(0);
        *ep = ep.wrapping_add(1);
    }

    /// Removes all series published by [plugin_id] across every target and bumps
    /// its invalidation epoch so in-flight calls cannot recreate cleared series.
    pub fn remove_plugin(&self, plugin_id: &str) {
        let mut guard = self.state.write().unwrap_or_else(|e| e.into_inner());
        let ep = guard.plugin_epochs.entry(plugin_id.to_string()).or_insert(0);
        *ep = ep.wrapping_add(1);
        for bucket in guard.targets.values_mut() {
            let before = bucket.series.len();
            bucket.series.retain(|_, s| s.owner != plugin_id);
            bucket.owner_counts.remove(plugin_id);
            if bucket.series.len() != before {
                bucket.revision = bucket.revision.wrapping_add(1);
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn gauge(key: &str, val: f64, ts_ms: u64) -> MetricSample {
        MetricSample {
            key: key.into(),
            labels: vec![],
            value: MetricValue::Gauge(val),
            ts_ms,
            unit: Some("%".into()),
        }
    }

    #[test]
    fn enforces_namespace_ownership_and_permissions() {
        let store = MetricStore::new();
        store
            .publish_core("srv-a", vec![gauge("core.cpu.total", 42.5, 1000)])
            .unwrap();

        // Plugin cannot spoof core.* or another plugin's namespace.
        let spoof_core = store.publish_plugin("srv-a", "lk.cpu", vec![gauge("core.cpu.total", 99.0, 1001)]);
        assert!(matches!(spoof_core, Err(AppError::PermissionDenied(_))));
        let spoof_other = store.publish_plugin(
            "srv-a",
            "lk.cpu",
            vec![gauge("plugin.lk.storage.temp", 50.0, 1001)],
        );
        assert!(matches!(spoof_other, Err(AppError::PermissionDenied(_))));

        // Own namespace publish succeeds.
        store
            .publish_plugin(
                "srv-a",
                "lk.cpu",
                vec![gauge("plugin.lk.cpu.freq_ghz", 3.8, 1002)],
            )
            .unwrap();

        // Without `status` permission, plugin only sees its own namespace.
        let own = store
            .query_latest_for_plugin("srv-a", "", "lk.cpu", false)
            .unwrap();
        assert_eq!(own.len(), 1);
        assert_eq!(own[0].key, "plugin.lk.cpu.freq_ghz");

        let denied = store.query_latest_for_plugin("srv-a", "core.", "lk.cpu", false);
        assert!(matches!(denied, Err(AppError::PermissionDenied(ref p)) if p == "status"));
        let denied_series = store.query_series_for_plugin("srv-a", "core.cpu.total", vec![], 0, "lk.cpu", false);
        assert!(matches!(denied_series, Err(AppError::PermissionDenied(ref p)) if p == "status"));

        // With `status` permission, plugin reads core.* and plugin.*.
        let all = store
            .query_latest_for_plugin("srv-a", "", "lk.cpu", true)
            .unwrap();
        assert_eq!(all.len(), 2);
        let core_series = store
            .query_series_for_plugin("srv-a", "core.cpu.total", vec![], 0, "lk.cpu", true)
            .unwrap();
        assert_eq!(core_series.len(), 1);
        assert_eq!(core_series[0].value, 42.5);
    }

    #[test]
    fn isolates_targets_bounds_ring_buffer_and_cardinality() {
        let store = MetricStore::new();
        for i in 0..(MAX_SERIES_POINTS + 25) {
            store
                .publish_plugin(
                    "srv-a",
                    "lk.demo",
                    vec![gauge("plugin.lk.demo.load", i as f64, (i as u64) + 1)],
                )
                .unwrap();
        }
        let pts = store.host_query_series("srv-a", "plugin.lk.demo.load", vec![], 0);
        assert_eq!(pts.len(), MAX_SERIES_POINTS);
        assert_eq!(pts.first().unwrap().value, 25.0);
        assert_eq!(pts.last().unwrap().value, (MAX_SERIES_POINTS + 24) as f64);

        // Server B is completely isolated.
        assert!(store.host_query_latest("srv-b", "").is_empty());

        // Rejects non-finite values and out-of-range ratios.
        assert!(matches!(
            store.publish_plugin("srv-a", "lk.demo", vec![gauge("plugin.lk.demo.bad", f64::NAN, 1)]),
            Err(AppError::InvalidArgument(_))
        ));
        assert!(matches!(
            store.publish_plugin(
                "srv-a",
                "lk.demo",
                vec![MetricSample {
                    key: "plugin.lk.demo.ratio".into(),
                    labels: vec![],
                    value: MetricValue::Ratio(1.5),
                    ts_ms: 1,
                    unit: None,
                }]
            ),
            Err(AppError::InvalidArgument(_))
        ));

        // When a batch pushes an owner past `MAX_SERIES_PER_PLUGIN`, the stalest
        // existing series for that owner is evicted LRU instead of permanently
        // stalling future publishes.
        let mut batch = Vec::new();
        for i in 0..MAX_SERIES_PER_PLUGIN {
            batch.push(MetricSample {
                key: "plugin.lk.demo.item".into(),
                labels: vec![("id".into(), i.to_string())],
                value: MetricValue::Counter(i as u64),
                ts_ms: 1000 + i as u64,
                unit: None,
            });
        }
        store.publish_plugin("srv-a", "lk.demo", batch).unwrap();
        let all = store.host_query_latest("srv-a", "plugin.lk.demo.");
        assert_eq!(all.len(), MAX_SERIES_PER_PLUGIN);
        // The oldest `load` series (ts_ms = 325) was evicted to make room.
        assert!(!all.iter().any(|s| s.key == "plugin.lk.demo.load"));

        // Strict query validation rejects invalid label keys and duplicates.
        assert!(matches!(
            store.host_query_series_with_revision(
                "srv-a",
                "plugin.lk.demo.item",
                vec![("BAD!".into(), "1".into())],
                0,
            ),
            Err(AppError::InvalidArgument(_))
        ));

        // Epoch guard rejects stale in-flight publishes after remove_plugin / remove_target.
        let t_ep = store.target_epoch("srv-a");
        let p_ep = store.plugin_epoch("lk.demo");
        let rev_before = store.revision("srv-a");
        store.remove_plugin("lk.demo");
        assert!(store.host_query_latest("srv-a", "plugin.lk.demo.").is_empty());
        assert_eq!(store.revision("srv-a"), rev_before + 1);
        assert!(matches!(
            store.publish_plugin_checked(
                "srv-a",
                "lk.demo",
                t_ep,
                p_ep,
                vec![gauge("plugin.lk.demo.ghost", 1.0, 2000)],
            ),
            Err(AppError::Cancelled)
        ));
        assert!(store.host_query_latest("srv-a", "plugin.lk.demo.").is_empty());

        let t_ep2 = store.target_epoch("srv-a");
        let p_ep2 = store.plugin_epoch("lk.demo");
        store.remove_target("srv-a");
        assert!(matches!(
            store.publish_plugin_checked(
                "srv-a",
                "lk.demo",
                t_ep2,
                p_ep2,
                vec![gauge("plugin.lk.demo.ghost2", 1.0, 2001)],
            ),
            Err(AppError::Cancelled)
        ));
    }
}
