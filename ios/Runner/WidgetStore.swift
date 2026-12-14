//
//  WidgetStore.swift
//  Runner / StatusWidget
//
//  Where the home-screen widgets find the server list and the credential to
//  fetch it with.
//
//  Two containers, for the same reason `WatchStore` uses two:
//
//  - The App Group holds the list — name, address, certificate handling. Not
//    secret, and the widget extension has to be able to read it before the
//    user has picked anything, since it *is* what they pick from.
//  - The Keychain holds the scoped token. `UserDefaults` is a plist on disk;
//    a read-only bearer credential is still a credential.
//
//  Reaching the Keychain from both processes needs the shared access group in
//  `keychain-access-groups` — the default group is per-target, so a token the
//  app wrote would be invisible to the extension and it would silently fetch
//  nothing.
//

import CryptoKit
import Foundation
import Security

enum WidgetKeys {
    /// `[WidgetServer]`, JSON. Never contains a token.
    static let servers = "widget_servers"
    /// `[String: WidgetSnapshot]` keyed by server id, JSON. Written by
    /// whichever process last fetched, read when a fetch fails or has not
    /// happened yet.
    static let snapshots = "widget_snapshots"
}

/// One server a widget may be pointed at.
///
/// `Codable` and deliberately flat: this is decoded by an extension that gets
/// a few seconds to draw, and by an `EntityQuery` that runs while the user is
/// looking at a configuration sheet.
struct WidgetServer: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    /// Base address of the agent, no trailing slash.
    let addr: String
    /// The same agent at another address, dialled when `addr` cannot be
    /// connected to (`MonitorHttpCredential.fallbackAddr`).
    let fallbackAddr: String?
    /// The certificate accepted for this agent in the app; see `certPinAccepts`.
    let certSha256: String?
    /// Whether this server was opted in to plaintext HTTP in the app.
    ///
    /// Carried rather than inferred from the scheme, because the question is
    /// not "is this http" but "did its owner agree to send a bearer token over
    /// it". `MonitorHttpCredential.allowInsecure` is where that was answered.
    let allowInsecure: Bool
    /// When the stored token lapses, seconds since epoch. Zero means there is
    /// no token — the app could not reach the agent when it last published.
    let tokenExpiresAt: Int
    /// Monitor route node ID whose endpoint-scoped token (`widget2:` / `widget3:`)
    /// is currently stored in Keychain, or nil for legacy `widget:<serverId>`.
    let nodeId: String?
    /// Non-secret agent `client_id` (`widget3:<hash>`, etc.) that issued the
    /// stored token, or nil when written by an older publisher build.
    let tokenClientId: String?

    var hasToken: Bool { tokenExpiresAt > 0 }
}

/// The last successful reading of one server, in the shape the widgets render.
///
/// Percentages are optional so a source that could not report one shows as no
/// data rather than as a convincing 0%. The same rule `WatchSnapshot` follows,
/// and the two are separate types on purpose: they live on different devices
/// and are versioned by different app releases.
struct WidgetSnapshot: Codable, Hashable {
    let serverId: String
    let name: String
    let updatedAt: Date

    let cpu: Double?
    let mem: Double?
    let disk: Double?

    let memText: String
    let diskText: String
    let netText: String
    let uptime: String?

    /// Oldest first, all sharing an index. Empty for an agent that has stored
    /// no history yet.
    let cpuSeries: [Double]
    let memSeries: [Double]
    let diskSeries: [Double]
    let netRxSeries: [Double]
    let netTxSeries: [Double]

    /// Bounds what goes into the App Group. A large widget draws about a
    /// hundred points across; the container is shared with the app and with
    /// every other widget's snapshot.
    static let maxSeriesPoints = 120

    static func placeholder(name: String) -> WidgetSnapshot {
        WidgetSnapshot(
            serverId: "", name: name, updatedAt: Date(),
            cpu: nil, mem: nil, disk: nil,
            memText: "-", diskText: "-", netText: "-", uptime: nil,
            cpuSeries: [], memSeries: [], diskSeries: [],
            netRxSeries: [], netTxSeries: []
        )
    }
}

enum WidgetStore {
    /// Falls back to `.standard` so a build whose App Group entitlement is
    /// missing still works within one process — the app keeps its list, only
    /// the extension goes blank. Losing the list entirely would be worse.
    private static var defaults: UserDefaults {
        UserDefaults(suiteName: groupId) ?? .standard
    }

    /// The App Group both processes share.
    ///
    /// iOS names it outright (`appGroupId`). On macOS the team-prefixed form
    /// (`TEAMID.com.lollipopkit.toolbox`) is the one an app can be signed for
    /// without a profile that registers the group, which a `group.` name needs;
    /// the unsandboxed app and its sandboxed extension both carry it. The
    /// prefix is only knowable at run time, so it is read from Info.plist
    /// (`TeamIdentifierPrefix`, falling back to `AppIdentifierPrefix`).
    private static var groupId: String? {
#if os(macOS)
        guard let prefix = plistPrefix(forKey: "TeamIdentifierPrefix") ?? appIdentifierPrefix else {
            return nil
        }
        return "\(prefix)com.lollipopkit.toolbox"
#else
        return appGroupId
#endif
    }

    /// Reads a signing prefix Xcode substituted into this bundle's Info.plist
    /// — `"TEAMID."` — or nil when it is empty (e.g. ad-hoc builds without a
    /// team), malformed, or still an unexpanded `$(...)` macro.
    private static func plistPrefix(forKey key: String) -> String? {
        guard let prefix = Bundle.main.object(forInfoDictionaryKey: key) as? String,
              prefix.count > 1,
              prefix.hasSuffix("."),
              !prefix.hasPrefix("$(")
        else { return nil }
        return prefix
    }

    /// `$(AppIdentifierPrefix)` as Xcode substituted it into this bundle's
    /// Info.plist — "TEAMID." — or nil when empty or unexpanded.
    private static var appIdentifierPrefix: String? {
        plistPrefix(forKey: "AppIdentifierPrefix")
    }

    private static let keychainService = "tech.lolli.toolbox.widget.monitor.token"

    /// Named explicitly on every query rather than left to the default.
    ///
    /// The default is the *first* entry of `keychain-access-groups`, and that
    /// slot belongs to the app's own group — the database encryption key goes
    /// through `flutter_secure_storage`, which names no group, and it must not
    /// start landing somewhere an extension can read it. So this is the second
    /// entry in both entitlement files, and nothing reaches it without asking.
    ///
    /// `$(AppIdentifierPrefix)` is substituted by Xcode at build time, so the
    /// team id is only knowable at runtime; the Info.plist key carries it
    /// across. Nil means the lookup failed, and every query then falls back to
    /// the default group — where the app's own writes would still be found,
    /// but the extension's would not, which is a widget that reads nothing
    /// rather than one that reads the wrong thing.
    private static var accessGroup: String? {
        guard let prefix = appIdentifierPrefix else { return nil }
        return "\(prefix)com.lollipopkit.toolbox.widgets"
    }

    // MARK: - Servers

    static func servers() -> [WidgetServer] {
        guard let data = defaults.data(forKey: WidgetKeys.servers) else { return [] }
        return (try? JSONDecoder().decode([WidgetServer].self, from: data)) ?? []
    }

    static func server(id: String) -> WidgetServer? {
        servers().first { $0.id == id }
    }

    /// Result of replacing the persisted widget server list and pruning stale
    /// Keychain credentials.
    struct SetServersResult {
        /// Whether the updated server list itself was persisted to `UserDefaults`.
        let listSaved: Bool
        /// Whether every stale Keychain credential for removed servers was deleted.
        let staleCleaned: Bool

        var allOk: Bool { listSaved && staleCleaned }
    }

    /// Replaces the whole list, and drops anything left behind by a server
    /// that is no longer in it.
    ///
    /// A full replacement rather than a merge because the app publishes the
    /// whole set every time: a server deleted there must not keep a live
    /// credential here, and a merge has no way to notice it is gone. The
    /// updated server list stays persisted even if stale-credential cleanup
    /// fails, while returning both statuses so callers can distinguish list
    /// persistence from local Keychain cleanup failure.
    @discardableResult
    static func setServersWithResult(_ servers: [WidgetServer]) -> SetServersResult {
        guard let data = try? JSONEncoder().encode(servers) else {
            return SetServersResult(listSaved: false, staleCleaned: false)
        }
        defaults.set(data, forKey: WidgetKeys.servers)

        let live = Set(servers.map(\.id))
        for id in snapshots().keys where !live.contains(id) {
            removeSnapshot(id: id)
        }
        var cleanupOk = true
        if let accounts = tokenAccounts() {
            for id in accounts where !live.contains(id) {
                if !setToken(nil, for: id) {
                    cleanupOk = false
                }
            }
        } else {
            cleanupOk = false
        }
        return SetServersResult(listSaved: true, staleCleaned: cleanupOk)
    }

    @discardableResult
    static func setServers(_ servers: [WidgetServer]) -> Bool {
        setServersWithResult(servers).allOk
    }

    // MARK: - Snapshots

    static func snapshots() -> [String: WidgetSnapshot] {
        guard let data = defaults.data(forKey: WidgetKeys.snapshots) else { return [:] }
        return (try? JSONDecoder().decode([String: WidgetSnapshot].self, from: data)) ?? [:]
    }

    static func snapshot(id: String) -> WidgetSnapshot? { snapshots()[id] }

    static func setSnapshot(_ snapshot: WidgetSnapshot) {
        var all = snapshots()
        all[snapshot.serverId] = snapshot
        writeSnapshots(all)
    }

    static func removeSnapshot(id: String) {
        var all = snapshots()
        guard all.removeValue(forKey: id) != nil else { return }
        writeSnapshots(all)
    }

    private static func writeSnapshots(_ all: [String: WidgetSnapshot]) {
        guard let data = try? JSONEncoder().encode(all) else { return }
        defaults.set(data, forKey: WidgetKeys.snapshots)
    }

    // MARK: - Tokens

    private static let tokenProcessLock = NSLock()

    /// Serializes Keychain credential writes and conditional invalidations
    /// across threads and across the app and widget extension processes via a
    /// short-lived `flock` inside the shared App Group container.
    ///
    /// Passes `true` to [body] when cross-process mutual exclusion is in
    /// effect (or unneeded because this build has no shared App Group), and
    /// `false` if acquiring the App Group lock failed.
    private static func withTokenLock<T>(_ body: (Bool) -> T) -> T {
        tokenProcessLock.lock()
        defer { tokenProcessLock.unlock() }
        guard let groupId else {
            return body(true)
        }
        guard let container = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: groupId
        ) else {
            return body(false)
        }
        try? FileManager.default.createDirectory(
            at: container,
            withIntermediateDirectories: true
        )
        let lockURL = container.appendingPathComponent("widget_token.lock")
        let fd = open(lockURL.path, O_CREAT | O_RDWR | O_CLOEXEC | O_NOFOLLOW, 0o600)
        guard fd >= 0 else { return body(false) }
        defer { close(fd) }
        var locked = false
        while true {
            if flock(fd, LOCK_EX) == 0 {
                locked = true
                break
            }
            if errno != EINTR { break }
        }
        defer {
            if locked { flock(fd, LOCK_UN) }
        }
        return body(locked)
    }

    private static func tokenTag(_ token: String) -> Data {
        Data(SHA256.hash(data: Data(token.utf8)))
    }

    static func normalizeEndpoint(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.hasSuffix("/") ? String(trimmed.dropLast()) : trimmed
    }

    /// Keychain value envelope binding a bearer token to the primary (and
    /// optional fallback) agent address it was issued for so an in-flight
    /// widget refresh cannot send a replacement token to an older address.
    private struct StoredTokenEnvelope: Codable {
        let v: Int
        let t: String
        let a: String
        let f: String?
    }

    private struct DecodedToken {
        let token: String
        let primaryAddr: String?
        let fallbackAddr: String?
    }

    private static func decodeStoredToken(_ data: Data) -> DecodedToken? {
        if let first = data.first, first == UInt8(ascii: "{"),
           let env = try? JSONDecoder().decode(StoredTokenEnvelope.self, from: data),
           env.v == 1,
           !env.t.isEmpty,
           !env.a.isEmpty
        {
            return DecodedToken(
                token: env.t,
                primaryAddr: normalizeEndpoint(env.a),
                fallbackAddr: env.f.map(normalizeEndpoint).flatMap { $0.isEmpty ? nil : $0 }
            )
        }
        guard let raw = String(data: data, encoding: .utf8), !raw.isEmpty else {
            return nil
        }
        return DecodedToken(token: raw, primaryAddr: nil, fallbackAddr: nil)
    }

    private static func encodeStoredToken(
        _ token: String,
        endpoint: String?,
        fallbackEndpoint: String?
    ) -> Data? {
        let normPrimary = endpoint.map(normalizeEndpoint) ?? ""
        if !normPrimary.isEmpty {
            let normFallback = fallbackEndpoint.map(normalizeEndpoint).flatMap { $0.isEmpty ? nil : $0 }
            let env = StoredTokenEnvelope(
                v: 1,
                t: token,
                a: normPrimary,
                f: normFallback
            )
            return try? JSONEncoder().encode(env)
        }
        return token.data(using: .utf8)
    }

    private static func rawDecodedToken(for id: String) -> DecodedToken? {
        var query = baseQuery(id)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data
        else { return nil }
        return decodeStoredToken(data)
    }

    private static func baseQuery(_ id: String) -> [String: Any] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: id,
        ]
        if let accessGroup { query[kSecAttrAccessGroup as String] = accessGroup }
        useDataProtectionKeychain(&query)
        return query
    }

    /// macOS keeps two keychains. The file-based one ignores
    /// `kSecAttrAccessGroup` and is not shared with a sandboxed extension; only
    /// the data protection keychain — the one `flutter_secure_storage` already
    /// writes the database key to — honours `keychain-access-groups`. iOS has
    /// only the latter, so there is nothing to ask for.
    private static func useDataProtectionKeychain(_ query: inout [String: Any]) {
#if os(macOS)
        query[kSecUseDataProtectionKeychain as String] = true
#endif
    }

    /// Returns the stored token for [id] only when it is bound to [primaryAddr]
    /// (or, for legacy pre-envelope items, when the current persisted server
    /// row still points at [primaryAddr]).
    static func token(for id: String, matchingPrimary primaryAddr: String) -> String? {
        let expected = normalizeEndpoint(primaryAddr)
        guard !expected.isEmpty, let decoded = rawDecodedToken(for: id) else { return nil }
        if let boundPrimary = decoded.primaryAddr {
            return boundPrimary == expected ? decoded.token : nil
        }
        guard let current = server(id: id),
              normalizeEndpoint(current.addr) == expected
        else { return nil }
        return decoded.token
    }

    /// Returns the stored token for [id] only when it belongs to [primaryAddr]
    /// and permits sending to [requestBase] (either the bound primary address
    /// or its bound fallback address). Prevents an in-flight widget refresh
    /// that read an older `WidgetServer` snapshot from sending a replacement
    /// token to the previous endpoint.
    static func token(
        for id: String,
        forRequestBase requestBase: String,
        primaryAddr: String
    ) -> String? {
        let expectedPrimary = normalizeEndpoint(primaryAddr)
        let targetBase = normalizeEndpoint(requestBase)
        guard !expectedPrimary.isEmpty, !targetBase.isEmpty,
              let decoded = rawDecodedToken(for: id)
        else { return nil }
        if let boundPrimary = decoded.primaryAddr {
            guard boundPrimary == expectedPrimary else { return nil }
            if targetBase == boundPrimary { return decoded.token }
            if let boundFallback = decoded.fallbackAddr, targetBase == boundFallback {
                return decoded.token
            }
            return nil
        }
        // Legacy pre-envelope token: verify the current server row still
        // matches the snapshot's primary address and request base.
        guard let current = server(id: id) else { return nil }
        let currentPrimary = normalizeEndpoint(current.addr)
        guard currentPrimary == expectedPrimary else { return nil }
        if targetBase == currentPrimary { return decoded.token }
        if let currentFallback = current.fallbackAddr.map(normalizeEndpoint),
           !currentFallback.isEmpty,
           targetBase == currentFallback
        {
            return decoded.token
        }
        return nil
    }

    /// Ensures any existing stored credential for [id] is bound to [endpoint]
    /// (and [fallbackEndpoint]) inside a v1 envelope so a legacy unbound token
    /// or removed fallback address cannot outlive a publish.
    @discardableResult
    static func ensureTokenBound(
        for id: String,
        endpoint: String,
        fallbackEndpoint: String?
    ) -> Bool {
        let normPrimary = normalizeEndpoint(endpoint)
        let normFallback = fallbackEndpoint.map(normalizeEndpoint).flatMap { $0.isEmpty ? nil : $0 }
        guard !normPrimary.isEmpty else { return true }
        return withTokenLock { crossProcessLocked in
            guard crossProcessLocked else {
                NSLog("[WidgetStore] Could not acquire cross-process token lock for binding")
                return false
            }
            var inspect = baseQuery(id)
            inspect[kSecReturnData as String] = true
            inspect[kSecReturnAttributes as String] = true
            inspect[kSecMatchLimit as String] = kSecMatchLimitOne
            var item: CFTypeRef?
            let copyStatus = SecItemCopyMatching(inspect as CFDictionary, &item)
            if copyStatus == errSecItemNotFound { return true }
            guard copyStatus == errSecSuccess,
                  let attrs = item as? [String: Any],
                  let data = attrs[kSecValueData as String] as? Data,
                  let decoded = decodeStoredToken(data)
            else {
                NSLog("[WidgetStore] Could not inspect widget token for endpoint binding: OSStatus \(copyStatus)")
                return false
            }
            if let boundPrimary = decoded.primaryAddr {
                // Never rebind a token belonging to a different endpoint.
                guard boundPrimary == normPrimary else { return false }
                let storedTag = attrs[kSecAttrGeneric as String] as? Data
                if decoded.fallbackAddr == normFallback,
                   storedTag == tokenTag(decoded.token)
                {
                    return true
                }
            }
            guard let updatedData = encodeStoredToken(
                decoded.token,
                endpoint: normPrimary,
                fallbackEndpoint: normFallback
            ) else { return false }
            let updateAttrs: [String: Any] = [
                kSecValueData as String: updatedData,
                kSecAttrGeneric as String: tokenTag(decoded.token),
                kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock,
            ]
            let status = SecItemUpdate(baseQuery(id) as CFDictionary, updateAttrs as CFDictionary)
            if status == errSecSuccess { return true }
            NSLog("[WidgetStore] Could not bind widget token to endpoint: OSStatus \(status)")
            return false
        }
    }

    @discardableResult
    static func setToken(
        _ token: String?,
        for id: String,
        endpoint: String? = nil,
        fallbackEndpoint: String? = nil
    ) -> Bool {
        withTokenLock { crossProcessLocked in
            guard crossProcessLocked else {
                // Refuse to report a Keychain mutation as successful without
                // cross-process mutual exclusion against legacy invalidation.
                NSLog("[WidgetStore] Could not acquire cross-process token lock")
                return false
            }
            let query = baseQuery(id)
            guard let token, !token.isEmpty else {
                let status = SecItemDelete(query as CFDictionary)
                if status == errSecSuccess || status == errSecItemNotFound { return true }
                NSLog("[WidgetStore] Could not delete a widget token: OSStatus \(status)")
                return false
            }
            guard let data = encodeStoredToken(
                token,
                endpoint: endpoint,
                fallbackEndpoint: fallbackEndpoint
            ) else { return false }
            let tag = tokenTag(token)
            // Update in place first so a failed write preserves the previous
            // credential rather than deleting it before adding the replacement.
            let updateAttrs: [String: Any] = [
                kSecValueData as String: data,
                kSecAttrGeneric as String: tag,
                // A widget's timeline is refreshed while the device sits locked in a
                // pocket, so anything stricter than this would fail exactly when the
                // widget is meant to be updating.
                kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock,
            ]
            let updateStatus = SecItemUpdate(query as CFDictionary, updateAttrs as CFDictionary)
            if updateStatus == errSecSuccess { return true }
            if updateStatus == errSecItemNotFound {
                var attrs = query
                attrs[kSecValueData as String] = data
                attrs[kSecAttrGeneric as String] = tag
                attrs[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
                let addStatus = SecItemAdd(attrs as CFDictionary, nil)
                if addStatus == errSecSuccess { return true }
                if addStatus == errSecDuplicateItem {
                    let retryStatus = SecItemUpdate(query as CFDictionary, updateAttrs as CFDictionary)
                    if retryStatus == errSecSuccess { return true }
                    NSLog("[WidgetStore] Could not update a widget token after race: OSStatus \(retryStatus)")
                    return false
                }
                NSLog("[WidgetStore] Could not store a widget token: OSStatus \(addStatus)")
                return false
            }
            // A refused write preserves the existing credential and reports failure
            // so Dart does not revoke the old token or advance upgraded metadata.
            NSLog("[WidgetStore] Could not update a widget token: OSStatus \(updateStatus)")
            return false
        }
    }

    /// Removes the stored credential for [id] only if it still matches
    /// [rejected].
    ///
    /// Prevents a delayed 401/403 from a widget fetch started with an older
    /// token from deleting a replacement token written concurrently by the
    /// app. Tagged items (`kSecAttrGeneric == SHA256(token)`) are deleted
    /// atomically by `SecItemDelete`; legacy untagged items fall back to a
    /// check-and-delete serialized under `withTokenLock` with `setToken`.
    @discardableResult
    static func invalidateToken(_ rejected: String, for id: String) -> Bool {
        guard !rejected.isEmpty else { return true }
        return withTokenLock { crossProcessLocked in
            var taggedQuery = baseQuery(id)
            taggedQuery[kSecAttrGeneric as String] = tokenTag(rejected)
            let status = SecItemDelete(taggedQuery as CFDictionary)
            if status == errSecSuccess { return true }
            if status != errSecItemNotFound {
                NSLog("[WidgetStore] Could not invalidate a widget token: OSStatus \(status)")
                return false
            }

            guard crossProcessLocked else {
                // Without the cross-process lock, a legacy untagged inspect-then-delete
                // could race with a concurrent `setToken` replacement in the app.
                NSLog("[WidgetStore] Skipped legacy untagged token invalidation without cross-process lock")
                return false
            }

            var inspect = baseQuery(id)
            inspect[kSecReturnData as String] = true
            inspect[kSecReturnAttributes as String] = true
            inspect[kSecMatchLimit as String] = kSecMatchLimitOne
            var item: CFTypeRef?
            let copyStatus = SecItemCopyMatching(inspect as CFDictionary, &item)
            if copyStatus == errSecItemNotFound { return true }
            guard copyStatus == errSecSuccess,
                  let attrs = item as? [String: Any],
                  let data = attrs[kSecValueData as String] as? Data,
                  let decoded = decodeStoredToken(data)
            else {
                if copyStatus != errSecSuccess {
                    NSLog("[WidgetStore] Could not inspect a widget token before invalidation: OSStatus \(copyStatus)")
                    return false
                }
                return true
            }
            let storedTag = attrs[kSecAttrGeneric as String] as? Data
            guard decoded.token == rejected, (storedTag == nil || storedTag!.isEmpty) else {
                // A newer replacement token is already stored; keep it intact.
                return true
            }
            let delStatus = SecItemDelete(baseQuery(id) as CFDictionary)
            if delStatus == errSecSuccess || delStatus == errSecItemNotFound { return true }
            NSLog("[WidgetStore] Could not delete legacy widget token: OSStatus \(delStatus)")
            return false
        }
    }

    private static func tokenAccounts() -> [String]? {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecReturnAttributes as String: true,
            kSecMatchLimit as String: kSecMatchLimitAll,
        ]
        if let accessGroup { query[kSecAttrAccessGroup as String] = accessGroup }
        useDataProtectionKeychain(&query)
        var items: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &items)
        if status == errSecItemNotFound { return [] }
        guard status == errSecSuccess,
              let entries = items as? [[String: Any]]
        else {
            NSLog("[WidgetStore] Could not enumerate widget tokens: OSStatus \(status)")
            return nil
        }
        return entries.compactMap { $0[kSecAttrAccount as String] as? String }
    }
}

/// Whether the leaf certificate of [trust] is the one [pin] names — SHA-256 of
/// its DER form, in hex. Read as `sbm_redfish`'s `normalize_fingerprint`
/// reads it — `:`, spaces and `-` dropped, case ignored — since the app
/// accepts a pin typed or imported in the colon form `openssl` prints. Asked
/// only once the system's own evaluation has failed, as the app does: an agent
/// with a CA-signed certificate needs no pin.
func certPinAccepts(_ trust: SecTrust, pin: String?) -> Bool {
    guard let pin, !pin.isEmpty,
          let chain = SecTrustCopyCertificateChain(trust) as? [SecCertificate],
          let leaf = chain.first
    else { return false }
    let der = SecCertificateCopyData(leaf) as Data
    let hex = SHA256.hash(data: der).map { String(format: "%02x", $0) }.joined()
    let normalized = pin.filter { $0 != ":" && $0 != " " && $0 != "-" }.lowercased()
    return hex == normalized
}
