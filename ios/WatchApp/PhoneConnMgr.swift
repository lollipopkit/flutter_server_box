//
//  PhoneConnMgr.swift
//  WatchEnd Watch App
//
//  Created by lolli on 2023/9/16.
//

import Foundation
import WatchConnectivity
import WidgetKit

/// Receives the server list from the iPhone app and keeps it on disk.
///
/// Every WatchConnectivity path the phone can use is handled, because which
/// one arrives depends on whether both apps happen to be running:
///
/// - the application context, which is what a watch that was asleep gets, and
///   which is read explicitly at activation rather than only waited for;
/// - a live message, in both the reply-carrying and reply-less shapes — the
///   phone sends the former, and a delegate implementing only the latter
///   cannot receive it at all, which is why the phone's "realtime update"
///   never worked before;
/// - the reply to this app's own `requestData`, which is how a freshly
///   installed watch app configures itself without the user having to open the
///   iPhone's settings page.
final class PhoneConnMgr: NSObject, ObservableObject, WCSessionDelegate {
    @Published private(set) var servers: [WatchServer] = []

    private var session: WCSession?

    override init() {
        super.init()

        servers = WatchStore.servers()

        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        session.delegate = self
        session.activate()
        self.session = session
    }

    // MARK: - WCSessionDelegate

    func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        guard activationState == .activated else { return }
        // Anything the phone sent while this app was not running is sitting
        // here already; the delegate callback for it is not guaranteed to
        // arrive again, so waiting for one loses the configuration.
        ingest(session.receivedApplicationContext)
        DispatchQueue.main.async { [weak self] in
            self?.sendPendingAckIfNeeded()
        }
        requestLatestData()
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        // Right after activation the phone app is usually not in the
        // foreground, so `isReachable` is false and the request below would be
        // dropped. Asking again when it flips is what actually gets an answer.
        if session.isReachable {
            DispatchQueue.main.async { [weak self] in
                self?.sendPendingAckIfNeeded()
            }
            requestLatestData()
        }
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        ingest(message)
    }

    func session(
        _ session: WCSession,
        didReceiveMessage message: [String: Any],
        replyHandler: @escaping ([String: Any]) -> Void
    ) {
        ingest(message)
        // The sender waits on this; not answering fails its send.
        replyHandler([:])
    }

    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any]) {
        ingest(userInfo)
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        ingest(applicationContext)
    }

    // MARK: - Pull

    func requestLatestData() {
        guard let session, session.activationState == .activated, session.isReachable else { return }
        session.sendMessage(["action": "requestData"]) { [weak self] reply in
            self?.ingest(reply)
        } errorHandler: { error in
            // Expected whenever the phone app is not in the foreground; the
            // application context covers that case.
            NSLog("Watch requestData failed: %@", error.localizedDescription)
        }
    }

    // MARK: - Payload

    struct EndpointId: Hashable {
        let serverId: String
        let nodeId: String
    }

    struct TokenEntry {
        let token: String
        let boundAddresses: [String]
    }

    struct ParsedPayload {
        let servers: [WatchServer]
        let endpointTokens: [EndpointId: TokenEntry]
        let legacyTokens: [String: TokenEntry]
        let replacementEndpoints: Set<EndpointId>
    }

    /// The `ts` of the newest payload accepted (even if some token writes failed,
    /// so an older delayed payload can never roll back the displayed server list).
    private var latestStamp: Int64 = 0

    /// The `ts` of the newest payload whose tokens, server list, and stale
    /// Keychain cleanup all persisted cleanly; equal timestamps are allowed to
    /// retry until fully persisted.
    private var fullyPersistedStamp: Int64 = 0

    /// Per-endpoint replacement persistence proofs awaiting phone confirmation
    /// (`reply["acked"] == true`). Keeping each endpoint's own revision stamp
    /// ensures a partial ACK for revision R2 never replaces R1's proof for
    /// another endpoint in `applicationContext` or misattributes R2's stamp.
    private var unconfirmedAcks: [EndpointId: Int64] = [:]

    /// Snapshot of `unconfirmedAcks` most recently accepted by
    /// `session.updateApplicationContext`, so failed context writes retry on
    /// duplicate delivery or session recovery without rewriting tokens.
    private var queuedContextAcks: [EndpointId: Int64] = [:]

    private func sendPendingAckIfNeeded() {
        guard !unconfirmedAcks.isEmpty,
              let session,
              session.activationState == .activated
        else { return }
        let snapshot = unconfirmedAcks
        let maxStamp = snapshot.values.max() ?? 0
        let encodedEndpoints: [[String: Any]] = snapshot
            .sorted { ($0.key.serverId, $0.key.nodeId) < ($1.key.serverId, $1.key.nodeId) }
            .map {
                [
                    "serverId": $0.key.serverId,
                    "nodeId": $0.key.nodeId,
                    "ts": $0.value,
                ]
            }
        let payload: [String: Any] = [
            "action": "ackContext",
            "ts": maxStamp,
            "storedEndpoints": encodedEndpoints,
        ]
        if queuedContextAcks != snapshot {
            do {
                try session.updateApplicationContext(payload)
                queuedContextAcks = snapshot
            } catch {
                NSLog("Watch ackContext updateApplicationContext failed: %@", error.localizedDescription)
            }
        }
        if session.isReachable {
            session.sendMessage(
                payload,
                replyHandler: { [weak self] reply in
                    guard reply["acked"] as? Bool == true else { return }
                    DispatchQueue.main.async {
                        guard let self else { return }
                        for (endpoint, sentStamp) in snapshot {
                            if let current = self.unconfirmedAcks[endpoint],
                               current <= sentStamp
                            {
                                self.unconfirmedAcks.removeValue(forKey: endpoint)
                            }
                        }
                        if self.unconfirmedAcks.isEmpty {
                            self.queuedContextAcks.removeAll()
                        }
                    }
                },
                errorHandler: nil
            )
        }
    }

    /// Applies a payload from the phone, ignoring one that carries no server
    /// list at all (an empty reply, or a message about something else), and one
    /// that has been overtaken.
    ///
    /// Nothing orders the three ways a payload arrives: a `userInfo` is queued
    /// and delivered whenever it can be, the application context holds only the
    /// latest, and a reply to `requestData` races both. An older one landing
    /// last used to overwrite a newer selection, which then stood until the
    /// phone next pushed.
    private func ingest(_ payload: [String: Any]) {
        guard let parsed = Self.parse(payload) else { return }
        let stamp = (payload["ts"] as? NSNumber)?.int64Value ?? 0

        DispatchQueue.main.async {
            // A phone that predates the stamp sends none; there is nothing to
            // order those by, so they apply as they always did.
            //
            // Equal counts as seen when already fully persisted, while still
            // retrying any pending ACK for that revision without rewriting tokens.
            if stamp != 0 && stamp < self.latestStamp {
                return
            }
            if stamp != 0 && stamp <= self.fullyPersistedStamp {
                self.sendPendingAckIfNeeded()
                return
            }

            let previousServers = WatchStore.servers()
            let previousEndpoints: [EndpointId: String] = {
                var map: [EndpointId: String] = [:]
                for server in previousServers {
                    for ep in server.endpoints {
                        map[EndpointId(serverId: server.id, nodeId: ep.nodeId)] =
                            WatchStore.normalizeEndpoint(ep.addr)
                    }
                }
                return map
            }()
            let previousServersById: [String: WatchServer] = Dictionary(
                previousServers.map { ($0.id, $0) },
                uniquingKeysWith: { _, last in last }
            )

            var allTokensPersisted = true
            var allCleanupSucceeded = true
            var storedEndpoints: Set<EndpointId> = []
            var keepPreviousServerIds: Set<String> = []
            for (endpoint, entry) in parsed.endpointTokens {
                let write = WatchStore.setToken(
                    entry.token,
                    for: .endpoint(serverId: endpoint.serverId, nodeId: endpoint.nodeId),
                    boundAddresses: entry.boundAddresses
                )
                if !write.cleanupSucceeded {
                    allCleanupSucceeded = false
                }
                if !write.tokenPersisted {
                    allTokensPersisted = false
                    // If the endpoint's address changed and storing the new
                    // token failed, best-effort clear the stale account (and
                    // Keychain address binding also rejects any address mismatch
                    // on read).
                    let nextAddr = entry.boundAddresses.first.map(WatchStore.normalizeEndpoint)
                    if let prevAddr = previousEndpoints[endpoint],
                       let nextAddr,
                       prevAddr != nextAddr
                    {
                        _ = WatchStore.setToken(
                            nil,
                            for: .endpoint(serverId: endpoint.serverId, nodeId: endpoint.nodeId)
                        )
                    }
                } else if parsed.replacementEndpoints.contains(endpoint) {
                    storedEndpoints.insert(endpoint)
                }
            }
            for (serverId, entry) in parsed.legacyTokens {
                let write = WatchStore.setToken(
                    entry.token,
                    for: .legacy(serverId: serverId),
                    boundAddresses: entry.boundAddresses
                )
                if !write.tokenPersisted {
                    allTokensPersisted = false
                    if let prev = previousServersById[serverId] {
                        let prevAddrs = Set(
                            [prev.addr, prev.fallbackAddr ?? ""]
                                .map(WatchStore.normalizeEndpoint)
                                .filter { !$0.isEmpty }
                        )
                        let nextAddrs = Set(
                            entry.boundAddresses
                                .map(WatchStore.normalizeEndpoint)
                                .filter { !$0.isEmpty }
                        )
                        if prevAddrs != nextAddrs {
                            let cleared = WatchStore.setToken(
                                nil,
                                for: .legacy(serverId: serverId)
                            )
                            if !cleared.tokenPersisted {
                                // Both write and clear failed on an address or
                                // fallbackAddr change: keep the previous server
                                // record intact so a pre-envelope bare legacy
                                // token can never be sent to the new address.
                                keepPreviousServerIds.insert(serverId)
                            }
                        }
                    }
                }
                if !write.cleanupSucceeded {
                    allCleanupSucceeded = false
                }
            }
            let serversToPersist: [WatchServer] = parsed.servers.map { server in
                if keepPreviousServerIds.contains(server.id),
                   let prev = previousServersById[server.id]
                {
                    return prev
                }
                return server
            }
            let result = WatchStore.setServers(serversToPersist)
            if result.listPersisted {
                // Advance ordering even on a partial update with retained rows
                // so delayed older payloads cannot roll back removals, while
                // keeping `fullyPersistedStamp` unchanged so this revision can
                // still retry.
                self.latestStamp = max(self.latestStamp, stamp)
            }
            if allTokensPersisted && allCleanupSucceeded && keepPreviousServerIds.isEmpty &&
                result.listPersisted && result.cleanupSucceeded
            {
                self.fullyPersistedStamp = max(self.fullyPersistedStamp, stamp)
            }
            if result.listPersisted {
                self.servers = serversToPersist
                // The widget reads the same container and would otherwise keep
                // showing a server that is no longer configured.
                WidgetCenter.shared.reloadAllTimelines()
                // Acknowledge persisted endpoint credentials back to the phone
                // with each endpoint's own revision stamp so it only revokes
                // legacy `watch:<serverId>` credentials after Keychain holds
                // their replacements.
                for endpoint in storedEndpoints
                    where !keepPreviousServerIds.contains(endpoint.serverId)
                {
                    let prev = self.unconfirmedAcks[endpoint] ?? 0
                    if self.unconfirmedAcks[endpoint] == nil || stamp >= prev {
                        self.unconfirmedAcks[endpoint] = stamp
                    }
                }
                self.sendPendingAckIfNeeded()
            }
        }
    }

    /// Payload shape (`WatchSync.buildPayload` on the phone):
    ///
    ///     {"v": 3,
    ///      "servers": [{"id", "name", "addr", "fallbackAddr", "token", "expiresAt", "certSha256"}]}
    ///
    /// The pre-v2 `urls` list is no longer accepted: it named the agent's
    /// Go-compat endpoint, which the agent no longer serves, so honouring it
    /// would only produce a page that fails a moment later instead of a list
    /// that is honestly empty.
    static func parse(_ payload: [String: Any]) -> ParsedPayload? {
        // Distinguishes "the phone says there are none" from "this isn't a
        // configuration payload"; only the latter is ignored.
        guard let rawServers = payload["servers"] as? [[String: Any]] else { return nil }

        var servers: [WatchServer] = []
        var endpointTokens: [EndpointId: TokenEntry] = [:]
        var legacyTokens: [String: TokenEntry] = [:]
        var replacementEndpoints: Set<EndpointId> = []

        for entry in rawServers {
            guard let id = entry["id"] as? String, !id.isEmpty else { continue }
            let fallbackAddr = (entry["fallbackAddr"] as? String)
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .flatMap { $0.isEmpty ? nil : $0 }

            var endpoints: [WatchEndpoint] = []
            if let rawEndpoints = entry["endpoints"] as? [[String: Any]] {
                for rawEp in rawEndpoints {
                    guard let nodeId = rawEp["nodeId"] as? String, !nodeId.isEmpty,
                          let epAddr = (rawEp["addr"] as? String)?
                              .trimmingCharacters(in: .whitespacesAndNewlines),
                          !epAddr.isEmpty
                    else { continue }
                    let isFirstEndpoint = endpoints.isEmpty
                    endpoints.append(
                        WatchEndpoint(
                            nodeId: nodeId,
                            addr: epAddr,
                            certSha256: rawEp["certSha256"] as? String,
                            allowInsecure: rawEp["allowInsecure"] as? Bool ?? false
                        )
                    )
                    // Absent means "no token", clearing any revoked credential.
                    let endpointId = EndpointId(serverId: id, nodeId: nodeId)
                    let epToken = rawEp["token"] as? String ?? ""
                    var boundAddresses = [epAddr]
                    if isFirstEndpoint, let fallbackAddr {
                        boundAddresses.append(fallbackAddr)
                    }
                    endpointTokens[endpointId] = TokenEntry(
                        token: epToken,
                        boundAddresses: boundAddresses
                    )
                    let isLegacy = rawEp["legacy"] as? Bool ?? false
                    if !isLegacy && !epToken.isEmpty {
                        replacementEndpoints.insert(endpointId)
                    }
                }
            }
            let topAddr = (entry["addr"] as? String)?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let addr = topAddr.isEmpty ? (endpoints.first?.addr ?? "") : topAddr
            guard !addr.isEmpty else { continue }
            servers.append(
                WatchServer(
                    id: id,
                    name: entry["name"] as? String ?? addr,
                    addr: addr,
                    fallbackAddr: fallbackAddr,
                    certSha256: entry["certSha256"] as? String,
                    allowInsecure: entry["allowInsecure"] as? Bool ?? false,
                    endpoints: endpoints
                )
            )
            // Keep the top-level token in its own legacy namespace bound to its
            // issuing address (and recognized legacy fallback, if present).
            var legacyBound = [addr]
            if let fallbackAddr {
                legacyBound.append(fallbackAddr)
            }
            legacyTokens[id] = TokenEntry(
                token: entry["token"] as? String ?? "",
                boundAddresses: legacyBound
            )
        }

        return ParsedPayload(
            servers: servers,
            endpointTokens: endpointTokens,
            legacyTokens: legacyTokens,
            replacementEndpoints: replacementEndpoints
        )
    }
}
