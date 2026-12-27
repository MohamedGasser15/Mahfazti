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
            registrar.register(NativeAssistantButtonFactory(messenger: registrar.messenger()), withId: "com.mahfazti/assistant_button")
            registrar.register(NativeHistoryActionFactory(messenger: registrar.messenger()), withId: "com.mahfazti/history_action")
            FlutterMethodChannel(name: "com.mahfazti/history_action_capability", binaryMessenger: registrar.messenger())
                .setMethodCallHandler { call, result in
                    if call.method == "available" { result(true) } else { result(FlutterMethodNotImplemented) }
                }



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

private final class NativeHistoryActionFactory: NSObject, FlutterPlatformViewFactory {
    private let messenger: FlutterBinaryMessenger
    init(messenger: FlutterBinaryMessenger) { self.messenger = messenger }
    func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol { FlutterStandardMessageCodec.sharedInstance() }
    func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
        NativeHistoryAction(frame: frame, viewId: viewId, arguments: args as? [String: Any] ?? [:], messenger: messenger)
    }
}

private final class NativeHistoryAction: NSObject, FlutterPlatformView {
    private let button: UIButton
    private let channel: FlutterMethodChannel

    init(frame: CGRect, viewId: Int64, arguments: [String: Any], messenger: FlutterBinaryMessenger) {
        button = UIButton(type: .system)
        channel = FlutterMethodChannel(name: "com.mahfazti/history_action/\(viewId)", binaryMessenger: messenger)
        super.init()
        button.frame = CGRect(origin: .zero, size: frame.size)
        button.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        let dark = arguments["isDark"] as? Bool ?? false
        let background = dark ? UIColor.white : UIColor(white: 0.07, alpha: 1)
        let foreground = dark ? UIColor.black : UIColor.white
        button.overrideUserInterfaceStyle = dark ? .light : .dark
        if #available(iOS 26.0, *) {
            var configuration = UIButton.Configuration.prominentGlass()
            configuration.cornerStyle = .capsule
            configuration.baseBackgroundColor = background
            configuration.background.backgroundColor = background
            configuration.baseForegroundColor = foreground
            var title = AttributedString(arguments["title"] as? String ?? "New chat")
            title.font = .systemFont(ofSize: 14, weight: .bold)
            configuration.attributedTitle = title
            button.configuration = configuration
        } else {
            button.backgroundColor = background
            button.layer.cornerRadius = frame.height / 2
            button.setTitle(arguments["title"] as? String ?? "New chat", for: .normal)
            button.setTitleColor(foreground, for: .normal)
            button.titleLabel?.font = .systemFont(ofSize: 14, weight: .bold)
        }
        button.tintColor = foreground
        button.accessibilityLabel = arguments["title"] as? String
        button.addTarget(self, action: #selector(tapped), for: .touchUpInside)
    }

    @objc private func tapped() { channel.invokeMethod("onTap", arguments: nil) }
    func view() -> UIView { button }
}

private final class NativeAssistantButtonFactory: NSObject, FlutterPlatformViewFactory {
    private let messenger: FlutterBinaryMessenger
    init(messenger: FlutterBinaryMessenger) { self.messenger = messenger }
    func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol { FlutterStandardMessageCodec.sharedInstance() }
    func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
        NativeAssistantButton(frame: frame, viewId: viewId, arguments: args as? [String: Any] ?? [:], messenger: messenger)
    }
}

private final class NativeAssistantButton: NSObject, FlutterPlatformView {
    private let container: UIView
    private let channel: FlutterMethodChannel
    private weak var glassButton: UIButton?
    private weak var mascotView: UIImageView?
    private var idleImage: UIImage?
    private var blinkImage: UIImage?
    private var blinkTimer: Timer?
    private var isAnimatingReaction = false
    private let isDark: Bool
    private var isSelected: Bool
    private let activeBadge = UIView()

    init(frame: CGRect, viewId: Int64, arguments: [String: Any], messenger: FlutterBinaryMessenger) {
        container = UIView(frame: frame)
        container.backgroundColor = .clear
        channel = FlutterMethodChannel(name: "com.mahfazti/assistant_button/\(viewId)", binaryMessenger: messenger)
        isDark = arguments["isDark"] as? Bool ?? false
        isSelected = arguments["isSelected"] as? Bool ?? false
        super.init()
        container.overrideUserInterfaceStyle = isDark ? .dark : .light
        let button = UIButton(type: .system)
        glassButton = button
        if #available(iOS 26.0, *) {
            var config = UIButton.Configuration.glass()
            config.cornerStyle = .capsule
            button.configuration = config
        } else {
            button.backgroundColor = UIColor.secondarySystemBackground.withAlphaComponent(0.88)
            button.layer.cornerRadius = 32
        }
        button.frame = container.bounds
        button.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        button.addTarget(self, action: #selector(tapped), for: .touchUpInside)
        button.addTarget(self, action: #selector(pressBegan), for: .touchDown)
        button.addTarget(self, action: #selector(pressEnded), for: [.touchUpInside, .touchUpOutside, .touchCancel])
        let idleKey = FlutterDartProject.lookupKey(forAsset: "assets/icons/mahfouz_mono.png")
        if let path = Bundle.main.path(forResource: idleKey, ofType: nil) {
            idleImage = UIImage(contentsOfFile: path)
        }
        let blinkKey = FlutterDartProject.lookupKey(forAsset: "assets/icons/mahfouz_blink.png")
        if let path = Bundle.main.path(forResource: blinkKey, ofType: nil) {
            blinkImage = UIImage(contentsOfFile: path)
        }
        if let image = idleImage {
            activeBadge.translatesAutoresizingMaskIntoConstraints = false
            activeBadge.isUserInteractionEnabled = false
            activeBadge.layer.cornerRadius = 25
            activeBadge.clipsToBounds = true
            // Neutral Mahfazti palette circle behind the white mascot (like the reference)
            activeBadge.backgroundColor = isDark
                ? UIColor(white: 1.0, alpha: 0.16)
                : UIColor(white: 0.0, alpha: 0.12)
            activeBadge.alpha = isSelected ? 1 : 0
            button.addSubview(activeBadge)

            let imageView = UIImageView(image: image)
            imageView.translatesAutoresizingMaskIntoConstraints = false
            imageView.contentMode = .scaleAspectFit
            imageView.isUserInteractionEnabled = false
            button.addSubview(imageView)
            mascotView = imageView
            NSLayoutConstraint.activate([
                activeBadge.centerXAnchor.constraint(equalTo: button.centerXAnchor),
                activeBadge.centerYAnchor.constraint(equalTo: button.centerYAnchor),
                activeBadge.widthAnchor.constraint(equalToConstant: 50),
                activeBadge.heightAnchor.constraint(equalToConstant: 50),
                imageView.centerXAnchor.constraint(equalTo: button.centerXAnchor),
                imageView.centerYAnchor.constraint(equalTo: button.centerYAnchor),
                imageView.widthAnchor.constraint(equalToConstant: 58),
                imageView.heightAnchor.constraint(equalToConstant: 58)
            ])
        }
        let drag = UIPanGestureRecognizer(target: self, action: #selector(dragged(_:)))
        drag.cancelsTouchesInView = false
        button.addGestureRecognizer(drag)
        container.addSubview(button)
        channel.setMethodCallHandler { [weak self] call, result in
            if call.method == "setSelected", let selected = call.arguments as? Bool {
                self?.applySelected(selected, animated: true)
                result(nil)
            } else {
                result(FlutterMethodNotImplemented)
            }
        }
        applySelected(isSelected, animated: false)
        scheduleNextBlink()
    }

    private func applySelected(_ selected: Bool, animated: Bool) {
        isSelected = selected
        let targetAlpha: CGFloat = selected ? 1.0 : 0.0
        let targetBadgeTransform = selected ? CGAffineTransform.identity : CGAffineTransform(scaleX: 0.85, y: 0.85)
        let updates = {
            self.activeBadge.alpha = targetAlpha
            self.activeBadge.transform = targetBadgeTransform
        }
        if animated && !UIAccessibility.isReduceMotionEnabled {
            UIView.animate(withDuration: 0.22, delay: 0, options: [.beginFromCurrentState, .curveEaseOut, .allowUserInteraction], animations: updates)
        } else {
            updates()
        }
    }

    deinit {
        blinkTimer?.invalidate()
        blinkTimer = nil
    }

    private func scheduleNextBlink() {
        blinkTimer?.invalidate()
        guard blinkImage != nil, idleImage != nil else { return }
        let interval = Double.random(in: 5.0...8.0)
        blinkTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: false) { [weak self] _ in
            self?.performIdleBlink()
        }
    }

    private func performIdleBlink() {
        guard let mascotView = mascotView,
              let blinkImage = blinkImage,
              let idleImage = idleImage,
              !isAnimatingReaction,
              !UIAccessibility.isReduceMotionEnabled,
              container.window != nil else {
            scheduleNextBlink()
            return
        }
        mascotView.image = blinkImage
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) { [weak self] in
            guard let self = self else { return }
            if !self.isAnimatingReaction {
                self.mascotView?.image = idleImage
            }
            self.scheduleNextBlink()
        }
    }

    private func playGreetingReaction() {
        guard let mascotView = mascotView else { return }
        isAnimatingReaction = true
        if let blinkImage = blinkImage {
            mascotView.image = blinkImage
        }
        if !UIAccessibility.isReduceMotionEnabled {
            let hop = CAKeyframeAnimation(keyPath: "transform.translation.y")
            hop.values = [0, -3.5, 0]
            hop.keyTimes = [0, 0.4, 1]
            hop.duration = 0.34
            hop.timingFunctions = [
                CAMediaTimingFunction(name: .easeOut),
                CAMediaTimingFunction(name: .easeInEaseOut),
            ]
            mascotView.layer.add(hop, forKey: "hiHop")
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.32) { [weak self] in
            guard let self = self else { return }
            if let idleImage = self.idleImage {
                self.mascotView?.image = idleImage
            }
            self.isAnimatingReaction = false
            self.scheduleNextBlink()
        }
    }

    @objc private func pressBegan() {
        UIView.animate(withDuration: 0.16, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction]) {
            self.mascotView?.transform = CGAffineTransform(scaleX: 1.12, y: 1.12)
        }
    }

    @objc private func pressEnded() {
        UIView.animate(withDuration: 0.35, delay: 0, usingSpringWithDamping: 0.7,
                       initialSpringVelocity: 0, options: [.beginFromCurrentState, .allowUserInteraction]) {
            self.mascotView?.transform = .identity
        }
    }
    @objc private func dragged(_ gesture: UIPanGestureRecognizer) {
        guard let button = glassButton else { return }
        switch gesture.state {
        case .changed:
            let offset = gesture.translation(in: container)
            let upward = max(0, min(1, -offset.y / 90))
            let x = max(-6, min(6, offset.x * 0.12))
            button.transform = CGAffineTransform(translationX: x, y: -upward * 14)
                .scaledBy(x: 1 - upward * 0.08, y: 1 + upward * 0.40)
        case .ended, .cancelled, .failed:
            UIView.animate(withDuration: 0.45, delay: 0,
                           usingSpringWithDamping: 0.65, initialSpringVelocity: 0,
                           options: [.beginFromCurrentState, .allowUserInteraction]) {
                button.transform = .identity
            }
        default: break
        }
    }
    @objc private func tapped() {
        playGreetingReaction()
        channel.invokeMethod("onTap", arguments: nil)
    }
    func view() -> UIView { container }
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
        tabBar.selectedItem = items.indices.contains(selectedIndex) ? items[selectedIndex] : nil

        channel.setMethodCallHandler { [weak self] call, result in
            guard call.method == "setSelectedIndex",
                  let index = call.arguments as? Int,
                  let items = self?.tabBar.items else {
                result(FlutterMethodNotImplemented)
                return
            }
            self?.tabBar.selectedItem = items.indices.contains(index) ? items[index] : nil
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
