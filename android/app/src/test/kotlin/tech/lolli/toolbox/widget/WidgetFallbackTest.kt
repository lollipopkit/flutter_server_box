package tech.lolli.toolbox.widget

import java.io.ByteArrayInputStream
import java.io.IOException
import java.net.InetAddress
import java.net.ServerSocket
import java.net.SocketTimeoutException
import java.util.concurrent.atomic.AtomicInteger
import java.util.concurrent.atomic.AtomicReference
import kotlin.concurrent.thread
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeoutOrNull
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertSame
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test

/** `WidgetServer.fallbackAddr` and HTTP policy checks in `WidgetApi`. */
class WidgetFallbackTest {
    private val servers = mutableListOf<ServerSocket>()

    @After
    fun stop() {
        servers.forEach { it.close() }
        WidgetApi.resetLastGoodForTesting()
    }

    /** An agent on loopback answering [code] to every request, counting them. */
    private fun agent(
        code: Int = 200,
        body: String = "{}",
        extraHeaders: Map<String, String> = emptyMap(),
        onAuthHeader: ((String?) -> Unit)? = null,
    ): Pair<String, () -> Int> {
        val hits = AtomicInteger()
        val server = ServerSocket(0, 50, InetAddress.getLoopbackAddress())
        servers.add(server)
        thread(isDaemon = true) {
            while (!server.isClosed) {
                val socket = runCatching { server.accept() }.getOrNull() ?: break
                socket.use { s ->
                    val reader = s.getInputStream().bufferedReader()
                    var auth: String? = null
                    do {
                        val line = reader.readLine()
                        if (line != null && line.startsWith("Authorization:", ignoreCase = true)) {
                            auth = line.substringAfter(':').trim()
                        }
                    } while (!line.isNullOrEmpty())
                    onAuthHeader?.invoke(auth)
                    hits.incrementAndGet()
                    val headerLines = extraHeaders.entries.joinToString("") { (k, v) -> "$k: $v\r\n" }
                    s.getOutputStream().write(
                        ("HTTP/1.1 $code X\r\nContent-Type: application/json\r\n$headerLines" +
                            "Content-Length: ${body.toByteArray().size}\r\nConnection: close\r\n\r\n$body")
                            .toByteArray(),
                    )
                }
            }
        }
        return "http://127.0.0.1:${server.localPort}" to { hits.get() }
    }

    /** An address nothing listens on: a port bound and given back. */
    private fun closed(): String {
        val port = ServerSocket(0).use { it.localPort }
        return "http://127.0.0.1:$port"
    }

    private fun server(
        id: String = "s1",
        addr: String,
        fallback: String? = null,
        allowInsecure: Boolean = true,
        certSha256: String? = null,
    ) = WidgetStore.WidgetServer(
        id = id,
        name = id,
        addr = addr,
        fallbackAddr = fallback,
        certSha256 = certSha256,
        allowInsecure = allowInsecure,
        tokenExpiresAt = 0,
    )

    @Test
    fun anAddressThatCannotBeConnectedToMovesToTheFallback() {
        val (addr, hits) = agent()
        assertEquals("{}", WidgetApi.get(server(addr = closed(), fallback = addr), "/api/v1/metrics", "t"))
        assertEquals(1, hits())
    }

    @Test
    fun anAnswerIsTheAgentAndIsNotRetriedElsewhere() {
        val (addr, _) = agent(code = 500)
        val (fallback, fallbackHits) = agent()
        assertThrows(IOException::class.java) {
            WidgetApi.get(server(addr = addr, fallback = fallback), "/api/v1/metrics", "t")
        }
        assertEquals(0, fallbackHits())
    }

    @Test
    fun neitherAnsweringFails() {
        val e = assertThrows(IOException::class.java) {
            WidgetApi.get(server(addr = closed(), fallback = closed()), "/api/v1/metrics", "t")
        }
        assertTrue(e !is WidgetApi.RejectedTokenException)
    }

    @Test
    fun redirectIsRefusedWithoutForwardingBearerToken() {
        val seenAuth = AtomicReference<String?>(null)
        val (target, targetHits) = agent(onAuthHeader = { seenAuth.set(it) })
        val (redirector, _) = agent(
            code = 302,
            extraHeaders = mapOf("Location" to "$target/api/v1/metrics"),
        )
        val e = assertThrows(IOException::class.java) {
            WidgetApi.get(server(addr = redirector), "/api/v1/metrics", "secret-token")
        }
        assertTrue(e.message.orEmpty().contains("302"))
        assertEquals(0, targetHits())
        assertNull(seenAuth.get())
    }

    @Test
    fun unauthorizedThrowsRejectedTokenAndForbiddenDoesNot() {
        val (unauth, _) = agent(code = 401)
        val rejected = assertThrows(WidgetApi.RejectedTokenException::class.java) {
            WidgetApi.get(server(addr = unauth), "/api/v1/metrics", "tok-1")
        }
        assertEquals("tok-1", rejected.rejectedToken)

        val (forbidden, _) = agent(code = 403)
        val e = assertThrows(IOException::class.java) {
            WidgetApi.get(server(addr = forbidden), "/api/v1/metrics", "tok-2")
        }
        assertFalse(e is WidgetApi.RejectedTokenException)
        assertTrue(e.message.orEmpty().contains("403"))
    }

    @Test
    fun insecureCandidateIsSkippedWhenSendableFallbackExists() {
        val (addr, hits) = agent()
        val srv = server(
            id = "s-insecure-skip",
            addr = "http://example.com:8080",
            fallback = addr,
            allowInsecure = false,
        )
        assertEquals("{}", WidgetApi.get(srv, "/api/v1/metrics", "t"))
        assertEquals(1, hits())
    }

    @Test
    fun nonHttpSchemeIsRejectedEvenWhenAllowInsecureIsTrue() {
        val e = assertThrows(IOException::class.java) {
            WidgetApi.get(server(addr = "file:///etc/passwd", allowInsecure = true), "", "t")
        }
        assertFalse(e is WidgetApi.InsecureException)
        assertTrue(e.message.orEmpty().contains("scheme", ignoreCase = true))
    }

    @Test
    fun responseBodyCapThrowsOnOverflow() {
        val payload = ByteArray(128) { 'a'.code.toByte() }
        assertEquals(128, WidgetApi.readBoundedUtf8(ByteArrayInputStream(payload), 128).length)
        assertThrows(IOException::class.java) {
            WidgetApi.readBoundedUtf8(ByteArrayInputStream(payload), 127)
        }
    }

    @Test
    fun retainLastGoodPrunesRemovedServers() {
        val (addr, _) = agent()
        WidgetApi.get(server(id = "keep", addr = addr), "/api/v1/metrics", "t")
        WidgetApi.get(server(id = "drop", addr = addr), "/api/v1/metrics", "t")
        assertEquals(addr, WidgetApi.lastGoodForTesting("keep"))
        assertEquals(addr, WidgetApi.lastGoodForTesting("drop"))
        WidgetApi.retainLastGood(setOf("keep"))
        assertEquals(addr, WidgetApi.lastGoodForTesting("keep"))
        assertNull(WidgetApi.lastGoodForTesting("drop"))
    }

    @Test
    fun expiredDeadlineReturnsZeroRemaining() {
        assertEquals(0L, WidgetApi.remainingTimeoutMs(deadlineNanos = 100L, nowNanos = 100L))
        assertEquals(0L, WidgetApi.remainingTimeoutMs(deadlineNanos = 100L, nowNanos = 250L))
        assertEquals(5L, WidgetApi.remainingTimeoutMs(deadlineNanos = 6_000_000L, nowNanos = 1_000_000L))
    }

    @Test
    fun slowResponseWithinReadTimeoutTimesOut() {
        val server = ServerSocket(0, 5, InetAddress.getLoopbackAddress())
        servers.add(server)
        thread(isDaemon = true) {
            runCatching { server.accept() }.getOrNull()?.use { socket ->
                Thread.sleep(500)
                runCatching { socket.close() }
            }
        }
        val addr = "http://127.0.0.1:${server.localPort}"
        assertThrows(SocketTimeoutException::class.java) {
            WidgetApi.get(server(addr = addr), "/api/v1/metrics", "t", timeoutMs = 100L)
        }
    }

    @Test
    fun retainLastGoodBlocksLateWritebackForRemovedServer() {
        val (addr, _) = agent()
        WidgetApi.retainLastGood(setOf("keep"))
        WidgetApi.recordLastGood("removed", addr)
        WidgetApi.recordLastGood("keep", addr)
        assertNull(WidgetApi.lastGoodForTesting("removed"))
        assertEquals(addr, WidgetApi.lastGoodForTesting("keep"))
    }

    @Test
    fun runCancellableReturnsImmediatelyOnTimeout() = runBlocking {
        val startMs = System.currentTimeMillis()
        val result = withTimeoutOrNull(100L) {
            WidgetApi.runCancellable {
                Thread.sleep(2_000L)
                "late"
            }
        }
        val elapsedMs = System.currentTimeMillis() - startMs
        assertNull(result)
        assertTrue("Expected fast cancellation, took ${elapsedMs}ms", elapsedMs < 800L)
    }

    @Test
    fun readBoundedUtf8HonorsDeadlineAndCancellation() {
        val payload = ByteArray(64) { 'x'.code.toByte() }
        assertThrows(SocketTimeoutException::class.java) {
            WidgetApi.readBoundedUtf8(
                ByteArrayInputStream(payload),
                128,
                deadlineNanos = System.nanoTime() - 1L,
            )
        }
        val ctx = WidgetApi.HttpCallContext().apply { cancel() }
        assertThrows(CancellationException::class.java) {
            WidgetApi.readBoundedUtf8(ByteArrayInputStream(payload), 128, callContext = ctx)
        }
    }

    @Test
    fun invalidPinFailsClosedAndValidPinIsCached() {
        assertThrows(IOException::class.java) {
            WidgetApi.pinnedTlsFor("not-a-pin")
        }
        val valid = "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
        val first = WidgetApi.pinnedTlsFor(valid)
        val second = WidgetApi.pinnedTlsFor(valid.uppercase().chunked(2).joinToString(":"))
        assertSame(first, second)
    }

    @Test
    fun attachAfterCancelThrowsCancellationExceptionAndChildContextPropagatesParent() {
        val parent = WidgetApi.HttpCallContext()
        val child = WidgetApi.HttpCallContext(parent = parent)
        parent.registerChild(child)
        parent.cancel()
        val url = java.net.URL("http://127.0.0.1:1/api/v1/metrics")
        val conn = url.openConnection() as java.net.HttpURLConnection
        assertThrows(CancellationException::class.java) {
            parent.attach(conn)
        }
        assertTrue(child.isCancelled())

        val lateParent = WidgetApi.HttpCallContext()
        val lateChild = WidgetApi.HttpCallContext(parent = lateParent)
        lateParent.cancel()
        lateParent.registerChild(lateChild)
        assertTrue(lateChild.isCancelled())
        lateParent.unregisterChild(lateChild)

        val childOnly = WidgetApi.HttpCallContext(parent = WidgetApi.HttpCallContext())
        childOnly.cancel()
        assertTrue(childOnly.isCancelled())
    }
}
