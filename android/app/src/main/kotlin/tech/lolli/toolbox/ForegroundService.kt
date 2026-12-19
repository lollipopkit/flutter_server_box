package tech.lolli.toolbox

import android.app.*
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.drawable.Icon
import android.os.Build
import android.os.IBinder
import android.util.Log
import org.json.JSONArray
import org.json.JSONObject
import java.util.concurrent.atomic.AtomicReference

internal enum class ForegroundStartBlock {
    NONE,
    BACKGROUND_ONLY,
    UNTIL_RESUME,
    PERMANENT,
}

internal object ForegroundServicePolicy {
    fun startType(sdkInt: Int): Int? =
        if (sdkInt >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE
        } else {
            null
        }

    fun isStartRestricted(
        isForeground: Boolean,
        startBlock: ForegroundStartBlock,
    ): Boolean = when (startBlock) {
        ForegroundStartBlock.NONE -> false
        ForegroundStartBlock.BACKGROUND_ONLY -> !isForeground
        ForegroundStartBlock.UNTIL_RESUME,
        ForegroundStartBlock.PERMANENT,
        -> true
    }

    fun mergeStartBlock(
        current: ForegroundStartBlock,
        incoming: ForegroundStartBlock,
    ): ForegroundStartBlock = if (incoming.ordinal > current.ordinal) incoming else current

    fun clearStartBlockOnResume(current: ForegroundStartBlock): ForegroundStartBlock =
        if (current == ForegroundStartBlock.PERMANENT) current else ForegroundStartBlock.NONE

    fun shouldStopOnStartError(
        isFgStarted: Boolean,
        isFatalError: Boolean,
    ): Boolean = isFatalError || !isFgStarted

    fun startCommandReturn(keepSticky: Boolean): Int =
        if (keepSticky) Service.START_STICKY else Service.START_NOT_STICKY
}

class ForegroundService : Service() {
    companion object {
        @Volatile
        var isRunning: Boolean = false

        @Volatile
        internal var startBlock: ForegroundStartBlock = ForegroundStartBlock.NONE
            private set

        val isStartBlocked: Boolean
            get() = startBlock != ForegroundStartBlock.NONE

        internal fun markStartBlocked(reason: ForegroundStartBlock) {
            startBlock = ForegroundServicePolicy.mergeStartBlock(startBlock, reason)
        }

        internal fun clearStartBlockOnResume() {
            startBlock = ForegroundServicePolicy.clearStartBlockOnResume(startBlock)
        }

        internal fun clearBackgroundStartBlock() {
            if (startBlock == ForegroundStartBlock.BACKGROUND_ONLY) {
                startBlock = ForegroundStartBlock.NONE
            }
        }

        internal fun resetStartBlockForTesting() {
            startBlock = ForegroundStartBlock.NONE
        }

        fun isStartNotAllowed(error: Throwable): Boolean =
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                error is ForegroundServiceStartNotAllowedException

        fun isInvalidServiceType(error: Throwable): Boolean =
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE &&
                error is InvalidForegroundServiceTypeException

        private val stopAllHandler = AtomicReference<Pair<Any, () -> Unit>?>(null)

        fun registerStopAllHandler(owner: Any, handler: () -> Unit) {
            stopAllHandler.set(owner to handler)
        }

        fun unregisterStopAllHandler(owner: Any) {
            stopAllHandler.updateAndGet { current -> if (current?.first === owner) null else current }
        }

        internal fun invokeStopAllHandlerForTesting(): Boolean {
            val handler = stopAllHandler.get()?.second ?: return false
            handler()
            return true
        }

        fun actionUpdateSessions(packageName: String): String = "$packageName.ACTION_UPDATE_SESSIONS"
        fun actionStopService(packageName: String): String = "$packageName.ACTION_STOP_SERVICE"
        /** Disconnects everything: the notification's "Stop All", the tile's tap. */
        fun actionStopForeground(packageName: String): String = "$packageName.ACTION_STOP_FOREGROUND"
        fun extraForegroundStart(packageName: String): String = "$packageName.EXTRA_FOREGROUND_START"

        /** What the Quick Settings tile shows; 0 while stopped. */
        @Volatile
        var sessionCount: Int = 0
            private set
    }
    private val chanId = "ForegroundServiceChannel"
    private val NOTIFICATION_ID = 1000

    private var isFgStarted = false

    private fun logError(message: String, error: Throwable? = null) {
        Log.e("ForegroundService", message, error)
    }

    override fun onCreate() {
        super.onCreate()
        Log.d("ForegroundService", "Service onCreate")
        isRunning = true
        createNotificationChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        try {
            if (intent?.action == actionStopService(packageName)) {
                Log.d("ForegroundService", "Stopping after queued starts")
                stopForegroundService(startId)
                return START_NOT_STICKY
            }

            // Before the permission check below, because stopping needs no
            // notification. A user who revokes the permission while this is
            // running still has the action on a notification the system has not
            // taken down yet, and it used to take the early exit — killing the
            // service without ever telling Flutter to disconnect anything.
            if (intent?.action == actionStopForeground(packageName)) {
                stopAllHandler.get()?.second?.invoke()
                // A transfer is not a session to end, and it needs the process
                // kept out of the freezer; Dart stops the service once it is done.
                if (TransferNotification.active && isFgStarted) return START_STICKY
                stopForegroundService(startId)
                return START_NOT_STICKY
            }

            val startedAsForeground =
                intent?.getBooleanExtra(extraForegroundStart(packageName), false) == true

            // If this command came from `startForegroundService` and
            // notifications are unavailable, enter foreground briefly before
            // stopping so Android's start contract is still discharged.
            if (!AppNotifications.areAllowed(this)) {
                Log.w("ForegroundService", "Notifications disabled or permission denied. Stopping service gracefully.")
                if (startedAsForeground && !isFgStarted) {
                    dischargeForegroundStartSilently()
                }
                stopForegroundService(startId)
                return START_NOT_STICKY
            }

            if (!isFgStarted && isStartBlocked) {
                if (startedAsForeground) {
                    // Only discharge an already-queued startForegroundService contract;
                    // do not stay running or clear the active block.
                    if (startBlock == ForegroundStartBlock.BACKGROUND_ONLY) {
                        dischargeForegroundStartSilently()
                    }
                }
                stopForegroundService(startId)
                return START_NOT_STICKY
            }

            // A null intent is the system restarting this service after killing
            // the process, which is exactly what START_STICKY asks it to do.
            // Stopping here threw that contract away: the one case the sticky
            // restart exists for — a backgrounded app with a session open —
            // ended with no service, no notification and a process free to be
            // frozen, and nothing left running to notice. The placeholder is
            // what re-enters the foreground; Dart re-states the session list
            // through `updateSessions` as soon as an engine is up.
            if (intent == null) {
                Log.w("ForegroundService", "Restarted with a null intent; going foreground with a placeholder")
                val started = ensureForeground(createMergedNotification(0, emptyList(), emptyList()), startId)
                return ForegroundServicePolicy.startCommandReturn(started)
            }

            val action = intent.action
            Log.d("ForegroundService", "onStartCommand action=$action")

            return when (action) {
                actionUpdateSessions(packageName) -> {
                    // The promise `startForegroundService` made, kept before
                    // anything downstream can decide not to.
                    //
                    // Every exit from `handleUpdateSessions` used to have to
                    // remember this for itself, and the one that stands down
                    // when nothing is connected did not: it cancelled the
                    // notification and called `stopSelf`, which does not
                    // discharge the obligation while a later start command is
                    // in flight. The system then kills the process with a
                    // `ForegroundServiceDidNotStartInTimeException` — thirty
                    // of them in one afternoon of testing, every time the last
                    // session closed with `bgRun` off.
                    //
                    // Entering the foreground and leaving it again is the
                    // sanctioned way to stand down. The placeholder is
                    // replaced within the same call, so nothing is shown.
                    if (!isFgStarted && !ensureForeground(createMergedNotification(0, emptyList(), emptyList()), startId)) {
                        return START_NOT_STICKY
                    }
                    val payload = intent.getStringExtra("payload") ?: "{}"
                    ForegroundServicePolicy.startCommandReturn(handleUpdateSessions(payload, startId))
                }
                else -> {
                    // Default bring up foreground with placeholder
                    val started = ensureForeground(createMergedNotification(0, emptyList(), emptyList()), startId)
                    ForegroundServicePolicy.startCommandReturn(started)
                }
            }
            
        } catch (e: Exception) {
            logError("Error in onStartCommand", e)
            stopForegroundService(startId)
            return START_NOT_STICKY
        }
    }

    override fun onTimeout(startId: Int, fgsType: Int) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.VANILLA_ICE_CREAM) {
            super.onTimeout(startId, fgsType)
        }
        // Stop immediately before doing any I/O so we stay well inside Android's
        // brief timeout grace window.
        markStartBlocked(ForegroundStartBlock.BACKGROUND_ONLY)
        stopForegroundService(startId = null)
        Log.e(
            "ForegroundService",
            "Foreground service timed out (startId=$startId, fgsType=$fgsType); stopped without disconnecting sessions",
        )
    }

    override fun onBind(intent: Intent?): IBinder? {
        return null
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            try {
                val manager = getSystemService(NotificationManager::class.java)
                if (manager == null) {
                    Log.e("ForegroundService", "Failed to get NotificationManager")
                    return
                }
                // Android O+ ignores importance/sound downgrades for an existing
                // channel ID; keep this ID to preserve explicit user toggles.
                val serviceChannel = NotificationChannel(
                    chanId,
                    getString(R.string.channel_sessions),
                    NotificationManager.IMPORTANCE_LOW,
                ).apply {
                    description = getString(R.string.channel_sessions_desc)
                    setSound(null, null)
                    enableVibration(false)
                    setShowBadge(false)
                }
                manager.createNotificationChannel(serviceChannel)
                Log.d("ForegroundService", "Notification channel created successfully")
            } catch (e: Exception) {
                logError("Failed to create notification channel", e)
            }
        }
    }

    private fun dischargeForegroundStartSilently() {
        try {
            val notification = createMergedNotification(0, emptyList(), emptyList())
            val fgsType = ForegroundServicePolicy.startType(Build.VERSION.SDK_INT)
            if (fgsType != null) {
                startForeground(NOTIFICATION_ID, notification, fgsType)
            } else {
                startForeground(NOTIFICATION_ID, notification)
            }
            isFgStarted = true
        } catch (e: SecurityException) {
            markStartBlocked(ForegroundStartBlock.UNTIL_RESUME)
            Log.w("ForegroundService", "Failed to discharge foreground start (security): ${e.message}")
        } catch (e: Exception) {
            if (isInvalidServiceType(e)) {
                markStartBlocked(ForegroundStartBlock.PERMANENT)
            } else if (isStartNotAllowed(e)) {
                markStartBlocked(ForegroundStartBlock.BACKGROUND_ONLY)
            }
            Log.w("ForegroundService", "Failed to discharge foreground start: ${e.message}")
        }
    }

    private fun ensureForeground(notification: Notification, startId: Int): Boolean {
        try {
            // Double-check notification availability before starting foreground service.
            if (!AppNotifications.areAllowed(this)) {
                Log.w("ForegroundService", "Cannot start foreground service without notification permission")
                if (!isFgStarted) {
                    dischargeForegroundStartSilently()
                }
                stopForegroundService(startId)
                return false
            }

            if (!isFgStarted) {
                val fgsType = ForegroundServicePolicy.startType(Build.VERSION.SDK_INT)
                if (fgsType != null) {
                    startForeground(NOTIFICATION_ID, notification, fgsType)
                } else {
                    startForeground(NOTIFICATION_ID, notification)
                }
                isFgStarted = true
                isRunning = true
                Log.d("ForegroundService", "Foreground service started successfully")
            } else {
                val nm = getSystemService(NotificationManager::class.java)
                if (nm != null) {
                    nm.notify(NOTIFICATION_ID, notification)
                } else {
                    Log.w("ForegroundService", "NotificationManager is null, cannot update notification")
                }
            }
            return true
        } catch (e: SecurityException) {
            markStartBlocked(ForegroundStartBlock.UNTIL_RESUME)
            logError("Security exception when starting foreground service (likely missing permission)", e)
            stopForegroundService(startId)
            return false
        } catch (e: Exception) {
            val startNotAllowed = isStartNotAllowed(e)
            val invalidType = isInvalidServiceType(e)
            if (invalidType) {
                markStartBlocked(ForegroundStartBlock.PERMANENT)
            } else if (startNotAllowed) {
                markStartBlocked(ForegroundStartBlock.BACKGROUND_ONLY)
            }
            logError("Failed to start/update foreground", e)
            if (ForegroundServicePolicy.shouldStopOnStartError(isFgStarted, startNotAllowed || invalidType)) {
                stopForegroundService(startId)
                return false
            }
            return true
        }
    }


    private fun createMergedNotification(count: Int, lines: List<String>, sessions: List<SessionItem>): Notification {
        val notificationIntent = Intent(this, MainActivity::class.java)
        val pendingIntent = PendingIntent.getActivity(
            this, 0, notificationIntent, PendingIntent.FLAG_IMMUTABLE
        )
        val stopIntent = Intent(this, ForegroundService::class.java).apply {
            action = actionStopForeground(packageName)
        }
        val stopPending = PendingIntent.getService(this, 0, stopIntent, PendingIntent.FLAG_IMMUTABLE)

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, chanId)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }

        // Use the earliest session's start time for chronometer
        val earliestStartTime = sessions.minOfOrNull { it.startWhen } ?: System.currentTimeMillis()

        val title = when (count) {
            0 -> getString(R.string.app_name)
            1 -> sessions.first().title
            else -> resources.getQuantityString(R.plurals.tile_sessions, count, count)
        }

        val contentText = when (count) {
            0 -> getString(R.string.tile_no_sessions)
            1 -> {
                val session = sessions.first()
                listOf(session.subtitle, lineOf(session)).filter { it.isNotEmpty() }.joinToString(" · ")
            }
            else -> sessions.joinToString(" · ") { it.title }
        }

        // For multiple sessions, show details in expanded view
        val style = if (count > 1) {
            val inbox = Notification.InboxStyle()
            val maxLines = 5
            val displayLines = if (lines.size > maxLines) {
                val rest = lines.size - maxLines
                lines.take(maxLines) + resources.getQuantityString(R.plurals.notification_more, rest, rest)
            } else {
                lines
            }
            displayLines.forEach { inbox.addLine(it) }
            inbox.setBigContentTitle(title)
            inbox
        } else {
            null
        }

        val notification = builder
            .setContentTitle(title)
            .setContentText(contentText)
            .setSmallIcon(R.drawable.ic_notification)
            .setWhen(earliestStartTime)
            // Nothing to time with nothing connected.
            .setShowWhen(count > 0)
            .setUsesChronometer(count > 0)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(pendingIntent)
            .addAction(
                Notification.Action.Builder(
                    Icon.createWithResource(this, android.R.drawable.ic_delete),
                    getString(R.string.notification_disconnect_all),
                    stopPending
                ).build()
            )

        if (style != null) {
            notification.setStyle(style)
        }

        return notification.build()
    }

    private fun handleUpdateSessions(payload: String, startId: Int): Boolean {
        val nm = getSystemService(NotificationManager::class.java)
        if (nm == null) {
            logError("NotificationManager null")
            return isFgStarted
        }

        val sessions = mutableListOf<SessionItem>()
        // Whether the app still needs the process kept out of the freezer even
        // with nothing connected — see `TermSessionManager._serviceWanted`.
        // Without this an empty list meant "stop being a foreground service",
        // which is exactly what a backgrounded app can never undo.
        var keepAlive = false
        try {
            val obj = JSONObject(payload)
            keepAlive = obj.optBoolean("keepAlive", false)
            val arr: JSONArray = obj.optJSONArray("sessions") ?: JSONArray()
            for (i in 0 until arr.length()) {
                val s = arr.optJSONObject(i) ?: continue
                val id = s.optString("id")
                val title = s.optString("title")
                val sub = s.optString("subtitle")
                val whenMs = s.optLong("startTimeMs", System.currentTimeMillis())
                val status = s.optString("status", "connected")
                val program = s.optString("program").ifEmpty { null }
                if (id.isNotEmpty()) {
                    sessions.add(SessionItem(id, title, sub, whenMs, status, program))
                }
            }
        } catch (e: Exception) {
            // Not read as "no sessions, no keep-alive", which is what falling
            // through would mean: one corrupt message would then cancel the
            // notification of a backgrounded app and take away the only thing
            // keeping it out of the freezer. Whatever was last shown stands.
            logError("Failed to parse payload", e)
            return isFgStarted
        }

        // Nothing connected. Either stand down, or stay foreground with a
        // placeholder so the app is still running when something can be
        // connected again.
        if (sessions.isEmpty()) {
            setSessionCount(0)
            if (!keepAlive) {
                stopForegroundService(startId)
                return false
            }
            return ensureForeground(createMergedNotification(0, emptyList(), emptyList()), startId)
        }

        val summaryLines = sessions.map { "${it.title}: ${lineOf(it)}" }
        val ok = ensureForeground(createMergedNotification(sessions.size, summaryLines, sessions), startId)
        setSessionCount(if (ok) sessions.size else 0)
        return ok
    }

    data class SessionItem(
        val id: String,
        val title: String,
        val subtitle: String,
        val startWhen: Long,
        val status: String,
        /** What the session's programs report (OSC 7501), when anything. */
        val program: String? = null,
    )

    /** The program's report over the connection state: it says more. */
    private fun lineOf(session: SessionItem): String = session.program ?: when (session.status.lowercase()) {
        "connected" -> getString(R.string.session_connected)
        "connecting" -> getString(R.string.session_connecting)
        "disconnected" -> getString(R.string.session_disconnected)
        else -> session.status
    }

    /**
     * Leaves the foreground, takes every notification down, and stops.
     *
     * `stopForeground` unconditionally, not only when this instance believes
     * it called `startForeground`: the flag is this process's view and the
     * notification outlives it. Cancelling the notification by hand instead —
     * which is what the callers used to do first — left the service foreground
     * as far as the system was concerned, and reset the flag so nothing here
     * would ever leave it.
     */
    private fun stopForegroundService(startId: Int? = null): Boolean {
        if (startId != null && !stopSelfResult(startId)) {
            Log.d("ForegroundService", "Skipping stop for stale startId=$startId")
            return false
        }
        isRunning = false
        try {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } catch (e: Exception) {
            logError("Error stopping foreground", e)
        }
        isFgStarted = false
        try {
            val nm = getSystemService(NotificationManager::class.java)
            nm?.cancel(NOTIFICATION_ID)
        } catch (e: Exception) {
            logError("Error cancelling notifications", e)
        }
        setSessionCount(0)
        if (startId == null) {
            stopSelf()
        }
        Log.d("ForegroundService", "ForegroundService stopped")
        return true
    }

    private fun setSessionCount(count: Int) {
        if (sessionCount == count) return
        sessionCount = count
        SessionsTileService.refresh(this)
    }

    override fun onDestroy() {
        super.onDestroy()
        Log.d("ForegroundService", "Service onDestroy")
        isFgStarted = false
        isRunning = false
        setSessionCount(0)
    }
}
