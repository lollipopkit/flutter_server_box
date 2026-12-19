package tech.lolli.toolbox

import android.os.Build
import org.junit.After
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import java.io.ByteArrayInputStream
import java.nio.charset.StandardCharsets

class CoreHardeningTest {
    private var fakeNowMs = 1_000L

    @Before
    fun setUp() {
        fakeNowMs = 1_000L
        TransferNotification.resetForTesting()
        TransferNotification.clockMs = { fakeNowMs }
    }

    @After
    fun tearDown() {
        TransferNotification.resetForTesting()
    }

    private class FakeProbeStore(
        var failMarkInProgress: Boolean = false,
        var failSaveResult: Boolean = false,
    ) : ImpellerCompatibility.ProbeStore {
        val data = mutableMapOf<String, Any>()
        var clearedCount = 0

        override fun getString(key: String): String? = data[key] as? String

        override fun getBoolean(key: String, defaultValue: Boolean): Boolean =
            (data[key] as? Boolean) ?: defaultValue

        override fun getInt(key: String, defaultValue: Int): Int =
            (data[key] as? Int) ?: defaultValue

        override fun contains(key: String): Boolean = data.containsKey(key)

        override fun markInProgress(signature: String): Boolean {
            if (failMarkInProgress) return false
            data[ImpellerCompatibility.KEY_SIGNATURE] = signature
            data[ImpellerCompatibility.KEY_IN_PROGRESS] = true
            data[ImpellerCompatibility.KEY_COMPLETE] = false
            data.remove(ImpellerCompatibility.KEY_DISABLE)
            data.remove(ImpellerCompatibility.KEY_REASON)
            return true
        }

        override fun saveResult(signature: String, result: ImpellerCompatibility.Result): Boolean {
            if (failSaveResult) return false
            data[ImpellerCompatibility.KEY_SIGNATURE] = signature
            data[ImpellerCompatibility.KEY_IN_PROGRESS] = false
            data[ImpellerCompatibility.KEY_COMPLETE] = true
            data[ImpellerCompatibility.KEY_DISABLE] = result.disableImpeller
            data[ImpellerCompatibility.KEY_REASON] = result.reason
            data.remove(ImpellerCompatibility.KEY_INCONCLUSIVE_ATTEMPTS)
            return true
        }

        override fun saveRetryableAttempt(signature: String, attempts: Int): Boolean {
            if (failSaveResult) return false
            data[ImpellerCompatibility.KEY_SIGNATURE] = signature
            data[ImpellerCompatibility.KEY_IN_PROGRESS] = false
            data[ImpellerCompatibility.KEY_COMPLETE] = false
            data[ImpellerCompatibility.KEY_INCONCLUSIVE_ATTEMPTS] = attempts
            data.remove(ImpellerCompatibility.KEY_DISABLE)
            data.remove(ImpellerCompatibility.KEY_REASON)
            return true
        }

        override fun clear(): Boolean {
            clearedCount++
            data.clear()
            return true
        }
    }

    @Test
    fun readBoundedBytesHandlesEmptyExactOverflowAndLargeChunks() {
        assertNull(ExitTraceReader.readBoundedBytes(ByteArrayInputStream(ByteArray(0)), 8))
        assertNull(ExitTraceReader.readBoundedBytes(ByteArrayInputStream(byteArrayOf(1)), 0))

        val exact = byteArrayOf(1, 2, 3, 4)
        var overflowed = false
        assertArrayEquals(
            exact,
            ExitTraceReader.readBoundedBytes(ByteArrayInputStream(exact), 4) {
                overflowed = true
            },
        )
        assertFalse(overflowed)

        val over = byteArrayOf(1, 2, 3, 4, 5)
        assertNull(
            ExitTraceReader.readBoundedBytes(ByteArrayInputStream(over), 4) {
                overflowed = true
            },
        )
        assertTrue(overflowed)

        val multiChunk = ByteArray(40 * 1024) { (it % 127).toByte() }
        assertArrayEquals(
            multiChunk,
            ExitTraceReader.readBoundedBytes(ByteArrayInputStream(multiChunk), multiChunk.size),
        )
        assertNull(
            ExitTraceReader.readBoundedBytes(ByteArrayInputStream(multiChunk), multiChunk.size - 1),
        )
    }

    @Test
    fun readBoundedTextTruncatesAtUtf8Boundary() {
        assertNull(ExitTraceReader.readBoundedText(ByteArrayInputStream(ByteArray(0)), 16))
        assertEquals(
            "hello",
            ExitTraceReader.readBoundedText(
                ByteArrayInputStream("hello".toByteArray(StandardCharsets.UTF_8)),
                5,
            ),
        )

        val cjk = "你好世界" // 3 bytes per char = 12 bytes
        var truncated = false
        val out = ExitTraceReader.readBoundedText(
            ByteArrayInputStream(cjk.toByteArray(StandardCharsets.UTF_8)),
            7,
        ) {
            truncated = true
        }
        assertNotNull(out)
        assertTrue(truncated)
        assertTrue(out!!.startsWith("你好\n... [truncated after 7 bytes]"))
        assertFalse(out.contains('\uFFFD'))

        val emoji = "a🚀b" // 1 + 4 + 1 bytes
        assertEquals(
            "a\n... [truncated after 3 bytes]",
            ExitTraceReader.readBoundedText(
                ByteArrayInputStream(emoji.toByteArray(StandardCharsets.UTF_8)),
                3,
            ),
        )

        assertEquals(
            "\n... [truncated after 1 bytes]",
            ExitTraceReader.readBoundedText(
                ByteArrayInputStream("你".toByteArray(StandardCharsets.UTF_8)),
                1,
            ),
        )

        val continuationOnly = byteArrayOf(0x80.toByte(), 0x80.toByte(), 0x80.toByte())
        assertEquals(
            "\n... [truncated after 2 bytes]",
            ExitTraceReader.readBoundedText(ByteArrayInputStream(continuationOnly), 2),
        )

        val multiChunkText = "a".repeat(20 * 1024)
        assertEquals(
            multiChunkText,
            ExitTraceReader.readBoundedText(
                ByteArrayInputStream(multiChunkText.toByteArray(StandardCharsets.UTF_8)),
                multiChunkText.length,
            ),
        )
    }

    @Test
    fun impellerSignatureAndRendererPolicy() {
        assertEquals(
            "3|google/test/build:16",
            ImpellerCompatibility.signatureFor("google/test/build:16"),
        )
        assertTrue(ImpellerCompatibility.isKnownUnsafeRenderer("Adreno (TM) 306"))
        assertTrue(ImpellerCompatibility.isKnownUnsafeRenderer("adreno 330"))
        assertFalse(ImpellerCompatibility.isKnownUnsafeRenderer("Adreno (TM) 640"))
        assertFalse(ImpellerCompatibility.isKnownUnsafeRenderer("Adreno (TM) 750"))
        assertFalse(ImpellerCompatibility.isKnownUnsafeRenderer("Mali-G710"))
    }

    @Test
    fun impellerStateMachineCachesPassInconclusiveAndCrashDeterministically() {
        val sig = ImpellerCompatibility.signatureFor("vendor/device:16")

        // First run caches passing result and skips probe on next launch.
        val passStore = FakeProbeStore()
        var probeCalls = 0
        val first = ImpellerCompatibility.checkWithStore(passStore, sig) {
            probeCalls++
            ImpellerCompatibility.ProbeOutcome(ImpellerCompatibility.Result(false, "ok"))
        }
        val second = ImpellerCompatibility.checkWithStore(passStore, sig) {
            probeCalls++
            ImpellerCompatibility.ProbeOutcome(ImpellerCompatibility.Result(true, "should-not-run"))
        }
        assertFalse(first.disableImpeller)
        assertFalse(second.disableImpeller)
        assertEquals(1, probeCalls)

        // Crash marker persists disable=true so driver crash does not alternate.
        val crashStore = FakeProbeStore()
        crashStore.markInProgress(sig)
        val afterCrash1 = ImpellerCompatibility.checkWithStore(crashStore, sig) {
            error("probe must not re-run after crash marker")
        }
        val afterCrash2 = ImpellerCompatibility.checkWithStore(crashStore, sig) {
            error("probe must stay cached as disabled")
        }
        assertTrue(afterCrash1.disableImpeller)
        assertTrue(afterCrash2.disableImpeller)
        assertEquals(false, crashStore.getBoolean(ImpellerCompatibility.KEY_IN_PROGRESS, true))
        assertEquals(true, crashStore.getBoolean(ImpellerCompatibility.KEY_COMPLETE, false))

        // Transient inconclusive probe retries so a later launch can still catch Adreno 3xx.
        val retryCatchStore = FakeProbeStore()
        var retryCatchCalls = 0
        val transient = ImpellerCompatibility.checkWithStore(retryCatchStore, sig) {
            retryCatchCalls++
            ImpellerCompatibility.ProbeOutcome(
                ImpellerCompatibility.Result(false, "EGL unavailable"),
                retryable = true,
            )
        }
        val caughtAdreno = ImpellerCompatibility.checkWithStore(retryCatchStore, sig) {
            retryCatchCalls++
            ImpellerCompatibility.ProbeOutcome(ImpellerCompatibility.Result(true, "Adreno 330"))
        }
        val cachedAdreno = ImpellerCompatibility.checkWithStore(retryCatchStore, sig) {
            retryCatchCalls++
            error("Adreno result must be cached")
        }
        assertFalse(transient.disableImpeller)
        assertTrue(caughtAdreno.disableImpeller)
        assertTrue(cachedAdreno.disableImpeller)
        assertEquals(2, retryCatchCalls)

        // Repeatedly inconclusive probes stop retrying after MAX_INCONCLUSIVE_ATTEMPTS.
        val inconclusiveStore = FakeProbeStore()
        var inconclusiveCalls = 0
        repeat(ImpellerCompatibility.MAX_INCONCLUSIVE_ATTEMPTS) {
            val res = ImpellerCompatibility.checkWithStore(inconclusiveStore, sig) {
                inconclusiveCalls++
                ImpellerCompatibility.ProbeOutcome(
                    ImpellerCompatibility.Result(false, "EGL unavailable"),
                    retryable = true,
                )
            }
            assertFalse(res.disableImpeller)
        }
        val settled = ImpellerCompatibility.checkWithStore(inconclusiveStore, sig) {
            inconclusiveCalls++
            error("probe must stop after MAX_INCONCLUSIVE_ATTEMPTS")
        }
        assertFalse(settled.disableImpeller)
        assertEquals(ImpellerCompatibility.MAX_INCONCLUSIVE_ATTEMPTS, inconclusiveCalls)

        // Adreno 3xx caches disable=true.
        val adrenoStore = FakeProbeStore()
        val adreno = ImpellerCompatibility.checkWithStore(adrenoStore, sig) {
            ImpellerCompatibility.ProbeOutcome(ImpellerCompatibility.Result(true, "Adreno 330"))
        }
        assertTrue(adreno.disableImpeller)
        assertTrue(adrenoStore.getBoolean(ImpellerCompatibility.KEY_DISABLE, false))

        // Incomplete cache clears and keeps Impeller enabled.
        val incompleteStore = FakeProbeStore()
        incompleteStore.data[ImpellerCompatibility.KEY_SIGNATURE] = sig
        incompleteStore.data[ImpellerCompatibility.KEY_COMPLETE] = true
        val incomplete = ImpellerCompatibility.checkWithStore(incompleteStore, sig) {
            error("incomplete cache returns without running probe")
        }
        assertFalse(incomplete.disableImpeller)
        assertEquals(1, incompleteStore.clearedCount)

        // Storage write failure does not disable Impeller.
        val writeFailStore = FakeProbeStore(failMarkInProgress = true)
        val writeFail = ImpellerCompatibility.checkWithStore(writeFailStore, sig) {
            error("must not probe without crash marker")
        }
        assertFalse(writeFail.disableImpeller)

        // Result save failure clears cache and preserves the probe result.
        val saveFailStore = FakeProbeStore(failSaveResult = true)
        val saveFail = ImpellerCompatibility.checkWithStore(saveFailStore, sig) {
            ImpellerCompatibility.ProbeOutcome(ImpellerCompatibility.Result(true, "Adreno 306"))
        }
        assertTrue(saveFail.disableImpeller)
        assertEquals(1, saveFailStore.clearedCount)
    }

    @Test
    fun transferPromotionRequiresApi36_1() {
        assertFalse(TransferNotification.shouldRequestPromotedOngoing(Build.VERSION_CODES_FULL.BAKLAVA))
        assertTrue(TransferNotification.shouldRequestPromotedOngoing(Build.VERSION_CODES_FULL.BAKLAVA_1))
    }

    @Test
    fun transferActiveTracksSuccessfulNotifyExpiryAndFailureCancel() {
        val sample = TransferNotification.Payload("Upload", "50%", 50, "50%")
        var cancelled = 0
        var posted = 0

        assertTrue(
            TransferNotification.applyUpdate(
                json = "{}",
                hasNotificationManager = true,
                notificationsAllowed = true,
                cancel = { cancelled++ },
                post = { posted++ },
                parse = { sample },
                nowMs = fakeNowMs,
            ),
        )
        assertTrue(TransferNotification.active)
        assertEquals(1, posted)

        // Expires automatically after TIMEOUT_MS if Dart never sends null.
        fakeNowMs += TransferNotification.TIMEOUT_MS - 1
        assertTrue(TransferNotification.active)
        fakeNowMs += 1
        assertFalse(TransferNotification.active)

        // Permission denial clears active without posting.
        TransferNotification.applyUpdate(
            json = "{}",
            hasNotificationManager = true,
            notificationsAllowed = true,
            cancel = { cancelled++ },
            post = { posted++ },
            parse = { sample },
            nowMs = fakeNowMs,
        )
        assertFalse(
            TransferNotification.applyUpdate(
                json = "{}",
                hasNotificationManager = true,
                notificationsAllowed = false,
                cancel = { cancelled++ },
                post = { posted++ },
                parse = { sample },
                nowMs = fakeNowMs,
            ),
        )
        assertFalse(TransferNotification.active)
        assertEquals(2, posted)

        // Missing NotificationManager clears active.
        TransferNotification.applyUpdate(
            json = "{}",
            hasNotificationManager = true,
            notificationsAllowed = true,
            cancel = { cancelled++ },
            post = { posted++ },
            parse = { sample },
            nowMs = fakeNowMs,
        )
        assertFalse(
            TransferNotification.applyUpdate(
                json = "{}",
                hasNotificationManager = false,
                notificationsAllowed = true,
                cancel = { cancelled++ },
                post = { posted++ },
                parse = { sample },
                nowMs = fakeNowMs,
            ),
        )
        assertFalse(TransferNotification.active)

        // Parse failure cancels any stale notification and clears active.
        TransferNotification.applyUpdate(
            json = "{}",
            hasNotificationManager = true,
            notificationsAllowed = true,
            cancel = { cancelled++ },
            post = { posted++ },
            parse = { sample },
            nowMs = fakeNowMs,
        )
        val parseFailed = try {
            TransferNotification.applyUpdate(
                json = "invalid",
                hasNotificationManager = true,
                notificationsAllowed = true,
                cancel = { cancelled++ },
                post = { posted++ },
                parse = { throw IllegalArgumentException("bad json") },
                nowMs = fakeNowMs,
            )
            false
        } catch (_: IllegalArgumentException) {
            true
        }
        assertTrue(parseFailed)
        assertFalse(TransferNotification.active)
        assertEquals(1, cancelled)

        // Post failure cancels any stale notification and clears active.
        TransferNotification.applyUpdate(
            json = "{}",
            hasNotificationManager = true,
            notificationsAllowed = true,
            cancel = { cancelled++ },
            post = { posted++ },
            parse = { sample },
            nowMs = fakeNowMs,
        )
        val postFailed = try {
            TransferNotification.applyUpdate(
                json = "{}",
                hasNotificationManager = true,
                notificationsAllowed = true,
                cancel = { cancelled++ },
                post = { throw SecurityException("blocked") },
                parse = { sample },
                nowMs = fakeNowMs,
            )
            false
        } catch (_: SecurityException) {
            true
        }
        assertTrue(postFailed)
        assertFalse(TransferNotification.active)
        assertEquals(2, cancelled)

        // Null payload cancels notification and clears active.
        assertFalse(
            TransferNotification.applyUpdate(
                json = null,
                hasNotificationManager = true,
                notificationsAllowed = true,
                cancel = { cancelled++ },
                post = { posted++ },
                parse = { sample },
                nowMs = fakeNowMs,
            ),
        )
        assertFalse(TransferNotification.active)
        assertEquals(3, cancelled)
    }
}
