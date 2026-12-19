package tech.lolli.toolbox.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.util.Log
import android.util.SizeF
import android.view.View
import android.widget.RemoteViews
import androidx.core.os.BundleCompat
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.joinAll
import kotlinx.coroutines.launch
import kotlinx.coroutines.withTimeoutOrNull
import org.json.JSONException
import tech.lolli.toolbox.MainActivity
import tech.lolli.toolbox.R
import java.io.IOException
import java.net.SocketTimeoutException
import java.util.Locale
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicLong
import kotlin.math.roundToInt

internal data class EndpointKey(
    val id: String,
    val addr: String,
    val fallbackAddr: String?,
    val certSha256: String?,
    val allowInsecure: Boolean,
)

/** One fetch, kept to draw again at a new size or under a refresh. */
internal class Data(
    val reading: WidgetApi.Reading,
    val history: List<WidgetApi.HistoryPoint>,
    val config: WidgetConfig,
    val endpointKey: EndpointKey,
    val time: String,
    val stale: Boolean = false,
)

/**
 * The home-screen widget.
 *
 * Reads the agent's `/api/v1` endpoints with the scoped, read-only token the
 * app published — see `WidgetStore`. An `AppWidgetProvider` is a
 * `BroadcastReceiver` in the app's own process, so everything it needs is
 * readable without a channel hop.
 *
 * One design at every size: what it shows follows the space the launcher gives
 * it and the text it is about to show ([WidgetForms]), and on Android 12+ each
 * size the launcher may show it at (portrait and landscape) gets its own
 * rendering, drawn for that size.
 */
abstract class HomeWidget : AppWidgetProvider() {
    companion object {
        /** Every provider, for the callers that mean "every widget". */
        val providers = listOf(
            StatusWidget::class.java,
            StatusWidgetSmall::class.java,
            StatusWidgetMedium::class.java,
        )

        /** Asks every placed widget to refresh. */
        fun broadcastUpdate(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            for (provider in providers) {
                val ids = manager.getAppWidgetIds(ComponentName(context, provider))
                if (ids.isEmpty()) continue
                context.sendBroadcast(
                    Intent(context, provider).apply {
                        action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
                        putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
                    }
                )
            }
        }

        private const val TAG = "HomeWidget"

        /** Matches `WidgetApi.TOTAL_TIMEOUT_MS` so broadcast updates finish inside `goAsync()`. */
        private const val COROUTINE_TIMEOUT = WidgetApi.TOTAL_TIMEOUT_MS

        private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
        private val nextGeneration = AtomicLong()
        private val stateLock = Any()

        private data class WidgetState(
            val generation: Long,
            val job: Job? = null,
            val data: Data? = null,
            val refreshing: Boolean = false,
        )

        /** Per-widget lifecycle state and last fetch, guarded by [stateLock]. */
        private val states = HashMap<Int, WidgetState>()

        /**
         * Serializes each widget's final state check with `updateAppWidget`.
         * Lock order: `applyLock` -> `stateLock`; never nest the other way.
         */
        private val applyLocks = ConcurrentHashMap<Int, Any>()

        internal fun endpointKeyOf(server: WidgetStore.WidgetServer): EndpointKey = EndpointKey(
            id = server.id,
            addr = WidgetStore.normalizeAddr(server.addr),
            fallbackAddr = server.fallbackAddr?.let { WidgetStore.normalizeAddr(it) }?.takeIf { it.isNotEmpty() },
            certSha256 = server.certSha256?.let { WidgetApi.normalizePin(it) }?.takeIf { it.isNotEmpty() },
            allowInsecure = server.allowInsecure,
        )

        internal fun isCacheCompatible(
            cachedConfig: WidgetConfig,
            cachedEndpoint: EndpointKey,
            currentConfig: WidgetConfig,
            currentServer: WidgetStore.WidgetServer,
        ): Boolean = cachedConfig == currentConfig && cachedEndpoint == endpointKeyOf(currentServer)

        private inline fun applyIfCurrent(
            appWidgetId: Int,
            commitAndCheck: () -> Boolean,
            update: () -> Unit,
        ) {
            val lock = applyLocks.computeIfAbsent(appWidgetId) { Any() }
            synchronized(lock) {
                val shouldApply = synchronized(stateLock) { commitAndCheck() }
                if (shouldApply) update()
            }
        }

        internal fun chartsFor(form: WidgetForm): Int = when (form) {
            WidgetForm.LARGE -> 2
            WidgetForm.MEDIUM -> 1
            WidgetForm.SMALL, WidgetForm.TINY -> 0
        }

        internal fun chartPixelBudget(
            forms: List<WidgetForm>,
            totalBudget: Int = WidgetChart.BUDGET_PIXELS,
        ): Int {
            val totalCharts = forms.sumOf { chartsFor(it) }
            return if (totalCharts > 0) totalBudget / totalCharts else totalBudget
        }

        internal fun shouldClearCachedData(error: Throwable): Boolean =
            error is WidgetApi.MissingTokenException ||
                error is WidgetApi.RejectedTokenException ||
                error is WidgetApi.InsecureException

        internal fun formatCompactBytes(bytes: Double): String =
            WidgetApi.formatCompactBytes(bytes)

        /** A meter turns to the warning colour from here, in percent. */
        private const val WARN_PERCENT = 90.0

        /** The refresh button while one is in flight: dimmed. */
        private const val REFRESHING_ALPHA = 90

        private const val PREVIEW_PREFS = "widget_preview"
        private const val KEY_PREVIEW_STAMP = "stamp"

        /** The size the picker's preview is drawn at: a 4x2 on a phone. */
        private val PREVIEW_SIZE = SizeF(360f, 200f)

        /**
         * The launcher picker's preview (Android 15+), drawn by the same code
         * as a placed widget from made-up readings. Once per install, font
         * scale, and language: the system limits how often previews may be set,
         * and a call it refuses is retried on a later launch.
         */
        @Synchronized
        fun publishPreviews(context: Context) {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.VANILLA_ICE_CREAM) return
            val appLocales = context.getSystemService(android.app.LocaleManager::class.java)
                ?.applicationLocales
            val locales = if (appLocales != null && !appLocales.isEmpty) {
                appLocales
            } else {
                android.content.res.Resources.getSystem().configuration.locales
            }
            val cfg = Configuration(context.resources.configuration).apply { setLocales(locales) }
            val previewContext = context.createConfigurationContext(cfg)
            val prefs = context.getSharedPreferences(PREVIEW_PREFS, Context.MODE_PRIVATE)
            // The install, not the version: the system drops generated previews
            // on every package update, a reinstall of the same version included.
            val installed = context.packageManager.getPackageInfo(context.packageName, 0).lastUpdateTime
            val stamp = "$installed/${cfg.locales.toLanguageTags()}/${cfg.fontScale}"
            val key = "$KEY_PREVIEW_STAMP/${StatusWidget::class.java.simpleName}"
            if (prefs.getString(key, null) == stamp) return
            val ok = try {
                AppWidgetManager.getInstance(context).setWidgetPreview(
                    ComponentName(context, StatusWidget::class.java),
                    android.appwidget.AppWidgetProviderInfo.WIDGET_CATEGORY_HOME_SCREEN,
                    StatusWidget().preview(previewContext),
                )
            } catch (e: Exception) {
                Log.w(TAG, "setWidgetPreview: ${e.message}")
                false
            }
            if (ok) prefs.edit().putString(key, stamp).apply()
            else Log.i(TAG, "setWidgetPreview refused; retried next launch")
        }

        private val SAMPLE_READING = WidgetApi.Reading(
            name = "web-01",
            cpu = 23.0,
            mem = 61.0,
            disk = 48.0,
            memText = "4.9g / 8.0g",
            diskText = "48g / 100g",
        )

        private val SAMPLE_HISTORY = (0 until 40).map { i ->
            val t = i / 39.0
            WidgetApi.HistoryPoint(
                cpu = 16 + 9 * kotlin.math.sin(t * 9) + 5 * kotlin.math.sin(t * 23) + 4 * t,
                memory = 55 + 6 * t,
                disk = 47 + t,
                netRx = 600_000 + 500_000 * kotlin.math.sin(t * 5 + 1).coerceAtLeast(0.0),
                netTx = 200_000 + 150_000 * kotlin.math.sin(t * 4),
            )
        }
    }

    private val WidgetForm.layout: Int
        get() = when (this) {
            WidgetForm.TINY -> R.layout.widget_tiny
            WidgetForm.SMALL -> R.layout.widget_small
            WidgetForm.MEDIUM -> R.layout.widget_medium
            WidgetForm.LARGE -> R.layout.widget_large
        }

    /** This widget with [SAMPLE_READING], at the size the picker shows it. */
    fun preview(context: Context): RemoteViews {
        val sampleEndpoint = EndpointKey("", "", null, null, false)
        val data = Data(SAMPLE_READING, SAMPLE_HISTORY, WidgetConfig("", WidgetMetric.CPU), sampleEndpoint, "12:00")
        val spec = layoutSpec(context, PREVIEW_SIZE, data)
        val budget = chartPixelBudget(listOf(spec.form))
        return build(context, PREVIEW_SIZE, data, spec, tap = null, refreshing = false, chartPixels = budget)
    }

    private fun finishOnce(pendingResult: PendingResult?): () -> Unit {
        val finished = AtomicBoolean(false)
        return {
            if (pendingResult != null && finished.compareAndSet(false, true)) {
                runCatching { pendingResult.finish() }
            }
        }
    }

    private fun safeUpdateAppWidget(manager: AppWidgetManager, appWidgetId: Int, views: RemoteViews) {
        try {
            manager.updateAppWidget(appWidgetId, views)
        } catch (e: RuntimeException) {
            Log.w(TAG, "updateAppWidget($appWidgetId) failed: ${e.message}")
        }
    }

    override fun onUpdate(context: Context, manager: AppWidgetManager, appWidgetIds: IntArray) {
        if (appWidgetIds.isEmpty()) return
        val appContext = context.applicationContext
        val appManager = AppWidgetManager.getInstance(appContext)
        val finish = finishOnce(goAsync())
        val jobs = appWidgetIds.map { id -> launchUpdate(appContext, appManager, id) }
        scope.launch {
            try {
                withTimeoutOrNull(COROUTINE_TIMEOUT + 1_000L) {
                    jobs.joinAll()
                }
            } finally {
                finish()
            }
        }
    }

    /**
     * Resized, or a launcher with a different grid: drawn again for the new
     * size, from the last fetch when there is one.
     */
    override fun onAppWidgetOptionsChanged(
        context: Context,
        manager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        val appContext = context.applicationContext
        val appManager = AppWidgetManager.getInstance(appContext)
        val snapshot = synchronized(stateLock) { states[appWidgetId] }
        val data = snapshot?.data
        val finish = finishOnce(goAsync())
        val job = if (data == null) {
            launchUpdate(appContext, appManager, appWidgetId)
        } else {
            val gen = snapshot.generation
            val refreshing = snapshot.refreshing
            scope.launch(Dispatchers.Default) {
                val currentConfig = WidgetConfig.load(appContext, appWidgetId)
                val currentServer = currentConfig.serverId.takeIf { it.isNotEmpty() }
                    ?.let { WidgetStore.server(appContext, it) }
                if (currentServer == null ||
                    !isCacheCompatible(data.config, data.endpointKey, currentConfig, currentServer)
                ) {
                    synchronized(stateLock) {
                        val current = states[appWidgetId]
                        if (current != null && current.generation == gen && current.data === data) {
                            states[appWidgetId] = current.copy(data = null, refreshing = false)
                        }
                    }
                    launchUpdate(appContext, appManager, appWidgetId).join()
                    return@launch
                }
                val targetSizes = sizesOf(appContext, appManager, appWidgetId)
                val views = renderForSizes(appContext, appManager, appWidgetId, targetSizes, data, refreshing = refreshing)
                val lock = applyLocks.computeIfAbsent(appWidgetId) { Any() }
                synchronized(lock) {
                    val sameSizes = sizesOf(appContext, appManager, appWidgetId) == targetSizes
                    val shouldApply = sameSizes && synchronized(stateLock) {
                        val current = states[appWidgetId]
                        current != null &&
                            current.generation == gen &&
                            current.data === data &&
                            current.refreshing == refreshing
                    }
                    if (shouldApply) {
                        safeUpdateAppWidget(appManager, appWidgetId, views)
                    }
                }
            }
        }
        scope.launch {
            try {
                withTimeoutOrNull(COROUTINE_TIMEOUT + 1_000L) {
                    job.join()
                }
            } finally {
                finish()
            }
        }
    }

    /** A widget dragged off the home screen must not leave its choices behind. */
    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        val appContext = context.applicationContext
        val cancelled = ArrayList<Job>(appWidgetIds.size)
        for (id in appWidgetIds) {
            val lock = applyLocks.computeIfAbsent(id) { Any() }
            synchronized(lock) {
                synchronized(stateLock) {
                    states.remove(id)?.job?.let { cancelled.add(it) }
                }
            }
            applyLocks.remove(id, lock)
        }
        cancelled.forEach { it.cancel() }
        for (id in appWidgetIds) {
            WidgetConfig.forget(appContext, id)
        }
    }

    private fun launchUpdate(context: Context, manager: AppWidgetManager, appWidgetId: Int): Job {
        val gen = nextGeneration.incrementAndGet()
        val job = scope.launch(start = CoroutineStart.LAZY) {
            try {
                val config = WidgetConfig.load(context, appWidgetId)
                val server = config.serverId.takeIf { it.isNotEmpty() }
                    ?.let { WidgetStore.server(context, it) }
                if (server == null) {
                    applyIfCurrent(
                        appWidgetId = appWidgetId,
                        commitAndCheck = {
                            val current = states[appWidgetId] ?: return@applyIfCurrent false
                            if (current.generation != gen) return@applyIfCurrent false
                            states[appWidgetId] = current.copy(data = null, refreshing = false)
                            true
                        },
                        update = {
                            showMessage(
                                context,
                                manager,
                                appWidgetId,
                                null,
                                context.getString(R.string.widget_err_not_configured),
                            )
                        },
                    )
                    return@launch
                }

                val endpointKey = endpointKeyOf(server)
                // Keep prior readings on screen marked as refreshing until the new
                // fetch completes, only when both config and endpoint match.
                val previous = synchronized(stateLock) {
                    val current = states[appWidgetId] ?: return@synchronized null
                    if (current.generation != gen) return@synchronized null
                    val cached = current.data ?: return@synchronized null
                    if (!isCacheCompatible(cached.config, cached.endpointKey, config, server)) {
                        states[appWidgetId] = current.copy(data = null, refreshing = false)
                        return@synchronized null
                    }
                    states[appWidgetId] = current.copy(refreshing = true)
                    cached
                }
                previous?.let {
                    val views = render(context, manager, appWidgetId, it, refreshing = true)
                    applyIfCurrent(
                        appWidgetId = appWidgetId,
                        commitAndCheck = {
                            val current = states[appWidgetId]
                            current != null && current.generation == gen && current.refreshing
                        },
                        update = { safeUpdateAppWidget(manager, appWidgetId, views) },
                    )
                }

                // Outer guard leaves room for `WidgetApi.load`'s shorter history
                // deadline to return fresh metrics before cancellation.
                val outcome = withTimeoutOrNull(COROUTINE_TIMEOUT + 500L) {
                    try {
                        val (reading, history) = WidgetApi.load(context, server, COROUTINE_TIMEOUT)
                        val time = android.text.format.DateFormat.getTimeFormat(context)
                            .format(java.util.Date())
                        Result.success(Data(reading, history, config, endpointKey, time, stale = false))
                    } catch (e: CancellationException) {
                        throw e
                    } catch (e: Exception) {
                        Result.failure(e)
                    }
                }

                if (outcome == null) {
                    Log.w(TAG, "Widget $appWidgetId update timed out")
                    handleFailure(
                        context,
                        manager,
                        appWidgetId,
                        server,
                        previous,
                        SocketTimeoutException("Timed out"),
                        gen,
                    )
                    return@launch
                }

                outcome.onSuccess { data ->
                    val views = render(context, manager, appWidgetId, data, refreshing = false)
                    applyIfCurrent(
                        appWidgetId = appWidgetId,
                        commitAndCheck = {
                            val current = states[appWidgetId] ?: return@applyIfCurrent false
                            if (current.generation != gen) return@applyIfCurrent false
                            states[appWidgetId] = current.copy(data = data, refreshing = false)
                            true
                        },
                        update = { safeUpdateAppWidget(manager, appWidgetId, views) },
                    )
                }.onFailure { e ->
                    Log.w(TAG, "Widget $appWidgetId update failed: ${e.message}")
                    handleFailure(context, manager, appWidgetId, server, previous, e, gen)
                }
            } finally {
                synchronized(stateLock) {
                    val current = states[appWidgetId]
                    if (current != null && current.generation == gen) {
                        states[appWidgetId] = current.copy(job = null, refreshing = false)
                    }
                }
            }
        }
        val previousJob = synchronized(stateLock) {
            val prev = states[appWidgetId]
            states[appWidgetId] = WidgetState(
                generation = gen,
                job = job,
                data = prev?.data,
                refreshing = false,
            )
            prev?.job
        }
        previousJob?.cancel()
        job.start()
        return job
    }

    private fun handleFailure(
        context: Context,
        manager: AppWidgetManager,
        appWidgetId: Int,
        server: WidgetStore.WidgetServer,
        previous: Data?,
        error: Throwable,
        gen: Long,
    ) {
        if (previous != null && !shouldClearCachedData(error)) {
            val staleData = Data(
                previous.reading,
                previous.history,
                previous.config,
                previous.endpointKey,
                previous.time,
                stale = true,
            )
            val views = render(context, manager, appWidgetId, staleData, refreshing = false)
            applyIfCurrent(
                appWidgetId = appWidgetId,
                commitAndCheck = {
                    val current = states[appWidgetId] ?: return@applyIfCurrent false
                    if (current.generation != gen) return@applyIfCurrent false
                    states[appWidgetId] = current.copy(data = staleData, refreshing = false)
                    true
                },
                update = { safeUpdateAppWidget(manager, appWidgetId, views) },
            )
            return
        }
        val message = when (error) {
            is WidgetApi.MissingTokenException,
            is WidgetApi.RejectedTokenException,
                -> R.string.widget_err_no_token
            is WidgetApi.InsecureException -> R.string.widget_err_insecure
            is SocketTimeoutException -> R.string.widget_err_timeout
            is JSONException, is IOException -> R.string.widget_err_network
            else -> R.string.widget_err_network
        }
        applyIfCurrent(
            appWidgetId = appWidgetId,
            commitAndCheck = {
                val current = states[appWidgetId] ?: return@applyIfCurrent false
                if (current.generation != gen) return@applyIfCurrent false
                states[appWidgetId] = current.copy(data = null, refreshing = false)
                true
            },
            update = { showMessage(context, manager, appWidgetId, server, context.getString(message)) },
        )
    }

    // MARK: - Sizes

    /**
     * Every size the widget may be shown at, in dp.
     *
     * Android 12+ reports them (`OPTION_APPWIDGET_SIZES`: portrait and
     * landscape, usually). Below that, one size read off the reported range,
     * whose useful end depends on the orientation: portrait shows the minimum
     * width and the maximum height, landscape the other way round.
     */
    private fun sizesOf(context: Context, manager: AppWidgetManager, appWidgetId: Int): List<SizeF> {
        val options = manager.getAppWidgetOptions(appWidgetId)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val sizes = BundleCompat.getParcelableArrayList(
                options, AppWidgetManager.OPTION_APPWIDGET_SIZES, SizeF::class.java,
            )
            if (!sizes.isNullOrEmpty()) return sizes.distinct()
        }
        val portrait = context.resources.configuration.orientation == Configuration.ORIENTATION_PORTRAIT
        fun read(key: String, fallback: String) =
            options.getInt(key, 0).takeIf { it > 0 } ?: options.getInt(fallback, 0).takeIf { it > 0 }
        val w = read(
            if (portrait) AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH else AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH,
            AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH,
        ) ?: 250
        val h = read(
            if (portrait) AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT else AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT,
            AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT,
        ) ?: 110
        return listOf(SizeF(w.toFloat(), h.toFloat()))
    }

    // MARK: - Rendering

    private class LayoutSpec(
        val hero: WidgetMetric,
        val others: List<WidgetMetric>,
        val metered: List<WidgetMetric>,
        val content: WidgetContent,
        val form: WidgetForm,
    )

    private fun layoutSpec(context: Context, size: SizeF, data: Data): LayoutSpec {
        val fontScale = context.resources.configuration.fontScale
        val hero = data.config.metric
        val others = hero.following(WidgetMetric.entries.size).drop(1)
        // Meters for the two that have one (`widget_small`), so a network lead
        // does not leave a row without a bar.
        val metered = others.filter { it.isPercent }.take(2)
        val content = WidgetContent(
            hero = heroValue(hero, data),
            label = context.getString(hero.labelRes),
            caption = heroCaption(context, hero, data),
            meterLabels = others.map { context.getString(it.labelRes) },
            meterValues = others.map { valueText(it, data, long = false) },
            side = others.take(2).map { inline(context, it, data) },
            name = data.reading.name,
        )
        val form = WidgetForms.formFor(size.width, size.height, fontScale, content)
        return LayoutSpec(hero, others, metered, content, form)
    }

    private fun render(
        context: Context,
        manager: AppWidgetManager,
        appWidgetId: Int,
        data: Data,
        refreshing: Boolean,
    ): RemoteViews {
        val sizes = sizesOf(context, manager, appWidgetId)
        return renderForSizes(context, manager, appWidgetId, sizes, data, refreshing)
    }

    private fun renderForSizes(
        context: Context,
        manager: AppWidgetManager,
        appWidgetId: Int,
        sizes: List<SizeF>,
        data: Data,
        refreshing: Boolean,
    ): RemoteViews {
        val tap = openIntent(context, appWidgetId, data.config.serverId)
        val refresh = refreshIntent(context, appWidgetId)
        val specs = sizes.map { size -> size to layoutSpec(context, size, data) }
        // One transaction carries every rendering, so the bitmap budget is
        // shared across the actual chart count rendered across all sizes.
        val perChart = chartPixelBudget(specs.map { it.second.form })
        fun one(size: SizeF, spec: LayoutSpec) = build(context, size, data, spec, tap, refreshing, perChart).also {
            it.setOnClickPendingIntent(R.id.widget_refresh, refresh)
        }
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && specs.size > 1) {
            RemoteViews(specs.associate { (size, spec) -> size to one(size, spec) })
        } else {
            val (size, spec) = specs.first()
            one(size, spec)
        }
    }

    private fun build(
        context: Context,
        size: SizeF,
        data: Data,
        spec: LayoutSpec,
        tap: PendingIntent?,
        refreshing: Boolean,
        chartPixels: Int,
    ): RemoteViews {
        val fontScale = context.resources.configuration.fontScale
        val hero = spec.hero
        val others = spec.others
        val metered = spec.metered
        val content = spec.content
        val form = spec.form
        val views = RemoteViews(context.packageName, form.layout)
        val density = context.resources.displayMetrics.density
        tap?.let { views.setOnClickPendingIntent(R.id.widget_root, it) }
        setDirection(context, views)

        views.setTextViewText(R.id.widget_name, data.reading.name)
        views.setViewVisibility(R.id.widget_dot, if (data.stale) View.GONE else View.VISIBLE)
        views.setViewVisibility(R.id.widget_dot_warn, if (data.stale) View.VISIBLE else View.GONE)
        if (form != WidgetForm.TINY) {
            views.setInt(R.id.widget_refresh, "setImageAlpha", if (refreshing) REFRESHING_ALPHA else 255)
        }
        if (form == WidgetForm.MEDIUM || form == WidgetForm.LARGE) {
            views.setTextViewText(R.id.widget_time, if (refreshing) "…" else data.time)
        }
        views.setTextViewText(R.id.hero_value, content.hero)
        views.setTextViewText(R.id.hero_caption, content.caption)

        when (form) {
            WidgetForm.TINY -> {
                val fit = WidgetForms.tiny(size.width, fontScale, content)
                when (fit.caption) {
                    WidgetForms.TinyCaption.NONE -> views.setViewVisibility(R.id.hero_caption, View.GONE)
                    WidgetForms.TinyCaption.LABEL -> {
                        views.setViewVisibility(R.id.hero_caption, View.VISIBLE)
                        views.setTextViewText(R.id.hero_caption, content.label)
                    }
                    WidgetForms.TinyCaption.FULL -> views.setViewVisibility(R.id.hero_caption, View.VISIBLE)
                }
                views.setTextViewText(R.id.s1_value, content.side[0])
                views.setTextViewText(R.id.s2_value, content.side[1])
                views.setViewVisibility(R.id.tiny_side, if (fit.side) View.VISIBLE else View.GONE)
            }
            WidgetForm.SMALL -> {
                bindStat(context, views, 1, metered[0], data)
                bindStat(context, views, 2, metered[1], data)
            }
            WidgetForm.MEDIUM, WidgetForm.LARGE -> {
                val maxCaptionDp = WidgetForms.heroCaptionMaxWidth(size.width, fontScale, content)
                views.setInt(R.id.hero_caption, "setMaxWidth", (maxCaptionDp * density).roundToInt())
                val stacked = WidgetForms.metersStacked(size.width, fontScale, content)
                others.forEachIndexed { i, m ->
                    bindStat(context, views, i + 1, m, data, stacked, constrainLines = true)
                }
                val (w, h) = WidgetForms.heroChartBox(form, size.width, size.height, fontScale, content)
                setChart(views, R.id.hero_chart, hero, data, w, h, density, chartPixels)
                if (form == WidgetForm.LARGE) {
                    // The most telling of the rest: network moves, disk does not.
                    val second = if (hero == WidgetMetric.NETWORK) WidgetMetric.CPU else WidgetMetric.NETWORK
                    views.setTextViewText(R.id.second_label, context.getString(second.labelRes))
                    views.setTextViewText(R.id.second_value, valueText(second, data, long = true))
                    val (sw, sh) = WidgetForms.secondChartBox(size.width, size.height, fontScale, content)
                    setChart(views, R.id.second_chart, second, data, sw, sh, density, chartPixels)
                }
            }
        }
        return views
    }

    /** A meter; a two-part value on two lines when [stacked] ([WidgetForms.metersStacked]). */
    private fun bindStat(
        context: Context,
        views: RemoteViews,
        index: Int,
        metric: WidgetMetric,
        data: Data,
        stacked: Boolean = false,
        constrainLines: Boolean = false,
    ) {
        val (label, value, bar, warn) = when (index) {
            1 -> StatIds(R.id.s1_label, R.id.s1_value, R.id.s1_bar, R.id.s1_bar_warn)
            2 -> StatIds(R.id.s2_label, R.id.s2_value, R.id.s2_bar, R.id.s2_bar_warn)
            else -> StatIds(R.id.s3_label, R.id.s3_value, R.id.s3_bar, R.id.s3_bar_warn)
        }
        views.setTextViewText(label, context.getString(metric.labelRes))
        val text = valueText(metric, data, long = false)
        if (constrainLines) {
            views.setInt(value, "setMaxLines", if (stacked) 2 else 1)
        }
        views.setTextViewText(value, if (stacked) text.replace(' ', '\n') else text)
        if (!metric.isPercent) {
            views.setViewVisibility(bar, View.GONE)
            views.setViewVisibility(warn, View.GONE)
            return
        }
        val percent = percentOf(metric, data) ?: 0.0
        val high = percent >= WARN_PERCENT
        views.setViewVisibility(bar, if (high) View.GONE else View.VISIBLE)
        views.setViewVisibility(warn, if (high) View.VISIBLE else View.GONE)
        views.setProgressBar(if (high) warn else bar, 100, percent.roundToInt().coerceIn(0, 100), false)
    }

    private data class StatIds(val label: Int, val value: Int, val bar: Int, val warn: Int)

    /**
     * [metric]'s trend into [id], drawn for a [widthDp] x [heightDp] box: an
     * estimate — a `RemoteViews` cannot be measured — that the `ImageView`
     * scales to fit, so being out only bends the line a little.
     */
    private fun setChart(
        views: RemoteViews,
        id: Int,
        metric: WidgetMetric,
        data: Data,
        widthDp: Float,
        heightDp: Float,
        density: Float,
        maxPixels: Int,
    ) {
        val history = data.history
        val bitmap = WidgetChart.render(
            values = history.map { metric.of(it) },
            secondary = if (metric == WidgetMetric.NETWORK) history.map { it.netTx } else emptyList(),
            isPercent = metric.isPercent,
            widthPx = (widthDp * density).roundToInt(),
            heightPx = (heightDp * density).roundToInt(),
            density = density,
            maxPixels = maxPixels,
        )
        if (bitmap == null) {
            views.setViewVisibility(id, View.INVISIBLE)
        } else {
            views.setImageViewBitmap(id, bitmap)
            views.setViewVisibility(id, View.VISIBLE)
        }
    }

    // MARK: - States

    private fun showMessage(
        context: Context,
        manager: AppWidgetManager,
        appWidgetId: Int,
        server: WidgetStore.WidgetServer?,
        message: String,
    ) {
        val views = RemoteViews(context.packageName, R.layout.widget_message)
        setDirection(context, views)
        views.setTextViewText(R.id.widget_name, server?.name ?: context.getString(R.string.app_name))
        views.setTextViewText(R.id.widget_message, message)
        // Unconfigured, a tap is how it gets configured; otherwise it opens
        // the server, where whatever went wrong can be looked at.
        views.setOnClickPendingIntent(
            R.id.widget_root,
            if (server == null) configureIntent(context, appWidgetId) else openIntent(context, appWidgetId, server.id),
        )
        if (server == null) {
            views.setViewVisibility(R.id.widget_refresh, View.GONE)
        } else {
            views.setViewVisibility(R.id.widget_refresh, View.VISIBLE)
            views.setInt(R.id.widget_refresh, "setImageAlpha", 255)
            views.setOnClickPendingIntent(R.id.widget_refresh, refreshIntent(context, appWidgetId))
        }
        safeUpdateAppWidget(manager, appWidgetId, views)
    }

    // MARK: - Intents

    private val immutable = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE

    /**
     * The server in the app (`serverbox://server/<id>`), on Android 12+. Below
     * that a launcher has no "reconfigure" entry on the widget, so the tap is
     * the only way back to its settings and keeps opening them.
     */
    private fun openIntent(context: Context, appWidgetId: Int, serverId: String): PendingIntent {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return configureIntent(context, appWidgetId)
        val intent = Intent(Intent.ACTION_VIEW, Uri.parse("serverbox://server/${Uri.encode(serverId)}"), context, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        return PendingIntent.getActivity(context, appWidgetId, intent, immutable)
    }

    private fun configureIntent(context: Context, appWidgetId: Int): PendingIntent {
        val intent = Intent(context, WidgetConfigureActivity::class.java).apply {
            putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
            // Without this the reused activity keeps the first widget's extras
            // and every widget reconfigures the same one.
            data = Uri.parse("sbm://widget/$appWidgetId")
        }
        return PendingIntent.getActivity(context, appWidgetId, intent, immutable)
    }

    /**
     * A broadcast back to this provider naming this one widget, which
     * `AppWidgetProvider.onReceive` turns into an `onUpdate` for it. The `data`
     * keeps the widgets apart: `filterEquals` ignores extras, so without it a
     * second widget's intent would overwrite the first one's target.
     */
    private fun refreshIntent(context: Context, appWidgetId: Int): PendingIntent {
        val refresh = Intent(context, javaClass).apply {
            action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
            putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, intArrayOf(appWidgetId))
            data = Uri.parse("sbm://widget/refresh/$appWidgetId")
        }
        return PendingIntent.getBroadcast(context, appWidgetId, refresh, immutable)
    }

    /**
     * The direction of the language the widget's text is in. The launcher lays
     * it out in its own — the system's — so an app language set apart from
     * the system's (Android 13+) put Persian text in a left-to-right widget.
     */
    private fun setDirection(context: Context, views: RemoteViews) {
        views.setInt(R.id.widget_root, "setLayoutDirection", context.resources.configuration.layoutDirection)
    }

    // MARK: - Reading a metric

    private fun percentOf(metric: WidgetMetric, data: Data): Double? = when (metric) {
        WidgetMetric.CPU -> data.reading.cpu
        WidgetMetric.MEMORY -> data.reading.mem
        WidgetMetric.DISK -> data.reading.disk
        WidgetMetric.NETWORK -> null
    }

    /**
     * [text] as one left-to-right run (an isolate): a reading set in a
     * right-to-left sentence otherwise has its arrows and "%" placed by the
     * surrounding text ("%76", "1.2k ↑9.8k↓"). Invisible in a left-to-right one.
     */
    private fun ltr(text: String) = "\u2066$text\u2069"

    private fun percentText(value: Double?): String =
        ltr(value?.let { String.format(Locale.US, "%.0f%%", it) } ?: "--")

    /**
     * Network as a rate, from the newest history point: the reading's own
     * byte counts are totals since boot, which say nothing about now.
     */
    private fun rate(bytesPerSecond: Double?): String =
        bytesPerSecond?.takeIf { it.isFinite() }?.let { "${formatCompactBytes(it)}/s" } ?: "--"

    /** Each direction its own run, so a stacked meter can split them at the space. */
    private fun valueText(metric: WidgetMetric, data: Data, long: Boolean): String {
        if (metric.isPercent) return percentText(percentOf(metric, data))
        val last = data.history.lastOrNull()
        if (long) return "${ltr("↓ ${rate(last?.netRx)}")}  ${ltr("↑ ${rate(last?.netTx)}")}"
        val down = last?.netRx?.takeIf { it.isFinite() }?.let { formatCompactBytes(it) } ?: "--"
        val up = last?.netTx?.takeIf { it.isFinite() }?.let { formatCompactBytes(it) } ?: "--"
        return "${ltr("↓$down")} ${ltr("↑$up")}"
    }

    private fun heroValue(metric: WidgetMetric, data: Data): String =
        if (metric.isPercent) percentText(percentOf(metric, data)) else ltr(rate(data.history.lastOrNull()?.netRx))

    /** What the big number is, and the detail that fits under it. */
    private fun heroCaption(context: Context, metric: WidgetMetric, data: Data): String {
        val name = context.getString(metric.labelRes)
        val detail = when (metric) {
            WidgetMetric.MEMORY -> ltr(data.reading.memText)
            WidgetMetric.DISK -> ltr(data.reading.diskText)
            WidgetMetric.NETWORK -> ltr("↑ ${rate(data.history.lastOrNull()?.netTx)}")
            WidgetMetric.CPU -> null
        }
        return if (detail.isNullOrEmpty()) name else "$name · $detail"
    }

    /** "Memory 61%", for the one-row widget. */
    private fun inline(context: Context, metric: WidgetMetric, data: Data): String =
        "${context.getString(metric.labelRes)} ${valueText(metric, data, long = false)}"
}

private fun WidgetMetric.of(point: WidgetApi.HistoryPoint): Double = when (this) {
    WidgetMetric.CPU -> point.cpu
    WidgetMetric.MEMORY -> point.memory
    WidgetMetric.DISK -> point.disk
    WidgetMetric.NETWORK -> point.netRx
}

/** The widget, at any size. */
class StatusWidget : HomeWidget()

/** TODO: remove with `widget_small.xml`; a 2x2 placed before `StatusWidget`. */
class StatusWidgetSmall : HomeWidget()

/** TODO: remove with `widget_medium.xml`; a 4x2 placed before `StatusWidget`. */
class StatusWidgetMedium : HomeWidget()
