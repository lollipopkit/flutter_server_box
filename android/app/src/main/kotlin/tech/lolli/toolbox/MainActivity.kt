package tech.lolli.toolbox

import android.app.ActivityManager
import android.app.ApplicationExitInfo
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import android.Manifest
import android.content.Context
import androidx.annotation.RequiresApi
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.view.KeyboardShortcutGroup
import android.view.Menu
import android.view.View
import android.widget.Toast
import java.io.File
import java.util.concurrent.Executors
import java.util.concurrent.RejectedExecutionException
import tech.lolli.toolbox.incoming.DropListener
import tech.lolli.toolbox.incoming.IncomingActivity
import tech.lolli.toolbox.incoming.IncomingFiles
import tech.lolli.toolbox.incoming.IncomingInbox
import tech.lolli.toolbox.linux.LinuxDocumentsProvider
import tech.lolli.toolbox.widget.HomeWidget
import tech.lolli.toolbox.widget.WidgetStore

class MainActivity: FlutterFragmentActivity() {
    private lateinit var channel: MethodChannel
    private var disableImpeller = false
    private var ownsFlutterEngine = false
    private var notificationPermissionRequestInFlight = false

    override fun onCreate(savedInstanceState: Bundle?) {
        // Tailscale's `logpolicy.LogsDir` panics on Android when no writable
        // logs/cache/tmp env var is set. Set `TS_LOGS_DIR` once before
        // `FlutterEngine` starts any Dart/Rust/Go threads so Go never calls
        // `setenv(3)` in a multithreaded process.
        try {
            val tsLogsDir = File(cacheDir, "tailscale_logs").apply { mkdirs() }
            android.system.Os.setenv("TS_LOGS_DIR", tsLogsDir.absolutePath, false)
        } catch (_: Throwable) {}
        // Before `super`, which is where `configureFlutterEngine` reads the
        // launch intent.
        launchIntentIsStale = savedInstanceState != null ||
            intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        val graphicsCompatibility = ImpellerCompatibility.check(this)
        disableImpeller = graphicsCompatibility.disableImpeller
        if (graphicsCompatibility.disableImpeller) {
            android.util.Log.w(
                "MainActivity",
                "Disabling Impeller: ${graphicsCompatibility.reason}",
            )
        }
        super.onCreate(savedInstanceState)
    }

    override fun provideFlutterEngine(context: Context): FlutterEngine? {
        if (!disableImpeller) return null
        val flutterEngine = FlutterEngine(context, arrayOf(ARG_DISABLE_IMPELLER), true, true)
        ownsFlutterEngine = true
        return flutterEngine
    }

    override fun shouldDestroyEngineWithHost(): Boolean {
        return ownsFlutterEngine || super.shouldDestroyEngineWithHost()
    }

    private companion object {
        const val ARG_DISABLE_IMPELLER = "--enable-impeller=false"
        const val PRIVACY_PREFS = "privacy_cover"
        const val KEY_PRIVACY_COVER = "enabled"
        const val NOTIFICATION_PERMISSION_REQUEST_CODE = 123
        const val NOTIFICATION_PERMISSION_PREFS = "notification_permission"
        const val KEY_NOTIFICATION_PERMISSION_REQUESTED = "requested"

        /**
         * The most tombstone this will carry across the method channel.
         *
         * Real ones run to tens of kilobytes; the ceiling is here so a
         * pathological record cannot be read into memory at launch, not
         * because 8 MiB is a size anything is expected to approach.
         */
        const val MAX_TOMBSTONE_BYTES = 8 * 1024 * 1024

        /**
         * The most text trace this will carry across the method channel.
         *
         * ANR thread dumps run to hundreds of kilobytes; capping them avoids
         * unbounded allocations while still preserving the useful head of the dump.
         */
        const val MAX_TEXT_TRACE_BYTES = 1 * 1024 * 1024

        /** Matches `AppLink.scheme` and the VIEW filter in the manifest. */
        const val LINK_SCHEME = "serverbox"

        /**
         * Process-wide FIFO queue for widget publish/state calls so activity
         * recreation cannot let an older publish commit after a newer one.
         */
        private val widgetExecutor = Executors.newSingleThreadExecutor()
    }

    /**
     * A `serverbox://` link this activity was opened with, until the Dart side
     * takes it.
     *
     * Held rather than pushed, as on iOS and macOS: on a cold start the intent
     * is here before Dart has a handler for anything, and a push then would be
     * lost. Dart pulls after its first frame and on every resume; [linkChannel]
     * only nudges it for the case neither covers, an app already in front.
     */
    private var pendingLink: String? = null
    private var linkChannel: MethodChannel? = null

    /** The app's keys for the system's shortcut list; see [KeyboardShortcuts]. */
    private var keyboardShortcuts: List<KeyboardShortcuts.Group> = emptyList()

    private var dropListener: DropListener? = null

    /**
     * Whether the intent this activity was created with was already answered.
     *
     * The system keeps an activity's launch intent with its record, outside
     * this process, and hands it back whenever it recreates the activity — a
     * process killed in the background and reopened from Recents comes back
     * with the same VIEW intent, and without `LAUNCHED_FROM_HISTORY` either.
     * Clearing `intent.data` here cannot reach that copy. A saved state is what
     * tells a recreation from a launch.
     */
    private var launchIntentIsStale = false

    // --- Privacy cover ------------------------------------------------------
    //
    // FLAG_SECURE rather than a view laid over the content: the recents
    // thumbnail is captured by the system around onPause, and anything that has
    // to render a frame first may not be up in time. The flag is applied by the
    // window compositor, so there is no race to lose.
    //
    // This is not the same thing the iOS side does. There a blur really covers
    // the pixels; here the running UI is untouched and only the recents
    // thumbnail and screenshots are blocked. Flutter renders into a SurfaceView,
    // whose contents live on a separate surface that RenderEffect does not
    // reach, so an in-app blur would mean PixelCopy plus an async round trip —
    // exactly the race this avoids.

    private val privacyPrefs by lazy {
        getSharedPreferences(PRIVACY_PREFS, Context.MODE_PRIVATE)
    }

    /// Set from Dart while the biometric lock is pending, so that coming back to
    /// the foreground does not clear the flag before the lock screen is up.
    private var privacyLocked = false
    private var isForeground = false
    private val shortcutExecutor = Executors.newSingleThreadExecutor()
    private val backgroundExecutor = Executors.newFixedThreadPool(2)

    private fun runWidget(onRejected: () -> Unit, task: () -> Unit) {
        try {
            widgetExecutor.execute(task)
        } catch (_: RejectedExecutionException) {
            onRejected()
        }
    }

    private fun runBackground(task: () -> Unit) {
        try {
            backgroundExecutor.execute(task)
        } catch (_: RejectedExecutionException) {
            // Activity is shutting down.
        }
    }

    private fun runOnUiThreadIfAlive(action: () -> Unit) {
        runOnUiThread {
            if (!isDestroyed && !isFinishing) {
                action()
            }
        }
    }

    /** `bgRun`, as Dart last said: whether `onPause` starts the keep-alive. */
    private var keepAliveInBackground = false

    private var privacyCoverEnabled: Boolean
        get() = privacyPrefs.getBoolean(KEY_PRIVACY_COVER, false)
        set(value) = privacyPrefs.edit().putBoolean(KEY_PRIVACY_COVER, value).apply()

    private fun applyPrivacyCover(on: Boolean) {
        if (on) {
            window.setFlags(
                WindowManager.LayoutParams.FLAG_SECURE,
                WindowManager.LayoutParams.FLAG_SECURE,
            )
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
    }

    override fun onPause() {
        super.onPause()
        isForeground = false
        if (privacyCoverEnabled) applyPrivacyCover(true)
        startKeepAlive()
        // Not Flutter's `inactive`, which a pulled-down shade also sends.
        if (::channel.isInitialized) channel.invokeMethod("activityPaused", null)
    }

    /**
     * Enters the foreground here, while the activity is still visible: the
     * request Dart makes on `activityPaused` can arrive after `onStop`, when
     * Android 12+ refuses it. Dart replaces the placeholder right after.
     */
    private fun startKeepAlive() {
        if (!keepAliveInBackground || ForegroundService.isRunning || !notificationsAllowed()) return
        if (ForegroundServicePolicy.isStartRestricted(isForeground = false, startBlock = ForegroundService.startBlock)) return
        try {
            val intent = Intent(this, ForegroundService::class.java)
                .setAction(ForegroundService.actionUpdateSessions(packageName))
                .putExtra(ForegroundService.extraForegroundStart(packageName), true)
                .putExtra("payload", """{"sessions":[],"keepAlive":true}""")
            ContextCompat.startForegroundService(this, intent)
        } catch (e: Exception) {
            if (ForegroundService.isStartNotAllowed(e)) {
                ForegroundService.markStartBlocked(ForegroundStartBlock.BACKGROUND_ONLY)
            }
            android.util.Log.e("MainActivity", "Failed to start keep-alive: ${e.message}")
        }
    }

    override fun onResume() {
        super.onResume()
        isForeground = true
        ForegroundService.clearStartBlockOnResume()
        // Paired with `activityPaused`; Flutter's `resumed` also waits for focus.
        if (::channel.isInitialized) channel.invokeMethod("activityResumed", null)
        if (!privacyLocked) applyPrivacyCover(false)
        // Here rather than once: `desktop_drop` sets its own listener when it
        // attaches to the activity, and this one has to be the one in place.
        dropListener?.let { findViewById<View>(android.R.id.content)?.setOnDragListener(it) }
    }

    override fun onProvideKeyboardShortcuts(
        data: MutableList<KeyboardShortcutGroup>,
        menu: Menu?,
        deviceId: Int,
    ) {
        super.onProvideKeyboardShortcuts(data, menu, deviceId)
        data.addAll(KeyboardShortcuts.toSystem(keyboardShortcuts))
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val binaryMessenger = flutterEngine.dartExecutor.binaryMessenger

        channel = MethodChannel(binaryMessenger, "tech.lolli.toolbox/main_chan")
        channel.setMethodCallHandler { method, result ->
                when (method.method) {
                    "takeOpenedLink" -> {
                        result.success(pendingLink)
                        pendingLink = null
                    }
                    // What `IncomingActivity` took in from another app.
                    "takeIncoming" -> result.success(IncomingInbox.take())
                    "discardIncoming" -> {
                        val dirs = (method.arguments as? List<*>).orEmpty()
                            .filterIsInstance<String>()
                            .mapNotNull { File(it).parentFile }
                            .toSet()
                        val appContext = applicationContext
                        runBackground { dirs.forEach { IncomingFiles.discardBatch(appContext, it) } }
                        result.success(null)
                    }
                    "setShortcuts" -> {
                        // Binder calls to the shortcut service, off the UI
                        // thread; one at a time, so the last list wins.
                        val json = method.arguments as? String
                        if (json == null) {
                            result.error("INVALID_ARGS", "Expected String", null)
                            return@setMethodCallHandler
                        }
                        val appContext = applicationContext
                        try {
                            shortcutExecutor.execute {
                                val error = try {
                                    AppShortcuts.publish(appContext, json)
                                    null
                                } catch (e: Exception) {
                                    e.message ?: e.toString()
                                }
                                runOnUiThreadIfAlive {
                                    if (error == null) result.success(null)
                                    else result.error("SHORTCUTS", error, null)
                                }
                            }
                        } catch (_: RejectedExecutionException) {
                            // Dropped only during shutdown; the engine is destroyed with this Activity.
                        }
                    }
                    "pinShortcut" -> {
                        val entry = AppShortcuts.entry(
                            method.argument<String>("id"),
                            method.argument<String>("label"),
                            method.argument<String>("uri"),
                        )
                        val pinned = entry != null && try {
                            AppShortcuts.requestPin(this, entry)
                        } catch (e: IllegalArgumentException) {
                            // A disabled shortcut of the same id, say.
                            false
                        }
                        result.success(pinned)
                    }
                    // The per-app language of Android 13+, which the app's
                    // own language setting is kept in step with.
                    "appLocale" -> result.success(AppLocale.read(this))
                    "setAppLocale" -> {
                        AppLocale.set(this, method.arguments as? String ?: "")
                        val appContext = applicationContext
                        runBackground { HomeWidget.publishPreviews(appContext) }
                        result.success(null)
                    }
                    "updateTransfers" -> {
                        try {
                            TransferNotification.update(applicationContext, method.arguments as? String)
                            result.success(null)
                        } catch (e: Exception) {
                            result.error("TRANSFERS", e.message, null)
                        }
                    }
                    "setKeyboardShortcuts" -> {
                        val json = method.arguments as? String
                        if (json == null) {
                            result.error("INVALID_ARGS", "Expected String", null)
                            return@setMethodCallHandler
                        }
                        try {
                            keyboardShortcuts = KeyboardShortcuts.parse(json)
                            result.success(null)
                        } catch (e: Exception) {
                            result.error("KEYBOARD_SHORTCUTS", e.message, null)
                        }
                    }
                    "sendToBackground" -> {
                        moveTaskToBack(true)
                        result.success(null)
                    }
                    "linuxSystemsChanged" -> {
                        LinuxDocumentsProvider.notifyRootsChanged(this)
                        result.success(null)
                    }
                    "isServiceRunning" -> {
                        result.success(ForegroundService.isRunning)
                    }
                    // Why the process died last time, from the system rather
                    // than from anything this app managed to run on its way
                    // out. Covers the crashes Dart cannot see at all: a SIGSEGV
                    // in the Rust FFI, in proot, or in sqlite.
                    "lastExitInfo" -> {
                        // Off the main thread: an ANR trace is a full thread
                        // dump and routinely hundreds of KB, and the Dart side
                        // awaits this before the first frame. Reading it inline
                        // would stall the UI thread on a device that has just
                        // been shown to be struggling.
                        val appContext = applicationContext
                        runBackground {
                            val info = lastExitInfo(appContext)
                            runOnUiThreadIfAlive { result.success(info) }
                        }
                    }
                    // Whether this app may post notifications at all. Without
                    // it there is no foreground service, and without that the
                    // system freezes the process the moment it is backgrounded
                    // — so "run in the background" is a switch that cannot do
                    // what it says. The settings page reads this to say so.
                    "notificationsAllowed" -> {
                        result.success(notificationsAllowed())
                    }
                    "openNotificationSettings" -> {
                        try {
                            val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                Intent(android.provider.Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                                    .putExtra(android.provider.Settings.EXTRA_APP_PACKAGE, packageName)
                            } else {
                                Intent(android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                                    .setData(android.net.Uri.fromParts("package", packageName, null))
                            }
                            startActivity(intent)
                            result.success(null)
                        } catch (e: Exception) {
                            android.util.Log.e("MainActivity", "Failed to open notification settings: ${e.message}")
                            result.error("SETTINGS_ERROR", e.message, null)
                        }
                    }
                    "setPrivacyBlur" -> {
                        privacyCoverEnabled = method.arguments as? Boolean ?: false
                        if (!privacyCoverEnabled) applyPrivacyCover(false)
                        result.success(null)
                    }
                    "setPrivacyBlurLocked" -> {
                        privacyLocked = method.arguments as? Boolean ?: false
                        // Only while frontmost: clearing it in the background
                        // would undo the cover on the recents thumbnail itself.
                        if (!privacyLocked && isForeground) applyPrivacyCover(false)
                        result.success(null)
                    }
                    "stopService" -> {
                        try {
                            // Queue the stop behind any pending foreground start.
                            // Context.stopService can destroy the instance before
                            // that start reaches onStartCommand, leaving Android's
                            // foreground-service obligation outstanding.
                            val serviceIntent = Intent(this@MainActivity, ForegroundService::class.java).apply {
                                action = ForegroundService.actionStopService(packageName)
                            }
                            startService(serviceIntent)
                            result.success(null)
                        } catch (e: Exception) {
                            android.util.Log.e("MainActivity", "Failed to stop service: ${e.message}")
                            result.error("SERVICE_ERROR", e.message, null)
                        }
                    }
                    "updateHomeWidget" -> {
                        HomeWidget.broadcastUpdate(applicationContext)
                        result.success(null)
                    }
                    "publishWidgetServers" -> {
                        val payload = method.arguments as? String
                        if (payload == null) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        val appContext = applicationContext
                        runWidget(
                            onRejected = {
                                result.error("WIDGET_UNAVAILABLE", "Widget worker unavailable", null)
                            },
                        ) {
                            val persisted = try {
                                WidgetStore.publish(appContext, payload)
                            } catch (e: Exception) {
                                runOnUiThreadIfAlive {
                                    result.error("WIDGET_PUBLISH", e.message ?: e.toString(), null)
                                }
                                return@runWidget
                            }
                            // Every placed widget of any size: a republish can
                            // change a name, an address or a credential, and
                            // which widget points at which server is not known here.
                            try {
                                HomeWidget.broadcastUpdate(appContext)
                            } catch (e: Exception) {
                                android.util.Log.w(
                                    "MainActivity",
                                    "Widget refresh broadcast failed after publish: ${e.message}",
                                )
                                runOnUiThreadIfAlive {
                                    result.error("WIDGET_REFRESH", e.message ?: e.toString(), persisted)
                                }
                                return@runWidget
                            }
                            runOnUiThreadIfAlive { result.success(persisted) }
                        }
                    }
                    "widgetTokenState" -> {
                        val appContext = applicationContext
                        runWidget(
                            onRejected = {
                                result.error("WIDGET_UNAVAILABLE", "Widget worker unavailable", null)
                            },
                        ) {
                            try {
                                val state = WidgetStore.tokenState(appContext)
                                runOnUiThreadIfAlive { result.success(state) }
                            } catch (e: Exception) {
                                runOnUiThreadIfAlive {
                                    result.error("WIDGET_TOKEN_STATE", e.message ?: e.toString(), null)
                                }
                            }
                        }
                    }
                    "setKeepAliveInBackground" -> {
                        keepAliveInBackground = method.arguments as? Boolean ?: false
                        result.success(null)
                    }
                    "updateSessions" -> {
                        val payload = method.arguments as? String
                        if (payload == null) {
                            result.error("INVALID_ARGS", "Expected String", null)
                            return@setMethodCallHandler
                        }
                        try {
                            requestNotificationPermissionOnce()
                            if (!notificationsAllowed()) {
                                // Avoid starting/continuing service updates when notifications are blocked
                                result.error("NOTIFICATION_PERMISSION_DENIED", "Notification permission not granted", null)
                                return@setMethodCallHandler
                            }
                            if (ForegroundServicePolicy.isStartRestricted(
                                    isForeground = isForeground,
                                    startBlock = ForegroundService.startBlock,
                                )
                            ) {
                                result.error(
                                    "SERVICE_START_BLOCKED",
                                    "Foreground service restart deferred",
                                    null,
                                )
                                return@setMethodCallHandler
                            }
                            if (isForeground) {
                                ForegroundService.clearBackgroundStartBlock()
                            }
                            val serviceIntent = Intent(this@MainActivity, ForegroundService::class.java)
                            serviceIntent.action = ForegroundService.actionUpdateSessions(packageName)
                            serviceIntent.putExtra("payload", payload)
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !ForegroundService.isRunning) {
                                serviceIntent.putExtra(ForegroundService.extraForegroundStart(packageName), true)
                                startForegroundService(serviceIntent)
                            } else {
                                startService(serviceIntent)
                            }
                            result.success(null)
                        } catch (e: Exception) {
                            if (ForegroundService.isStartNotAllowed(e) ||
                                (!isForeground && e is IllegalStateException)
                            ) {
                                ForegroundService.markStartBlocked(ForegroundStartBlock.BACKGROUND_ONLY)
                                result.error("SERVICE_START_BLOCKED", e.message, null)
                            } else {
                                android.util.Log.e("MainActivity", "Failed to update sessions: ${e.message}")
                                result.error("SERVICE_ERROR", e.message, null)
                            }
                        }
                    }
                    else -> {
                        result.notImplemented()
                    }
                }
        }

        // Its own channel, as on iOS and macOS: `main_chan` has one handler on
        // the Dart side and it is already taken.
        linkChannel = MethodChannel(binaryMessenger, "tech.lolli.toolbox/incoming_share")

        dropListener = DropListener(
            this,
            binaryMessenger,
            accepts = { answer ->
                channel.invokeMethod("acceptsDrop", null, object : MethodChannel.Result {
                    override fun success(result: Any?) = answer(result == true)
                    override fun error(code: String, message: String?, details: Any?) = answer(false)
                    override fun notImplemented() = answer(false)
                })
            },
            onFailed = { incomingFailed() },
        )

        if (!launchIntentIsStale) {
            acceptLink(intent)
            acceptIncoming(intent)
        }
        val appContext = applicationContext
        runBackground {
            IncomingFiles.purgeStale(appContext)
            HomeWidget.publishPreviews(appContext)
        }

        setupStopAllHandler()
    }

    private fun requestNotificationPermissionOnce() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return

        if (ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED) return
        if (notificationPermissionRequestInFlight) return

        val permissionPrefs = getSharedPreferences(
            NOTIFICATION_PERMISSION_PREFS,
            Context.MODE_PRIVATE,
        )
        if (permissionPrefs.getBoolean(KEY_NOTIFICATION_PERMISSION_REQUESTED, false)) return

        // Record this before launching Android's permission activity. That
        // activity changes the Flutter lifecycle, which immediately causes
        // another session sync; without both guards every sync launches a new
        // permission activity until Android removes the task.
        notificationPermissionRequestInFlight = true
        permissionPrefs.edit().putBoolean(KEY_NOTIFICATION_PERMISSION_REQUESTED, true).apply()

        try {
            ActivityCompat.requestPermissions(
                this,
                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                NOTIFICATION_PERMISSION_REQUEST_CODE,
            )
        } catch (e: Exception) {
            notificationPermissionRequestInFlight = false
            // A failed launch did not ask the user anything, so allow a later
            // sync to make one genuine retry.
            permissionPrefs.edit().remove(KEY_NOTIFICATION_PERMISSION_REQUESTED).apply()
            android.util.Log.e("MainActivity", "Failed to request permissions: ${e.message}")
        }
    }

    private fun notificationsAllowed(): Boolean = AppNotifications.areAllowed(this)

    /**
     * How the process ended last time, as the system recorded it.
     *
     * The only way to see a native crash from inside the app. A SIGSEGV in the
     * Rust FFI, in proot, or in sqlite takes the process with it, so nothing in
     * Dart runs afterwards and nothing is written -- but the system keeps a
     * record, and this reads it on the next launch.
     *
     * Deliberately not a signal handler. Collection happens out of process, so
     * no code runs inside a crashing app and no handler is installed for
     * SIGSEGV or SIGABRT -- which matters here beyond the usual reasons,
     * because the iOS Linux engine interrupts its guest threads with SIGUSR1
     * and a crash reporter fighting over signal disposition is a class of bug
     * this avoids entirely.
     *
     * Null below API 30, where the API does not exist.
     *
     * Two shapes of trace come back, and which one depends on the reason. ANR
     * hands over a thread dump as plain text and it is passed through as
     * `trace`. A native crash hands over a tombstone serialised as a protocol
     * buffer (API 31+); the bytes are passed through as `traceProto` and
     * decoded on the Dart side, which is where they can be tested against a
     * fixture without a device.
     */
    private fun lastExitInfo(context: Context): Map<String, Any?>? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return null
        return try {
            val am = context.getSystemService(Context.ACTIVITY_SERVICE) as? ActivityManager ?: return null
            // One record: the caller compares timestamps to decide whether it
            // has seen this one, and anything older it has seen already.
            val info = am.getHistoricalProcessExitReasons(context.packageName, 0, 1)
                .firstOrNull() ?: return null
            mapOf(
                "reason" to exitReasonName(info.reason),
                "timestamp" to info.timestamp,
                "description" to info.description,
                "status" to info.status,
                // Whether the app was in front when it died. A crash the user
                // was looking at and one that happened in the background are
                // different reports.
                "importance" to info.importance,
                "trace" to textTrace(info),
                "traceProto" to tombstoneBytes(info),
            )
        } catch (e: Exception) {
            android.util.Log.e("MainActivity", "lastExitInfo: ${e.message}")
            null
        }
    }

    /**
     * The thread dump the system kept for this record, which is text.
     *
     * Not gated on `REASON_ANR`, and that is the point. `getTraceInputStream`
     * documents that a process which hits an ANR, *recovers*, and dies later
     * for some other reason still carries that trace on the record of the
     * death that eventually happened. Requiring ANR here threw exactly those
     * away -- the case where the trace explains a reason that cannot explain
     * itself, such as a run the system killed after it had been wedged.
     *
     * Skipped only where the stream is a tombstone instead: a native crash on
     * API 31+, which [tombstoneBytes] reads as the protobuf it is. Read as
     * text that would be mojibake. The two are mutually exclusive by
     * [hasTombstone], so a record yields one or the other and never both.
     */
    @RequiresApi(Build.VERSION_CODES.R)
    private fun textTrace(info: ApplicationExitInfo): String? {
        if (hasTombstone(info)) return null
        return try {
            // Kept in a global circular buffer, so another app's crash can
            // evict it and this is null often enough to be normal.
            info.traceInputStream?.use {
                ExitTraceReader.readBoundedText(it, MAX_TEXT_TRACE_BYTES) {
                    android.util.Log.w("MainActivity", "textTrace over ${MAX_TEXT_TRACE_BYTES}B, truncated")
                }
            }
        } catch (e: Exception) {
            // Logged rather than swallowed: a null here is indistinguishable
            // from the ordinary evicted-trace case, so without this a trace
            // that failed to read looks exactly like one never recorded.
            android.util.Log.w("MainActivity", "textTrace: ${e.message}")
            null
        }
    }

    /**
     * The tombstone for a native crash, as the bytes the system wrote.
     *
     * Handed over undecoded on purpose. The `Tombstone` protobuf is read in
     * Dart, so the parser it needs is covered by `flutter test` against a
     * recorded fixture rather than only by a device that has to crash first --
     * and adding the protobuf runtime and its Gradle plugin here would put a
     * dependency and a code generator into the build that F-Droid rebuilds and
     * `androidReproducible` compares.
     *
     * API 31 is where the stream starts carrying this; on API 30 a native
     * crash's record still has a reason but no tombstone to go with it, and
     * [textTrace] takes whatever the stream holds instead.
     */
    @RequiresApi(Build.VERSION_CODES.R)
    private fun tombstoneBytes(info: ApplicationExitInfo): ByteArray? {
        if (!hasTombstone(info)) return null
        return try {
            // Kept in a global circular buffer, so another app's crash can
            // evict it and this is null often enough to be normal.
            val stream = info.traceInputStream ?: return null
            // A tombstone carries memory dumps, every mapping and the tail of
            // the log buffers, so it is bounded rather than trusted to be
            // small -- this crosses a method channel at launch. The cap is far
            // above any real one; hitting it means something is wrong, and a
            // truncated protobuf is refused by the parser rather than
            // half-read.
            stream.use {
                ExitTraceReader.readBoundedBytes(it, MAX_TOMBSTONE_BYTES) {
                    android.util.Log.w("MainActivity", "tombstone over ${MAX_TOMBSTONE_BYTES}B, dropped")
                }
            }
        } catch (e: Exception) {
            // Same reason as [textTrace]: the caller cannot tell a read that
            // failed from a tombstone that was evicted, and a native crash
            // reported with no stack is the case worth being able to explain.
            android.util.Log.w("MainActivity", "tombstoneBytes: ${e.message}")
            null
        }
    }

    /**
     * Whether this record's trace stream is a tombstone rather than text.
     *
     * The one place the split is decided, so [textTrace] and [tombstoneBytes]
     * cannot both claim a record or both pass on it.
     */
    @RequiresApi(Build.VERSION_CODES.R)
    private fun hasTombstone(info: ApplicationExitInfo): Boolean =
        info.reason == ApplicationExitInfo.REASON_CRASH_NATIVE &&
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.S

    /**
     * The reason as a name rather than an int, because the int is a platform
     * constant whose meaning is not obvious in a bug report pasted by a user.
     */
    @RequiresApi(Build.VERSION_CODES.R)
    private fun exitReasonName(reason: Int): String = when (reason) {
        ApplicationExitInfo.REASON_ANR -> "anr"
        ApplicationExitInfo.REASON_CRASH -> "crash"
        ApplicationExitInfo.REASON_CRASH_NATIVE -> "crash_native"
        ApplicationExitInfo.REASON_DEPENDENCY_DIED -> "dependency_died"
        ApplicationExitInfo.REASON_EXCESSIVE_RESOURCE_USAGE -> "excessive_resource_usage"
        ApplicationExitInfo.REASON_EXIT_SELF -> "exit_self"
        // API 33. A compile-time constant, so naming it here costs nothing on
        // an older device -- the value simply never matches. The app was
        // cached, frozen and then dropped, which is the ordinary end of a
        // backgrounded run and reads as a mystery under `unknown(14)`.
        ApplicationExitInfo.REASON_FREEZER -> "freezer"
        ApplicationExitInfo.REASON_INITIALIZATION_FAILURE -> "initialization_failure"
        ApplicationExitInfo.REASON_LOW_MEMORY -> "low_memory"
        ApplicationExitInfo.REASON_OTHER -> "other"
        // API 34, and the pair a self-update produces: the process is stopped
        // because its own package changed. Worth telling apart from a crash by
        // name, since that is when a user is most likely to be looking.
        ApplicationExitInfo.REASON_PACKAGE_STATE_CHANGE -> "package_state_change"
        ApplicationExitInfo.REASON_PACKAGE_UPDATED -> "package_updated"
        ApplicationExitInfo.REASON_PERMISSION_CHANGE -> "permission_change"
        ApplicationExitInfo.REASON_SIGNALED -> "signaled"
        ApplicationExitInfo.REASON_USER_REQUESTED -> "user_requested"
        ApplicationExitInfo.REASON_USER_STOPPED -> "user_stopped"
        else -> "unknown($reason)"
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        acceptLink(intent)
        acceptIncoming(intent)
    }

    /** [IncomingActivity] left something in the inbox; Dart pulls it. */
    private fun acceptIncoming(intent: Intent?) {
        if (intent?.action == IncomingActivity.ACTION_DELIVER) linkChannel?.invokeMethod("opened", null)
    }

    private fun incomingFailed() {
        Toast.makeText(this, R.string.incoming_failed, Toast.LENGTH_LONG).show()
    }

    /** A new intent only: see [launchIntentIsStale] for the one that is not. */
    private fun acceptLink(intent: Intent?) {
        if (intent == null || intent.action != Intent.ACTION_VIEW) return
        val data = intent.data ?: return
        if (!data.scheme.equals(LINK_SCHEME, ignoreCase = true)) return
        pendingLink = data.toString()
        linkChannel?.invokeMethod("opened", null)
    }

    private fun setupStopAllHandler() {
        ForegroundService.registerStopAllHandler(this) {
            runOnUiThreadIfAlive {
                if (::channel.isInitialized) {
                    try {
                        channel.invokeMethod("stopAllConnections", null)
                    } catch (e: Exception) {
                        android.util.Log.e("MainActivity", "Failed to invoke stopAllConnections: ${e.message}")
                    }
                }
            }
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == NOTIFICATION_PERMISSION_REQUEST_CODE) {
            notificationPermissionRequestInFlight = false
            // An empty result is Android's word for "the dialog went away
            // without an answer" — the user switched apps while it was on
            // screen. The flag is written *before* the request, so that a
            // lifecycle-driven re-sync cannot launch a second permission
            // activity; left set here it would also mean never asking again,
            // and with no notification permission there is no foreground
            // service and no background operation, for good and with nothing
            // said about it. A dialog nobody answered was not a decision.
            if (grantResults.isEmpty()) {
                android.util.Log.i("MainActivity", "Notification permission dialog dismissed")
                getSharedPreferences(NOTIFICATION_PERMISSION_PREFS, Context.MODE_PRIVATE)
                    .edit()
                    .remove(KEY_NOTIFICATION_PERMISSION_REQUESTED)
                    .apply()
            } else if (grantResults[0] == PackageManager.PERMISSION_GRANTED) {
                android.util.Log.i("MainActivity", "Notification permission granted")
                ForegroundService.clearStartBlockOnResume()
                // The permission request is asynchronous and `updateSessions`
                // test the permission the moment after asking for it, so the
                // first attempt is always refused and nothing retries it. With
                // a session already open and no further lifecycle change
                // coming, the service stayed stopped and the process was free
                // to be frozen — despite the user having just said yes. Telling
                // Dart is what makes it ask again.
                if (::channel.isInitialized) {
                    try {
                        channel.invokeMethod("notificationPermissionGranted", null)
                    } catch (e: Exception) {
                        android.util.Log.e("MainActivity", "Failed to report the grant: ${e.message}")
                    }
                }
            } else {
                android.util.Log.w("MainActivity", "Notification permission denied")
                // Optionally inform user about the limitation
            }
        }
    }

    override fun onDestroy() {
        ForegroundService.unregisterStopAllHandler(this)
        shortcutExecutor.shutdown()
        backgroundExecutor.shutdown()
        super.onDestroy()
    }
}
