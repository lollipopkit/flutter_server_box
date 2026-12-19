-- Renames retired pre-signing `lk.*` built-in plugin IDs to `serverbox.*` in
-- the remaining desk reference tables omitted from migration 047.
-- TODO: drop after legacy `lk.*` Monitor installs have migrated.

-- Delete legacy dock entries when the renamed `serverbox.*` entry is already
-- pinned for the same account so the UNIQUE (user_id, app_id) constraint holds,
-- then rename the rest in place to preserve dock ordering.
DELETE FROM desk_dock
WHERE app_id IN (
    'lk.cron', 'lk.users', 'lk.services', 'lk.firewall', 'lk.storage', 'lk.sensors',
    'lk.gpu', 'lk.battery', 'lk.shares', 'lk.iperf', 'lk.process', 'lk.benchmark'
)
AND EXISTS (
    SELECT 1 FROM desk_dock existing
    WHERE existing.user_id = desk_dock.user_id
      AND existing.app_id = 'serverbox.' || substr(desk_dock.app_id, 4)
);

UPDATE desk_dock
SET app_id = 'serverbox.' || substr(app_id, 4)
WHERE app_id IN (
    'lk.cron', 'lk.users', 'lk.services', 'lk.firewall', 'lk.storage', 'lk.sensors',
    'lk.gpu', 'lk.battery', 'lk.shares', 'lk.iperf', 'lk.process', 'lk.benchmark'
);

UPDATE desk_icon
SET app_id = 'serverbox.' || substr(app_id, 4)
WHERE app_id IN (
    'lk.cron', 'lk.users', 'lk.services', 'lk.firewall', 'lk.storage', 'lk.sensors',
    'lk.gpu', 'lk.battery', 'lk.shares', 'lk.iperf', 'lk.process', 'lk.benchmark'
);

UPDATE desk_window
SET app_id = 'serverbox.' || substr(app_id, 4)
WHERE app_id IN (
    'lk.cron', 'lk.users', 'lk.services', 'lk.firewall', 'lk.storage', 'lk.sensors',
    'lk.gpu', 'lk.battery', 'lk.shares', 'lk.iperf', 'lk.process', 'lk.benchmark'
);

INSERT OR IGNORE INTO desk_background_denied (user_id, app_id)
SELECT user_id, 'serverbox.' || substr(app_id, 4)
FROM desk_background_denied
WHERE app_id IN (
    'lk.cron', 'lk.users', 'lk.services', 'lk.firewall', 'lk.storage', 'lk.sensors',
    'lk.gpu', 'lk.battery', 'lk.shares', 'lk.iperf', 'lk.process', 'lk.benchmark'
);

DELETE FROM desk_background_denied
WHERE app_id IN (
    'lk.cron', 'lk.users', 'lk.services', 'lk.firewall', 'lk.storage', 'lk.sensors',
    'lk.gpu', 'lk.battery', 'lk.shares', 'lk.iperf', 'lk.process', 'lk.benchmark'
);
