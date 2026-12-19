-- Renames retired pre-signing `lk.*` built-in plugin IDs to `serverbox.*`.
-- Foreign-key safe: copies parent `desk_app_package` rows first, then child
-- rows, then removes legacy `lk.*` rows (cascading remaining legacy files).
-- TODO: drop after legacy `lk.*` Monitor installs have migrated.

INSERT OR IGNORE INTO desk_app_package (
    app_id, version, manifest, sha256, approved_permissions, installed_at, approved_at, signed_by
)
SELECT
    'serverbox.' || substr(app_id, 4),
    version, manifest, sha256, approved_permissions, installed_at, approved_at, signed_by
FROM desk_app_package
WHERE app_id IN (
    'lk.cron', 'lk.users', 'lk.services', 'lk.firewall', 'lk.storage', 'lk.sensors',
    'lk.gpu', 'lk.battery', 'lk.shares', 'lk.iperf', 'lk.process', 'lk.benchmark'
);

-- Copy file metadata only for packages newly migrated above so pre-existing
-- `serverbox.*` installs never inherit stale file entries from retired `lk.*` rows.
-- `manifest` and `signed_by` are kept verbatim to avoid misrepresenting an
-- unsigned legacy package as signed first-party content.
INSERT OR IGNORE INTO desk_app_file (app_id, path, sha256, size)
SELECT
    'serverbox.' || substr(f.app_id, 4),
    f.path, f.sha256, f.size
FROM desk_app_file f
WHERE f.app_id IN (
    'lk.cron', 'lk.users', 'lk.services', 'lk.firewall', 'lk.storage', 'lk.sensors',
    'lk.gpu', 'lk.battery', 'lk.shares', 'lk.iperf', 'lk.process', 'lk.benchmark'
)
AND NOT EXISTS (
    SELECT 1 FROM desk_app_file existing
    WHERE existing.app_id = 'serverbox.' || substr(f.app_id, 4)
);

DELETE FROM desk_app_package
WHERE app_id IN (
    'lk.cron', 'lk.users', 'lk.services', 'lk.firewall', 'lk.storage', 'lk.sensors',
    'lk.gpu', 'lk.battery', 'lk.shares', 'lk.iperf', 'lk.process', 'lk.benchmark'
);

INSERT OR IGNORE INTO desk_app_declined (app_id, declined_at)
SELECT 'serverbox.' || substr(app_id, 4), declined_at
FROM desk_app_declined
WHERE app_id IN (
    'lk.cron', 'lk.users', 'lk.services', 'lk.firewall', 'lk.storage', 'lk.sensors',
    'lk.gpu', 'lk.battery', 'lk.shares', 'lk.iperf', 'lk.process', 'lk.benchmark'
);

DELETE FROM desk_app_declined
WHERE app_id IN (
    'lk.cron', 'lk.users', 'lk.services', 'lk.firewall', 'lk.storage', 'lk.sensors',
    'lk.gpu', 'lk.battery', 'lk.shares', 'lk.iperf', 'lk.process', 'lk.benchmark'
);

INSERT OR IGNORE INTO desk_app_storage (user_id, app_id, key, value, updated_at)
SELECT user_id, 'serverbox.' || substr(app_id, 4), key, value, updated_at
FROM desk_app_storage
WHERE app_id IN (
    'lk.cron', 'lk.users', 'lk.services', 'lk.firewall', 'lk.storage', 'lk.sensors',
    'lk.gpu', 'lk.battery', 'lk.shares', 'lk.iperf', 'lk.process', 'lk.benchmark'
);

DELETE FROM desk_app_storage
WHERE app_id IN (
    'lk.cron', 'lk.users', 'lk.services', 'lk.firewall', 'lk.storage', 'lk.sensors',
    'lk.gpu', 'lk.battery', 'lk.shares', 'lk.iperf', 'lk.process', 'lk.benchmark'
);

INSERT OR IGNORE INTO plugin_task_schedule (
    app_id, task_id, every, at_time, day, last_run, last_error, updated_at
)
SELECT
    'serverbox.' || substr(app_id, 4),
    task_id, every, at_time, day, last_run, last_error, updated_at
FROM plugin_task_schedule
WHERE app_id IN (
    'lk.cron', 'lk.users', 'lk.services', 'lk.firewall', 'lk.storage', 'lk.sensors',
    'lk.gpu', 'lk.battery', 'lk.shares', 'lk.iperf', 'lk.process', 'lk.benchmark'
);

DELETE FROM plugin_task_schedule
WHERE app_id IN (
    'lk.cron', 'lk.users', 'lk.services', 'lk.firewall', 'lk.storage', 'lk.sensors',
    'lk.gpu', 'lk.battery', 'lk.shares', 'lk.iperf', 'lk.process', 'lk.benchmark'
);
