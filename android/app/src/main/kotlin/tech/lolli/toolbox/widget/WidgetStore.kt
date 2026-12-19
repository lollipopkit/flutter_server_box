package tech.lolli.toolbox.widget

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyPermanentlyInvalidatedException
import android.security.keystore.KeyProperties
import android.util.Base64
import android.util.Log
import org.json.JSONArray
import org.json.JSONObject
import java.security.KeyStore
import java.security.UnrecoverableKeyException
import javax.crypto.AEADBadTagException
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

internal fun JSONObject.optStringOrNull(key: String): String? =
    if (has(key) && !isNull(key)) optString(key).takeIf { it.isNotEmpty() } else null

/**
 * Where the home-screen widget finds the server list and the credential to
 * fetch it with.
 *
 * Two stores, mirroring the iOS side:
 *
 * - The **list** — name, address, certificate handling — is not secret and
 *   lives in ordinary app preferences. The configuration screen has to read it
 *   before the user has picked anything, since it *is* what they pick from.
 * - The **token** is encrypted with a key held in the Android Keystore, whose
 *   private half never leaves it. App-private storage is already sandboxed, so
 *   this buys nothing against another app; what it buys is that an `adb backup`,
 *   a rooted read, or a stray file copy yields ciphertext with no key beside it.
 *
 * Both are readable from the widget without a channel hop, because an
 * `AppWidgetProvider` is a `BroadcastReceiver` in this app's own process — the
 * thing iOS needs a shared Keychain group for.
 */
object WidgetStore {
    private const val TAG = "WidgetStore"

    /** The list. Deliberately *not* Flutter's shared preferences file: this is
     *  written by native code and read by native code, and putting it beside
     *  the Dart key-value pairs would invite one to be mistaken for the other. */
    private const val PREFS = "sbm_widget_servers"
    private const val KEY_SERVERS = "servers"

    /** Lock order: `publishLock` -> (`listLock` | `tokenLock`); leaf locks never nest. */
    private val publishLock = Any()
    private val listLock = Any()
    private val tokenLock = Any()

    @Volatile
    private var hasUncommittedListFailure = false

    @Volatile
    private var lastCommittedListRaw: String? = null

    @Volatile
    private var hasUncommittedTokenFailure = false

    @Volatile
    private var lastCommittedTokens: Map<String, String> = emptyMap()

    internal fun normalizeAddr(raw: String): String = raw.trim().trimEnd('/')

    internal fun isUnrecoverableKeyError(e: Throwable): Boolean =
        e is UnrecoverableKeyException || e is KeyPermanentlyInvalidatedException

    internal fun isUnrecoverableCiphertextError(e: Throwable): Boolean =
        isUnrecoverableKeyError(e) || e is AEADBadTagException || e is IllegalArgumentException

    internal data class PublishMetadata(
        val tokenExpiresAt: Long,
        val nodeId: String?,
        val tokenClientId: String?,
    )

    internal fun resolvePublishMetadata(
        hasNewToken: Boolean,
        newTokenPersisted: Boolean,
        newExpiresAt: Long,
        newNodeId: String?,
        newClientId: String?,
        sameEndpoint: Boolean,
        stored: WidgetServer?,
    ): PublishMetadata = when {
        hasNewToken && newTokenPersisted -> PublishMetadata(
            tokenExpiresAt = newExpiresAt.coerceAtLeast(0L),
            nodeId = newNodeId,
            tokenClientId = newClientId,
        )
        sameEndpoint && stored != null -> PublishMetadata(
            tokenExpiresAt = stored.tokenExpiresAt,
            nodeId = stored.nodeId,
            tokenClientId = stored.tokenClientId,
        )
        else -> PublishMetadata(
            tokenExpiresAt = 0L,
            nodeId = null,
            tokenClientId = null,
        )
    }

    private fun decodeServersJson(raw: String?): List<WidgetServer> {
        if (raw.isNullOrEmpty()) return emptyList()
        return try {
            val arr = JSONArray(raw)
            (0 until arr.length()).mapNotNull { WidgetServer.fromJson(arr.getJSONObject(it)) }
        } catch (e: Exception) {
            Log.w(TAG, "Could not read the widget server list: ${e.message}")
            emptyList()
        }
    }

    private fun committedServers(context: Context): List<WidgetServer> = synchronized(listLock) {
        val raw = if (hasUncommittedListFailure) {
            lastCommittedListRaw
        } else {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .getString(KEY_SERVERS, null)
        }
        decodeServersJson(raw)
    }

    private fun committedTokenMap(context: Context): Map<String, String> = synchronized(tokenLock) {
        if (hasUncommittedTokenFailure) {
            return@synchronized lastCommittedTokens
        }
        val all = context.getSharedPreferences(TOKEN_PREFS, Context.MODE_PRIVATE).all
        val out = HashMap<String, String>(all.size)
        for ((k, v) in all) {
            if (v is String) out[k] = v
        }
        out
    }

    private const val TOKEN_PREFS = "sbm_widget_tokens"
    private const val KEYSTORE = "AndroidKeyStore"
    private const val KEY_ALIAS = "sbm_widget_token_key"

    /** GCM's nonce. 12 bytes is what the mode is specified around; anything
     *  else forces a slower derivation and buys nothing. */
    private const val IV_BYTES = 12
    private const val TAG_BITS = 128

    // MARK: - Servers

    data class WidgetServer(
        val id: String,
        val name: String,
        /** Base address of the agent, no trailing slash. */
        val addr: String,
        /** The same agent at another address, dialled when [addr] cannot be
         *  connected to (`MonitorHttpCredential.fallbackAddr`). */
        val fallbackAddr: String? = null,
        /** The certificate accepted for this agent in the app, SHA-256 of its
         *  DER form in lowercase hex (`MonitorHttpCredential.certSha256`). */
        val certSha256: String?,
        /**
         * Whether this server was opted in to plaintext HTTP in the app.
         *
         * Carried rather than inferred from the scheme. `usesCleartextTraffic`
         * in the manifest lets this *process* speak plaintext at all; it says
         * nothing about whether a given server's owner agreed to put a bearer
         * token on an unencrypted wire. That answer is
         * `MonitorHttpCredential.allowInsecure`, and this is it.
         */
        val allowInsecure: Boolean,
        /** When the stored token lapses, seconds since epoch. Zero means there
         *  is none — the app could not reach the agent when it last published. */
        val tokenExpiresAt: Long,
        /** Monitor route node ID whose endpoint-scoped token (`widget2:` / `widget3:`) is
         *  stored in Keystore, or null for legacy `widget:<serverId>`. */
        val nodeId: String? = null,
        /** Non-secret agent `client_id` (`widget3:<hash>`, etc.) that issued
         *  the stored token, or null when written by an older publisher. */
        val tokenClientId: String? = null,
    ) {
        fun toJson(): JSONObject = JSONObject()
            .put("id", id)
            .put("name", name)
            .put("addr", addr)
            .put("allowInsecure", allowInsecure)
            .put("tokenExpiresAt", tokenExpiresAt)
            // Absent rather than `null`: `optString` reads a JSON null as "null".
            .apply { certSha256?.let { put("certSha256", it) } }
            .apply { fallbackAddr?.let { put("fallbackAddr", it) } }
            .apply { nodeId?.let { put("nodeId", it) } }
            .apply { tokenClientId?.let { put("clientId", it) } }

        companion object {
            fun fromJson(o: JSONObject): WidgetServer? {
                val id = o.optStringOrNull("id") ?: return null
                val addr = o.optStringOrNull("addr") ?: return null
                val directNodeId = o.optStringOrNull("nodeId")
                val endpointNodeId = directNodeId ?: o.optJSONArray("endpoints")
                    ?.optJSONObject(0)
                    ?.optStringOrNull("nodeId")
                val directClientId = o.optStringOrNull("clientId")
                val endpointClientId = directClientId ?: o.optJSONArray("endpoints")
                    ?.optJSONObject(0)
                    ?.optStringOrNull("clientId")
                return WidgetServer(
                    id = id,
                    name = o.optStringOrNull("name") ?: addr,
                    addr = addr,
                    fallbackAddr = o.optStringOrNull("fallbackAddr"),
                    // An entry from before the pin carries `ignoreCert`, which
                    // is not read: it accepted any certificate unseen.
                    certSha256 = o.optStringOrNull("certSha256"),
                    allowInsecure = o.optBoolean("allowInsecure", false),
                    tokenExpiresAt = o.optLong("tokenExpiresAt", 0L),
                    nodeId = endpointNodeId,
                    tokenClientId = endpointClientId,
                )
            }
        }
    }

    fun servers(context: Context): List<WidgetServer> = committedServers(context)

    fun server(context: Context, id: String): WidgetServer? =
        servers(context).firstOrNull { it.id == id }

    /**
     * Replaces the whole list, and drops the token of anything no longer in it.
     *
     * A full replacement rather than a merge: the app publishes the entire set
     * every time, so a server deleted there must not keep a live credential
     * here — and a merge has no way to notice one is gone.
     */
    fun setServers(context: Context, servers: List<WidgetServer>): Boolean {
        val (savedList, cleanedStale) = setServersWithResult(context, servers)
        return savedList && cleanedStale
    }

    private fun setServersWithResult(
        context: Context,
        servers: List<WidgetServer>,
    ): Pair<Boolean, Boolean> {
        val live = servers.map { it.id }.toSet()
        val savedList = synchronized(listLock) {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val priorCommitted = if (hasUncommittedListFailure) {
                lastCommittedListRaw
            } else {
                prefs.getString(KEY_SERVERS, null)
            }
            val arr = JSONArray()
            servers.forEach { arr.put(it.toJson()) }
            val encoded = arr.toString()
            val committed = prefs
                .edit()
                .putString(KEY_SERVERS, encoded)
                .commit()
            if (committed) {
                lastCommittedListRaw = encoded
                hasUncommittedListFailure = false
                WidgetApi.retainLastGood(live)
            } else {
                // SharedPreferencesImpl updates its in-memory map even when the
                // disk write returns false; retain the last disk-committed list so
                // readback via `servers()` / `tokenState()` never confirms an
                // uncommitted metadata write, and skip stale-token pruning while
                // the committed list still references prior servers.
                lastCommittedListRaw = priorCommitted
                hasUncommittedListFailure = true
            }
            committed
        }
        if (!savedList) return Pair(false, false)

        val cleanedStale = synchronized(tokenLock) {
            val tokenPrefs = context.getSharedPreferences(TOKEN_PREFS, Context.MODE_PRIVATE)
            val priorTokens = committedTokenMap(context)
            val stale = (priorTokens.keys + tokenPrefs.all.keys).filterNot { live.contains(it) }.distinct()
            if (stale.isEmpty()) return@synchronized true
            val editor = tokenPrefs.edit()
            if (hasUncommittedTokenFailure) {
                // Reconcile the full map back to committed entries minus stale
                // keys before committing so prior failed writes never get
                // piggybacked into disk storage.
                editor.clear()
                for ((k, v) in priorTokens) {
                    if (live.contains(k)) editor.putString(k, v)
                }
            } else {
                stale.forEach { editor.remove(it) }
            }
            val committed = editor.commit()
            if (committed) {
                lastCommittedTokens = priorTokens.filterKeys { live.contains(it) }
                hasUncommittedTokenFailure = false
            } else {
                lastCommittedTokens = priorTokens
                hasUncommittedTokenFailure = true
            }
            committed
        }
        return Pair(true, cleanedStale)
    }

    // MARK: - Tokens

    internal data class DecodedToken(
        val token: String,
        val primaryAddr: String?,
        val fallbackAddr: String?,
    )

    internal fun decodeTokenPlaintext(plaintext: String): DecodedToken? {
        if (plaintext.isEmpty()) return null
        if (plaintext.startsWith("{")) {
            val obj = runCatching { JSONObject(plaintext) }.getOrNull()
            if (obj != null && obj.optInt("__v", 0) == 1) {
                val tok = obj.optStringOrNull("t") ?: return null
                val boundAddr = obj.optStringOrNull("a")?.let { normalizeAddr(it) }?.takeIf { it.isNotEmpty() }
                val boundFallback = obj.optStringOrNull("f")
                    ?.let { normalizeAddr(it) }
                    ?.takeIf { it.isNotEmpty() }
                return DecodedToken(
                    token = tok,
                    primaryAddr = boundAddr,
                    fallbackAddr = boundFallback,
                )
            }
        }
        return DecodedToken(token = plaintext, primaryAddr = null, fallbackAddr = null)
    }

    private sealed interface DecryptResult {
        data object Missing : DecryptResult
        data object TransientFailure : DecryptResult
        data class Ok(val plaintext: String, val usedLegacyNoAad: Boolean) : DecryptResult
    }

    private fun decryptRaw(
        context: Context,
        id: String,
        dropOnUnrecoverable: Boolean,
    ): DecryptResult {
        val stored = committedTokenMap(context)[id] ?: return DecryptResult.Missing
        val blob = try {
            Base64.decode(stored, Base64.NO_WRAP)
        } catch (e: IllegalArgumentException) {
            Log.w(TAG, "Dropping malformed widget token encoding: ${e.message}")
            if (dropOnUnrecoverable) setToken(context, id, null)
            return DecryptResult.Missing
        }
        if (blob.size <= IV_BYTES + TAG_BITS / 8) {
            if (dropOnUnrecoverable) setToken(context, id, null)
            return DecryptResult.Missing
        }
        val key = try {
            secretKey()
        } catch (e: Exception) {
            if (isUnrecoverableKeyError(e)) {
                Log.w(TAG, "Dropping widget token with unrecoverable key: ${e.message}")
                runCatching { replaceSecretKey() }
                if (dropOnUnrecoverable) setToken(context, id, null)
                return DecryptResult.Missing
            }
            Log.w(TAG, "Transient Keystore failure reading widget key: ${e.message}")
            return DecryptResult.TransientFailure
        }
        return try {
            val plaintext = decryptWithKey(key, blob, id.toByteArray(Charsets.UTF_8))
            DecryptResult.Ok(plaintext, usedLegacyNoAad = false)
        } catch (aadError: AEADBadTagException) {
            // TODO: remove legacy no-AAD fallback once existing stored tokens are migrated.
            try {
                val plaintext = decryptWithKey(key, blob, aad = null)
                DecryptResult.Ok(plaintext, usedLegacyNoAad = true)
            } catch (legacyError: Exception) {
                if (isUnrecoverableCiphertextError(legacyError)) {
                    if (isUnrecoverableKeyError(legacyError)) {
                        runCatching { replaceSecretKey() }
                    }
                    Log.w(TAG, "Dropping an undecryptable widget token: ${aadError.message}")
                    if (dropOnUnrecoverable) setToken(context, id, null)
                    DecryptResult.Missing
                } else {
                    Log.w(TAG, "Transient error decrypting widget token: ${legacyError.message}")
                    DecryptResult.TransientFailure
                }
            }
        } catch (e: Exception) {
            if (isUnrecoverableCiphertextError(e)) {
                if (isUnrecoverableKeyError(e)) {
                    // Android Keystore typically throws KeyPermanentlyInvalidatedException
                    // from Cipher.init() rather than KeyStore.getEntry().
                    runCatching { replaceSecretKey() }
                }
                Log.w(TAG, "Dropping an undecryptable widget token: ${e.message}")
                if (dropOnUnrecoverable) setToken(context, id, null)
                DecryptResult.Missing
            } else {
                Log.w(TAG, "Transient error decrypting widget token: ${e.message}")
                DecryptResult.TransientFailure
            }
        }
    }

    private fun decryptWithKey(key: SecretKey, blob: ByteArray, aad: ByteArray?): String {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(
            Cipher.DECRYPT_MODE,
            key,
            GCMParameterSpec(TAG_BITS, blob, 0, IV_BYTES),
        )
        if (aad != null) cipher.updateAAD(aad)
        return String(cipher.doFinal(blob, IV_BYTES, blob.size - IV_BYTES), Charsets.UTF_8)
    }

    private fun decryptToken(context: Context, id: String): DecodedToken? =
        when (val result = decryptRaw(context, id, dropOnUnrecoverable = true)) {
            is DecryptResult.Ok -> decodeTokenPlaintext(result.plaintext)
            DecryptResult.Missing, DecryptResult.TransientFailure -> null
        }

    fun token(context: Context, id: String, expectedAddr: String? = null): String? =
        synchronized(publishLock) {
            val expected = (expectedAddr ?: server(context, id)?.addr)
                ?.let { normalizeAddr(it) }
                ?.takeIf { it.isNotEmpty() }
                ?: return@synchronized null
            val decoded = decryptToken(context, id) ?: return@synchronized null
            val boundAddr = decoded.primaryAddr
            if (boundAddr != null) {
                return@synchronized if (boundAddr == expected) decoded.token else null
            }
            // Legacy pre-envelope token: require the current persisted server row
            // to still point at [expected].
            val current = server(context, id) ?: return@synchronized null
            if (normalizeAddr(current.addr) == expected) decoded.token else null
        }

    internal sealed interface TokenLookup {
        data class Found(val token: String) : TokenLookup
        data object Missing : TokenLookup
        data object TransientUnavailable : TokenLookup
        data class PolicyChanged(val plaintextDisabled: Boolean) : TokenLookup
    }

    internal fun hasMatchingTransportPolicy(
        committedAllowInsecure: Boolean,
        committedCertSha256: String?,
        expectedAllowInsecure: Boolean,
        expectedCertSha256: String?,
    ): Boolean {
        val normCommittedPin = committedCertSha256?.let { WidgetApi.normalizePin(it) }?.takeIf { it.isNotEmpty() }
        val normExpectedPin = expectedCertSha256?.let { WidgetApi.normalizePin(it) }?.takeIf { it.isNotEmpty() }
        return committedAllowInsecure == expectedAllowInsecure && normCommittedPin == normExpectedPin
    }

    internal fun authorizeRequestToken(
        committedPrimary: String?,
        committedFallback: String?,
        expectedPrimary: String,
        targetBase: String,
        decodedPrimary: String?,
        decodedFallback: String?,
        token: String,
    ): String? {
        if (committedPrimary == null) return null
        val normCommittedPrimary = normalizeAddr(committedPrimary)
        val normCommittedFallback = committedFallback?.let { normalizeAddr(it) }?.takeIf { it.isNotEmpty() }
        val normExpected = normalizeAddr(expectedPrimary)
        val normTarget = normalizeAddr(targetBase)
        if (normExpected.isEmpty() || normTarget.isEmpty()) return null
        if (normCommittedPrimary != normExpected) return null
        val rowAllowsTarget = normTarget == normCommittedPrimary ||
            (normCommittedFallback != null && normTarget == normCommittedFallback)
        if (!rowAllowsTarget) return null
        if (decodedPrimary != null) {
            val normBoundPrimary = normalizeAddr(decodedPrimary)
            val normBoundFallback = decodedFallback?.let { normalizeAddr(it) }?.takeIf { it.isNotEmpty() }
            if (normBoundPrimary != normCommittedPrimary) return null
            val bindingAllowsTarget = normTarget == normBoundPrimary ||
                (normBoundFallback != null && normTarget == normBoundFallback)
            if (!bindingAllowsTarget) return null
        }
        return token
    }

    /**
     * Returns the stored token for [id] only when both the committed server row
     * (including transport policy) and the token binding agree with the request.
     */
    internal fun tokenForRequestResult(
        context: Context,
        id: String,
        requestBase: String,
        primaryAddr: String,
        expectedAllowInsecure: Boolean,
        expectedCertSha256: String?,
    ): TokenLookup = synchronized(publishLock) {
        val current = server(context, id) ?: return@synchronized TokenLookup.Missing
        if (!hasMatchingTransportPolicy(
                committedAllowInsecure = current.allowInsecure,
                committedCertSha256 = current.certSha256,
                expectedAllowInsecure = expectedAllowInsecure,
                expectedCertSha256 = expectedCertSha256,
            )
        ) {
            return@synchronized TokenLookup.PolicyChanged(
                plaintextDisabled = expectedAllowInsecure && !current.allowInsecure,
            )
        }
        val raw = decryptRaw(context, id, dropOnUnrecoverable = true)
        val ok = when (raw) {
            DecryptResult.Missing -> return@synchronized TokenLookup.Missing
            DecryptResult.TransientFailure -> return@synchronized TokenLookup.TransientUnavailable
            is DecryptResult.Ok -> raw
        }
        val decoded = decodeTokenPlaintext(ok.plaintext) ?: return@synchronized TokenLookup.Missing
        val authorized = authorizeRequestToken(
            committedPrimary = current.addr,
            committedFallback = current.fallbackAddr,
            expectedPrimary = primaryAddr,
            targetBase = requestBase,
            decodedPrimary = decoded.primaryAddr,
            decodedFallback = decoded.fallbackAddr,
            token = decoded.token,
        )
        if (authorized != null) TokenLookup.Found(authorized) else TokenLookup.Missing
    }

    fun tokenForRequest(
        context: Context,
        id: String,
        requestBase: String,
        primaryAddr: String,
        expectedAllowInsecure: Boolean,
        expectedCertSha256: String?,
    ): String? = when (
        val res = tokenForRequestResult(
            context,
            id,
            requestBase,
            primaryAddr,
            expectedAllowInsecure,
            expectedCertSha256,
        )
    ) {
        is TokenLookup.Found -> res.token
        TokenLookup.Missing,
        TokenLookup.TransientUnavailable,
        is TokenLookup.PolicyChanged,
            -> null
    }

    private fun encryptTokenPayload(id: String, payload: String, key: SecretKey): String {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, key)
        cipher.updateAAD(id.toByteArray(Charsets.UTF_8))
        val encrypted = cipher.doFinal(payload.toByteArray(Charsets.UTF_8))
        // The IV is generated by the cipher and must travel with the
        // ciphertext; GCM with a repeated nonce under one key is broken
        // outright, which is why it is never chosen here.
        val blob = cipher.iv + encrypted
        return Base64.encodeToString(blob, Base64.NO_WRAP)
    }

    private fun buildTokenBlob(
        id: String,
        token: String,
        boundAddr: String?,
        boundFallbackAddr: String?,
    ): String? = synchronized(tokenLock) {
        val normPrimary = boundAddr?.let { normalizeAddr(it) }?.takeIf { it.isNotEmpty() }
        val normFallback = boundFallbackAddr?.let { normalizeAddr(it) }?.takeIf { it.isNotEmpty() }
        val payload = if (normPrimary != null) {
            JSONObject()
                .put("__v", 1)
                .put("t", token)
                .put("a", normPrimary)
                .apply { normFallback?.let { put("f", it) } }
                .toString()
        } else {
            token
        }
        try {
            encryptTokenPayload(id, payload, secretKey())
        } catch (e: Exception) {
            if (!isUnrecoverableKeyError(e)) {
                Log.w(TAG, "Could not store a widget token: ${e.message}")
                return@synchronized null
            }
            try {
                // KeyPermanentlyInvalidatedException is raised by Cipher.init().
                Log.w(TAG, "Replacing invalidated widget key on write: ${e.message}")
                encryptTokenPayload(id, payload, replaceSecretKey())
            } catch (retryError: Exception) {
                Log.w(TAG, "Could not store a widget token after key replacement: ${retryError.message}")
                null
            }
        }
    }

    private fun applyTokenMutations(
        context: Context,
        upserts: Map<String, String>,
        removals: Set<String>,
        pruneStaleForLiveIds: Set<String>? = null,
    ): Boolean = synchronized(tokenLock) {
        val prefs = context.getSharedPreferences(TOKEN_PREFS, Context.MODE_PRIVATE)
        val priorTokens = committedTokenMap(context)
        val nextTokens = HashMap(priorTokens)
        if (pruneStaleForLiveIds != null) {
            nextTokens.keys.retainAll(pruneStaleForLiveIds)
        }
        for (id in removals) {
            nextTokens.remove(id)
        }
        nextTokens.putAll(upserts)
        val staleKeys = if (pruneStaleForLiveIds != null) {
            (priorTokens.keys + prefs.all.keys).filterNot { pruneStaleForLiveIds.contains(it) }
        } else {
            emptyList()
        }
        if (upserts.isEmpty() && removals.isEmpty() && staleKeys.isEmpty() && !hasUncommittedTokenFailure) {
            return@synchronized true
        }
        val editor = prefs.edit()
        if (hasUncommittedTokenFailure) {
            editor.clear()
            for ((k, v) in nextTokens) {
                editor.putString(k, v)
            }
        } else {
            for (k in staleKeys) editor.remove(k)
            for (id in removals) editor.remove(id)
            for ((id, blob) in upserts) editor.putString(id, blob)
        }
        val committed = editor.commit()
        if (committed) {
            lastCommittedTokens = nextTokens
            hasUncommittedTokenFailure = false
        } else {
            lastCommittedTokens = priorTokens
            hasUncommittedTokenFailure = true
        }
        committed
    }

    fun setToken(
        context: Context,
        id: String,
        token: String?,
        boundAddr: String? = null,
        boundFallbackAddr: String? = null,
    ): Boolean = synchronized(tokenLock) {
        if (token.isNullOrEmpty()) {
            return@synchronized applyTokenMutations(
                context,
                upserts = emptyMap(),
                removals = setOf(id),
            )
        }
        val encodedBlob = buildTokenBlob(id, token, boundAddr, boundFallbackAddr)
            ?: return@synchronized false
        applyTokenMutations(
            context,
            upserts = mapOf(id to encodedBlob),
            removals = emptySet(),
        )
    }

    /**
     * Removes the stored credential for [id] only if it still matches
     * [rejected], preventing a delayed 401 from deleting a replacement
     * token written concurrently by [publish].
     */
    fun invalidateToken(context: Context, id: String, rejected: String): Boolean =
        synchronized(publishLock) {
            if (rejected.isEmpty()) return@synchronized true
            if (!committedTokenMap(context).containsKey(id)) return@synchronized true
            val decoded = decryptToken(context, id) ?: return@synchronized true
            if (decoded.token != rejected) return@synchronized true
            setToken(context, id, null)
        }

    /**
     * Read-or-create, serialised under [tokenLock].
     *
     * Two callers racing here — a widget refresh and a publish from the app —
     * would both find no key and both generate one under the same alias. The
     * second replaces the first, and every token already encrypted under it
     * becomes undecryptable.
     */
    private fun secretKey(): SecretKey = synchronized(tokenLock) {
        val keyStore = KeyStore.getInstance(KEYSTORE).apply { load(null) }
        try {
            (keyStore.getEntry(KEY_ALIAS, null) as? KeyStore.SecretKeyEntry)?.let { return@synchronized it.secretKey }
        } catch (e: Exception) {
            if (!isUnrecoverableKeyError(e)) {
                throw e
            }
            // The alias is present and permanently unusable — a key invalidated
            // by a lock-screen change, or restored onto another device. Only
            // unrecoverable key failures warrant replacing the master key.
            Log.w(TAG, "Replacing an unusable widget key: ${e.message}")
            runCatching { keyStore.deleteEntry(KEY_ALIAS) }
        }
        generateSecretKey()
    }

    private fun replaceSecretKey(): SecretKey = synchronized(tokenLock) {
        val keyStore = KeyStore.getInstance(KEYSTORE).apply { load(null) }
        runCatching { keyStore.deleteEntry(KEY_ALIAS) }
        generateSecretKey()
    }

    private fun generateSecretKey(): SecretKey {
        val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, KEYSTORE)
        generator.init(
            KeyGenParameterSpec.Builder(
                KEY_ALIAS,
                KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
            )
                .setKeySize(256)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                // Not tied to the lock screen. A widget refreshes while the
                // device sits locked in a pocket, which is exactly when a
                // user-authentication requirement would refuse — the widget
                // would then be blank precisely when it is being looked at.
                .setUserAuthenticationRequired(false)
                .build()
        )
        return generator.generateKey()
    }

    // MARK: - The channel payload

    private sealed interface BindPreparation {
        data object NoChange : BindPreparation
        data class Rebind(val encodedBlob: String) : BindPreparation
        data object ClearNeeded : BindPreparation
        data object TransientFailure : BindPreparation
    }

    private fun prepareBoundToAddress(
        context: Context,
        id: String,
        addr: String,
        fallbackAddr: String? = null,
    ): BindPreparation = synchronized(tokenLock) {
        val normPrimary = normalizeAddr(addr)
        val normFallback = fallbackAddr?.let { normalizeAddr(it) }?.takeIf { it.isNotEmpty() }
        val result = decryptRaw(context, id, dropOnUnrecoverable = false)
        val ok = when (result) {
            DecryptResult.Missing -> return@synchronized BindPreparation.NoChange
            DecryptResult.TransientFailure -> return@synchronized BindPreparation.TransientFailure
            is DecryptResult.Ok -> result
        }
        val decoded = decodeTokenPlaintext(ok.plaintext)
            ?: return@synchronized BindPreparation.ClearNeeded
        if (decoded.primaryAddr != null) {
            if (decoded.primaryAddr != normPrimary) {
                return@synchronized BindPreparation.ClearNeeded
            }
            if (decoded.fallbackAddr == normFallback && !ok.usedLegacyNoAad) {
                return@synchronized BindPreparation.NoChange
            }
        }
        val blob = buildTokenBlob(id, decoded.token, boundAddr = normPrimary, boundFallbackAddr = normFallback)
            ?: return@synchronized BindPreparation.TransientFailure
        BindPreparation.Rebind(blob)
    }

    private fun commitServerListOnly(context: Context, servers: List<WidgetServer>): Boolean =
        synchronized(listLock) {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val priorCommitted = if (hasUncommittedListFailure) {
                lastCommittedListRaw
            } else {
                prefs.getString(KEY_SERVERS, null)
            }
            val arr = JSONArray()
            servers.forEach { arr.put(it.toJson()) }
            val encoded = arr.toString()
            val committed = prefs.edit().putString(KEY_SERVERS, encoded).commit()
            if (committed) {
                lastCommittedListRaw = encoded
                hasUncommittedListFailure = false
                WidgetApi.retainLastGood(servers.map { it.id }.toSet())
            } else {
                lastCommittedListRaw = priorCommitted
                hasUncommittedListFailure = true
            }
            committed
        }

    /**
     * Splits `WidgetSync`'s payload between the two stores: the list into
     * preferences, every token into the Keystore-backed one.
     *
     * Uses two-phase staging: encrypt and prepare token updates in memory,
     * commit the server list first, and apply all token mutations in one commit
     * afterwards. If the list commit fails, existing rows and tokens stay
     * intact; if the token commit fails, the previous list is restored.
     */
    fun publish(context: Context, payload: String): Boolean = synchronized(publishLock) {
        try {
            val root = JSONObject(payload)
            val raw = root.optJSONArray("servers") ?: JSONArray()
            val priorServers = committedServers(context)
            val priorTokens = committedTokenMap(context)
            val servers = ArrayList<WidgetServer>(raw.length())
            val stagedUpserts = HashMap<String, String>()
            val stagedRemovals = HashSet<String>()
            val preCommitBindings = HashMap<String, String>()
            var allPersisted = true
            for (i in 0 until raw.length()) {
                val entry = raw.optJSONObject(i) ?: continue
                if (entry.optBoolean("preserveStored", false)) {
                    val preserveId = entry.optStringOrNull("id")
                    if (preserveId != null) {
                        server(context, preserveId)?.let { servers.add(it) }
                    }
                    continue
                }
                val parsed = WidgetServer.fromJson(entry) ?: continue

                // Only while the entry still names the endpoint the stored
                // credential was minted against. A token is scoped to one
                // agent, so after an address change the held one is not a
                // credential to fall back on.
                val stored = server(context, parsed.id)
                val sameEndpoint = stored != null &&
                    normalizeAddr(stored.addr) == normalizeAddr(parsed.addr)

                val token = entry.optStringOrNull("token")
                val hasNewToken = token != null
                var tokenPersisted = true
                if (token != null) {
                    val newBlob = buildTokenBlob(
                        id = parsed.id,
                        token = token,
                        boundAddr = parsed.addr,
                        boundFallbackAddr = parsed.fallbackAddr,
                    )
                    if (newBlob != null) {
                        stagedUpserts[parsed.id] = newBlob
                    } else {
                        tokenPersisted = false
                        allPersisted = false
                        if (!sameEndpoint) {
                            if (stored != null) {
                                when (
                                    val prep = prepareBoundToAddress(
                                        context,
                                        parsed.id,
                                        stored.addr,
                                        stored.fallbackAddr,
                                    )
                                ) {
                                    BindPreparation.NoChange, BindPreparation.ClearNeeded -> {
                                        stagedRemovals.add(parsed.id)
                                    }
                                    is BindPreparation.Rebind -> {
                                        preCommitBindings[parsed.id] = prep.encodedBlob
                                        stagedRemovals.add(parsed.id)
                                    }
                                    BindPreparation.TransientFailure -> {
                                        servers.add(stored)
                                        continue
                                    }
                                }
                            } else if (priorTokens.containsKey(parsed.id)) {
                                stagedRemovals.add(parsed.id)
                            }
                        }
                    }
                } else if (!sameEndpoint) {
                    if (stored != null) {
                        when (
                            val prep = prepareBoundToAddress(
                                context,
                                parsed.id,
                                stored.addr,
                                stored.fallbackAddr,
                            )
                        ) {
                            BindPreparation.NoChange, BindPreparation.ClearNeeded -> {
                                stagedRemovals.add(parsed.id)
                            }
                            is BindPreparation.Rebind -> {
                                preCommitBindings[parsed.id] = prep.encodedBlob
                                stagedRemovals.add(parsed.id)
                            }
                            BindPreparation.TransientFailure -> {
                                allPersisted = false
                                servers.add(stored)
                                continue
                            }
                        }
                    } else if (priorTokens.containsKey(parsed.id)) {
                        stagedRemovals.add(parsed.id)
                    }
                } else {
                    when (
                        val prep = prepareBoundToAddress(
                            context,
                            parsed.id,
                            parsed.addr,
                            parsed.fallbackAddr,
                        )
                    ) {
                        BindPreparation.NoChange -> Unit
                        is BindPreparation.Rebind -> stagedUpserts[parsed.id] = prep.encodedBlob
                        BindPreparation.ClearNeeded -> stagedRemovals.add(parsed.id)
                        BindPreparation.TransientFailure -> {
                            allPersisted = false
                            servers.add(stored)
                            continue
                        }
                    }
                }

                val expiresAt = entry.optLong("expiresAt", 0L)
                val metadata = resolvePublishMetadata(
                    hasNewToken = hasNewToken,
                    newTokenPersisted = tokenPersisted,
                    newExpiresAt = expiresAt,
                    newNodeId = parsed.nodeId,
                    newClientId = parsed.tokenClientId,
                    sameEndpoint = sameEndpoint,
                    stored = stored,
                )
                servers.add(
                    parsed.copy(
                        tokenExpiresAt = metadata.tokenExpiresAt,
                        nodeId = metadata.nodeId,
                        tokenClientId = metadata.tokenClientId,
                    )
                )
            }

            // Lock legacy unbound tokens to their old address before exposing a
            // changed endpoint row; a failure leaves the row and token intact.
            if (preCommitBindings.isNotEmpty()) {
                val bound = applyTokenMutations(
                    context,
                    upserts = preCommitBindings,
                    removals = emptySet(),
                )
                if (!bound) {
                    return@synchronized false
                }
            }

            if (!commitServerListOnly(context, servers)) {
                return@synchronized false
            }

            val live = servers.map { it.id }.toSet()
            val tokensCommitted = applyTokenMutations(
                context,
                upserts = stagedUpserts,
                removals = stagedRemovals,
                pruneStaleForLiveIds = live,
            )
            if (!tokensCommitted) {
                // Roll back the list so rows and credentials stay aligned.
                commitServerListOnly(context, priorServers)
                return@synchronized false
            }
            allPersisted
        } catch (e: Exception) {
            Log.e(TAG, "Could not publish the widget server list: ${e.message}", e)
            false
        }
    }

    /**
     * What is actually held, as JSON — never the tokens themselves.
     *
     * The token store is consulted per server rather than trusting the stored
     * `tokenExpiresAt`, because the two can disagree: a Keystore key can be
     * lost while the preferences survive, and a renewal decision made from a
     * deadline whose credential no longer decrypts would skip that server for
     * as long as the deadline says it is fine.
     */
    fun tokenState(context: Context): String = synchronized(publishLock) {
        val arr = JSONArray()
        for (server in committedServers(context)) {
            if (token(context, server.id, expectedAddr = server.addr) == null) continue
            arr.put(
                JSONObject()
                    .put("id", server.id)
                    .put("endpoint", server.addr)
                    .put("expiresAt", server.tokenExpiresAt)
                    .apply { server.nodeId?.let { put("nodeId", it) } }
                    .apply { server.tokenClientId?.let { put("clientId", it) } }
            )
        }
        arr.toString()
    }
}
