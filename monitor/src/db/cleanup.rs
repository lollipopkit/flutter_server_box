use crate::core::config::DataRetentionConfig;
use anyhow::Result;
use chrono::{Duration, Utc};
use sqlx::SqlitePool;
use tracing::{error, info, warn};

const MIN_AUDIT_ROWS: i64 = 100;

pub struct DataCleanupService {
    pool: SqlitePool,
    config: DataRetentionConfig,
}

impl DataCleanupService {
    pub fn new(pool: SqlitePool, config: DataRetentionConfig) -> Self {
        Self { pool, config }
    }

    pub async fn cleanup_expired_data(&self) -> Result<()> {
        let start_time = std::time::Instant::now();
        info!("Starting data cleanup task");

        let metrics_deleted = self.cleanup_old_metrics().await?;
        let alerts_deleted = self.cleanup_old_alerts().await?;
        let policy_deleted = self.cleanup_policy_tables().await?;
        let size_deleted = self.enforce_db_size_limit().await?;
        let reclaimed = self.reclaim_free_pages().await?;
        self.shorten_wal().await;

        let duration = start_time.elapsed();
        info!(
            "Data cleanup completed in {:?}. Deleted {} metrics records, {} alerts records, {} policy-table records, {} size-cap records, reclaimed {} bytes",
            duration, metrics_deleted, alerts_deleted, policy_deleted, size_deleted, reclaimed
        );

        Ok(())
    }

    /// Tables trimmed oldest-first when the database exceeds the size cap.
    /// Includes metric tables plus audit/access logs that would otherwise
    /// grow unbounded when retention is disabled; alert tables are handled
    /// separately via their own retention.
    const SIZE_CAPPED_TABLES: &'static [&'static str] = &[
        "system_metrics",
        "metrics_disk_usage",
        "metrics_iface",
        "metrics_gpu",
        "metrics_temp",
        "network_totals",
        "component_metrics",
        "rule_executions",
        "performance_metrics",
        "alerts",
        "enhanced_alerts",
        "config_audit_log",
        "access_log",
    ];

    /// Fraction of the file that has to be freelist before it is worth
    /// reclaiming. A database that is mostly holes still has to be walked past
    /// on every cache miss, which is the cost this exists to bound.
    const FREELIST_RECLAIM_RATIO: f64 = 0.25;

    /// Below this the file is small enough that the ratio above says nothing.
    /// 1024 pages is 4 MiB at the default page size.
    const FREELIST_RECLAIM_MIN_PAGES: i64 = 1024;

    /// `page_count`, `freelist_count`, `page_size`.
    async fn page_stats(&self) -> Result<(i64, i64, i64)> {
        let page_count: i64 = sqlx::query_scalar("PRAGMA page_count")
            .fetch_one(&self.pool)
            .await?;
        let freelist: i64 = sqlx::query_scalar("PRAGMA freelist_count")
            .fetch_one(&self.pool)
            .await?;
        let page_size: i64 = sqlx::query_scalar("PRAGMA page_size")
            .fetch_one(&self.pool)
            .await?;
        Ok((page_count, freelist, page_size.max(0)))
    }

    /// Live data size: pages in use excluding the freelist, so deletions count
    /// immediately without requiring a blocking full-database VACUUM.
    async fn live_db_bytes(&self) -> Result<u64> {
        let (page_count, freelist, page_size) = self.page_stats().await?;
        Ok((page_count - freelist).max(0) as u64 * page_size as u64)
    }

    /// Give pages the deletions above freed back to the filesystem, and
    /// answer with how many bytes that was.
    ///
    /// Retention deletes rows; it does not shrink the file. Without this the
    /// freelist is the whole difference between a database that has been
    /// running for a month and one that has not — measured at 20329 of 33331
    /// pages, a 136 MB file carrying 53 MB — and every page of it is something
    /// a cold read walks past.
    ///
    /// `incremental_vacuum` is the cheap path: it moves free pages to the end
    /// and truncates, with no rewrite and no long lock. It does nothing unless
    /// the database was *created* with `auto_vacuum = INCREMENTAL`, which is
    /// why the other branch exists at all — a file from before that setting
    /// reports NONE, and the one full VACUUM below both reclaims it and
    /// converts it, since VACUUM adopts the running connection's setting.
    pub async fn reclaim_free_pages(&self) -> Result<u64> {
        let (page_count, freelist, page_size) = self.page_stats().await?;
        if page_count <= 0
            || freelist < Self::FREELIST_RECLAIM_MIN_PAGES
            || (freelist as f64) / (page_count as f64) < Self::FREELIST_RECLAIM_RATIO
        {
            return Ok(0);
        }

        let auto_vacuum: i64 = sqlx::query_scalar("PRAGMA auto_vacuum")
            .fetch_one(&self.pool)
            .await?;
        // 2 is INCREMENTAL; 0 NONE, 1 FULL (which reclaims on its own).
        if auto_vacuum == 2 {
            info!("Reclaiming {} free database pages incrementally", freelist);
            sqlx::query("PRAGMA incremental_vacuum")
                .execute(&self.pool)
                .await?;
        } else {
            self.vacuum_database().await?;
        }

        let (after, _, _) = self.page_stats().await?;
        Ok((page_count - after).max(0) as u64 * page_size as u64)
    }

    /// Enforce `max_db_size_mb`: while over the cap, drop the oldest ~10% of
    /// each time-series table. Zero disables the cap.
    pub async fn enforce_db_size_limit(&self) -> Result<u64> {
        let max_bytes = self.config.max_db_size_mb.saturating_mul(1024 * 1024);
        if max_bytes == 0 {
            return Ok(0);
        }

        let mut deleted_total = 0u64;
        loop {
            let size = self.live_db_bytes().await?;
            if size <= max_bytes {
                break;
            }
            let mut deleted_round = 0u64;
            for table in Self::SIZE_CAPPED_TABLES {
                let keep = if matches!(*table, "config_audit_log" | "access_log") {
                    MIN_AUDIT_ROWS
                } else {
                    0
                };
                let deleted = self.trim_oldest(table, keep).await?;
                deleted_round += deleted;
                if self.live_db_bytes().await? <= max_bytes {
                    break;
                }
            }
            deleted_total += deleted_round;
            // Only stop when nothing was deletable; a sparse table set can
            // delete fewer than SIZE_CAPPED_TABLES rows yet still have rows
            // left, so breaking on <= len() would leave the DB over cap.
            if deleted_round == 0 {
                break;
            }
        }

        if deleted_total > 0 {
            warn!(
                "Database exceeded the {} MB size cap; deleted {} oldest time-series rows",
                self.config.max_db_size_mb, deleted_total
            );
        }
        Ok(deleted_total)
    }

    /// Shorten the WAL file to `journal_size_limit`.
    ///
    /// A checkpoint resets the WAL, it does not shorten the file, so the file
    /// stays as large as the largest transaction ever written through it —
    /// and VACUUM writes the whole database through it. Measured on a real
    /// agent upgrading: 84 MB reclaimed from the database and a 52 MB WAL left
    /// where it went. `journal_size_limit` covers this on its own only when a
    /// checkpoint gets to *reset* the WAL, which a passive one under a
    /// connection pool often cannot, so this asks for the reset outright.
    ///
    /// A step of the cleanup pass rather than part of [`reclaim_free_pages`],
    /// which returns early when there is nothing on the freelist: an agent
    /// whose file was already reclaimed still has the WAL that reclaiming
    /// left, and nothing else would ever shorten it.
    ///
    /// Best effort, and a WAL that stays long for another day is worth less
    /// than anything this would be worth interrupting — but the outcome is
    /// read, because "blocked" is not an error here. A reader holding the WAL
    /// makes TRUNCATE answer `busy = 1` and *succeed*, so discarding the row
    /// leaves the one case worth knowing about looking exactly like the one
    /// that worked: a WAL growing on disk with nothing in the log about it.
    async fn shorten_wal(&self) {
        use sqlx::Row;

        match sqlx::query("PRAGMA wal_checkpoint(TRUNCATE)")
            .fetch_one(&self.pool)
            .await
        {
            // (busy, log, checkpointed). `log` is the frames still in the WAL,
            // which is what says how much was left behind.
            Ok(row) => {
                let busy: i64 = row.try_get("busy").unwrap_or_default();
                if busy != 0 {
                    let frames: i64 = row.try_get("log").unwrap_or_default();
                    warn!(
                        "Could not shorten the WAL: a reader held it, {} frames left",
                        frames
                    );
                }
            }
            Err(e) => warn!("Could not shorten the WAL: {}", e),
        }
    }

    async fn trim_oldest(&self, table: &'static str, keep: i64) -> Result<u64> {
        let order_col = match table {
            "metrics_disk_usage" | "metrics_iface" | "metrics_gpu" | "metrics_temp" => "end",
            _ => "timestamp",
        };
        Ok(sqlx::query(sqlx::AssertSqlSafe(format!(
            "DELETE FROM {table} WHERE rowid IN              (SELECT rowid FROM {table} ORDER BY {order_col} LIMIT               (SELECT MIN(count(*) / 10 + 1, MAX(count(*) - {keep}, 0)) FROM {table}))"
        )))
        .execute(&self.pool)
        .await?
        .rows_affected())
    }

    /// Cleanup driven by retention_policies. Table names are allowlisted against SQL
    /// injection; system_metrics/alerts are governed explicitly by DataRetentionConfig
    /// and excluded here
    const POLICY_TABLES: &'static [&'static str] = &[
        "network_totals",
        "enhanced_alerts",
        "component_metrics",
        "rule_executions",
        "performance_metrics",
        "config_audit_log",
        "access_log",
    ];

    async fn cleanup_policy_tables(&self) -> Result<u64> {
        use sqlx::Row;

        let policies = sqlx::query(
            "SELECT table_name, retention_days FROM retention_policies WHERE enabled = 1",
        )
        .fetch_all(&self.pool)
        .await?;

        let mut total = 0u64;
        for p in policies {
            let table_name: String = p.get("table_name");
            let retention_days: i64 = p.get("retention_days");
            let Some(&table) = Self::POLICY_TABLES.iter().find(|t| **t == table_name) else {
                continue;
            };
            if retention_days <= 0 {
                warn!(
                    "Ignoring invalid retention policy for {}: {} days",
                    table, retention_days
                );
                continue;
            }
            let cutoff = Utc::now() - Duration::days(retention_days);
            // Table name comes from the &'static str allowlist above; injection is impossible
            let deleted = sqlx::query(sqlx::AssertSqlSafe(format!(
                "DELETE FROM {table} WHERE timestamp < ?"
            )))
            .bind(cutoff)
            .execute(&self.pool)
            .await?
            .rows_affected();
            if deleted > 0 {
                info!(
                    "Deleted {} rows from {} older than {} days",
                    deleted, table, retention_days
                );
            }
            sqlx::query(
                "UPDATE retention_policies SET last_cleanup = CURRENT_TIMESTAMP WHERE table_name = ?",
            )
            .bind(table)
            .execute(&self.pool)
            .await?;
            total += deleted;
        }
        Ok(total)
    }

    async fn cleanup_old_metrics(&self) -> Result<u64> {
        let cutoff_date = Utc::now() - Duration::days(self.config.metrics_days as i64);

        let result = sqlx::query!(
            "DELETE FROM system_metrics WHERE timestamp < ?",
            cutoff_date
        )
        .execute(&self.pool)
        .await?;

        let deleted_count = result.rows_affected();

        // The per-device tables behind each sample; see migration 044. Deleting
        // `system_metrics` alone would leave them to grow without bound. Each
        // row is a stretch, so it goes when the stretch ended before the
        // cutoff rather than when it began.
        let mut detail = 0u64;
        for table in [
            "metrics_disk_usage",
            "metrics_iface",
            "metrics_gpu",
            "metrics_temp",
        ] {
            // `query`, not `query!`: the table name is a loop variable out of
            // the list just above, which the macro cannot check at build time.
            let rows = sqlx::query(sqlx::AssertSqlSafe(format!(
                "DELETE FROM {table} WHERE end < ?"
            )))
            .bind(cutoff_date)
            .execute(&self.pool)
            .await?
            .rows_affected();
            detail += rows;
        }

        if deleted_count > 0 || detail > 0 {
            info!(
                "Deleted {} old metrics records and {} detail rows older than {} days",
                deleted_count, detail, self.config.metrics_days
            );
        }

        Ok(deleted_count + detail)
    }

    async fn cleanup_old_alerts(&self) -> Result<u64> {
        let cutoff_date = Utc::now() - Duration::days(self.config.alerts_days as i64);

        let result = sqlx::query!("DELETE FROM alerts WHERE timestamp < ?", cutoff_date)
            .execute(&self.pool)
            .await?;

        let deleted_count = result.rows_affected();

        if deleted_count > 0 {
            info!(
                "Deleted {} old alert records older than {} days",
                deleted_count, self.config.alerts_days
            );
        }

        Ok(deleted_count)
    }

    pub async fn get_data_statistics(&self) -> Result<DataStatistics> {
        let metrics_count = sqlx::query_scalar!("SELECT COUNT(*) FROM system_metrics")
            .fetch_one(&self.pool)
            .await?;

        let alerts_count = sqlx::query_scalar!("SELECT COUNT(*) FROM alerts")
            .fetch_one(&self.pool)
            .await?;

        let oldest_metric = sqlx::query_scalar!("SELECT MIN(timestamp) FROM system_metrics")
            .fetch_optional(&self.pool)
            .await?
            .flatten()
            .map(|dt| dt.to_string());

        let oldest_alert = sqlx::query_scalar!("SELECT MIN(timestamp) FROM alerts")
            .fetch_optional(&self.pool)
            .await?
            .flatten()
            .map(|dt| dt.to_string());

        Ok(DataStatistics {
            metrics_count: metrics_count as u64,
            alerts_count: alerts_count as u64,
            oldest_metric,
            oldest_alert,
        })
    }

    pub async fn vacuum_database(&self) -> Result<()> {
        info!("Running database VACUUM to reclaim space");

        let start_time = std::time::Instant::now();

        sqlx::query("VACUUM").execute(&self.pool).await?;

        let duration = start_time.elapsed();
        info!("Database VACUUM completed in {:?}", duration);

        Ok(())
    }
}

#[derive(Debug, Clone)]
pub struct DataStatistics {
    pub metrics_count: u64,
    pub alerts_count: u64,
    pub oldest_metric: Option<String>,
    pub oldest_alert: Option<String>,
}

pub async fn start_cleanup_scheduler(
    pool: SqlitePool,
    config: DataRetentionConfig,
    plugin_stores: Option<std::sync::Arc<crate::apps::store::PluginStoreManager>>,
) -> Result<()> {
    config.validate().map_err(anyhow::Error::msg)?;
    let cleanup_service = DataCleanupService::new(pool, config.clone());

    info!(
        "Starting data cleanup scheduler: metrics retention {} days, alerts retention {} days, cleanup interval {} hours",
        config.metrics_days, config.alerts_days, config.cleanup_interval_hours
    );

    // Reclaiming space is part of a cleanup pass rather than a timer of its
    // own. It used to be one fixed at seven times the cleanup interval and
    // starting a full period out, so a default install rewrote the whole file
    // every seven days whether or not there was anything to reclaim — and
    // reclaimed nothing at all before then, or ever, on an agent restarted
    // more often than that. `reclaim_free_pages` asks the freelist instead.
    tokio::spawn(async move {
        let cleanup_period =
            tokio::time::Duration::from_secs(config.cleanup_interval_hours as u64 * 3600);
        let mut interval = tokio::time::interval(cleanup_period);

        loop {
            interval.tick().await;
            if let Err(e) = cleanup_service.cleanup_expired_data().await {
                error!("Failed to cleanup expired data: {}", e);
            }
            if let Some(ref stores) = plugin_stores {
                stores.cleanup_all(config.metrics_days).await;
            }
        }
    });

    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    use sqlx::sqlite::SqlitePoolOptions;

    #[tokio::test]
    async fn size_cap_includes_alerts_and_preserves_recent_audit_rows() {
        assert!(DataCleanupService::SIZE_CAPPED_TABLES.contains(&"alerts"));

        let pool = SqlitePoolOptions::new()
            .max_connections(1)
            .connect("sqlite::memory:")
            .await
            .unwrap();
        sqlx::query("CREATE TABLE config_audit_log (timestamp INTEGER NOT NULL)")
            .execute(&pool)
            .await
            .unwrap();
        for timestamp in 0..150 {
            sqlx::query("INSERT INTO config_audit_log (timestamp) VALUES (?)")
                .bind(timestamp)
                .execute(&pool)
                .await
                .unwrap();
        }

        let cleanup = DataCleanupService::new(pool.clone(), DataRetentionConfig::default());
        while cleanup
            .trim_oldest("config_audit_log", MIN_AUDIT_ROWS)
            .await
            .unwrap()
            > 0
        {}

        let remaining: i64 = sqlx::query_scalar("SELECT count(*) FROM config_audit_log")
            .fetch_one(&pool)
            .await
            .unwrap();
        assert_eq!(remaining, MIN_AUDIT_ROWS);
    }

    #[tokio::test]
    async fn size_cap_trims_detail_tables_by_end_column() {
        let pool = SqlitePoolOptions::new()
            .max_connections(1)
            .connect("sqlite::memory:")
            .await
            .unwrap();
        sqlx::migrate!("./migrations").run(&pool).await.unwrap();

        let t0 = Utc::now() - Duration::hours(2);
        let t1 = Utc::now() - Duration::hours(1);
        sqlx::query(
            "INSERT INTO metrics_disk_usage (mount, start, end, used, total) VALUES ('/', ?1, ?1, 10, 100), ('/', ?2, ?2, 20, 100)",
        )
        .bind(t0)
        .bind(t1)
        .execute(&pool)
        .await
        .unwrap();
        sqlx::query(
            "INSERT INTO metrics_iface (name, start, end, rx_bytes_per_sec, tx_bytes_per_sec) VALUES ('eth0', ?1, ?1, 100, 100), ('eth0', ?2, ?2, 200, 200)",
        )
        .bind(t0)
        .bind(t1)
        .execute(&pool)
        .await
        .unwrap();
        sqlx::query(
            "INSERT INTO metrics_gpu (id, start, end, name, usage_percent, memory_used, memory_total) VALUES ('g0', ?1, ?1, 'GPU', 10, 100, 1000), ('g0', ?2, ?2, 'GPU', 20, 200, 1000)",
        )
        .bind(t0)
        .bind(t1)
        .execute(&pool)
        .await
        .unwrap();
        sqlx::query(
            "INSERT INTO metrics_temp (device, start, end, celsius) VALUES ('cpu', ?1, ?1, 40), ('cpu', ?2, ?2, 50)",
        )
        .bind(t0)
        .bind(t1)
        .execute(&pool)
        .await
        .unwrap();

        let cleanup = DataCleanupService::new(pool.clone(), DataRetentionConfig::default());
        for table in [
            "metrics_disk_usage",
            "metrics_iface",
            "metrics_gpu",
            "metrics_temp",
        ] {
            assert!(DataCleanupService::SIZE_CAPPED_TABLES.contains(&table));
            let deleted = cleanup.trim_oldest(table, 0).await.unwrap();
            assert_eq!(deleted, 1, "{table} should delete oldest row");
        }

        let (remaining_start,): (chrono::DateTime<Utc>,) =
            sqlx::query_as("SELECT start FROM metrics_disk_usage")
                .fetch_one(&pool)
                .await
                .unwrap();
        assert_eq!(remaining_start, t1, "newer stretch stays");
    }
}
