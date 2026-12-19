package tech.lolli.toolbox.widget

import android.content.Context
import android.net.Uri
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.suspendCancellableCoroutine
import org.json.JSONArray
import org.json.JSONObject
import tech.lolli.toolbox.ExitTraceReader
import java.io.IOException
import java.io.InputStream
import java.net.HttpURLConnection
import java.net.SocketTimeoutException
import java.net.URL
import java.security.KeyStore
import java.security.MessageDigest
import java.security.SecureRandom
import java.security.cert.CertificateException
import java.security.cert.X509Certificate
import java.util.LinkedHashMap
import java.util.Locale
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.CopyOnWriteArrayList
import java.util.concurrent.Executors
import java.util.concurrent.LinkedBlockingQueue
import java.util.concurrent.RejectedExecutionException
import java.util.concurrent.ScheduledFuture
import java.util.concurrent.ThreadPoolExecutor
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicReference
import javax.net.ssl.HostnameVerifier
import javax.net.ssl.HttpsURLConnection
import javax.net.ssl.SSLContext
import javax.net.ssl.SSLException
import javax.net.ssl.SSLSocketFactory
import javax.net.ssl.TrustManager
import javax.net.ssl.TrustManagerFactory
import javax.net.ssl.X509TrustManager
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException

/**
 * Reads one server's `/api/v1/metrics` and `/api/v1/metrics/history` with the
 * scoped, read-only token the app obtained from the agent.
 *
 * The widget fetches for itself rather than being fed by the app, for the same
 * reason the watch does: a widget refreshes on the system's schedule, and one
 * that only showed what the app last saw would be as stale as the last time
 * someone opened it.
 */
object WidgetApi {
    /**
     * A refusal that is a decision rather than a fault, and has to read as one.
     *
     * "Network error" for a plaintext address the user never opted in to would
     * send them looking at their Wi-Fi.
     */
    class InsecureException : IOException("HTTPS required")

    class MissingTokenException : IOException("No credential")

    class TransientTokenException(
        message: String = "Credential store temporarily unavailable",
        cause: Throwable? = null,
    ) : IOException(message, cause)

    /**
     * The agent refused the stored credential.
     *
     * Its own type because the stored token is dropped when it happens: a
     * scoped token that the agent will not accept is not going to start
     * working, and leaving it in place wedges the widget until it expires —
     * up to ninety days. Dropping it makes `widgetTokenState` stop reporting
     * one, so the app mints a replacement on its next publish.
     */
    class RejectedTokenException(val rejectedToken: String = "") :
        IOException("Credential rejected")

    /** One reading, reduced to what a widget shows. */
    data class Reading(
        val name: String,
        val cpu: Double?,
        val mem: Double?,
        val disk: Double?,
        val memText: String,
        val diskText: String,
    )

    /** One bucket of the agent's stored history, oldest first. */
    data class HistoryPoint(
        val cpu: Double,
        val memory: Double,
        val disk: Double,
        val netRx: Double,
        val netTx: Double,
    )

    /** Total budget for one widget refresh, leaving headroom inside Android's 10s broadcast window. */
    const val TOTAL_TIMEOUT_MS = 7_500L

    private const val SINGLE_ATTEMPT_TIMEOUT_MS = 6_500L
    private const val FALLBACK_ATTEMPT_TIMEOUT_MS = 3_500L
    private const val HISTORY_RETURN_MARGIN_MS = 500L
    private const val MIN_HISTORY_TIMEOUT_MS = 250L

    /** Response body cap (1 MiB), well above `/metrics` and 120-point `/metrics/history`. */
    internal const val MAX_RESPONSE_BYTES = 1024 * 1024

    private const val MAX_PIN_CACHE_SIZE = 64
    private val PIN_HEX_REGEX = Regex("^[0-9a-f]{64}$")

    private val httpExecutor = ThreadPoolExecutor(
        4,
        4,
        30L,
        TimeUnit.SECONDS,
        LinkedBlockingQueue(32),
        { r -> Thread(r, "widget-http").apply { isDaemon = true } },
        ThreadPoolExecutor.AbortPolicy(),
    ).apply { allowCoreThreadTimeOut(true) }

    private val abortExecutor = ThreadPoolExecutor(
        4,
        4,
        30L,
        TimeUnit.SECONDS,
        LinkedBlockingQueue(64),
        { r -> Thread(r, "widget-http-abort").apply { isDaemon = true } },
        ThreadPoolExecutor.DiscardOldestPolicy(),
    ).apply { allowCoreThreadTimeOut(true) }

    private val deadlineScheduler = Executors.newSingleThreadScheduledExecutor { r ->
        Thread(r, "widget-http-deadline").apply { isDaemon = true }
    }

    internal data class PinnedTls(
        val sslSocketFactory: SSLSocketFactory,
        val hostnameVerifier: HostnameVerifier,
    )

    private val pinCache = object : LinkedHashMap<String, PinnedTls>(16, 0.75f, true) {
        override fun removeEldestEntry(eldest: MutableMap.MutableEntry<String, PinnedTls>?): Boolean =
            size > MAX_PIN_CACHE_SIZE
    }

    private val systemTrustManager: X509TrustManager by lazy {
        TrustManagerFactory.getInstance(TrustManagerFactory.getDefaultAlgorithm())
            .apply { init(null as KeyStore?) }
            .trustManagers.filterIsInstance<X509TrustManager>().first()
    }

    private val systemHostnameVerifier: HostnameVerifier by lazy {
        HttpsURLConnection.getDefaultHostnameVerifier()
    }

    internal class HttpCallContext(
        private val parent: HttpCallContext? = null,
    ) {
        private val cancelled = AtomicBoolean(false)
        private val current = AtomicReference<HttpURLConnection?>()
        private val children = CopyOnWriteArrayList<HttpCallContext>()

        fun isCancelled(): Boolean = cancelled.get() || parent?.isCancelled() == true

        fun registerChild(child: HttpCallContext) {
            children.add(child)
            if (isCancelled()) child.cancel()
        }

        fun unregisterChild(child: HttpCallContext) {
            children.remove(child)
        }

        fun attach(conn: HttpURLConnection) {
            if (isCancelled()) {
                abortAsync(conn)
                throw CancellationException("Widget request cancelled")
            }
            current.set(conn)
            if (isCancelled()) {
                if (current.compareAndSet(conn, null)) {
                    abortAsync(conn)
                }
                throw CancellationException("Widget request cancelled")
            }
        }

        fun detach(conn: HttpURLConnection) {
            current.compareAndSet(conn, null)
        }

        fun cancel() {
            cancelled.set(true)
            current.getAndSet(null)?.let { abortAsync(it) }
            for (child in children) {
                child.cancel()
            }
        }

        private fun abortAsync(conn: HttpURLConnection) {
            runCatching { abortExecutor.execute { runCatching { conn.disconnect() } } }
        }
    }

    internal suspend fun <T> runCancellable(block: (HttpCallContext) -> T): T =
        suspendCancellableCoroutine { cont ->
            val callContext = HttpCallContext()
            val future = try {
                httpExecutor.submit {
                    try {
                        val value = block(callContext)
                        if (cont.isActive) cont.resume(value)
                    } catch (t: Throwable) {
                        if (cont.isActive) cont.resumeWithException(t)
                    }
                }
            } catch (e: RejectedExecutionException) {
                cont.resumeWithException(IOException("Widget HTTP pool busy", e))
                return@suspendCancellableCoroutine
            }
            cont.invokeOnCancellation {
                callContext.cancel()
                future.cancel(true)
                if (future is Runnable) {
                    httpExecutor.remove(future)
                }
            }
        }

    /** `sbm_parser::protocol::PROTOCOL`; `crates/sbm_parser/tests/protocol_clients.rs` keeps it equal. */
    private const val SBM_PROTOCOL = "4"

    /**
     * How many history points to ask the agent for.
     *
     * The chart is a bitmap a few hundred pixels wide, drawn into a binder
     * transaction with a hard size limit, so there is nothing to do with more
     * than this. The agent averages its window into this many buckets, which
     * keeps a spike that dropping every Nth row would lose; an agent too old
     * to know the parameter answers with its own 300 and the chart draws them
     * all, as it did before.
     */
    private const val MAX_HISTORY_POINTS = 120

    suspend fun load(
        context: Context,
        server: WidgetStore.WidgetServer,
        timeoutMs: Long = TOTAL_TIMEOUT_MS,
    ): Pair<Reading, List<HistoryPoint>> = runCancellable { callContext ->
        val deadlineNanos = System.nanoTime() + timeoutMs.coerceAtLeast(1L) * 1_000_000L
        val tokenProvider: (String) -> String = { base ->
            when (
                val lookup = WidgetStore.tokenForRequestResult(
                    context = context,
                    id = server.id,
                    requestBase = base,
                    primaryAddr = server.addr,
                    expectedAllowInsecure = server.allowInsecure,
                    expectedCertSha256 = server.certSha256,
                )
            ) {
                is WidgetStore.TokenLookup.Found -> lookup.token
                WidgetStore.TokenLookup.Missing -> throw MissingTokenException()
                WidgetStore.TokenLookup.TransientUnavailable -> throw TransientTokenException()
                is WidgetStore.TokenLookup.PolicyChanged -> {
                    if (lookup.plaintextDisabled) {
                        throw InsecureException()
                    }
                    throw IOException("Server TLS policy changed")
                }
            }
        }
        val reading = try {
            parseMetrics(
                server,
                get(server, "/api/v1/metrics", tokenProvider, deadlineNanos, callContext),
            )
        } catch (e: RejectedTokenException) {
            WidgetStore.invalidateToken(context, server.id, e.rejectedToken)
            throw e
        }
        if (callContext.isCancelled()) throw CancellationException("Widget request cancelled")
        // History gets a shorter deadline so a slow history request returns
        // the fresh metrics reading before the outer timeout cancels `load`.
        val historyDeadlineNanos = deadlineNanos - HISTORY_RETURN_MARGIN_MS * 1_000_000L
        val history = if (remainingTimeoutMs(historyDeadlineNanos) < MIN_HISTORY_TIMEOUT_MS) {
            emptyList()
        } else {
            val historyContext = HttpCallContext(parent = callContext)
            callContext.registerChild(historyContext)
            try {
                parseHistory(
                    get(
                        server,
                        "/api/v1/metrics/history?minutes=180" +
                            "&max_points=$MAX_HISTORY_POINTS",
                        tokenProvider,
                        historyDeadlineNanos,
                        historyContext,
                    ),
                )
            } catch (e: CancellationException) {
                if (callContext.isCancelled()) throw e
                emptyList()
            } catch (e: RejectedTokenException) {
                WidgetStore.invalidateToken(context, server.id, e.rejectedToken)
                emptyList()
            } catch (e: Exception) {
                if (callContext.isCancelled()) throw CancellationException("Widget request cancelled", e)
                emptyList()
            } finally {
                callContext.unregisterChild(historyContext)
            }
        }
        reading to history
    }

    internal fun remainingTimeoutMs(deadlineNanos: Long, nowNanos: Long = System.nanoTime()): Long {
        val remainingNanos = deadlineNanos - nowNanos
        if (remainingNanos <= 0L) return 0L
        return remainingNanos / 1_000_000L
    }

    private fun isAllowedScheme(url: URL): Boolean =
        url.protocol.equals("https", ignoreCase = true) ||
            url.protocol.equals("http", ignoreCase = true)

    /**
     * Whether this connection may carry a credential.
     *
     * The same question the app asks before every request. Loopback counts as
     * secure without TLS — the reverse-proxy-on-the-same-host case, which
     * really is encrypted — and everything else in plaintext needs the
     * server's own opt-in.
     *
     * Distinct from `usesCleartextTraffic` in the manifest, which answers
     * whether this *process* may speak plaintext at all. That flag is what
     * makes an `http://` request possible; this is what decides whether one is
     * allowed to carry a bearer token.
     */
    private fun isSendable(server: WidgetStore.WidgetServer, url: URL): Boolean {
        if (url.protocol.equals("https", ignoreCase = true)) return true
        if (!url.protocol.equals("http", ignoreCase = true)) return false
        if (server.allowInsecure) return true
        val host = url.host?.lowercase(Locale.ROOT) ?: return false
        return host == "localhost" || host == "127.0.0.1" || host == "::1" || host == "[::1]"
    }

    /** Which address answered last, per server, tried first next time. */
    private val lastGood = ConcurrentHashMap<String, String>()
    private var knownLiveIds: Set<String>? = null

    internal fun retainLastGood(liveIds: Set<String>) {
        synchronized(lastGood) {
            knownLiveIds = liveIds.toSet()
            lastGood.keys.retainAll(liveIds)
        }
    }

    internal fun recordLastGood(serverId: String, base: String) {
        synchronized(lastGood) {
            val live = knownLiveIds
            if (live == null || serverId in live) {
                lastGood[serverId] = base
            }
        }
    }

    internal fun resetLastGoodForTesting() {
        synchronized(lastGood) {
            knownLiveIds = null
            lastGood.clear()
        }
    }

    internal fun lastGoodForTesting(serverId: String): String? = lastGood[serverId]

    /**
     * [path] from the first of the server's addresses that can be connected
     * to: [WidgetStore.WidgetServer.addr], then its fallback.
     *
     * Only a connection that never opened (or a candidate blocked by policy
     * when another candidate exists) moves on. An answer, even a refusal,
     * came from the agent, and a certificate it refused is the same one at
     * every address.
     */
    internal fun get(
        server: WidgetStore.WidgetServer,
        path: String,
        token: String,
        timeoutMs: Long = TOTAL_TIMEOUT_MS,
        callContext: HttpCallContext? = null,
    ): String = get(
        server = server,
        path = path,
        tokenForBase = { token },
        deadlineNanos = System.nanoTime() + timeoutMs.coerceAtLeast(1L) * 1_000_000L,
        callContext = callContext,
    )

    private fun get(
        server: WidgetStore.WidgetServer,
        path: String,
        tokenForBase: (String) -> String,
        deadlineNanos: Long,
        callContext: HttpCallContext?,
    ): String {
        val addrs = listOfNotNull(server.addr, server.fallbackAddr)
            .map { it.trim().trimEnd('/') }
            .filter { it.isNotEmpty() }
            .distinct()
        if (addrs.isEmpty()) throw IOException("No address")
        val ordered = lastGood[server.id]
            ?.takeIf { it in addrs }
            ?.let { good -> listOf(good) + (addrs - good) }
            ?: addrs
        val attemptCapMs = if (ordered.size > 1) FALLBACK_ATTEMPT_TIMEOUT_MS else SINGLE_ATTEMPT_TIMEOUT_MS
        var unreachable: IOException? = null
        var insecure: InsecureException? = null
        for (base in ordered) {
            if (callContext?.isCancelled() == true) {
                throw CancellationException("Widget request cancelled")
            }
            try {
                return getAt(
                    server = server,
                    base = base,
                    path = path,
                    tokenProvider = { tokenForBase(base) },
                    attemptCapMs = attemptCapMs,
                    deadlineNanos = deadlineNanos,
                    callContext = callContext,
                ).also {
                    recordLastGood(server.id, base)
                }
            } catch (e: InsecureException) {
                insecure = e
            } catch (e: UnreachableException) {
                unreachable = e.cause as? IOException ?: e
            }
        }
        throw unreachable ?: insecure ?: IOException("No address")
    }

    /** The connection never opened at an address. */
    private class UnreachableException(cause: IOException) : IOException(cause)

    private fun getAt(
        server: WidgetStore.WidgetServer,
        base: String,
        path: String,
        tokenProvider: () -> String,
        attemptCapMs: Long,
        deadlineNanos: Long,
        callContext: HttpCallContext?,
    ): String {
        val url = URL(base + path)
        if (!isAllowedScheme(url)) throw IOException("Unsupported URL scheme")
        if (!isSendable(server, url)) throw InsecureException()

        val remainingMs = remainingTimeoutMs(deadlineNanos)
        if (remainingMs <= 0L) throw SocketTimeoutException("Timed out")
        val attemptTimeoutMs = minOf(attemptCapMs, remainingMs).toInt().coerceAtLeast(1)

        val token = tokenProvider()
        var connection: HttpURLConnection? = null
        var deadlineAbort: ScheduledFuture<*>? = null
        val deadlineExpired = AtomicBoolean(false)
        try {
            connection = (url.openConnection() as HttpURLConnection).apply {
                // Never follow redirects while carrying `Authorization: Bearer`.
                instanceFollowRedirects = false
                // What the system trusts is trusted; past that, only the
                // certificate the user accepted for this agent in the app, and
                // only on *this* connection. Installing it through
                // `HttpsURLConnection.setDefault*` would widen what every other
                // request the process makes accepts.
                val pin = server.certSha256
                if (this is HttpsURLConnection && !pin.isNullOrEmpty()) {
                    val pinnedTls = pinnedTlsFor(pin)
                    sslSocketFactory = pinnedTls.sslSocketFactory
                    hostnameVerifier = pinnedTls.hostnameVerifier
                }
                requestMethod = "GET"
                connectTimeout = attemptTimeoutMs
                readTimeout = attemptTimeoutMs
                setRequestProperty("Authorization", "Bearer $token")
                setRequestProperty("Accept", "application/json")
                setRequestProperty("User-Agent", "ServerBox-Widget/2")
                setRequestProperty("X-SBM-Protocol", SBM_PROTOCOL)
            }
            callContext?.attach(connection)
            val activeConn = connection
            val abortDelayMs = remainingTimeoutMs(deadlineNanos)
            if (abortDelayMs <= 0L) throw SocketTimeoutException("Timed out")
            deadlineAbort = runCatching {
                deadlineScheduler.schedule(
                    {
                        deadlineExpired.set(true)
                        runCatching { abortExecutor.execute { runCatching { activeConn.disconnect() } } }
                    },
                    abortDelayMs,
                    TimeUnit.MILLISECONDS,
                )
            }.getOrNull()
            try {
                connection.connect()
            } catch (e: SSLException) {
                if (callContext?.isCancelled() == true) {
                    throw CancellationException("Widget request cancelled", e)
                }
                if (deadlineExpired.get()) throw SocketTimeoutException("Timed out")
                throw e
            } catch (e: IOException) {
                if (callContext?.isCancelled() == true) {
                    throw CancellationException("Widget request cancelled", e)
                }
                if (deadlineExpired.get()) throw SocketTimeoutException("Timed out")
                throw UnreachableException(e)
            }
            val code = try {
                connection.responseCode
            } catch (e: IOException) {
                if (callContext?.isCancelled() == true) {
                    throw CancellationException("Widget request cancelled", e)
                }
                if (deadlineExpired.get()) throw SocketTimeoutException("Timed out")
                throw e
            }
            if (callContext?.isCancelled() == true) {
                throw CancellationException("Widget request cancelled")
            }
            if (deadlineExpired.get()) throw SocketTimeoutException("Timed out")
            if (code in 300..399) {
                runCatching { connection.errorStream?.close() }
                throw IOException("Redirect refused (HTTP $code)")
            }
            // Only 401 indicates an invalid/revoked credential in monitor's API;
            // 403 can come from transport policy, proxies, or WAF rules.
            if (code == 401) {
                runCatching { connection.errorStream?.close() }
                throw RejectedTokenException(token)
            }
            if (code !in 200..299) {
                runCatching { connection.errorStream?.close() }
                throw IOException("HTTP $code")
            }
            return try {
                connection.inputStream.use {
                    readBoundedUtf8(it, MAX_RESPONSE_BYTES, deadlineNanos, callContext)
                }
            } catch (e: IOException) {
                if (callContext?.isCancelled() == true) {
                    throw CancellationException("Widget request cancelled", e)
                }
                if (deadlineExpired.get()) throw SocketTimeoutException("Timed out")
                throw e
            }
        } finally {
            deadlineAbort?.cancel(false)
            connection?.let {
                callContext?.detach(it)
                runCatching { it.disconnect() }
            }
        }
    }

    internal fun readBoundedUtf8(
        stream: InputStream,
        limit: Int,
        deadlineNanos: Long? = null,
        callContext: HttpCallContext? = null,
    ): String {
        val stopCheck: (() -> Throwable?)? = if (deadlineNanos == null && callContext == null) {
            null
        } else {
            {
                when {
                    callContext?.isCancelled() == true -> CancellationException("Widget request cancelled")
                    deadlineNanos != null && remainingTimeoutMs(deadlineNanos) <= 0L -> SocketTimeoutException("Timed out")
                    else -> null
                }
            }
        }
        val (out, overflowed) = ExitTraceReader.readUpTo(stream, limit, stopCheck)
            ?: throw IOException("Invalid response size limit")
        if (overflowed) throw IOException("Response exceeded ${limit}B")
        return out.toString(Charsets.UTF_8.name())
    }

    private fun parseMetrics(server: WidgetStore.WidgetServer, body: String): Reading {
        val o = JSONObject(body)
        val mem = o.optJSONObject("memory") ?: JSONObject()
        val disk = o.optJSONObject("disk") ?: JSONObject()
        return Reading(
            name = o.optStringOrNull("server_name") ?: server.name,
            cpu = o.optDoubleOrNull("cpu_usage"),
            mem = mem.optDoubleOrNull("usage_percent"),
            disk = disk.optDoubleOrNull("usage_percent"),
            memText = "${formatBytes(mem.optFiniteDouble("used"))} / ${formatBytes(mem.optFiniteDouble("total"))}",
            diskText = "${formatBytes(disk.optFiniteDouble("used"))} / ${formatBytes(disk.optFiniteDouble("total"))}",
        )
    }

    private fun parseHistory(body: String): List<HistoryPoint> {
        val arr = JSONArray(body)
        return (0 until arr.length()).mapNotNull { i ->
            val o = arr.optJSONObject(i) ?: return@mapNotNull null
            HistoryPoint(
                cpu = o.optFiniteDouble("cpu"),
                memory = o.optFiniteDouble("memory"),
                disk = o.optFiniteDouble("disk"),
                netRx = o.optFiniteDouble("net_rx_speed"),
                netTx = o.optFiniteDouble("net_tx_speed"),
            )
        }
    }

    /**
     * Null rather than 0 for a reading the agent did not report or sent as
     * non-finite (`NaN` / `Infinity`).
     */
    private fun JSONObject.optDoubleOrNull(key: String): Double? =
        if (has(key) && !isNull(key)) optDouble(key).takeIf { it.isFinite() } else null

    private fun JSONObject.optFiniteDouble(key: String): Double =
        optDoubleOrNull(key) ?: 0.0

    /** SHA-256 of [der], lowercase hex: the form a pin is kept in. */
    internal fun sha256Hex(der: ByteArray): String =
        MessageDigest.getInstance("SHA-256").digest(der).joinToString("") { "%02x".format(Locale.ROOT, it) }

    /**
     * [pin] as `sbm_redfish`'s `normalize_fingerprint` reads it — `:`, spaces
     * and `-` dropped, lowercased — since the app accepts one typed or imported
     * in the colon form `openssl` prints.
     */
    internal fun normalizePin(pin: String): String =
        pin.filterNot { it == ':' || it == ' ' || it == '-' }.lowercase(Locale.ROOT)

    internal fun isValidPin(raw: String): Boolean = PIN_HEX_REGEX.matches(normalizePin(raw))

    internal fun pinnedTlsFor(raw: String): PinnedTls {
        val pin = normalizePin(raw)
        if (!PIN_HEX_REGEX.matches(pin)) throw IOException("Invalid certificate pin")
        synchronized(pinCache) {
            pinCache[pin]?.let { return it }
        }
        val built = PinnedTls(
            sslSocketFactory = pinnedSslContext(pin).socketFactory,
            hostnameVerifier = pinnedHostnameVerifier(pin),
        )
        return synchronized(pinCache) {
            pinCache[pin] ?: built.also { pinCache[pin] = it }
        }
    }

    /**
     * A TLS context that trusts what the platform trusts, and otherwise only a
     * leaf certificate [pin] names — the app's `badCertificateCallback`.
     */
    private fun pinnedSslContext(pin: String): SSLContext {
        val system = systemTrustManager
        val pinned = object : X509TrustManager {
            override fun checkClientTrusted(chain: Array<X509Certificate>?, authType: String?) =
                system.checkClientTrusted(chain, authType)

            override fun checkServerTrusted(chain: Array<X509Certificate>, authType: String) {
                try {
                    system.checkServerTrusted(chain, authType)
                } catch (e: CertificateException) {
                    val leaf = chain.firstOrNull() ?: throw e
                    if (sha256Hex(leaf.encoded) != pin) throw e
                }
            }

            override fun getAcceptedIssuers(): Array<X509Certificate> = system.acceptedIssuers
        }
        return SSLContext.getInstance("TLS").apply {
            init(null, arrayOf<TrustManager>(pinned), SecureRandom())
        }
    }

    /**
     * The platform's host name check, and past it the pinned leaf alone: the
     * app's callback covers a name mismatch the same way, since an agent's own
     * certificate seldom names the address it is reached at.
     */
    private fun pinnedHostnameVerifier(pin: String): HostnameVerifier {
        val system = systemHostnameVerifier
        return HostnameVerifier { host, session ->
            system.verify(host, session) ||
                session.peerCertificates.firstOrNull()?.let {
                    sha256Hex(it.encoded) == pin
                } == true
        }
    }

    private val BYTE_UNITS = listOf("b", "k", "m", "g", "t", "p")
    private val COMPACT_BYTE_UNITS = listOf("b", "k", "m", "g", "t")

    private fun formatBytesValue(
        bytes: Double,
        units: List<String>,
        threshold: Double,
        compactLarge: Boolean,
    ): String {
        if (!bytes.isFinite()) return "--"
        var value = bytes.coerceAtLeast(0.0)
        var idx = 0
        while (value >= threshold && idx < units.size - 1) {
            value /= 1024
            idx++
        }
        // `Locale.US` explicitly: the default locale decides the decimal
        // separator, so a German device printed "1,3g" beside the app's own
        // "1.3g" for the same number.
        val number = when {
            idx == 0 -> value.toInt().toString()
            compactLarge && value >= 10 -> String.format(Locale.US, "%.0f", value)
            else -> String.format(Locale.US, "%.1f", value)
        }
        return number + units[idx]
    }

    /** Byte counts the way the rest of the app prints them ("1.3g"). */
    fun formatBytes(bytes: Double): String =
        formatBytesValue(bytes, BYTE_UNITS, threshold = 1024.0, compactLarge = false)

    /**
     * A byte count in as few glyphs as reads well: "340k", "1.2m". One decimal
     * only below ten, where it is a tenth of the number rather than a hundredth.
     */
    fun formatCompactBytes(bytes: Double): String =
        formatBytesValue(bytes, COMPACT_BYTE_UNITS, threshold = 1000.0, compactLarge = true)

    /** A host to show in a list, without the scheme or the port. */
    fun displayHost(addr: String): String =
        runCatching { Uri.parse(addr).host ?: addr }.getOrDefault(addr)
}
