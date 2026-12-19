package tech.lolli.toolbox

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.SystemClock
import org.json.JSONObject

/**
 * File transfers in progress, as one ongoing notification.
 *
 * On Android 16 a Live Update: `ProgressStyle`, with the percentage as the
 * status bar chip; on Android 16.1+ also asks to be promoted. Earlier, a plain
 * progress bar.
 *
 * The text arrives already localized: this is only posted while the app runs.
 */
object TransferNotification {
    private const val CHANNEL = "transfers"
    private const val ID = 1100

    /** See `AndroidSystemSync.transferHeartbeat`, which must stay well below this. */
    internal const val TIMEOUT_MS = 30_000L

    @Volatile
    private var lastPostedAtMs: Long? = null

    internal var clockMs: () -> Long = { SystemClock.elapsedRealtime() }

    /**
     * Whether a transfer notification is currently posted and unexpired: what
     * keeps `ForegroundService` up through Stop All, since it could not be
     * started again from the background once stopped.
     */
    val active: Boolean
        get() = isActiveAt(clockMs())

    internal fun isActiveAt(nowMs: Long): Boolean {
        val postedAt = lastPostedAtMs ?: return false
        return (nowMs - postedAt) in 0 until TIMEOUT_MS
    }

    internal fun resetForTesting() {
        lastPostedAtMs = null
        clockMs = { SystemClock.elapsedRealtime() }
    }

    /** `{"title","text","progress":0..100 or -1,"chip"}`, or null to take it down. */
    fun update(context: Context, json: String?) {
        val nm = context.getSystemService(NotificationManager::class.java)
        applyUpdate(
            json = json,
            hasNotificationManager = nm != null,
            notificationsAllowed = nm != null && AppNotifications.areAllowed(context),
            cancel = { nm?.cancel(ID) },
            post = { payload ->
                val notificationManager = checkNotNull(nm)
                ensureChannel(context, notificationManager)
                notificationManager.notify(
                    ID,
                    build(
                        context,
                        payload.title,
                        payload.text,
                        payload.progress,
                        payload.chip,
                    ),
                )
            },
        )
    }

    internal data class Payload(
        val title: String,
        val text: String,
        val progress: Int,
        val chip: String,
    )

    internal fun shouldRequestPromotedOngoing(sdkIntFull: Int): Boolean =
        sdkIntFull >= Build.VERSION_CODES_FULL.BAKLAVA_1

    internal fun parsePayload(json: String): Payload {
        val o = JSONObject(json)
        return Payload(
            title = o.optString("title"),
            text = o.optString("text"),
            progress = o.optInt("progress", -1).coerceIn(-1, 100),
            chip = o.optString("chip"),
        )
    }

    internal fun applyUpdate(
        json: String?,
        hasNotificationManager: Boolean,
        notificationsAllowed: Boolean,
        cancel: () -> Unit,
        post: (Payload) -> Unit,
        parse: (String) -> Payload = ::parsePayload,
        nowMs: Long = clockMs(),
    ): Boolean {
        if (!hasNotificationManager) {
            lastPostedAtMs = null
            return false
        }
        if (json == null) {
            lastPostedAtMs = null
            cancel()
            return false
        }
        if (!notificationsAllowed) {
            lastPostedAtMs = null
            return false
        }
        return try {
            val payload = parse(json)
            post(payload)
            lastPostedAtMs = nowMs
            true
        } catch (e: Exception) {
            // Keep notification state aligned with `active == false`.
            runCatching { cancel() }
            lastPostedAtMs = null
            throw e
        }
    }

    private fun build(context: Context, title: String, text: String, progress: Int, chip: String): Notification {
        val open = PendingIntent.getActivity(
            context,
            0,
            Intent(context, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE,
        )
        val b = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, CHANNEL)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }
        b.setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(title)
            .setContentText(text)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setShowWhen(false)
            .setCategory(Notification.CATEGORY_PROGRESS)
            .setContentIntent(open)
        // Ongoing and owned by no service: if the process dies, nothing else
        // takes it down. Dart reposts well inside this while a transfer runs.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) b.setTimeoutAfter(TIMEOUT_MS)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.BAKLAVA) {
            b.setStyle(
                Notification.ProgressStyle()
                    .setProgressSegments(listOf(Notification.ProgressStyle.Segment(100)))
                    .setProgress(progress.coerceAtLeast(0))
                    .setProgressIndeterminate(progress < 0),
            )
            if (chip.isNotEmpty()) b.setShortCriticalText(chip)
            if (shouldRequestPromotedOngoing(Build.VERSION.SDK_INT_FULL)) {
                b.setRequestPromotedOngoing(true)
            }
        } else {
            b.setProgress(100, progress.coerceAtLeast(0), progress < 0)
        }
        return b.build()
    }

    private fun ensureChannel(context: Context, nm: NotificationManager) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        if (nm.getNotificationChannel(CHANNEL) != null) return
        // Default rather than low: a Live Update is only promoted from a
        // channel that may interrupt. Silent all the same: progress is not news.
        val channel = NotificationChannel(
            CHANNEL,
            context.getString(R.string.channel_transfers),
            NotificationManager.IMPORTANCE_DEFAULT,
        ).apply {
            setSound(null, null)
            enableVibration(false)
            setShowBadge(false)
        }
        nm.createNotificationChannel(channel)
    }
}
