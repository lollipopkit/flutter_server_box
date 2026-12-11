//
//  Store.swift
//  WatchEnd Watch App
//
//  Created by lolli on 2023/9/16.
//

import Foundation

/// Where the watch keeps what the phone sent it.
///
/// Two containers on purpose:
///
/// - The App Group holds the server list and the last reading, because the
///   widget process has to read them too.
/// - The Keychain holds scoped monitor tokens. `UserDefaults` is a plist on
///   disk; even a read-only bearer credential does not belong there.
enum WatchStore {
    /// Falls back to `.standard` so that a build whose App Group entitlement
    /// is missing or mis-provisioned still works as an app — only the widget
    /// goes stale, which beats losing the server list entirely.
    private static var defaults: UserDefaults {
        UserDefaults(suiteName: watchAppGroupId) ?? .standard
    }

    private static let keychainService = "tech.lolli.toolbox.watch.monitor.token"
    private static let endpointKeychainService = "tech.lolli.toolbox.watch.monitor.endpointToken"
    private static let legacyPasswordService = "tech.lolli.toolbox.watch.monitor"

    /// Serializes Keychain reads, writes, conditional rejection deletes, and
    /// stale-account cleanup so a stale 401/403 can never race a token renewal.
    private static let tokenLock = NSLock()

    private struct TokenEnvelope: Codable {
        let v: Int
        let t: String
        let a: [String]
    }

    struct TokenWriteResult {
        let tokenPersisted: Bool
        let cleanupSucceeded: Bool
    }

    static func normalizeEndpoint(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let stripped = trimmed.hasSuffix("/") ? String(trimmed.dropLast()) : trimmed
        guard var comps = URLComponents(string: stripped) else { return stripped }
        if let scheme = comps.scheme { comps.scheme = scheme.lowercased() }
        if let host = comps.host { comps.host = host.lowercased() }
        let rebuilt = comps.string ?? stripped
        return rebuilt.hasSuffix("/") ? String(rebuilt.dropLast()) : rebuilt
    }

    /// Distinguishes bare compatibility tokens from per-endpoint tokens so a
    /// server ID containing `:` can never collide with another server's
    /// `(serverId, nodeId)` Keychain entry.
    enum TokenAccount: Hashable {
        case legacy(serverId: String)
        case endpoint(serverId: String, nodeId: String)

        var service: String {
            switch self {
            case .legacy:
                return WatchStore.keychainService
            case .endpoint:
                return WatchStore.endpointKeychainService
            }
        }

        var account: String {
            switch self {
            case .legacy(let serverId):
                return serverId
            case .endpoint(let serverId, let nodeId):
                return WatchStore.endpointAccount(serverId: serverId, nodeId: nodeId)
            }
        }
    }

    struct SetServersResult {
        let listPersisted: Bool
        let cleanupSucceeded: Bool
    }

    // MARK: - Servers

    static func servers() -> [WatchServer] {
        guard let data = defaults.data(forKey: WatchKeys.servers) else { return [] }
        return (try? JSONDecoder().decode([WatchServer].self, from: data)) ?? []
    }

    @discardableResult
    static func setServers(_ servers: [WatchServer]) -> SetServersResult {
        guard let data = try? JSONEncoder().encode(servers) else {
            return SetServersResult(listPersisted: false, cleanupSucceeded: false)
        }
        defaults.set(data, forKey: WatchKeys.servers)

        // A server or endpoint the phone stopped sending must not leave its
        // token (or a stale reading) behind on the watch.
        let liveServers = Set(servers.map(\.id))
        var liveEndpointAccounts: Set<String> = []
        for server in servers {
            for ep in server.endpoints {
                liveEndpointAccounts.insert(
                    endpointAccount(serverId: server.id, nodeId: ep.nodeId)
                )
            }
        }
        for id in snapshots().keys where !liveServers.contains(id) {
            removeSnapshot(id: id)
        }
        tokenLock.lock()
        defer { tokenLock.unlock() }
        var cleanupSucceeded = true
        if let accounts = tokenAccounts(service: endpointKeychainService) {
            for account in accounts where !liveEndpointAccounts.contains(account) {
                if !deleteKeychainItem(service: endpointKeychainService, account: account) {
                    cleanupSucceeded = false
                }
            }
        } else {
            cleanupSucceeded = false
        }
        if let accounts = tokenAccounts(service: keychainService) {
            for account in accounts where !liveServers.contains(account) {
                if !deleteKeychainItem(service: keychainService, account: account) {
                    cleanupSucceeded = false
                }
            }
        } else {
            cleanupSucceeded = false
        }
        // `legacyPasswordService` holds obsolete pre-v2 panel passwords that
        // are never read anymore; clean every remaining account so a prior
        // deletion failure on a live server is retried automatically.
        if let accounts = tokenAccounts(service: legacyPasswordService) {
            for account in accounts {
                if !deleteKeychainItem(service: legacyPasswordService, account: account) {
                    cleanupSucceeded = false
                }
            }
        } else {
            cleanupSucceeded = false
        }
        return SetServersResult(
            listPersisted: true,
            cleanupSucceeded: cleanupSucceeded
        )
    }

    // MARK: - Selection

    static var selectedServerId: String? {
        get { defaults.string(forKey: WatchKeys.selectedServerId) }
        set { defaults.set(newValue, forKey: WatchKeys.selectedServerId) }
    }

    /// The server the app was last showing, or the first one.
    ///
    /// Falling back rather than answering nil: a complication that goes blank
    /// because a server was renamed elsewhere is worse than one showing the
    /// first server in the list.
    static func selectedServer() -> WatchServer? {
        let all = servers()
        guard !all.isEmpty else { return nil }
        if let id = selectedServerId, let match = all.first(where: { $0.id == id }) {
            return match
        }
        return all.first
    }

    /// Which chart the user was last on, so the complication shows the same
    /// one. Defaults to the overview, which is also what an unset key reads as.
    static var selectedChart: WatchChart {
        get { WatchChart(rawValue: defaults.integer(forKey: WatchKeys.selectedChart)) ?? .overview }
        set { defaults.set(newValue.rawValue, forKey: WatchKeys.selectedChart) }
    }

    // MARK: - Snapshots

    static func snapshots() -> [String: WatchSnapshot] {
        guard let data = defaults.data(forKey: WatchKeys.snapshots) else { return [:] }
        return (try? JSONDecoder().decode([String: WatchSnapshot].self, from: data)) ?? [:]
    }

    static func snapshot(id: String) -> WatchSnapshot? {
        snapshots()[id]
    }

    static func setSnapshot(_ snapshot: WatchSnapshot) {
        var all = snapshots()
        all[snapshot.serverId] = snapshot
        writeSnapshots(all)
    }

    static func removeSnapshot(id: String) {
        var all = snapshots()
        guard all.removeValue(forKey: id) != nil else { return }
        writeSnapshots(all)
    }

    private static func writeSnapshots(_ all: [String: WatchSnapshot]) {
        guard let data = try? JSONEncoder().encode(all) else { return }
        defaults.set(data, forKey: WatchKeys.snapshots)
    }

    // MARK: - Tokens

    /// Length-prefixed Keychain account for an endpoint-scoped watch token,
    /// injective even when `serverId` or `nodeId` contains `:`.
    static func endpointAccount(serverId: String, nodeId: String) -> String {
        "\(serverId.utf8.count):\(serverId):\(nodeId)"
    }

    private static func readRawTokenData(for account: TokenAccount) -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: account.service,
            kSecAttrAccount as String: account.account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data
        else { return nil }
        return data
    }

    private static func decodeStoredToken(_ data: Data) -> (token: String, boundAddresses: [String]?)? {
        if let env = try? JSONDecoder().decode(TokenEnvelope.self, from: data), env.v == 1 {
            guard !env.t.isEmpty else { return nil }
            return (env.t, env.a)
        }
        guard let raw = String(data: data, encoding: .utf8), !raw.isEmpty else { return nil }
        return (raw, nil)
    }

    /// Reads the stored token for [account] only if it is bound to [address]
    /// (or is a pre-envelope legacy bare token for `.legacy`), preventing a
    /// stale credential from being sent after an in-place address change.
    static func token(for account: TokenAccount, address: String) -> String? {
        tokenLock.lock()
        defer { tokenLock.unlock() }
        guard let data = readRawTokenData(for: account),
              let decoded = decodeStoredToken(data)
        else { return nil }
        if let bound = decoded.boundAddresses {
            let expected = normalizeEndpoint(address)
            guard !expected.isEmpty, bound.contains(expected) else { return nil }
            return decoded.token
        }
        switch account {
        case .legacy:
            return decoded.token
        case .endpoint:
            return nil
        }
    }

    @discardableResult
    static func setToken(
        _ token: String?,
        for account: TokenAccount,
        boundAddresses: [String] = []
    ) -> TokenWriteResult {
        tokenLock.lock()
        defer { tokenLock.unlock() }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: account.service,
            kSecAttrAccount as String: account.account,
        ]
        let legacyServerId: String? = switch account {
        case .legacy(let serverId): serverId
        case .endpoint: nil
        }

        guard let token, !token.isEmpty else {
            let deleted = deleteKeychainItem(service: account.service, account: account.account)
            let legacyCleaned = legacyServerId.map {
                deleteKeychainItem(service: legacyPasswordService, account: $0)
            } ?? true
            return TokenWriteResult(
                tokenPersisted: deleted,
                cleanupSucceeded: legacyCleaned
            )
        }
        let normalizedBound = Array(
            Set(boundAddresses.map(normalizeEndpoint).filter { !$0.isEmpty })
        ).sorted()
        let data: Data?
        if !normalizedBound.isEmpty {
            data = try? JSONEncoder().encode(
                TokenEnvelope(v: 1, t: token, a: normalizedBound)
            )
        } else {
            data = token.data(using: .utf8)
        }
        guard let data else {
            return TokenWriteResult(tokenPersisted: false, cleanupSucceeded: false)
        }
        // Update in place first so a failed Keychain write preserves any
        // existing working credential rather than deleting it up front.
        let updateAttrs: [String: Any] = [
            kSecValueData as String: data,
            // The watch is unlocked whenever it is on the wrist, and a refresh may
            // run while the screen is off; anything stricter would fail there.
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock,
        ]
        var status = SecItemUpdate(query as CFDictionary, updateAttrs as CFDictionary)
        if status == errSecItemNotFound {
            var addAttrs = query
            addAttrs[kSecValueData as String] = data
            addAttrs[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
            status = SecItemAdd(addAttrs as CFDictionary, nil)
        }
        if status == errSecSuccess {
            let legacyCleaned = legacyServerId.map {
                deleteKeychainItem(service: legacyPasswordService, account: $0)
            } ?? true
            return TokenWriteResult(
                tokenPersisted: true,
                cleanupSucceeded: legacyCleaned
            )
        }
        return TokenWriteResult(tokenPersisted: false, cleanupSucceeded: false)
    }

    /// Deletes the Keychain credential for [account] only if it still holds
    /// [rejectedToken], so an in-flight 401/403 from an older request never
    /// wipes a newly persisted token renewal.
    static func deleteTokenIfMatches(_ rejectedToken: String, for account: TokenAccount) {
        tokenLock.lock()
        defer { tokenLock.unlock() }
        guard let data = readRawTokenData(for: account),
              let decoded = decodeStoredToken(data),
              decoded.token == rejectedToken
        else { return }
        deleteKeychainItem(service: account.service, account: account.account)
    }

    @discardableResult
    private static func deleteKeychainItem(service: String, account: String) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        let status = SecItemDelete(query as CFDictionary)
        return status == errSecSuccess || status == errSecItemNotFound
    }

    private static func tokenAccounts(service: String) -> [String]? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecReturnAttributes as String: true,
            kSecMatchLimit as String: kSecMatchLimitAll,
        ]
        var items: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &items)
        if status == errSecItemNotFound {
            return []
        }
        guard status == errSecSuccess,
              let entries = items as? [[String: Any]]
        else { return nil }
        return entries.compactMap { $0[kSecAttrAccount as String] as? String }
    }
}
