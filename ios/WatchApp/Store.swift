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
    private static let legacyPasswordService = "tech.lolli.toolbox.watch.monitor"

    // MARK: - Servers

    static func servers() -> [WatchServer] {
        guard let data = defaults.data(forKey: WatchKeys.servers) else { return [] }
        return (try? JSONDecoder().decode([WatchServer].self, from: data)) ?? []
    }

    @discardableResult
    static func setServers(_ servers: [WatchServer]) -> Bool {
        guard let data = try? JSONEncoder().encode(servers) else { return false }
        defaults.set(data, forKey: WatchKeys.servers)

        // A server or endpoint the phone stopped sending must not leave its
        // token (or a stale reading) behind on the watch.
        let liveServers = Set(servers.map(\.id))
        var liveTokenAccounts = liveServers
        for server in servers {
            for ep in server.endpoints {
                liveTokenAccounts.insert(tokenKey(serverId: server.id, nodeId: ep.nodeId))
            }
        }
        for id in snapshots().keys where !liveServers.contains(id) {
            removeSnapshot(id: id)
        }
        for account in tokenAccounts() where !liveTokenAccounts.contains(account) {
            setToken(nil, for: account)
        }
        for account in tokenAccounts(service: legacyPasswordService)
            where !liveTokenAccounts.contains(account)
        {
            setToken(nil, for: account)
        }
        return true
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

    /// Keychain account identifier for an endpoint-scoped watch token.
    static func tokenKey(serverId: String, nodeId: String) -> String {
        "\(serverId):\(nodeId)"
    }

    static func token(for id: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: id,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data
        else { return nil }
        return String(data: data, encoding: .utf8)
    }

    @discardableResult
    static func setToken(_ token: String?, for id: String) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: id,
        ]
        let legacyQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: legacyPasswordService,
            kSecAttrAccount as String: id,
        ]

        guard let token, !token.isEmpty else {
            let deleteStatus = SecItemDelete(query as CFDictionary)
            SecItemDelete(legacyQuery as CFDictionary)
            return deleteStatus == errSecSuccess || deleteStatus == errSecItemNotFound
        }
        guard let data = token.data(using: .utf8) else { return false }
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
            SecItemDelete(legacyQuery as CFDictionary)
            return true
        }
        return false
    }

    private static func tokenAccounts() -> [String] {
        tokenAccounts(service: keychainService)
    }

    private static func tokenAccounts(service: String) -> [String] {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecReturnAttributes as String: true,
            kSecMatchLimit as String: kSecMatchLimitAll,
        ]
        var items: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &items) == errSecSuccess,
              let entries = items as? [[String: Any]]
        else { return [] }
        return entries.compactMap { $0[kSecAttrAccount as String] as? String }
    }
}
