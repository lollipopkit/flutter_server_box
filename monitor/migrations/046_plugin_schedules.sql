-- Unified host-managed calendar schedules for Wasm plugins (`sbm:app/schedule`).
-- Migrates any existing `storage_maintenance` rows into `lk.storage` and drops
-- the legacy table.

CREATE TABLE IF NOT EXISTS plugin_task_schedule (
    app_id     TEXT    NOT NULL,
    task_id    TEXT    NOT NULL,
    every      TEXT    NOT NULL,
    at_time    TEXT    NOT NULL,
    day        INTEGER NOT NULL,
    last_run   TEXT,
    last_error TEXT,
    updated_at TEXT    NOT NULL,
    PRIMARY KEY (app_id, task_id)
);

INSERT OR IGNORE INTO plugin_task_schedule (
    app_id, task_id, every, at_time, day, last_run, last_error, updated_at
)
SELECT
    'lk.storage',
    task,
    every,
    at,
    day,
    last_run,
    last_error,
    updated_at
FROM storage_maintenance;

DROP TABLE IF EXISTS storage_maintenance;
