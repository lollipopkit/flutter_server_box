//
//  WidgetPublisher.swift
//  Runner (iOS and macOS)
//
//  What the app does with `WidgetSync`'s payload, and what it answers when
//  asked what it holds. One implementation for both platforms: the iOS and the
//  macOS widget extensions read the same `WidgetStore`, so a second copy of
//  the rules for what replaces what — and what survives a failed write —
//  would be two places for them to drift.
//
//  Moved out of the iOS `AppDelegate` unchanged; the macOS `AppDelegate` calls
//  it too.
//

import Foundation
import WidgetKit

enum WidgetPublisher {
    /// Every kind: which of the home widgets is placed is not knowable from
    /// here. The availability differs per platform, the call does not.
    static func reloadTimelines() {
#if os(macOS)
        if #available(macOS 11.0, *) {
            WidgetCenter.shared.reloadAllTimelines()
        }
#else
        if #available(iOS 14.0, *) {
            WidgetCenter.shared.reloadAllTimelines()
        }
#endif
    }

    /// Splits `WidgetSync`'s payload between the two containers: the list into
    /// the App Group, every token into the shared Keychain.
    ///
    /// A server whose entry carries no `token` keeps whatever is already
    /// stored for it. The app publishes the full list on every change, and an
    /// agent that happened to be unreachable when it did so must not cost the
    /// widget the credential it was working with — the entry's `expiresAt` is
    /// zero in that case, so nothing here claims it has one either.
    static func publish(_ payload: String) -> Bool {
        guard let data = payload.data(using: .utf8),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let raw = root["servers"] as? [[String: Any]]
        else { return false }

        var allPersisted = true
        var servers: [WidgetServer] = []
        for entry in raw {
            guard let id = entry["id"] as? String, !id.isEmpty else { continue }
            if entry["preserveStored"] as? Bool == true {
                if let stored = WidgetStore.server(id: id) {
                    servers.append(stored)
                }
                continue
            }
            guard let addr = entry["addr"] as? String, !addr.isEmpty else { continue }

            let stored = WidgetStore.server(id: id)
            let fallbackAddr = (entry["fallbackAddr"] as? String).flatMap { $0.isEmpty ? nil : $0 }
            // Only while the entry still names the endpoint the stored
            // credential was minted against. A token is scoped to one agent,
            // so after an address change the held one is not a credential the
            // widget can fall back on — it is a request that will be refused,
            // and an `expiresAt` inherited alongside it would report a working
            // credential and stop anything asking for a real one.
            let sameEndpoint = stored.map {
                WidgetStore.normalizeEndpoint($0.addr) == WidgetStore.normalizeEndpoint(addr)
            } ?? false
            let entryNodeId: String? = {
                if let direct = entry["nodeId"] as? String, !direct.isEmpty {
                    return direct
                }
                if let eps = entry["endpoints"] as? [[String: Any]],
                   let first = eps.first,
                   let nid = first["nodeId"] as? String, !nid.isEmpty
                {
                    return nid
                }
                return nil
            }()
            let entryClientId: String? = {
                if let direct = entry["clientId"] as? String, !direct.isEmpty {
                    return direct
                }
                if let eps = entry["endpoints"] as? [[String: Any]],
                   let first = eps.first,
                   let cid = first["clientId"] as? String, !cid.isEmpty
                {
                    return cid
                }
                return nil
            }()
            let token = entry["token"] as? String
            let hasNewToken = token != nil && !(token!.isEmpty)
            var tokenPersisted = true
            if let token, !token.isEmpty {
                tokenPersisted = WidgetStore.setToken(
                    token,
                    for: id,
                    endpoint: addr,
                    fallbackEndpoint: fallbackAddr
                )
                if !tokenPersisted {
                    allPersisted = false
                    // When the address changed and storing the new token failed,
                    // never pair the old endpoint's credential with the new URL:
                    // clear the old credential, or if clearing also fails keep
                    // the previous entry intact rather than advancing `addr`.
                    if !sameEndpoint {
                        if !WidgetStore.setToken(nil, for: id) {
                            if let stored { servers.append(stored) }
                            continue
                        }
                    }
                }
            } else if !sameEndpoint {
                if !WidgetStore.setToken(nil, for: id) {
                    allPersisted = false
                    if let stored { servers.append(stored) }
                    continue
                }
            } else if !WidgetStore.ensureTokenBound(
                for: id,
                endpoint: addr,
                fallbackEndpoint: fallbackAddr
            ) {
                allPersisted = false
            }
            let expiresAt = (entry["expiresAt"] as? NSNumber)?.intValue ?? 0
            let persistedNodeId: String? = (hasNewToken && tokenPersisted)
                ? entryNodeId
                : (sameEndpoint ? stored?.nodeId : nil)
            let persistedClientId: String? = (hasNewToken && tokenPersisted)
                ? entryClientId
                : (sameEndpoint ? stored?.tokenClientId : nil)
            servers.append(
                WidgetServer(
                    id: id,
                    name: entry["name"] as? String ?? addr,
                    addr: addr,
                    fallbackAddr: fallbackAddr,
                    certSha256: entry["certSha256"] as? String,
                    allowInsecure: entry["allowInsecure"] as? Bool ?? false,
                    // Kept from the stored entry when this push brought no
                    // token or replacement storage failed on the same endpoint,
                    // so a transient failure does not advance metadata or claim
                    // a missing key.
                    tokenExpiresAt: (hasNewToken && tokenPersisted && expiresAt > 0)
                        ? expiresAt
                        : (sameEndpoint ? stored?.tokenExpiresAt ?? 0 : 0),
                    nodeId: persistedNodeId,
                    tokenClientId: persistedClientId
                )
            )
        }

        let saveResult = WidgetStore.setServersWithResult(servers)
        if !saveResult.allOk {
            allPersisted = false
        }
        reloadTimelines()
        return allPersisted
    }

    /// What is actually held, as JSON — never the tokens themselves.
    ///
    /// The Keychain is consulted per server rather than trusting the stored
    /// `tokenExpiresAt`, because the two can disagree: a restore brings back
    /// one container without the other, and a renewal decision made from a
    /// deadline whose credential no longer exists would skip the server
    /// forever.
    static func tokenState() -> String {
        let held = WidgetStore.servers().compactMap { server -> [String: Any]? in
            guard WidgetStore.token(for: server.id, matchingPrimary: server.addr) != nil else {
                return nil
            }
            var item: [String: Any] = [
                "id": server.id,
                "endpoint": server.addr,
                "expiresAt": server.tokenExpiresAt,
            ]
            if let nodeId = server.nodeId, !nodeId.isEmpty {
                item["nodeId"] = nodeId
            }
            if let clientId = server.tokenClientId, !clientId.isEmpty {
                item["clientId"] = clientId
            }
            return item
        }
        guard let data = try? JSONSerialization.data(withJSONObject: held),
              let json = String(data: data, encoding: .utf8)
        else { return "[]" }
        return json
    }
}
