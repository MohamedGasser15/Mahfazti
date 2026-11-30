import Flutter
import UIKit
import WatchConnectivity

@main
@objc class AppDelegate: FlutterAppDelegate, WCSessionDelegate {
    
    private var flutterChannel: FlutterMethodChannel?
    
    override func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        
        print("🚀🚀🚀 APP DELEGATE STARTED 🚀🚀🚀")
    
        GeneratedPluginRegistrant.register(with: self)

        if let registrar = registrar(forPlugin: "MahfaztiNativeTabBar") {
            registrar.register(
                NativeTabBarFactory(messenger: registrar.messenger()),
                withId: "com.mahfazti/native_tab_bar"
            )
        }
        
        if WCSession.isSupported() {
            WCSession.default.delegate = self
            WCSession.default.activate()
        }
        
        // ✅ استنى الـ UI يتجهز بـ timer
        setupFlutterChannelWhenReady()

        return super.application(application, didFinishLaunchingWithOptions: launchOptions)
    }

    override func application(
        _ app: UIApplication,
        open url: URL,
        options: [UIApplication.OpenURLOptionsKey: Any] = [:]
    ) -> Bool {
        return super.application(app, open: url, options: options)
    }
    
    private func setupFlutterChannelWhenReady() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
            guard self.flutterChannel == nil else { return }
            
            // ✅ ابحث في كل الـ scenes والـ windows
            var found = false
            for scene in UIApplication.shared.connectedScenes {
                guard let windowScene = scene as? UIWindowScene else { continue }
                for window in windowScene.windows {
                    if let controller = window.rootViewController as? FlutterViewController {
                        self.flutterChannel = FlutterMethodChannel(
                            name: "com.mahfazti.watch/connector",
                            binaryMessenger: controller.binaryMessenger
                        )
                        self.flutterChannel?.setMethodCallHandler { [weak self] call, result in
                            if call.method == "sendDataToWatch",
                               let args = call.arguments as? [String: Any] {
                                self?.sendDataToWatch(args)
                                result(true)
                            } else {
                                result(FlutterMethodNotImplemented)
                            }
                        }
                        print("✅ Flutter channel ready!")
                        found = true
                        break
                    }
                }
                if found { break }
            }
            
            if !found {
                print("❌ Not found yet, retrying...")
                self.setupFlutterChannelWhenReady()
            }
        }
    }
    
    // ── استقبال Messages من الـ Watch ──
    func session(
        _ session: WCSession,
        didReceiveMessage message: [String: Any],
        replyHandler: @escaping ([String: Any]) -> Void
    ) {
        guard let action = message["action"] as? String else {
            replyHandler(["error": "no action"])
            return
        }
        print("📱 Watch → iPhone: \(action)")
        
        DispatchQueue.main.async { [weak self] in
            guard let channel = self?.flutterChannel else {
                print("❌ Channel not ready!")
                replyHandler(["error": "channel not ready"])
                return
            }
            switch action {
            case "getHomeData":
                channel.invokeMethod("getHomeData", arguments: nil) { result in
                    print("📱 Flutter replied: \(String(describing: result))")
                    if let data = result as? [String: Any] {
                        replyHandler(data)
                    } else {
                        replyHandler(["totalBalance": 0.0, "totalDeposits": 0.0, "totalWithdrawals": 0.0, "recentTransactions": []])
                    }
                }
            case "parseVoice":
                let text = message["text"] as? String ?? ""
                let language = message["language"] as? String ?? "en"
                channel.invokeMethod("parseVoice", arguments: ["text": text, "language": language]) { result in
                    replyHandler(result as? [String: Any] ?? ["isSuccess": false])
                }
            case "addTransaction":
                let amount = (message["amount"] as? NSNumber)?.doubleValue ?? 0
                let type = message["type"] as? String ?? "Withdrawal"
                let category = message["category"] as? String ?? "Other"
                channel.invokeMethod("addTransaction", arguments: ["amount": amount, "type": type, "category": category]) { result in
                    replyHandler(["success": result as? Bool ?? false])
                }
            default:
                replyHandler(["error": "unknown action"])
            }
        }
    }
    
    private func sendDataToWatch(_ data: [String: Any]) {
        guard WCSession.default.activationState == .activated else { return }
        if WCSession.default.isReachable {
            WCSession.default.sendMessage(data, replyHandler: nil) { error in
                print("Send error: \(error)")
            }
        } else {
            try? WCSession.default.updateApplicationContext(data)
        }
    }
    
    func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) {
        print("📱 WCSession: \(state.rawValue)")
    }
    func sessionDidBecomeInactive(_ session: WCSession) {}
    func sessionDidDeactivate(_ session: WCSession) { WCSession.default.activate() }
}

private final class NativeTabBarFactory: NSObject, FlutterPlatformViewFactory {
    private let messenger: FlutterBinaryMessenger

    init(messenger: FlutterBinaryMessenger) {
        self.messenger = messenger
        super.init()
    }

    func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
        FlutterStandardMessageCodec.sharedInstance()
    }

    func create(
        withFrame frame: CGRect,
        viewIdentifier viewId: Int64,
        arguments args: Any?
    ) -> FlutterPlatformView {
        NativeTabBarPlatformView(
            frame: frame,
            viewId: viewId,
            arguments: args as? [String: Any] ?? [:],
            messenger: messenger
        )
    }
}

private final class NativeTabBarPlatformView: NSObject, FlutterPlatformView, UITabBarDelegate {
    private let tabBar: UITabBar
    private let channel: FlutterMethodChannel

    init(
        frame: CGRect,
        viewId: Int64,
        arguments: [String: Any],
        messenger: FlutterBinaryMessenger
    ) {
        tabBar = UITabBar(frame: frame)
        channel = FlutterMethodChannel(
            name: "com.mahfazti/native_tab_bar/\(viewId)",
            binaryMessenger: messenger
        )
        super.init()

        let isDark = arguments["isDark"] as? Bool ?? false
        tabBar.overrideUserInterfaceStyle = isDark ? .dark : .light
        tabBar.delegate = self

        let appearance = UITabBarAppearance()
        appearance.configureWithDefaultBackground()
        appearance.shadowColor = .clear
        appearance.shadowImage = UIImage()

        let tintColor: UIColor
        if let rawTint = arguments["tintColor"] as? NSNumber {
            let argb = rawTint.uint32Value
            tintColor = UIColor(
                red: CGFloat((argb >> 16) & 0xFF) / 255,
                green: CGFloat((argb >> 8) & 0xFF) / 255,
                blue: CGFloat(argb & 0xFF) / 255,
                alpha: CGFloat((argb >> 24) & 0xFF) / 255
            )
        } else {
            tintColor = isDark ? .white : UIColor(red: 24/255, green: 24/255, blue: 27/255, alpha: 1)
        }

        tabBar.tintColor = tintColor
        appearance.stackedLayoutAppearance.selected.iconColor = tintColor
        appearance.stackedLayoutAppearance.selected.titleTextAttributes = [
            .foregroundColor: tintColor
        ]

        let unselectedColor = isDark
            ? UIColor(white: 1.0, alpha: 0.50)
            : UIColor(white: 0.0, alpha: 0.45)
        tabBar.unselectedItemTintColor = unselectedColor
        appearance.stackedLayoutAppearance.normal.iconColor = unselectedColor
        appearance.stackedLayoutAppearance.normal.titleTextAttributes = [
            .foregroundColor: unselectedColor
        ]

        tabBar.standardAppearance = appearance
        if #available(iOS 15.0, *) {
            tabBar.scrollEdgeAppearance = appearance
        }

        let items = (arguments["items"] as? [[String: String]] ?? []).map { item in
            let iconName = item["icon"] ?? "circle"
            let selectedIconName = item["selectedIcon"] ?? "circle.fill"
            let fallbackIcon = iconName == "wallet.bifold" ? "creditcard" : "chart.bar"
            let fallbackSelectedIcon = iconName == "wallet.bifold" ? "creditcard.fill" : "chart.bar.fill"
            let image = UIImage(systemName: iconName) ?? UIImage(systemName: fallbackIcon)
            let selectedImage = UIImage(systemName: selectedIconName)
                ?? UIImage(systemName: fallbackSelectedIcon)
            return UITabBarItem(
                title: item["title"],
                image: image,
                selectedImage: selectedImage
            )
        }
        tabBar.items = items
        let selectedIndex = arguments["selectedIndex"] as? Int ?? 0
        if items.indices.contains(selectedIndex) {
            tabBar.selectedItem = items[selectedIndex]
        }

        channel.setMethodCallHandler { [weak self] call, result in
            guard call.method == "setSelectedIndex",
                  let index = call.arguments as? Int,
                  let items = self?.tabBar.items,
                  items.indices.contains(index) else {
                result(FlutterMethodNotImplemented)
                return
            }
            self?.tabBar.selectedItem = items[index]
            result(nil)
        }
    }

    func view() -> UIView { tabBar }

    func tabBar(_ tabBar: UITabBar, didSelect item: UITabBarItem) {
        guard let index = tabBar.items?.firstIndex(of: item) else { return }
        channel.invokeMethod("onTabSelected", arguments: index)
    }

    deinit {
        channel.setMethodCallHandler(nil)
    }
}
