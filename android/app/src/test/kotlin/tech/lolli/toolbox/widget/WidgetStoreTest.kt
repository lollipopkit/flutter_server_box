package tech.lolli.toolbox.widget

import android.security.keystore.KeyPermanentlyInvalidatedException
import java.io.IOException
import java.security.KeyStoreException
import java.security.ProviderException
import java.security.UnrecoverableKeyException
import javax.crypto.AEADBadTagException
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class WidgetStoreTest {
    private val existing = WidgetStore.WidgetServer(
        id = "s1",
        name = "web-01",
        addr = "https://example.com",
        certSha256 = null,
        allowInsecure = false,
        tokenExpiresAt = 1_900_000_000L,
        nodeId = "old-node",
        tokenClientId = "widget3:old",
    )

    @Test
    fun normalizeAddrTrimsWhitespaceAndAllTrailingSlashes() {
        assertEquals("https://example.com", WidgetStore.normalizeAddr("  https://example.com///  "))
        assertEquals("https://example.com/api", WidgetStore.normalizeAddr("https://example.com/api/"))
        assertEquals("", WidgetStore.normalizeAddr("///"))
    }

    @Test
    fun keyAndCiphertextDeletionMatchOnlyUnrecoverableExceptions() {
        assertTrue(WidgetStore.isUnrecoverableKeyError(UnrecoverableKeyException("gone")))
        assertTrue(WidgetStore.isUnrecoverableKeyError(KeyPermanentlyInvalidatedException("lock changed")))
        assertFalse(WidgetStore.isUnrecoverableKeyError(KeyStoreException("busy")))
        assertFalse(WidgetStore.isUnrecoverableKeyError(ProviderException("ipc")))
        assertFalse(WidgetStore.isUnrecoverableKeyError(AEADBadTagException("bad tag")))

        assertTrue(WidgetStore.isUnrecoverableCiphertextError(UnrecoverableKeyException("gone")))
        assertTrue(WidgetStore.isUnrecoverableCiphertextError(KeyPermanentlyInvalidatedException("lock changed")))
        assertTrue(WidgetStore.isUnrecoverableCiphertextError(AEADBadTagException("bad tag")))
        assertTrue(WidgetStore.isUnrecoverableCiphertextError(IllegalArgumentException("bad base64")))
        assertFalse(WidgetStore.isUnrecoverableCiphertextError(ProviderException("ipc")))
        assertFalse(WidgetStore.isUnrecoverableCiphertextError(IOException("transient")))
    }

    @Test
    fun newTokenWithoutExpiresAtDoesNotInheritPreviousExpiry() {
        val meta = WidgetStore.resolvePublishMetadata(
            hasNewToken = true,
            newTokenPersisted = true,
            newExpiresAt = 0L,
            newNodeId = "new-node",
            newClientId = "widget3:new",
            sameEndpoint = true,
            stored = existing,
        )
        assertEquals(0L, meta.tokenExpiresAt)
        assertEquals("new-node", meta.nodeId)
        assertEquals("widget3:new", meta.tokenClientId)
    }

    @Test
    fun negativeExpiresAtClampsToZeroAndPreservesUnchangedEndpoint() {
        val replaced = WidgetStore.resolvePublishMetadata(
            hasNewToken = true,
            newTokenPersisted = true,
            newExpiresAt = -5L,
            newNodeId = null,
            newClientId = null,
            sameEndpoint = true,
            stored = existing,
        )
        assertEquals(0L, replaced.tokenExpiresAt)
        assertNull(replaced.nodeId)
        assertNull(replaced.tokenClientId)

        val kept = WidgetStore.resolvePublishMetadata(
            hasNewToken = false,
            newTokenPersisted = true,
            newExpiresAt = 999L,
            newNodeId = "other",
            newClientId = "other",
            sameEndpoint = true,
            stored = existing,
        )
        assertEquals(1_900_000_000L, kept.tokenExpiresAt)
        assertEquals("old-node", kept.nodeId)
        assertEquals("widget3:old", kept.tokenClientId)

        val changed = WidgetStore.resolvePublishMetadata(
            hasNewToken = false,
            newTokenPersisted = true,
            newExpiresAt = 999L,
            newNodeId = "other",
            newClientId = "other",
            sameEndpoint = false,
            stored = existing,
        )
        assertEquals(0L, changed.tokenExpiresAt)
        assertNull(changed.nodeId)
        assertNull(changed.tokenClientId)
    }

    @Test
    fun authorizeRequestTokenRequiresBothCommittedRowAndBindingToAgree() {
        // Committed row moved fallback from f1 to f2 while token still binds f1.
        assertNull(
            WidgetStore.authorizeRequestToken(
                committedPrimary = "https://a.example.com",
                committedFallback = "https://f2.example.com",
                expectedPrimary = "https://a.example.com",
                targetBase = "https://f1.example.com",
                decodedPrimary = "https://a.example.com",
                decodedFallback = "https://f1.example.com",
                token = "tok",
            ),
        )
        assertNull(
            WidgetStore.authorizeRequestToken(
                committedPrimary = "https://a.example.com",
                committedFallback = "https://f2.example.com",
                expectedPrimary = "https://a.example.com",
                targetBase = "https://f2.example.com",
                decodedPrimary = "https://a.example.com",
                decodedFallback = "https://f1.example.com",
                token = "tok",
            ),
        )
        // Once both agree on f2, f2 is authorized and f1 is rejected.
        assertEquals(
            "tok",
            WidgetStore.authorizeRequestToken(
                committedPrimary = "https://a.example.com/",
                committedFallback = "https://f2.example.com/",
                expectedPrimary = "https://a.example.com",
                targetBase = "https://f2.example.com",
                decodedPrimary = "https://a.example.com",
                decodedFallback = "https://f2.example.com",
                token = "tok",
            ),
        )
        // Legacy pre-envelope token still follows committed row.
        assertEquals(
            "tok",
            WidgetStore.authorizeRequestToken(
                committedPrimary = "https://a.example.com",
                committedFallback = "https://f2.example.com",
                expectedPrimary = "https://a.example.com",
                targetBase = "https://f2.example.com",
                decodedPrimary = null,
                decodedFallback = null,
                token = "tok",
            ),
        )
        assertNull(
            WidgetStore.authorizeRequestToken(
                committedPrimary = "https://a.example.com",
                committedFallback = "https://f2.example.com",
                expectedPrimary = "https://a.example.com",
                targetBase = "https://f1.example.com",
                decodedPrimary = null,
                decodedFallback = null,
                token = "tok",
            ),
        )
    }

    @Test
    fun hasMatchingTransportPolicyDetectsAllowInsecureAndPinChanges() {
        val pinA = "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
        val pinAColons = pinA.uppercase().chunked(2).joinToString(":")
        val pinB = "000016bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"

        assertTrue(WidgetStore.hasMatchingTransportPolicy(false, pinA, false, pinAColons))
        assertTrue(WidgetStore.hasMatchingTransportPolicy(true, null, true, ""))
        assertFalse(WidgetStore.hasMatchingTransportPolicy(false, pinA, true, pinA))
        assertFalse(WidgetStore.hasMatchingTransportPolicy(false, pinB, false, pinA))
        assertFalse(WidgetStore.hasMatchingTransportPolicy(false, null, false, pinA))
    }
}
