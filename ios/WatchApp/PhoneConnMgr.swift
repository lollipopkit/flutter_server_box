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
        requestLatestData()
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        // Right after activation the phone app is usually not in the
        // foreground, so `isReachable` is false and the request below would be
        // dropped. Asking again when it flips is what actually gets an answer.
        if session.isReachable { requestLatestData() }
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

    /// The `ts` of the newest payload accepted (even if some token writes failed,
    /// so an older delayed payload can never roll back the displayed server list).
    private var latestStamp: Int64 = 0

    /// The `ts` of the newest payload whose tokens and server list all persisted
    /// cleanly; equal timestamps are allowed to retry until fully persisted.
    private var fullyPersistedStamp: Int64 = 0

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
            // Equal counts as seen. The phone's revision strictly increases per
            // snapshot, so the same one arriving twice is the same payload
            // reaching here by two of the routes above, and applying it again
            // only costs a widget reload.
            if stamp != 0 && (stamp < self.latestStamp || stamp <= self.fullyPersistedStamp) {
                return
            }

            var allTokensPersisted = true
            var storedKeys: [String] = []
            for (id, token) in parsed.tokens {
                let ok = WatchStore.setToken(token, for: id)
                if !ok {
                    allTokensPersisted = false
                } else if parsed.replacementKeys.contains(id) {
                    storedKeys.append(id)
                }
            }
            let serversPersisted = WatchStore.setServers(parsed.servers)
            if serversPersisted {
                self.latestStamp = max(self.latestStamp, stamp)
            }
            if allTokensPersisted && serversPersisted {
                self.fullyPersistedStamp = max(self.fullyPersistedStamp, stamp)
            }
            if serversPersisted {
                self.servers = parsed.servers
                // The widget reads the same container and would otherwise keep
                // showing a server that is no longer configured.
                WidgetCenter.shared.reloadAllTimelines()
                // Acknowledge persisted endpoint keys back to the phone so it
                // only revokes legacy `watch:<serverId>` credentials after the
                // watch Keychain actually holds their replacements.
                if !storedKeys.isEmpty, let session = self.session,
                   session.activationState == .activated
                {
                    let ack: [String: Any] = [
                        "action": "ackContext",
                        "ts": stamp,
                        "storedKeys": storedKeys,
                    ]
                    try? session.updateApplicationContext(ack)
                    if session.isReachable {
                        session.sendMessage(ack, replyHandler: nil, errorHandler: nil)
                    }
                }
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
    static func parse(_ payload: [String: Any]) -> (servers: [WatchServer], tokens: [String: String], replacementKeys: Set<String>)? {
        // Distinguishes "the phone says there are none" from "this isn't a
        // configuration payload"; only the latter is ignored.
        guard let rawServers = payload["servers"] as? [[String: Any]] else { return nil }

        var servers: [WatchServer] = []
        var tokens: [String: String] = [:]
        var replacementKeys: Set<String> = []

        for entry in rawServers {
            guard let id = entry["id"] as? String, !id.isEmpty else { continue }
            var endpoints: [WatchEndpoint] = []
            if let rawEndpoints = entry["endpoints"] as? [[String: Any]] {
                for rawEp in rawEndpoints {
                    guard let nodeId = rawEp["nodeId"] as? String, !nodeId.isEmpty,
                          let epAddr = (rawEp["addr"] as? String)?
                              .trimmingCharacters(in: .whitespacesAndNewlines),
                          !epAddr.isEmpty
                    else { continue }
                    endpoints.append(
                        WatchEndpoint(
                            nodeId: nodeId,
                            addr: epAddr,
                            certSha256: rawEp["certSha256"] as? String,
                            allowInsecure: rawEp["allowInsecure"] as? Bool ?? false
                        )
                    )
                    // Absent means "no token", clearing any revoked credential.
                    let key = WatchStore.tokenKey(serverId: id, nodeId: nodeId)
                    let epToken = rawEp["token"] as? String ?? ""
                    tokens[key] = epToken
                    let isLegacy = rawEp["legacy"] as? Bool ?? false
                    if !isLegacy && !epToken.isEmpty {
                        replacementKeys.insert(key)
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
                    fallbackAddr: (entry["fallbackAddr"] as? String)
                        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                        .flatMap { $0.isEmpty ? nil : $0 },
                    certSha256: entry["certSha256"] as? String,
                    allowInsecure: entry["allowInsecure"] as? Bool ?? false,
                    endpoints: endpoints
                )
            )
            // Keep the top-level token for fallback / legacy payloads.
            tokens[id] = entry["token"] as? String ?? ""
        }

        return (servers, tokens, replacementKeys)
    }
}
