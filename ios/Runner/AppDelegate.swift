import UIKit
import WidgetKit
import Flutter
import ActivityKit
import FileProvider
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
    override func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        // No scene is connected yet at this point, and the scene delegate is
        // `FlutterSceneDelegate` (see UIApplicationSceneManifest), so there is
        // no subclass of ours to hook. Observing is what gets a UIWindowScene to
        // work with. Both fire again on every foreground, and both calls are
        // idempotent.
        NotificationCenter.default.addObserver(
            forName: UIScene.didActivateNotification,
            object: nil,
            queue: .main
        ) { note in
            guard let scene = note.object as? UIWindowScene else { return }
            DynamicIslandBrand.shared.install(in: scene)
            WindowControls.shared.install(in: scene)
            PrivacyBlur.shared.hideIfUnlocked()
        }

        // `willDeactivate` and not `didEnterBackground`: the switcher snapshot
        // is taken between the two, and by the latter it is already on file.
        // The cost is that a pulled-down notification centre or a system alert
        // also blurs for as long as it is up.
        NotificationCenter.default.addObserver(
            forName: UIScene.willDeactivateNotification,
            object: nil,
            queue: .main
        ) { note in
            guard let scene = note.object as? UIWindowScene else { return }
            PrivacyBlur.shared.show(in: scene)
        }

        // Subscribed at launch because delivery is on the system's schedule:
        // a payload for a crash arrives some time after the launch following
        // it, and a subscriber registered later simply misses that window.
        if #available(iOS 14.0, *) {
            CrashDiagnostics.shared.start()
        }

        // flutter_local_notifications answers through the app delegate, which
        // `FlutterAppDelegate` forwards to its plugins: without this, a
        // notification shown while the app is in front is not presented, and a
        // tap on one is not reported.
        UNUserNotificationCenter.current().delegate = self

        // TODO(appearance): remove after installs using the old alternate icon have migrated.
        if application.alternateIconName != nil {
            application.setAlternateIconName(nil)
        }

        return super.application(application, didFinishLaunchingWithOptions: launchOptions)
    }

    /// The `aps-environment` of the embedded provisioning profile.
    private static func apsEnvironment() -> String {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let data = try? Data(contentsOf: url),
              // A CMS envelope around a plist: the plist is the readable part.
              let text = String(data: data, encoding: .isoLatin1),
              let start = text.range(of: "<plist"),
              let end = text.range(of: "</plist>", range: start.upperBound..<text.endIndex),
              let plist = try? PropertyListSerialization.propertyList(
                  from: Data(text[start.lowerBound..<end.upperBound].utf8), format: nil
              ) as? [String: Any],
              let entitlements = plist["Entitlements"] as? [String: Any],
              let env = entitlements["aps-environment"] as? String
        else { return "production" }
        return env
    }

    /// A tap on a remote notification: answered, as nothing on the Dart side
    /// takes it yet. The plugin returns without calling the handler for any
    /// notification it did not post, as it does in `willPresent`.
    override func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        if response.notification.request.trigger is UNPushNotificationTrigger {
            completionHandler()
            return
        }
        super.userNotificationCenter(center, didReceive: response, withCompletionHandler: completionHandler)
    }

    /// A remote notification, homebase's, shown while the app is in front.
    ///
    /// flutter_local_notifications answers only the ones it posted, and never
    /// calls the handler for any other: a push arriving in front was dropped,
    /// neither shown nor kept in Notification Center.
    override func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        if notification.request.trigger is UNPushNotificationTrigger {
            completionHandler([.banner, .list, .sound])
            return
        }
        super.userNotificationCenter(center, willPresent: notification, withCompletionHandler: completionHandler)
    }

    func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
        GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
        setupMethodChannels(binaryMessenger: engineBridge.applicationRegistrar.messenger())
    }

    private func setupMethodChannels(binaryMessenger: FlutterBinaryMessenger) {
        // Its own channel: `main_chan` has one handler and the Dart side has
        // already given it to the terminal service. This one only ever carries
        // a nudge -- the payload still leaves through `takeOpenedShare` or
        // `takeOpenedLink`.
        let shareChannel = FlutterMethodChannel(name: "tech.lolli.toolbox/incoming_share", binaryMessenger: binaryMessenger)
        // Captured strongly, and that is the whole of it: the channel is a
        // local, so nothing else holds one. Captured weakly it was deallocated
        // the moment this method returned, and every later nudge went to nil --
        // the payload still arrived and still sat there until an unrelated
        // resume raised it, which is exactly the bug this closure is for.
        // There is no cycle to break: the closure is owned by `IncomingShare`,
        // not by the channel.
        IncomingShare.onArrival = {
            // Already on the main thread, since every URL callback is; hopped
            // explicitly anyway, because a channel call from anywhere else is
            // undefined rather than merely late.
            DispatchQueue.main.async {
                shareChannel.invokeMethod("opened", arguments: nil)
            }
        }

        // Pushed on change, and readable once: the first layout can report
        // before Dart has set its handler, and a push nobody hears is lost.
        let windowControlsChannel = FlutterMethodChannel(name: "tech.lolli.toolbox/window_controls", binaryMessenger: binaryMessenger)
        WindowControls.shared.onChange = { state in
            windowControlsChannel.invokeMethod("changed", arguments: state)
        }
        windowControlsChannel.setMethodCallHandler({(call: FlutterMethodCall, result: @escaping FlutterResult) -> Void in
            switch call.method {
            case "state":
                result(WindowControls.shared.state)
            default:
                result(FlutterMethodNotImplemented)
            }
        })

        let homeWidgetChannel = FlutterMethodChannel(name: "tech.lolli.toolbox/home_widget", binaryMessenger: binaryMessenger)
        homeWidgetChannel.setMethodCallHandler({(call: FlutterMethodCall, result: @escaping FlutterResult) -> Void in
            switch call.method {
            case "update":
                if #available(iOS 14.0, *) {
                    // Every kind: there are two home widgets now, and which
                    // one is placed is not knowable from here.
                    WidgetCenter.shared.reloadAllTimelines()
                }
                result(nil)
            default:
                result(FlutterMethodNotImplemented)
            }
        })

        // Sent synchronously from `sendAction`, so it is queued before the
        // text view's insert of the same paste.
        let textInputChannel = FlutterMethodChannel(name: "tech.lolli.toolbox/text_input", binaryMessenger: binaryMessenger)
        SBApplication.onPaste = { text in
            textInputChannel.invokeMethod("paste", arguments: text)
        }

        let mainChannel = FlutterMethodChannel(name: "tech.lolli.toolbox/main_chan", binaryMessenger: binaryMessenger)
        mainChannel.setMethodCallHandler({(call: FlutterMethodCall, result: @escaping FlutterResult) -> Void in
            switch call.method {
            case "updateHomeWidget":
                if #available(iOS 14.0, *) {
                    // Every kind: there are two home widgets now, and which
                    // one is placed is not knowable from here.
                    WidgetCenter.shared.reloadAllTimelines()
                }
                result(nil)
            // What MetricKit has reported since this was last asked. Cleared
            // by the read — the caller writes them into a log that persists,
            // and keeping a copy here would report the same crash forever.
            case "takeCrashDiagnostics":
                if #available(iOS 14.0, *) {
                    result(CrashDiagnostics.take())
                } else {
                    result(nil)
                }
            // Whether the system would let us put one up at all: refused per
            // app or device-wide in Settings, in which case `Activity.request`
            // fails and there is nothing in the failure to show a user. Cheap
            // and synchronous, unlike the two below.
            // Which APNs environment this build's tokens are for, from how it
            // was signed: a development profile says development; an App
            // Store or TestFlight build has no profile and is production.
            case "apsEnvironment":
                result(Self.apsEnvironment())
            case "liveActivityAvailable":
                if #available(iOS 16.2, *) {
                    result(ActivityAuthorizationInfo().areActivitiesEnabled)
                } else {
                    result(false)
                }
            // The two Live Activity cases below answer from inside the Task,
            // not after starting it. ActivityKit is what takes the time here,
            // and none of it may run on this thread; replying only once it is
            // done is also what keeps the Dart side's queue ordering these
            // calls.
            //
            // No `startLiveActivity`: `update` starts one when there is none,
            // which is the only way Dart has ever raised one. The case existed
            // with nothing on the other side of the channel to call it.
            case "updateLiveActivity":
                if #available(iOS 16.2, *), let payload = call.arguments as? String {
                    Task {
                        await LiveActivityManager.shared.update(json: payload)
                        result(nil)
                    }
                } else {
                    result(nil)
                }
            case "stopLiveActivity":
                if #available(iOS 16.2, *) {
                    Task {
                        await LiveActivityManager.shared.stop()
                        result(nil)
                    }
                } else {
                    result(nil)
                }
            case "setIslandBrandColors":
                if let args = call.arguments as? [String: Any],
                   let bg = args["bg"] as? Int,
                   let fg = args["fg"] as? Int {
                    DynamicIslandBrand.shared.setColors(background: bg, foreground: fg)
                }
                result(nil)
            // The Files app lists the systems again (`ios/LinuxFiles`).
            case "linuxSystemsChanged":
                NSFileProviderManager.default.signalEnumerator(for: .rootContainer) { _ in }
                result(nil)
            // Whether something is in flight that suspension would cut off:
            // see [InFlightWork].
            case "setInFlightWork":
                InFlightWork.set(call.arguments as? Bool ?? false)
                result(nil)
            case "setPrivacyBlur":
                PrivacyBlur.shared.isEnabled = call.arguments as? Bool ?? false
                result(nil)
            case "setPrivacyBlurLocked":
                PrivacyBlur.shared.setLocked(call.arguments as? Bool ?? false)
                result(nil)
            case "publishWidgetServers":
                guard let payload = call.arguments as? String else {
                    result(false)
                    return
                }
                result(Self.publishWidgetServers(payload))
            case "widgetTokenState":
                result(Self.widgetTokenState())
            // A `.sbxsrv` the platform handed this app — see [IncomingShare]
            // and [SceneDelegate], which is where it is picked up.
            case "takeOpenedShare":
                result(IncomingShare.take())
            // A `serverbox://` link, held the same way.
            case "takeOpenedLink":
                result(IncomingShare.takeLink())
            default:
                result(FlutterMethodNotImplemented)
            }
        })
    }

    /// Splits `WidgetSync`'s payload between the two containers: the list into
    /// the App Group, every token into the shared Keychain.
    ///
    /// A server whose entry carries no `token` keeps whatever is already
    /// stored for it. The app publishes the full list on every change, and an
    /// agent that happened to be unreachable when it did so must not cost the
    /// widget the credential it was working with — the entry's `expiresAt` is
    /// zero in that case, so nothing here claims it has one either.
    private static func publishWidgetServers(_ payload: String) -> Bool {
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
            // Only while the entry still names the endpoint the stored
            // credential was minted against. A token is scoped to one agent,
            // so after an address change the held one is not a credential the
            // widget can fall back on — it is a request that will be refused,
            // and an `expiresAt` inherited alongside it would report a working
            // credential and stop anything asking for a real one.
            let sameEndpoint = stored?.addr == addr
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
            let token = entry["token"] as? String
            let hasNewToken = token != nil && !(token!.isEmpty)
            var tokenPersisted = true
            if let token, !token.isEmpty {
                tokenPersisted = WidgetStore.setToken(token, for: id)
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
            }
            let expiresAt = (entry["expiresAt"] as? NSNumber)?.intValue ?? 0
            let persistedNodeId: String? = (hasNewToken && tokenPersisted)
                ? entryNodeId
                : (sameEndpoint ? stored?.nodeId : nil)
            servers.append(
                WidgetServer(
                    id: id,
                    name: entry["name"] as? String ?? addr,
                    addr: addr,
                    fallbackAddr: (entry["fallbackAddr"] as? String).flatMap { $0.isEmpty ? nil : $0 },
                    certSha256: entry["certSha256"] as? String,
                    allowInsecure: entry["allowInsecure"] as? Bool ?? false,
                    // Kept from the stored entry when this push brought no
                    // token or replacement storage failed on the same endpoint,
                    // so a transient failure does not advance metadata or claim
                    // a missing key.
                    tokenExpiresAt: (tokenPersisted && expiresAt > 0)
                        ? expiresAt
                        : (sameEndpoint ? stored?.tokenExpiresAt ?? 0 : 0),
                    nodeId: persistedNodeId
                )
            )
        }

        if !WidgetStore.setServers(servers) {
            allPersisted = false
        }
        if #available(iOS 14.0, *) {
            WidgetCenter.shared.reloadAllTimelines()
        }
        return allPersisted
    }

    /// What is actually held, as JSON — never the tokens themselves.
    ///
    /// The Keychain is consulted per server rather than trusting the stored
    /// `tokenExpiresAt`, because the two can disagree: a restore brings back
    /// one container without the other, and a renewal decision made from a
    /// deadline whose credential no longer exists would skip the server
    /// forever.
    private static func widgetTokenState() -> String {
        let held = WidgetStore.servers().compactMap { server -> [String: Any]? in
            guard WidgetStore.token(for: server.id) != nil else { return nil }
            var item: [String: Any] = [
                "id": server.id,
                "endpoint": server.addr,
                "expiresAt": server.tokenExpiresAt,
            ]
            if let nodeId = server.nodeId, !nodeId.isEmpty {
                item["nodeId"] = nodeId
            }
            return item
        }
        guard let data = try? JSONSerialization.data(withJSONObject: held),
              let json = String(data: data, encoding: .utf8)
        else { return "[]" }
        return json
    }

    override func application(_ app: UIApplication, open url: URL, options: [UIApplication.OpenURLOptionsKey : Any] = [:]) -> Bool {
        if url.scheme == "https" || url.scheme == "http" {
            UIApplication.shared.open(url)
        } else {
            // Pass
        }
        return true
    }

    override func application(_ application: UIApplication, didDiscardSceneSessions sceneSessions: Set<UISceneSession>) {
        // UIScene apps use this callback when the user closes the app from the
        // app switcher. applicationWillTerminate is not reliable for that path.
        //
        // Deliberately no `super`. This is an optional UIApplicationDelegate
        // method and FlutterAppDelegate does not implement it, so forwarding
        // raises NSInvalidArgumentException and terminates the app. Checked
        // with `otool -oV Flutter`: the selector is in the protocol's name
        // table with no imp behind it.
        if #available(iOS 16.2, *) {
            Task { await LiveActivityManager.shared.stop() }
        }
    }

    override func applicationWillTerminate(_ application: UIApplication) {
        // Stop Live Activity when app is about to terminate
        if #available(iOS 16.2, *) {
            Task { await LiveActivityManager.shared.stop() }
        }
        // This one FlutterAppDelegate does implement, and it is how registered
        // plugins hear that the app is going away.
        super.applicationWillTerminate(application)
    }
}

/// Background time for work running when the app leaves the foreground: a
/// file transfer, an Agent reply.
///
/// Without it the process is suspended at once, and the connection under the
/// work is often gone by the time it resumes. The system grants about half a
/// minute, not indefinitely: once it runs out the task is ended here, as the
/// expiration handler must, and the work is suspended with the app. Asked for
/// again when the app is back in the foreground, for the next time it leaves.
private enum InFlightWork {
    private static var task: UIBackgroundTaskIdentifier = .invalid
    private static var inFlight = false
    private static var foreground: NSObjectProtocol?

    static func set(_ inFlight: Bool) {
        self.inFlight = inFlight
        guard inFlight else {
            end(task)
            return
        }
        if foreground == nil {
            foreground = NotificationCenter.default.addObserver(
                forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main
            ) { _ in begin() }
        }
        begin()
    }

    private static func begin() {
        guard inFlight, task == .invalid else { return }
        // The handler ends the task it was registered for, never whichever
        // one is current when it runs: an expiry still queued when Dart turns
        // the work off and on again would otherwise end the new task.
        var id = UIBackgroundTaskIdentifier.invalid
        id = UIApplication.shared.beginBackgroundTask(withName: "InFlightWork") {
            end(id)
        }
        task = id
    }

    private static func end(_ id: UIBackgroundTaskIdentifier) {
        guard id != .invalid else { return }
        UIApplication.shared.endBackgroundTask(id)
        if task == id { task = .invalid }
    }
}

/// The app's `UIApplication`, for the one action it has to see first: paste.
///
/// The system edit menu's Paste and ⌘V reach Flutter's text view as
/// `insertText` of the clipboard, which Dart cannot tell from typing. The
/// terminal has to: a paste is sent bracketed, so a shell does not run its
/// lines as it receives them. Told here, before `super` delivers the action,
/// the message reaches Dart ahead of the insert it describes.
@objc(SBApplication)
final class SBApplication: UIApplication {
    static var onPaste: ((String) -> Void)?

    override func sendAction(_ action: Selector, to target: Any?, from sender: Any?, for event: UIEvent?) -> Bool {
        // Read in the paste the user asked for, as the text view's own read
        // is, so no permission prompt. The text is what lets Dart tell the
        // insert from an update that comes before it.
        if action == #selector(UIResponderStandardEditActions.paste(_:)),
           UIPasteboard.general.hasStrings,
           let text = UIPasteboard.general.string {
            SBApplication.onPaste?(text)
        }
        return super.sendAction(action, to: target, from: sender, for: event)
    }
}
