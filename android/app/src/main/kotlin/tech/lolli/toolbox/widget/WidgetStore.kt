package tech.lolli.toolbox.widget

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import android.util.Log
import org.json.JSONArray
import org.json.JSONObject
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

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

    @Volatile
    private var hasUncommittedListFailure = false

    @Volatile
    private var lastCommittedListRaw: String? = null

    @Volatile
    private var hasUncommittedTokenFailure = false

    @Volatile
    private var lastCommittedTokens: Map<String, String> = emptyMap()

    private fun normalizeAddr(raw: String): String {
        val trimmed = raw.trim()
        return if (trimmed.endsWith("/")) trimmed.dropLast(1) else trimmed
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

    @Synchronized
    private fun committedServers(context: Context): List<WidgetServer> {
        val raw = if (hasUncommittedListFailure) {
            lastCommittedListRaw
        } else {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .getString(KEY_SERVERS, null)
        }
        return decodeServersJson(raw)
    }

    @Synchronized
    private fun committedTokenMap(context: Context): Map<String, String> {
        if (hasUncommittedTokenFailure) {
            return lastCommittedTokens
        }
        val all = context.getSharedPreferences(TOKEN_PREFS, Context.MODE_PRIVATE).all
        val out = HashMap<String, String>(all.size)
        for ((k, v) in all) {
            if (v is String) out[k] = v
        }
        return out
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

        companion object {
            fun fromJson(o: JSONObject): WidgetServer? {
                val id = o.optString("id").takeIf { it.isNotEmpty() } ?: return null
                val addr = o.optString("addr").takeIf { it.isNotEmpty() } ?: return null
                val directNodeId = o.optString("nodeId").takeIf { it.isNotEmpty() }
                val endpointNodeId = directNodeId ?: o.optJSONArray("endpoints")
                    ?.optJSONObject(0)
                    ?.optString("nodeId")
                    ?.takeIf { it.isNotEmpty() }
                return WidgetServer(
                    id = id,
                    name = o.optString("name").takeIf { it.isNotEmpty() } ?: addr,
                    addr = addr,
                    fallbackAddr = o.optString("fallbackAddr").takeIf { it.isNotEmpty() },
                    // An entry from before the pin carries `ignoreCert`, which
                    // is not read: it accepted any certificate unseen.
                    certSha256 = o.optString("certSha256").takeIf { it.isNotEmpty() },
                    allowInsecure = o.optBoolean("allowInsecure", false),
                    tokenExpiresAt = o.optLong("tokenExpiresAt", 0L),
                    nodeId = endpointNodeId,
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

    @Synchronized
    private fun setServersWithResult(
        context: Context,
        servers: List<WidgetServer>,
    ): Pair<Boolean, Boolean> {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val priorCommitted = if (hasUncommittedListFailure) {
            lastCommittedListRaw
        } else {
            prefs.getString(KEY_SERVERS, null)
        }
        val arr = JSONArray()
        servers.forEach { arr.put(it.toJson()) }
        val encoded = arr.toString()
        val savedList = prefs
            .edit()
            .putString(KEY_SERVERS, encoded)
            .commit()
        if (savedList) {
            lastCommittedListRaw = encoded
            hasUncommittedListFailure = false
        } else {
            // SharedPreferencesImpl updates its in-memory map even when the
            // disk write returns false; retain the last disk-committed list so
            // readback via `servers()` / `tokenState()` never confirms an
            // uncommitted metadata write, and skip stale-token pruning while
            // the committed list still references prior servers.
            lastCommittedListRaw = priorCommitted
            hasUncommittedListFailure = true
            return Pair(false, false)
        }

        val live = servers.map { it.id }.toSet()
        val tokenPrefs = context.getSharedPreferences(TOKEN_PREFS, Context.MODE_PRIVATE)
        val priorTokens = committedTokenMap(context)
        val stale = (priorTokens.keys + tokenPrefs.all.keys).filterNot { live.contains(it) }.distinct()
        var cleanedStale = true
        if (stale.isNotEmpty()) {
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
            cleanedStale = editor.commit()
            if (cleanedStale) {
                lastCommittedTokens = priorTokens.filterKeys { live.contains(it) }
                hasUncommittedTokenFailure = false
            } else {
                lastCommittedTokens = priorTokens
                hasUncommittedTokenFailure = true
            }
        }
        return Pair(true, cleanedStale)
    }

    // MARK: - Tokens

    fun token(context: Context, id: String, expectedAddr: String? = null): String? {
        val addr = expectedAddr ?: server(context, id)?.addr
        val stored = committedTokenMap(context)[id] ?: return null
        return try {
            val blob = Base64.decode(stored, Base64.NO_WRAP)
            if (blob.size <= IV_BYTES) return null
            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
            cipher.init(
                Cipher.DECRYPT_MODE,
                secretKey(),
                GCMParameterSpec(TAG_BITS, blob, 0, IV_BYTES),
            )
            val plaintext = String(cipher.doFinal(blob, IV_BYTES, blob.size - IV_BYTES), Charsets.UTF_8)
            if (plaintext.startsWith("{")) {
                val obj = runCatching { JSONObject(plaintext) }.getOrNull()
                if (obj != null && obj.optInt("__v", 0) == 1) {
                    val tok = obj.optString("t")
                    val boundAddr = obj.optString("a")
                    if (tok.isEmpty()) return null
                    if (boundAddr.isNotEmpty()) {
                        val expected = addr?.let { normalizeAddr(it) } ?: return null
                        if (normalizeAddr(boundAddr) != expected) return null
                    }
                    return tok
                }
            }
            plaintext
        } catch (e: Exception) {
            // A key the Keystore no longer has — a restore onto another device,
            // or a lock-screen change that invalidated it. The ciphertext is
            // unreadable for good, so drop it and let the app publish again
            // rather than keep answering with something that cannot be decrypted.
            Log.w(TAG, "Dropping an undecryptable widget token: ${e.message}")
            setToken(context, id, null)
            null
        }
    }

    @Synchronized
    fun setToken(context: Context, id: String, token: String?, boundAddr: String? = null): Boolean {
        val prefs = context.getSharedPreferences(TOKEN_PREFS, Context.MODE_PRIVATE)
        val priorTokens = committedTokenMap(context)
        val nextTokens = HashMap(priorTokens)
        if (token.isNullOrEmpty()) {
            nextTokens.remove(id)
        } else {
            val encodedBlob = try {
                val payload = if (!boundAddr.isNullOrBlank()) {
                    JSONObject()
                        .put("__v", 1)
                        .put("t", token)
                        .put("a", normalizeAddr(boundAddr))
                        .toString()
                } else {
                    token
                }
                val cipher = Cipher.getInstance("AES/GCM/NoPadding")
                cipher.init(Cipher.ENCRYPT_MODE, secretKey())
                val encrypted = cipher.doFinal(payload.toByteArray(Charsets.UTF_8))
                // The IV is generated by the cipher and must travel with the
                // ciphertext; GCM with a repeated nonce under one key is broken
                // outright, which is why it is never chosen here.
                val blob = cipher.iv + encrypted
                Base64.encodeToString(blob, Base64.NO_WRAP)
            } catch (e: Exception) {
                // Preserve the previous stored credential when replacement fails so
                // the widget stays working and Dart does not revoke the old token.
                Log.w(TAG, "Could not store a widget token: ${e.message}")
                return false
            }
            nextTokens[id] = encodedBlob
        }
        val editor = prefs.edit()
        if (hasUncommittedTokenFailure) {
            editor.clear()
            for ((k, v) in nextTokens) {
                editor.putString(k, v)
            }
        } else if (token.isNullOrEmpty()) {
            editor.remove(id)
        } else {
            editor.putString(id, nextTokens[id])
        }
        val committed = editor.commit()
        if (committed) {
            lastCommittedTokens = nextTokens
            hasUncommittedTokenFailure = false
        } else {
            lastCommittedTokens = priorTokens
            hasUncommittedTokenFailure = true
        }
        return committed
    }

    /**
     * Read-or-create, serialised.
     *
     * Two callers racing here — a widget refresh and a publish from the app —
     * would both find no key and both generate one under the same alias. The
     * second replaces the first, and every token already encrypted under it
     * becomes undecryptable.
     */
    @Synchronized
    private fun secretKey(): SecretKey {
        val keyStore = KeyStore.getInstance(KEYSTORE).apply { load(null) }
        try {
            (keyStore.getEntry(KEY_ALIAS, null) as? KeyStore.SecretKeyEntry)?.let { return it.secretKey }
        } catch (e: Exception) {
            // The alias is present and unusable — a key invalidated by a
            // lock-screen change, or one restored onto a device whose Keystore
            // never held its private half. Asking again answers the same way,
            // so without replacing it every token this store is ever asked to
            // keep fails to encrypt, for the life of the install: the widget
            // never holds a credential again and nothing says why. Dropping it
            // costs nothing that is not already lost — whatever it encrypted
            // cannot be read either, and the app publishes a fresh token.
            Log.w(TAG, "Replacing an unusable widget key: ${e.message}")
            runCatching { keyStore.deleteEntry(KEY_ALIAS) }
        }

        val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, KEYSTORE)
        generator.init(
            KeyGenParameterSpec.Builder(
                KEY_ALIAS,
                KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
            )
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

    /**
     * Ensures any existing stored credential for [id] is bound to [addr] in a
     * v1 envelope so a subsequent address change cannot inherit an unbound
     * pre-envelope token if deferred clearing fails. Returns true if no token
     * exists, the token is already bound, or binding succeeded.
     */
    @Synchronized
    private fun ensureBoundToAddress(context: Context, id: String, addr: String): Boolean {
        val stored = committedTokenMap(context)[id] ?: return true
        val rawPlaintext = try {
            val blob = Base64.decode(stored, Base64.NO_WRAP)
            if (blob.size <= IV_BYTES) return true
            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
            cipher.init(
                Cipher.DECRYPT_MODE,
                secretKey(),
                GCMParameterSpec(TAG_BITS, blob, 0, IV_BYTES),
            )
            String(cipher.doFinal(blob, IV_BYTES, blob.size - IV_BYTES), Charsets.UTF_8)
        } catch (e: Exception) {
            Log.w(TAG, "Could not inspect widget token for address binding: ${e.message}")
            return false
        }
        if (rawPlaintext.startsWith("{")) {
            val obj = runCatching { JSONObject(rawPlaintext) }.getOrNull()
            if (obj != null && obj.optInt("__v", 0) == 1 && obj.optString("a").isNotEmpty()) {
                return true
            }
        }
        if (rawPlaintext.isEmpty()) return true
        return setToken(context, id, rawPlaintext, boundAddr = addr)
    }

    /**
     * Splits `WidgetSync`'s payload between the two stores: the list into
     * preferences, every token into the Keystore-backed one.
     *
     * An entry with no `token` keeps whatever is already stored for it. The app
     * publishes the full list on every change, and an agent that happened to be
     * unreachable when it did so must not cost the widget a working credential.
     */
    fun publish(context: Context, payload: String): Boolean {
        return try {
            val root = JSONObject(payload)
            val raw = root.optJSONArray("servers") ?: JSONArray()
            val servers = ArrayList<WidgetServer>(raw.length())
            val deferredClearIds = ArrayList<String>()
            var allPersisted = true
            for (i in 0 until raw.length()) {
                val entry = raw.optJSONObject(i) ?: continue
                if (entry.optBoolean("preserveStored", false)) {
                    val preserveId = entry.optString("id")
                    if (preserveId.isNotEmpty()) {
                        server(context, preserveId)?.let { servers.add(it) }
                    }
                    continue
                }
                val parsed = WidgetServer.fromJson(entry) ?: continue

                // Only while the entry still names the endpoint the stored
                // credential was minted against. A token is scoped to one
                // agent, so after an address change the held one is not a
                // credential to fall back on — it is a secret sent to whatever
                // now answers at the new address, and an `expiresAt` inherited
                // beside it reports a working credential, so nothing ever asks
                // for a real one. Matches `AppDelegate.swift`'s `sameEndpoint`.
                val stored = server(context, parsed.id)
                val sameEndpoint = stored?.addr == parsed.addr

                val token = entry.optString("token")
                var tokenPersisted = true
                if (token.isNotEmpty()) {
                    tokenPersisted = setToken(
                        context,
                        parsed.id,
                        token,
                        boundAddr = parsed.addr,
                    )
                    if (!tokenPersisted) {
                        allPersisted = false
                        // Defer clearing the old endpoint's token until the new
                        // list commits so a failed list commit preserves the
                        // old working credential; ensure any legacy unbound
                        // token is bound to `stored.addr` first so the new
                        // address can never read it even if clearing later fails.
                        if (!sameEndpoint) {
                            if (stored != null) {
                                if (ensureBoundToAddress(context, parsed.id, stored.addr)) {
                                    deferredClearIds.add(parsed.id)
                                } else if (!setToken(context, parsed.id, null)) {
                                    servers.add(stored)
                                    continue
                                }
                            } else if (committedTokenMap(context).containsKey(parsed.id)) {
                                if (!setToken(context, parsed.id, null)) {
                                    continue
                                }
                            }
                        }
                    }
                } else if (!sameEndpoint) {
                    if (stored != null) {
                        if (ensureBoundToAddress(context, parsed.id, stored.addr)) {
                            deferredClearIds.add(parsed.id)
                        } else if (!setToken(context, parsed.id, null)) {
                            allPersisted = false
                            servers.add(stored)
                            continue
                        }
                    } else if (committedTokenMap(context).containsKey(parsed.id)) {
                        if (!setToken(context, parsed.id, null)) {
                            allPersisted = false
                            continue
                        }
                    }
                }

                val expiresAt = entry.optLong("expiresAt", 0L)
                val persistedNodeId = if (token.isNotEmpty() && tokenPersisted) {
                    parsed.nodeId
                } else if (sameEndpoint) {
                    stored?.nodeId
                } else {
                    null
                }
                servers.add(
                    parsed.copy(
                        tokenExpiresAt = if (tokenPersisted && expiresAt > 0) {
                            expiresAt
                        } else if (sameEndpoint) {
                            stored?.tokenExpiresAt ?: 0L
                        } else {
                            0L
                        },
                        nodeId = persistedNodeId,
                    )
                )
            }
            val (listCommitted, staleCleaned) = setServersWithResult(context, servers)
            if (!listCommitted) {
                return false
            }
            if (!staleCleaned) {
                allPersisted = false
            }
            for (clearId in deferredClearIds) {
                if (!setToken(context, clearId, null)) {
                    allPersisted = false
                }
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
    fun tokenState(context: Context): String {
        val arr = JSONArray()
        for (server in committedServers(context)) {
            if (token(context, server.id, expectedAddr = server.addr) == null) continue
            arr.put(
                JSONObject()
                    .put("id", server.id)
                    .put("endpoint", server.addr)
                    .put("expiresAt", server.tokenExpiresAt)
                    .apply { server.nodeId?.let { put("nodeId", it) } }
            )
        }
        return arr.toString()
    }
}
