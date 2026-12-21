
//  AltStore/TabBarController.swift
//  TabBarController.swift
//  AltStore
//

@preconcurrency import UIKit
import CoreData
import Darwin
import Network
import Minimuxer
import SideSign

extension Notification.Name {
    static let anisetteActiveServerDidChange = Notification.Name("SideStore.AnisetteActiveServerDidChange")
}

private enum DiagnosticSerialHelper {
    static func normalize(_ raw: String?) -> String {
        guard let raw else { return "" }
        var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .replacingOccurrences(of: ":", with: "")
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "-", with: "")
        if cleaned.hasPrefix("0x") {
            cleaned = String(cleaned.dropFirst(2))
        }
        while cleaned.count > 1 && cleaned.first == "0" {
            cleaned.removeFirst()
        }
        return cleaned
    }

    static func conciseServerName(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.lowercased().hasPrefix("sidestore ") {
            let dropped = String(trimmed.dropFirst("SideStore ".count)).trimmingCharacters(in: .whitespacesAndNewlines)
            if !dropped.isEmpty {
                return dropped
            }
        }
        return trimmed
    }
}

private enum DiagnosticNetworkProbe {
    static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 2.0
        config.timeoutIntervalForResource = 2.2
        config.waitsForConnectivity = false
        config.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        config.urlCache = nil
        config.httpCookieStorage = nil
        config.httpMaximumConnectionsPerHost = 6
        return URLSession(configuration: config)
    }()

    /// Kiểm tra nhanh thiết bị có mạng Internet hay đang Mất mạng / Chế độ máy bay
    static func hasActiveInternetConnection() async -> Bool {
        // Kiểm tra nhanh bảng định tuyến socket ngoài (loại bỏ trường hợp chỉ có mỗi utun nội bộ 10.7.x.x ở Chế độ máy bay)
        if !hasExternalNetworkInterface() {
            return false
        }

        return await withCheckedContinuation { continuation in
            let monitor = NWPathMonitor()
            let queue = DispatchQueue(label: "SideStore.DiagnosticNetworkCheck")
            final class ResumeGate: @unchecked Sendable {
                private let lock = NSLock()
                private var resumed = false
                func tryEnter() -> Bool {
                    lock.lock()
                    defer { lock.unlock() }
                    if resumed { return false }
                    resumed = true
                    return true
                }
            }
            let gate = ResumeGate()

            monitor.pathUpdateHandler = { path in
                guard gate.tryEnter() else { return }
                monitor.cancel()
                let satisfied = (path.status == .satisfied) && (
                    path.usesInterfaceType(.wifi) ||
                    path.usesInterfaceType(.cellular) ||
                    path.usesInterfaceType(.wiredEthernet)
                )
                continuation.resume(returning: satisfied)
            }
            monitor.start(queue: queue)

            queue.asyncAfter(deadline: .now() + 0.6) {
                guard gate.tryEnter() else { return }
                let currentPath = monitor.currentPath
                monitor.cancel()
                let satisfied = (currentPath.status == .satisfied) && (
                    currentPath.usesInterfaceType(.wifi) ||
                    currentPath.usesInterfaceType(.cellular) ||
                    currentPath.usesInterfaceType(.wiredEthernet)
                )
                continuation.resume(returning: satisfied)
            }
        }
    }

    private static func hasExternalNetworkInterface() -> Bool {
        #if targetEnvironment(simulator)
        return true
        #else
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let firstAddr = ifaddr else { return false }
        defer { freeifaddrs(ifaddr) }

        var ptr: UnsafeMutablePointer<ifaddrs>? = firstAddr
        while let current = ptr {
            let flags = Int32(current.pointee.ifa_flags)
            let isUp = (flags & IFF_UP) != 0 && (flags & IFF_RUNNING) != 0
            let isLoopback = (flags & IFF_LOOPBACK) != 0

            if isUp && !isLoopback,
               let namePtr = current.pointee.ifa_name,
               let addr = current.pointee.ifa_addr {
                let name = String(cString: namePtr)
                // en* (Wi-Fi/Ethernet), pdp_ip* (Cellular 4G/5G), bridge*
                if name.hasPrefix("en") || name.hasPrefix("pdp_ip") || name.hasPrefix("bridge") {
                    let family = Int32(addr.pointee.sa_family)
                    if family == AF_INET {
                        let sin = addr.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { $0.pointee }
                        var buffer = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
                        var addrCopy = sin.sin_addr
                        inet_ntop(AF_INET, &addrCopy, &buffer, socklen_t(INET_ADDRSTRLEN))
                        let ip = String(cString: buffer)
                        if !ip.isEmpty && !ip.hasPrefix("169.254.") && ip != "0.0.0.0" {
                            return true
                        }
                    } else if family == AF_INET6 {
                        let sin6 = addr.withMemoryRebound(to: sockaddr_in6.self, capacity: 1) { $0.pointee }
                        var buffer = [CChar](repeating: 0, count: Int(INET6_ADDRSTRLEN))
                        var addr6Copy = sin6.sin6_addr
                        inet_ntop(AF_INET6, &addr6Copy, &buffer, socklen_t(INET6_ADDRSTRLEN))
                        let ip6 = String(cString: buffer).lowercased()
                        if !ip6.isEmpty && !ip6.hasPrefix("fe80:") && ip6 != "::1" {
                            return true
                        }
                    }
                }
            }
            ptr = current.pointee.ifa_next
        }
        return false
        #endif
    }
}

private struct ServerCheckTimeoutError: LocalizedError, Sendable {
    var errorDescription: String? {
        return "Quá thời gian phản hồi"
    }
}

@MainActor
private final class MainActorBox<Value> {
    var value: Value?
}

private struct DiagnosticCSSTheme {
    static let white = UIColor.white
    static let cardBackground = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 27/255, green: 31/255, blue: 48/255, alpha: 1.0)
            : UIColor.white
    }
    static let pureBlack = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 243/255, green: 246/255, blue: 252/255, alpha: 1.0)
            : UIColor(red: 15/255, green: 20/255, blue: 32/255, alpha: 1.0)
    }
    static let subText = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 175/255, green: 186/255, blue: 210/255, alpha: 1.0)
            : UIColor(red: 82/255, green: 92/255, blue: 112/255, alpha: 1.0)
    }
    static let light = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 36/255, green: 42/255, blue: 62/255, alpha: 1.0)
            : UIColor(red: 245/255, green: 248/255, blue: 255/255, alpha: 1.0)
    }
    static let border = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(white: 1.0, alpha: 0.11)
            : UIColor(red: 220/255, green: 226/255, blue: 236/255, alpha: 1.0)
    }
    static let innerBorder = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(white: 1.0, alpha: 0.09)
            : UIColor(red: 222/255, green: 229/255, blue: 240/255, alpha: 1.0)
    }
    static let popupBorder = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(white: 1.0, alpha: 0.16)
            : UIColor.white.withAlphaComponent(0.88)
    }
    static let cardShadow = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor.black.withAlphaComponent(0.32)
            : UIColor(red: 0/255, green: 123/255, blue: 255/255, alpha: 0.09)
    }
    static let dimBackdrop = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor.black.withAlphaComponent(0.65)
            : UIColor.black.withAlphaComponent(0.48)
    }
    static let blue = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 64/255, green: 156/255, blue: 255/255, alpha: 1.0)
            : UIColor(red: 0/255, green: 122/255, blue: 255/255, alpha: 1.0)
    }
    static let bluePressed = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 36/255, green: 128/255, blue: 235/255, alpha: 1.0)
            : UIColor(red: 0/255, green: 98/255, blue: 214/255, alpha: 1.0)
    }
    static let purple = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 162/255, green: 120/255, blue: 248/255, alpha: 1.0)
            : UIColor(red: 111/255, green: 66/255, blue: 193/255, alpha: 1.0)
    }
    static let indigo = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 130/255, green: 128/255, blue: 255/255, alpha: 1.0)
            : UIColor(red: 88/255, green: 86/255, blue: 214/255, alpha: 1.0)
    }
    static let teal = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 52/255, green: 205/255, blue: 228/255, alpha: 1.0)
            : UIColor(red: 20/255, green: 155/255, blue: 178/255, alpha: 1.0)
    }
    static let orange = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 255/255, green: 154/255, blue: 56/255, alpha: 1.0)
            : UIColor(red: 245/255, green: 122/255, blue: 16/255, alpha: 1.0)
    }
    static let green = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 56/255, green: 212/255, blue: 96/255, alpha: 1.0)
            : UIColor(red: 36/255, green: 162/255, blue: 68/255, alpha: 1.0)
    }
    static let red = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 255/255, green: 88/255, blue: 104/255, alpha: 1.0)
            : UIColor(red: 220/255, green: 53/255, blue: 69/255, alpha: 1.0)
    }
    static let magenta = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 255/255, green: 82/255, blue: 142/255, alpha: 1.0)
            : UIColor(red: 228/255, green: 30/255, blue: 99/255, alpha: 1.0)
    }

    static let bgGradientStartColor = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 17/255, green: 19/255, blue: 31/255, alpha: 1.0)
            : UIColor(red: 243/255, green: 226/255, blue: 255/255, alpha: 1.0)
    }
    static let bgGradientEndColor = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 12/255, green: 23/255, blue: 38/255, alpha: 1.0)
            : UIColor(red: 224/255, green: 246/255, blue: 255/255, alpha: 1.0)
    }

    static let heroStartColor = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 22/255, green: 106/255, blue: 228/255, alpha: 0.92)
            : UIColor(red: 0/255, green: 123/255, blue: 255/255, alpha: 0.95)
    }
    static let heroEndColor = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 98/255, green: 54/255, blue: 184/255, alpha: 0.90)
            : UIColor(red: 111/255, green: 66/255, blue: 193/255, alpha: 0.92)
    }
    static var heroStart: CGColor { heroStartColor.cgColor }
    static var heroEnd: CGColor { heroEndColor.cgColor }

    static let cornerRadius: CGFloat = 18.0
}

private final class DiagnosticGradientBackgroundView: UIView {
    override class var layerClass: AnyClass {
        return CAGradientLayer.self
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupGradient()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupGradient()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if previousTraitCollection?.hasDifferentColorAppearance(comparedTo: traitCollection) == true {
            updateGradientColors()
        }
    }

    private func setupGradient() {
        guard let gradientLayer = self.layer as? CAGradientLayer else { return }
        gradientLayer.startPoint = CGPoint(x: 0.0, y: 0.0)
        gradientLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
        updateGradientColors()
    }

    private func updateGradientColors() {
        guard let gradientLayer = self.layer as? CAGradientLayer else { return }
        gradientLayer.colors = [
            DiagnosticCSSTheme.bgGradientStartColor.resolvedColor(with: traitCollection).cgColor,
            DiagnosticCSSTheme.bgGradientEndColor.resolvedColor(with: traitCollection).cgColor
        ]
    }
}

/// View Gradient chuyên dụng cho Header để tránh lỗi CAGradientLayer che mất hoặc làm ẩn chữ tiêu đề
private final class DiagnosticHeroGradientView: UIView {
    override class var layerClass: AnyClass {
        return CAGradientLayer.self
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        configureGradient()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        configureGradient()
    }

    private func configureGradient() {
        guard let grad = self.layer as? CAGradientLayer else { return }
        grad.colors = [
            DiagnosticCSSTheme.heroStartColor.resolvedColor(with: traitCollection).cgColor,
            DiagnosticCSSTheme.heroEndColor.resolvedColor(with: traitCollection).cgColor
        ]
        grad.startPoint = CGPoint(x: 0.0, y: 0.0)
        grad.endPoint = CGPoint(x: 1.0, y: 1.0)
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if previousTraitCollection?.hasDifferentColorAppearance(comparedTo: traitCollection) == true {
            configureGradient()
        }
    }
}

// MARK: - Mô hình dữ liệu Chẩn đoán dùng chung (Shared Diagnostic Models)

enum DiagnosticCheckState: Sendable {
    case idle
    case running(String)
    case success(String)
    case warning(String)
    case failure(String)

    var isHealthy: Bool {
        if case .success = self { return true }
        return false
    }

    var messageText: String {
        switch self {
        case .idle: return "Chưa kiểm tra"
        case .running(let m), .success(let m), .warning(let m), .failure(let m): return m
        }
    }
}

struct VerifiedAnisetteServerInfo: Sendable, Hashable {
    let name: String
    let address: String
    let pingMs: Int
    let totalMs: Int
    let testedAppName: String
    let adiBlobBase64: String?
    let isV3: Bool
    let verifiedViaPortalAppID: Bool

    init(
        name: String,
        address: String,
        pingMs: Int,
        totalMs: Int,
        testedAppName: String,
        adiBlobBase64: String? = nil,
        isV3: Bool = true,
        verifiedViaPortalAppID: Bool = true
    ) {
        self.name = name
        self.address = address
        self.pingMs = pingMs
        self.totalMs = totalMs
        self.testedAppName = testedAppName
        self.adiBlobBase64 = adiBlobBase64
        self.isV3 = isV3
        self.verifiedViaPortalAppID = verifiedViaPortalAppID
    }

    var protocolBadgeText: String {
        return isV3 ? " • V3" : " • V1"
    }

    func isPreferredBefore(_ other: VerifiedAnisetteServerInfo) -> Bool {
        if self.isV3 != other.isV3 {
            return self.isV3 && !other.isV3
        }
        if self.pingMs != other.pingMs {
            return self.pingMs < other.pingMs
        }
        return self.totalMs < other.totalMs
    }
}

enum AnisetteScanSummary: Sendable {
    case skippedNotSignedIn
    case skippedNoNetwork
    case currentServerHealthy(serverLabel: String, pingMs: Int, totalMs: Int)
    case appleAccountIssue(serverLabel: String, errorDetail: String)
    case scanningAlternativesLive(
        failedServerLabel: String,
        failedReason: String,
        progressText: String,
        foundHealthyServers: [VerifiedAnisetteServerInfo],
        completedCount: Int,
        totalOtherCount: Int
    )
    case currentFailedFoundAlternatives(
        failedServerLabel: String,
        failedReason: String,
        healthyServers: [VerifiedAnisetteServerInfo],
        totalScannedOtherCount: Int
    )
    case allServersFailed(
        failedServerLabel: String,
        totalScannedCount: Int,
        lastErrorDetail: String
    )

    var isAnisetteHealthy: Bool {
        switch self {
        case .currentServerHealthy, .skippedNotSignedIn, .skippedNoNetwork:
            return true
        case .appleAccountIssue, .scanningAlternativesLive, .currentFailedFoundAlternatives, .allServersFailed:
            return false
        }
    }
}

struct FullSystemDiagnosticReport: Sendable {
    let timestamp: Date
    let stepStates: [DiagnosticCheckState]
    let step5InstalledAppCount: Int?
    let remediationTips: [String]
    let anisetteSummary: AnisetteScanSummary?

    var isCompletelyHealthy: Bool {
        let allStepsOK = stepStates.allSatisfy { $0.isHealthy }
        if !allStepsOK { return false }
        if let summary = anisetteSummary {
            if case .currentServerHealthy = summary { return true }
            return false
        }
        return true
    }
}

// MARK: - TabBarController

extension TabBarController
{
    fileprivate enum Tab: Int, CaseIterable
    {
        case news
        case sources
        case browse
        case myApps
        case settings

        var vietnameseTitle: String {
            switch self {
            case .news:     return "Tổng quan"
            case .sources:  return "Sửa lỗi"
            case .browse:   return "Kho App"
            case .myApps:   return "Ứng dụng"
            case .settings: return "Cài đặt"
            }
        }

        var normalSymbolName: String {
            switch self {
            case .news:     return "checkmark.shield"
            case .sources:  return "wrench.and.screwdriver"
            case .browse:   return "square.grid.2x2"
            case .myApps:   return "square.stack.3d.up"
            case .settings: return "gearshape"
            }
        }

        var selectedSymbolName: String {
            switch self {
            case .news:     return "checkmark.shield.fill"
            case .sources:  return "wrench.and.screwdriver.fill"
            case .browse:   return "square.grid.2x2.fill"
            case .myApps:   return "square.stack.3d.up.fill"
            case .settings: return "gearshape.fill"
            }
        }
    }
}

final class TabBarController: UITabBarController, UITabBarControllerDelegate
{
    private var initialSegue: (identifier: String, sender: Any?)?
    private var _viewDidAppear = false
    private var didTriggerStartupAutoCheck = false

    private var sourcesViewController: SourcesViewController!

    private lazy var cachedNormalIcons: [Tab: UIImage] = {
        let cfg = UIImage.SymbolConfiguration(pointSize: 18, weight: .medium)
        var dict: [Tab: UIImage] = [:]
        for tab in Tab.allCases {
            dict[tab] = UIImage(systemName: tab.normalSymbolName, withConfiguration: cfg)
        }
        return dict
    }()

    private lazy var cachedSelectedIcons: [Tab: UIImage] = {
        let cfg = UIImage.SymbolConfiguration(pointSize: 18, weight: .bold)
        var dict: [Tab: UIImage] = [:]
        for tab in Tab.allCases {
            dict[tab] = UIImage(systemName: tab.selectedSymbolName, withConfiguration: cfg)
        }
        return dict
    }()

    required init?(coder aDecoder: NSCoder)
    {
        super.init(coder: aDecoder)

        NotificationCenter.default.addObserver(self, selector: #selector(TabBarController.importApp(_:)), name: AppDelegate.importAppDeepLinkNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(TabBarController.presentSources(_:)), name: AppDelegate.addSourceDeepLinkNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(TabBarController.openErrorLog(_:)), name: ToastView.openErrorLogNotification, object: nil)
    }

    private func syncGlobalSavedAppearanceMode()
    {
        let rawMode = UserDefaults.standard.integer(forKey: "com.sidestore.settings.appearanceMode")
        let style: UIUserInterfaceStyle
        switch rawMode {
        case 1: style = .light
        case 2: style = .dark
        default: style = .unspecified
        }
        self.overrideUserInterfaceStyle = style
        let windows = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
        for window in windows where window.overrideUserInterfaceStyle != style {
            window.overrideUserInterfaceStyle = style
        }
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?)
    {
        super.traitCollectionDidChange(previousTraitCollection)
        if previousTraitCollection?.hasDifferentColorAppearance(comparedTo: traitCollection) == true {
            self.configureAdaptiveTabBarAppearance()
            self.applyVietnameseTabBarItems()
        }
    }

    override func viewDidLoad()
    {
        super.viewDidLoad()
        debugLog("[TabBarController] viewDidLoad()")

        self.syncGlobalSavedAppearanceMode()
        self.delegate = self
        self.configureAdaptiveTabBarAppearance()

        if let viewControllers = self.viewControllers {
            for vc in viewControllers {
                if let nav = vc as? UINavigationController,
                   let foundSources = nav.viewControllers.first as? SourcesViewController {
                    self.sourcesViewController = foundSources
                    break
                } else if let foundSources = vc as? SourcesViewController {
                    self.sourcesViewController = foundSources
                    break
                }
            }
        }

        self.applyVietnameseTabBarItems()
        self.selectedIndex = Tab.myApps.rawValue
    }

    private func configureAdaptiveTabBarAppearance()
    {
        let appearance = UITabBarAppearance()
        appearance.configureWithDefaultBackground()
        appearance.backgroundColor = DiagnosticCSSTheme.cardBackground.withAlphaComponent(0.95)
        appearance.shadowColor = DiagnosticCSSTheme.border

        let normalAttrs: [NSAttributedString.Key: Any] = [
            .foregroundColor: DiagnosticCSSTheme.subText,
            .font: UIFont.systemFont(ofSize: 10.5, weight: .semibold)
        ]
        let selectedAttrs: [NSAttributedString.Key: Any] = [
            .foregroundColor: DiagnosticCSSTheme.blue,
            .font: UIFont.systemFont(ofSize: 10.5, weight: .bold)
        ]

        let itemAppearances = [
            appearance.stackedLayoutAppearance,
            appearance.inlineLayoutAppearance,
            appearance.compactInlineLayoutAppearance
        ]
        for itemApp in itemAppearances {
            itemApp.normal.iconColor = DiagnosticCSSTheme.subText
            itemApp.normal.titleTextAttributes = normalAttrs
            itemApp.selected.iconColor = DiagnosticCSSTheme.blue
            itemApp.selected.titleTextAttributes = selectedAttrs
        }

        self.tabBar.tintColor = DiagnosticCSSTheme.blue
        self.tabBar.unselectedItemTintColor = DiagnosticCSSTheme.subText
        self.tabBar.standardAppearance = appearance
        if #available(iOS 15.0, *) {
            self.tabBar.scrollEdgeAppearance = appearance
        }
    }

    override func viewWillAppear(_ animated: Bool)
    {
        super.viewWillAppear(animated)
        self.applyVietnameseTabBarItems()
    }

    override func viewDidAppear(_ animated: Bool)
    {
        super.viewDidAppear(animated)
        debugLog("[TabBarController] viewDidAppear() — TabBarController is now visible")

        self.applyVietnameseTabBarItems()

        _viewDidAppear = true

        if let (identifier, sender) = self.initialSegue
        {
            self.initialSegue = nil
            self.performSegue(withIdentifier: identifier, sender: sender)
        }

        if !didTriggerStartupAutoCheck {
            didTriggerStartupAutoCheck = true
            SystemDiagnosticEngine.shared.runBackgroundStartupCheckIfNeeded(on: self)
        }
    }

    override func performSegue(withIdentifier identifier: String, sender: Any?)
    {
        guard _viewDidAppear else {
            self.initialSegue = (identifier, sender)
            return
        }

        super.performSegue(withIdentifier: identifier, sender: sender)
    }

    fileprivate func applyVietnameseTabBarItems()
    {
        guard let viewControllers = self.viewControllers else { return }

        for tab in Tab.allCases
        {
            guard tab.rawValue < viewControllers.count else { continue }
            let vc = viewControllers[tab.rawValue]

            let title = tab.vietnameseTitle
            let normalImage = cachedNormalIcons[tab]
            let selectedImage = cachedSelectedIcons[tab]

            vc.tabBarItem.title = title
            vc.tabBarItem.image = normalImage
            vc.tabBarItem.selectedImage = selectedImage

            if let nav = vc as? UINavigationController, let rootVC = nav.viewControllers.first
            {
                if tab == .browse
                {
                    rootVC.title = title
                    rootVC.navigationItem.title = title
                }
                else if let currentTitle = rootVC.title,
                        ["News", "Sources", "Browse", "My Apps", "Settings"].contains(currentTitle)
                {
                    rootVC.title = title
                }

                rootVC.tabBarItem.title = title
                rootVC.tabBarItem.image = normalImage
                rootVC.tabBarItem.selectedImage = selectedImage
            }
        }
    }

    func tabBarController(_ tabBarController: UITabBarController, didSelect viewController: UIViewController)
    {
        self.applyVietnameseTabBarItems()

        DispatchQueue.main.async { [weak self] in
            self?.applyVietnameseTabBarItems()
        }
    }

    @MainActor
    func navigateToSystemDiagnostic(with report: FullSystemDiagnosticReport? = nil)
    {
        SystemDiagnosticEngine.shared.cancelBackgroundStartupCheck()

        if let report {
            SystemDiagnosticEngine.shared.latestReport = report
        }

        if let vcs = self.viewControllers {
            for (idx, vc) in vcs.enumerated() {
                if let diagVC = vc as? SystemDiagnosticViewController {
                    self.selectedIndex = idx
                    diagVC.applyExternalReportIfAvailable()
                    self.applyVietnameseTabBarItems()
                    return
                }
                if let nav = vc as? UINavigationController,
                   let diagVC = nav.viewControllers.first(where: { $0 is SystemDiagnosticViewController }) as? SystemDiagnosticViewController {
                    self.selectedIndex = idx
                    nav.popToViewController(diagVC, animated: false)
                    diagVC.applyExternalReportIfAvailable()
                    self.applyVietnameseTabBarItems()
                    return
                }
            }
        }

        let modalDiag = SystemDiagnosticViewController()
        let nav = UINavigationController(rootViewController: modalDiag)
        nav.modalPresentationStyle = .pageSheet
        self.topMostPresenter().present(nav, animated: true)
    }

    @MainActor
    fileprivate func topMostPresenter() -> UIViewController
    {
        var top: UIViewController = self
        while let presented = top.presentedViewController, !presented.isBeingDismissed {
            top = presented
        }
        return top
    }
}

extension TabBarController
{
    @objc func presentSources(_ sender: Any)
    {
        if let presentedViewController = self.presentedViewController
        {
            presentedViewController.dismiss(animated: true) {
                self.presentSources(sender)
            }
            return
        }

        if let notification = (sender as? Notification),
           let sourceURL = notification.userInfo?[AppDelegate.addSourceDeepLinkURLKey] as? URL
        {
            self.sourcesViewController?.deepLinkSourceURL = sourceURL
        }

        if let sourcesVC = self.sourcesViewController,
           let vcs = self.viewControllers,
           let targetIndex = vcs.firstIndex(where: {
               $0 === sourcesVC || (($0 as? UINavigationController)?.viewControllers.contains(sourcesVC) == true)
           }) {
            self.selectedIndex = targetIndex
        } else {
            self.selectedIndex = Tab.sources.rawValue
        }
        self.applyVietnameseTabBarItems()
    }
}

private extension TabBarController
{
    @objc func importApp(_ notification: Notification)
    {
        SystemDiagnosticEngine.shared.cancelBackgroundStartupCheck()
        self.selectedIndex = Tab.myApps.rawValue
        self.applyVietnameseTabBarItems()
    }

    @objc func openErrorLog(_ notification: Notification)
    {
        self.selectedIndex = Tab.settings.rawValue
        self.applyVietnameseTabBarItems()
    }
}

// MARK: - BỘ MÁY CHẨN ĐOÁN DÙNG CHUNG (AUTO-DOCTOR ENGINE)

@MainActor
final class SystemDiagnosticEngine
{
    static let shared = SystemDiagnosticEngine()

    private(set) var isRunning: Bool = false
    private(set) var isRunningFullDiagnostic: Bool = false
    private(set) var isRunningBackgroundCheck: Bool = false

    var latestReport: FullSystemDiagnosticReport?
    var latestStartupAnisetteSummary: AnisetteScanSummary?

    private var backgroundStartupTask: Task<Void, Never>?
    private var backgroundActivityMonitorTask: Task<Void, Never>?
    private var backgroundStartupTaskID: UUID?
    private weak var activeStartupPopup: SystemDiagnosticStartupPopupViewController?
    private var isPresentingStartupPopup = false

    private var isFetchingAnisetteData = false
    private var anisetteFetchWaiters: [(id: UUID, continuation: CheckedContinuation<Void, Never>)] = []

    struct InstalledAppCandidate: Sendable {
        let name: String
        let bundleIdentifier: String
        let resignedBundleIdentifier: String
        let teamIdentifier: String?
        let isSideStore: Bool
    }

    private struct PreparedAppleAuthContext {
        let adsid: String
        let xcodeToken: String
        let teamIdentifier: String
        let xcodeVersion: String
        let candidates: [InstalledAppCandidate]
    }

    private struct FetchedAnisetteBundle {
        let data: ALTAnisetteData
        let adiBlobBase64: String?
        let isV3: Bool
        let didFreshProvisionWithApple: Bool
    }

    private struct AnisetteHeaderSnapshot: Sendable {
        let oneTimePassword: String
        let machineID: String
        let localUserID: String
        let routingInfo: String
        let deviceDescription: String
        let date: Date
        let clientTimeString: String?
    }

    private nonisolated static func extractAnisetteTimestamp(from anisetteData: ALTAnisetteData) -> (date: Date, clientTimeString: String?)
    {
        let validLabels: Set<String> = ["date", "clienttime", "client_time", "xappleiclienttime"]
        let isoWithFrac = ISO8601DateFormatter()
        isoWithFrac.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let isoBasic = ISO8601DateFormatter()
        isoBasic.formatOptions = [.withInternetDateTime]

        for child in Mirror(reflecting: anisetteData).children {
            guard let rawLabel = child.label?.lowercased(), validLabels.contains(rawLabel) else {
                continue
            }
            if let dateVal = child.value as? Date {
                return (dateVal, nil)
            }
            if let strVal = child.value as? String {
                let trimmed = strVal.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty,
                   let parsedDate = isoWithFrac.date(from: trimmed) ?? isoBasic.date(from: trimmed) {
                    return (parsedDate, trimmed)
                }
            }
        }
        return (Date(), nil)
    }

    private struct AnisetteProbeInfo: Sendable {
        let statusCode: Int
        let isLikelyV3: Bool
        let elapsedMs: Int
    }

    private struct SavedAnisetteSettingsSnapshot: Sendable {
        let useOnDeviceAnisette: Bool
        let textServer: Bool
        let textInputAnisetteURL: String?
        let customAnisetteURL: String?
        let menuAnisetteURL: String
        let anisetteAdiBlob: String?
    }

    private struct PortalAppTargetInfo: Sendable {
        let displayName: String
        let bundleIdentifier: String
        let appIdId: String
    }

    private nonisolated static let appleGSASession: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 5.5
        config.timeoutIntervalForResource = 6.5
        config.waitsForConnectivity = false
        config.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        config.urlCache = nil
        config.httpCookieStorage = nil
        config.httpMaximumConnectionsPerHost = 4
        return URLSession(configuration: config)
    }()

    private nonisolated static let appleDeveloperPortalSession: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 10.0
        config.timeoutIntervalForResource = 12.0
        config.waitsForConnectivity = false
        config.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        config.urlCache = nil
        config.httpCookieStorage = nil
        config.httpMaximumConnectionsPerHost = 4
        return URLSession(configuration: config)
    }()

    @MainActor
    private final class ScanSessionContext {
        let isBackgroundCheck: Bool
        let hasSignedInAccount: Bool
        let xcodeVersion: String
        var cachedAuth: PreparedAppleAuthContext?
        let fetcher: @MainActor (URL, Bool, Bool) async throws -> FetchedAnisetteBundle

        init(
            isBackgroundCheck: Bool,
            hasSignedInAccount: Bool,
            xcodeVersion: String,
            cachedAuth: PreparedAppleAuthContext? = nil,
            fetcher: @escaping @MainActor (URL, Bool, Bool) async throws -> FetchedAnisetteBundle
        ) {
            self.isBackgroundCheck = isBackgroundCheck
            self.hasSignedInAccount = hasSignedInAccount
            self.xcodeVersion = xcodeVersion
            self.cachedAuth = cachedAuth
            self.fetcher = fetcher
        }
    }

    private enum SingleServerCheckOutcome: Sendable {
        case healthy(
            pingMs: Int,
            totalMs: Int,
            testedAppName: String,
            adiBlobBase64: String?,
            isV3: Bool,
            verifiedViaPortalAppID: Bool
        )
        case appleAccountError(pingMs: Int, detail: String)
        case deadServer(detail: String)
        case fakeOrRejectedServer(
            pingMs: Int,
            detail: String,
            applePortalErrorSignature: String?,
            isVerifiedV3GSA: Bool
        )
    }

    private init() {}

    /// Kiểm tra xem người dùng có đang bấm Làm mới hoặc Cài đặt ứng dụng hay không
    private func hasActiveAppRefreshOrInstall(includeStoreApps: Bool = true) -> Bool
    {
        let context = DatabaseManager.shared.viewContext
        var installedApps: [InstalledApp] = []
        var storeApps: [StoreApp] = []

        context.performAndWait {
            installedApps = InstalledApp.all(in: context)
            if includeStoreApps {
                storeApps = StoreApp.all(in: context)
            }
        }

        for app in installedApps {
            if let progress = AppManager.shared.refreshProgress(for: app),
               !progress.isFinished && !progress.isCancelled {
                return true
            }
            if let progress = AppManager.shared.installationProgress(for: app),
               !progress.isFinished && !progress.isCancelled {
                return true
            }
        }

        if includeStoreApps {
            for app in storeApps {
                if let progress = AppManager.shared.installationProgress(for: app),
                   !progress.isFinished && !progress.isCancelled {
                    return true
                }
                if let progress = AppManager.shared.refreshProgress(for: app),
                   !progress.isFinished && !progress.isCancelled {
                    return true
                }
            }
        }

        return false
    }

    private func startBackgroundActivityMonitor(for taskID: UUID, on tabBarController: TabBarController)
    {
        backgroundActivityMonitorTask?.cancel()
        backgroundActivityMonitorTask = Task { @MainActor [weak self, weak tabBarController] in
            var tick = 0
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 250_000_000)
                guard let self,
                      !Task.isCancelled,
                      self.backgroundStartupTaskID == taskID,
                      self.isRunningBackgroundCheck else {
                    return
                }
                tick += 1
                if self.hasActiveAppRefreshOrInstall(includeStoreApps: tick % 4 == 0) {
                    debugLog("[AutoDoctor] Active app refresh/install detected. Stopping background Anisette check immediately.")
                    self.cancelBackgroundStartupCheck()
                    return
                }
                if let tabBarController,
                   let presented = tabBarController.presentedViewController,
                   presented !== self.activeStartupPopup,
                   !(presented is SystemDiagnosticStartupPopupViewController) {
                    debugLog("[AutoDoctor] Another modal presented during startup scan. Stopping background Anisette check.")
                    self.cancelBackgroundStartupCheck()
                    return
                }
            }
        }
    }

    /// Dừng ngay lập tức tiến trình kiểm tra máy chủ Anisette chạy ngầm (khi người dùng chủ động nhấn Khám bệnh, Làm mới/Cài đặt app hoặc đã chọn đổi máy chủ)
    func cancelBackgroundStartupCheck(dismissPopup: Bool = true)
    {
        backgroundStartupTaskID = nil
        backgroundActivityMonitorTask?.cancel()
        backgroundActivityMonitorTask = nil
        if let task = backgroundStartupTask {
            debugLog("[AutoDoctor] Stopping background startup Anisette server check immediately.")
            task.cancel()
            backgroundStartupTask = nil
        }
        isRunningBackgroundCheck = false
        isRunning = isRunningFullDiagnostic

        if dismissPopup {
            if let popup = activeStartupPopup, !popup.isBeingDismissed {
                popup.dismiss(animated: false)
            }
            activeStartupPopup = nil
            isPresentingStartupPopup = false
        }
    }

    func switchActiveAnisetteServer(to server: VerifiedAnisetteServerInfo)
    {
        let ud = UserDefaults.standard
        ud.useOnDeviceAnisette = false
        ud.textServer = false
        ud.customAnisetteURL = nil
        ud.menuAnisetteURL = server.address
        ud.synchronize()

        AnisetteConfigManager.shared.anisetteAdiBlob = server.adiBlobBase64
        SideSign.AnisetteDataManager.shared.clearCache()
        NotificationCenter.default.post(
            name: .anisetteActiveServerDidChange,
            object: nil,
            userInfo: ["address": server.address, "name": server.name]
        )
        debugLog("[AutoDoctor] Switched active Anisette server to: \(server.name) (\(server.address)) [V3=\(server.isV3), hasAdiBlob=\(server.adiBlobBase64 != nil)]")
    }

    /// Kiểm tra thiết bị đã đăng nhập tài khoản Apple ID trong SideStore hay chưa (Đọc trực tiếp từ máy, không phụ thuộc máy chủ cũ đang chết)
    private func hasSignedInAppleAccount() -> Bool
    {
        if let adsid = AuthManager.shared.adsid?.trimmingCharacters(in: .whitespacesAndNewlines), !adsid.isEmpty {
            return true
        }
        let context = DatabaseManager.shared.viewContext
        var hasAccount = false
        context.performAndWait {
            hasAccount = (DatabaseManager.shared.activeAccount(in: context) != nil)
        }
        return hasAccount
    }

    private func captureAnisetteSettingsSnapshot() -> SavedAnisetteSettingsSnapshot
    {
        let ud = UserDefaults.standard
        return SavedAnisetteSettingsSnapshot(
            useOnDeviceAnisette: ud.useOnDeviceAnisette,
            textServer: ud.textServer,
            textInputAnisetteURL: ud.textInputAnisetteURL,
            customAnisetteURL: ud.customAnisetteURL,
            menuAnisetteURL: ud.menuAnisetteURL,
            anisetteAdiBlob: AnisetteConfigManager.shared.anisetteAdiBlob
        )
    }

    private func restoreAnisetteSettingsSnapshot(_ snapshot: SavedAnisetteSettingsSnapshot)
    {
        let ud = UserDefaults.standard
        ud.useOnDeviceAnisette = snapshot.useOnDeviceAnisette
        ud.textServer = snapshot.textServer
        ud.textInputAnisetteURL = snapshot.textInputAnisetteURL
        ud.customAnisetteURL = snapshot.customAnisetteURL
        ud.menuAnisetteURL = snapshot.menuAnisetteURL
        AnisetteConfigManager.shared.anisetteAdiBlob = snapshot.anisetteAdiBlob
        SideSign.AnisetteDataManager.shared.clearCache()
    }

    /// Xác thực phiên Apple Developer thật (adsid + xcodeToken mới nhất + ALTTeam) trực tiếp thông qua máy chủ Anisette đang thử nghiệm
    private func refreshAppleAuthOnServer(
        url: URL,
        adiBlobBase64: String?,
        xcodeVersion: String,
        persistSettings: Bool,
        timeout: TimeInterval
    ) async throws -> (auth: PreparedAppleAuthContext, updatedAdiBlobBase64: String?)
    {
        return try await withSerializedAnisetteFetch {
            let savedSnapshot = self.captureAnisetteSettingsSnapshot()
            var succeeded = false
            defer {
                if !(persistSettings && succeeded) {
                    self.restoreAnisetteSettingsSnapshot(savedSnapshot)
                }
            }

            let ud = UserDefaults.standard
            ud.useOnDeviceAnisette = false
            ud.textServer = false
            ud.customAnisetteURL = nil
            ud.menuAnisetteURL = url.absoluteString
            AnisetteConfigManager.shared.anisetteAdiBlob = adiBlobBase64
            SideSign.AnisetteDataManager.shared.clearCache()

            let team = try await self.runMainActorWithTimeout(seconds: timeout) {
                try await AuthManager.shared.getAuthenticatedTeam()
            }

            // Đọc adsid và xcodeToken SAU KHI getAuthenticatedTeam() vừa xác thực/gia hạn xong
            guard let freshAdsid = AuthManager.shared.adsid?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !freshAdsid.isEmpty,
                  let freshToken = AuthManager.shared.xcodeToken?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !freshToken.isEmpty else {
                throw NSError(
                    domain: "SideStore.ApplePortalQH65B2",
                    code: -22411,
                    userInfo: [NSLocalizedDescriptionKey: "Không lấy được phiên xác thực Xcode Token từ Apple"]
                )
            }

            let updatedBlob = AnisetteConfigManager.shared.anisetteAdiBlob ?? adiBlobBase64
            let cands = self.loadInstalledAppCandidates(preferredTeamID: team.identifier)
            let authContext = PreparedAppleAuthContext(
                adsid: freshAdsid,
                xcodeToken: freshToken,
                teamIdentifier: team.identifier,
                xcodeVersion: xcodeVersion,
                candidates: cands
            )
            succeeded = true
            return (authContext, updatedBlob)
        }
    }

    /// Chạy ngầm khi mở App: Kiểm tra chuyên biệt Máy chủ Anisette từ xa (Hỗ trợ cả trước & sau khi đăng nhập Apple ID)
    /// - Dừng ngay nếu Mất mạng / Chế độ máy bay
    /// - Nếu máy chủ hiện tại lỗi: Thử chuyển ngầm SideStore (New) V3, nếu vẫn lỗi thì hiện bảng & dò trực tiếp
    func runBackgroundStartupCheckIfNeeded(on tabBarController: TabBarController)
    {
        cancelBackgroundStartupCheck()
        let taskID = UUID()
        backgroundStartupTaskID = taskID

        backgroundStartupTask = Task { @MainActor [weak self, weak tabBarController] in
            guard let self else { return }

            try? await Task.sleep(nanoseconds: 990_000_000)
            guard !Task.isCancelled, self.backgroundStartupTaskID == taskID, !self.isRunningFullDiagnostic else { return }
            guard let tabBarController else { return }

            var waitCycles = 0
            while (tabBarController.presentedViewController != nil || AppBootManager.shared.needsPairingPrompt) && waitCycles < 45 {
                try? await Task.sleep(nanoseconds: 600_000_000)
                guard !Task.isCancelled, self.backgroundStartupTaskID == taskID, !self.isRunningFullDiagnostic else { return }
                waitCycles += 1
            }

            guard !Task.isCancelled, self.backgroundStartupTaskID == taskID, !self.isRunningFullDiagnostic else { return }

            if AppBootManager.shared.needsPairingPrompt ||
                tabBarController.presentedViewController != nil ||
                UIApplication.shared.applicationState != .active {
                debugLog("[AutoDoctor] Pairing prompt or modal still active after startup wait (or app inactive). Skipping startup Anisette check.")
                self.backgroundStartupTask = nil
                self.backgroundStartupTaskID = nil
                return
            }

            // 1. Nếu Mất mạng / Chế độ máy bay -> Không kiểm tra
            let hasInternet = await DiagnosticNetworkProbe.hasActiveInternetConnection()
            guard hasInternet else {
                debugLog("[AutoDoctor] Offline / Airplane Mode detected. Skipping startup Anisette check.")
                self.backgroundStartupTask = nil
                self.backgroundStartupTaskID = nil
                return
            }

            guard !Task.isCancelled, self.backgroundStartupTaskID == taskID, !self.isRunningFullDiagnostic else { return }

            if AppBootManager.shared.needsPairingPrompt ||
                tabBarController.presentedViewController != nil ||
                UIApplication.shared.applicationState != .active {
                self.backgroundStartupTask = nil
                self.backgroundStartupTaskID = nil
                return
            }

            // Nếu người dùng vừa bấm Làm mới hoặc Cài đặt ứng dụng -> Dừng kiểm tra ngầm ngay
            guard !self.hasActiveAppRefreshOrInstall(includeStoreApps: true) else {
                debugLog("[AutoDoctor] App refresh/install already running. Skipping startup Anisette check.")
                self.backgroundStartupTask = nil
                self.backgroundStartupTaskID = nil
                return
            }

            debugLog("[AutoDoctor] Starting fast silent background Anisette server check...")
            self.isRunningBackgroundCheck = true
            self.isRunning = true
            self.startBackgroundActivityMonitor(for: taskID, on: tabBarController)

            let anisetteCheck = await self.verifyAndScanAnisetteServers(
                isBackgroundCheck: true,
                scanAlternativesIfCurrentFails: true,
                onProgress: { _ in },
                onLiveSummaryUpdate: { [weak self, weak tabBarController] liveSummary in
                    guard let self,
                          !Task.isCancelled,
                          self.backgroundStartupTaskID == taskID,
                          !self.isRunningFullDiagnostic,
                          let tabBarController else { return }
                    self.latestStartupAnisetteSummary = liveSummary
                    self.presentOrUpdateStartupAlert(summary: liveSummary, on: tabBarController)
                }
            )

            guard !Task.isCancelled, self.backgroundStartupTaskID == taskID, !self.isRunningFullDiagnostic else {
                if self.backgroundStartupTaskID == taskID {
                    self.backgroundActivityMonitorTask?.cancel()
                    self.backgroundActivityMonitorTask = nil
                    self.backgroundStartupTask = nil
                    self.backgroundStartupTaskID = nil
                    self.isRunningBackgroundCheck = false
                    self.isRunning = self.isRunningFullDiagnostic
                }
                debugLog("[AutoDoctor] Background Anisette server check stopped because manual diagnostic/refresh took over or user switched server.")
                return
            }

            self.backgroundActivityMonitorTask?.cancel()
            self.backgroundActivityMonitorTask = nil
            self.backgroundStartupTask = nil
            self.backgroundStartupTaskID = nil
            self.isRunningBackgroundCheck = false
            self.isRunning = self.isRunningFullDiagnostic

            let summary = anisetteCheck.summary
            self.latestStartupAnisetteSummary = summary

            if summary.isAnisetteHealthy {
                debugLog("[AutoDoctor] Current Anisette server is healthy (or skipped). Staying silent.")
                return
            }

            debugLog("[AutoDoctor] Finalizing startup Anisette server popup with scan results...")
            self.presentOrUpdateStartupAlert(summary: summary, on: tabBarController)
        }
    }

    private func presentOrUpdateStartupAlert(summary: AnisetteScanSummary, on tabBarController: TabBarController)
    {
        guard !isRunningFullDiagnostic else { return }
        guard UIApplication.shared.applicationState == .active else { return }
        guard !hasActiveAppRefreshOrInstall(includeStoreApps: false) else {
            cancelBackgroundStartupCheck()
            return
        }

        // Nếu bảng thông báo đã hiển thị hoặc đang trong quá trình animate present, chỉ cập nhật nội dung chứ không tạo mới chồng lên nhau
        if let existingPopup = activeStartupPopup, !existingPopup.isBeingDismissed {
            if existingPopup.presentingViewController != nil || isPresentingStartupPopup {
                existingPopup.updateSummary(summary)
                return
            }
        }

        let presenter = tabBarController.topMostPresenter()
        if let presentedPopup = presenter as? SystemDiagnosticStartupPopupViewController, !presentedPopup.isBeingDismissed {
            activeStartupPopup = presentedPopup
            presentedPopup.updateSummary(summary)
            return
        }
        if presenter is SystemDiagnosticViewController || presenter is UIAlertController {
            return
        }
        guard presenter.presentedViewController == nil,
              !presenter.isBeingPresented,
              !presenter.isBeingDismissed else {
            return
        }

        let popup = SystemDiagnosticStartupPopupViewController(
            summary: summary,
            onSelectServer: { [weak self, weak tabBarController] chosenServer in
                guard let self else { return }
                // Người dùng đã bấm chọn máy chủ tốt -> Hủy ngay luồng dò còn lại nhưng giữ hiệu ứng xác nhận đóng mượt của popup
                self.cancelBackgroundStartupCheck(dismissPopup: false)
                self.switchActiveAnisetteServer(to: chosenServer)
                self.latestStartupAnisetteSummary = .currentServerHealthy(
                    serverLabel: chosenServer.name,
                    pingMs: chosenServer.pingMs,
                    totalMs: chosenServer.totalMs
                )
                if let diagVC = tabBarController?.selectedViewController as? SystemDiagnosticViewController {
                    diagVC.applyExternalReportIfAvailable()
                } else if let nav = tabBarController?.selectedViewController as? UINavigationController,
                          let diagVC = nav.visibleViewController as? SystemDiagnosticViewController {
                    diagVC.applyExternalReportIfAvailable()
                }
            },
            onOpenFullDoctor: { [weak self, weak tabBarController] in
                self?.cancelBackgroundStartupCheck(dismissPopup: false)
                tabBarController?.navigateToSystemDiagnostic()
            },
            onDismissCancelScan: { [weak self, weak tabBarController] in
                self?.cancelBackgroundStartupCheck(dismissPopup: false)
                self?.activeStartupPopup = nil
                self?.isPresentingStartupPopup = false
                if let diagVC = tabBarController?.selectedViewController as? SystemDiagnosticViewController {
                    diagVC.applyExternalReportIfAvailable()
                } else if let nav = tabBarController?.selectedViewController as? UINavigationController,
                          let diagVC = nav.visibleViewController as? SystemDiagnosticViewController {
                    diagVC.applyExternalReportIfAvailable()
                }
            }
        )
        activeStartupPopup = popup
        isPresentingStartupPopup = true
        popup.modalPresentationStyle = .overFullScreen
        popup.modalTransitionStyle = .crossDissolve
        presenter.present(popup, animated: true) { [weak self, weak popup] in
            guard let self else { return }
            self.isPresentingStartupPopup = false
            if popup?.presentingViewController == nil {
                self.activeStartupPopup = nil
            }
        }
    }

    func executeDiagnosticFlow(
        allowCellularShortcutToggle: Bool,
        scanAlternativeServersOnFailure: Bool,
        onStepUpdate: ((Int, DiagnosticCheckState) -> Void)?,
        onStep5CountUpdate: ((Int) -> Void)?
    ) async -> FullSystemDiagnosticReport
    {
        cancelBackgroundStartupCheck()

        isRunningFullDiagnostic = true
        isRunning = true
        defer {
            isRunningFullDiagnostic = false
            isRunning = isRunningBackgroundCheck
        }

        var states: [DiagnosticCheckState] = Array(repeating: .idle, count: 6)
        var remediationTips: [String] = []
        var step5Count: Int? = nil
        var anisetteSummary: AnisetteScanSummary? = nil
        var didToggleOffCellularInStep2 = false

        func setStep(_ idx: Int, _ st: DiagnosticCheckState) {
            states[idx] = st
            onStepUpdate?(idx, st)
        }

        // BƯỚC 1: KẾT NỐI LOCALDEVVPN
        setStep(0, .running("Đang quét giao diện mạng tun/utun của LocalDevVPN..."))
        await Task.yield()

        let vpnActive = await checkLocalDevVPNActive()
        let isWifi = minimuxer.network.isWifiSatisfied

        if vpnActive {
            setStep(0, .success(isWifi ? "Đã bật LocalDevVPN (Đang dùng Wi-Fi)" : "Đã bật LocalDevVPN (Đang dùng 4G)"))
        } else {
            setStep(0, .failure("Chưa bật LocalDevVPN (hoặc StosVPN)!"))
            remediationTips.append("Chưa bật LocalDevVPN: Bạn hãy mở ứng dụng LocalDevVPN (hoặc StosVPN) lên và gạt nút Bật kết nối VPN trước khi Làm mới / Cài đặt ứng dụng nhé!")
        }

        // BƯỚC 2: ĐƯỜNG TRUYỀN NGẦM & FILE PAIRING
        setStep(1, .running("Tầng 1: Đang kiểm tra cấu trúc File Pairing..."))
        await Task.yield()

        let hasValidPairingPlist: Bool = {
            guard let pairingString = PairingFileManager.shared.fetchPairingFile(),
                  let pairingData = pairingString.data(using: .utf8),
                  let plist = try? PropertyListSerialization.propertyList(from: pairingData, options: [], format: nil) as? [String: Any],
                  !plist.isEmpty else {
                return false
            }
            return true
        }()

        if !hasValidPairingPlist {
            setStep(1, .failure("Thiếu File Pairing hoặc cấu trúc file bị hỏng (Cần cắm máy tính tạo lại)!"))
            remediationTips.append("Thiếu File Pairing: Hãy cắm iPhone/iPad vào máy tính, dùng idevicepair (hoặc jitterbugpair) để tạo lại file ghép nối rồi nạp lại vào ứng dụng.")
        } else if !vpnActive {
            setStep(1, .warning("File Pairing hợp lệ (Chờ bật LocalDevVPN để kiểm tra đường truyền ngầm lockdownd)."))
        } else {
            if !isWifi && allowCellularShortcutToggle {
                setStep(1, .running("Không có Wi-Fi: Đang gọi Phím tắt TẮT 4G để kiểm tra đường truyền 127.0.0.1..."))
                didToggleOffCellularInStep2 = await CellularRefreshManager.shared.turnOffDataIfNeeded()
            }

            setStep(1, .running("Tầng 2: Đang ping đường truyền ngầm lockdownd (Minimuxer)..."))
            let lockdownOK = await testMinimuxerLiveLockdownConnection(allowFullReset: allowCellularShortcutToggle || isWifi)

            if lockdownOK {
                setStep(1, .success("Ghép nối & Đường truyền ngầm: Hoạt động hoàn hảo!"))
            } else if !isWifi && !allowCellularShortcutToggle {
                if let cachedUDID = try? await fetchUDID(forceLive: false), !cachedUDID.isEmpty {
                    setStep(1, .success("File Pairing hợp lệ • Đang dùng 4G (Sẵn sàng tự tắt/bật 4G khi Làm mới)."))
                } else {
                    setStep(1, .warning("Đang dùng 4G: Vào Bác Sĩ Hệ Thống bấm Khám bệnh hoặc kết nối Wi-Fi để đo trực tiếp đường truyền ngầm."))
                }
            } else {
                setStep(1, .failure("Lỗi File Pairing hoặc Thiết bị đã ghép nối trên iPhone có vấn đề hoặc Kẹt đường truyền ngầm của iOS!"))
                remediationTips.append("Kẹt đường truyền ngầm / Lỗi ghép nối: Hãy Khởi động lại (Restart) iPhone/iPad rồi thử lại. Nếu vẫn báo lỗi này, hãy cắm máy tính để thiết lập lại Thiết bị đã ghép nối (Trust) và tạo lại Pairing File mới!")
            }
        }

        if didToggleOffCellularInStep2 {
            setStep(2, .running("Đang gọi Phím tắt BẬT LẠI 4G để kiểm tra Máy chủ Anisette..."))
            _ = await CellularRefreshManager.shared.turnOnDataIfNeeded(addOnDelay: 1.2)
            didToggleOffCellularInStep2 = false
            try? await Task.sleep(nanoseconds: 500_000_000)
        }

        // BƯỚC 3: MÁY CHỦ ANISETTE TỪ XA (BỎ QUA KHI MẤT MẠNG HOẶC CHƯA ĐĂNG NHẬP APPLE ID)
        let anisetteResult = await verifyAndScanAnisetteServers(
            scanAlternativesIfCurrentFails: scanAlternativeServersOnFailure,
            onProgress: { progressText in
                setStep(2, .running(progressText))
            },
            onLiveSummaryUpdate: nil
        )
        anisetteSummary = anisetteResult.summary
        setStep(2, anisetteResult.stepState)
        if let tip = anisetteResult.remediationTip {
            remediationTips.append(tip)
        }

        // BƯỚC 4 & 5: CHỨNG CHỈ GỐC & ĐỒNG BỘ CHỨNG CHỈ APP ĐANG CÀI
        setStep(3, .running("Đang kiểm tra Chứng chỉ phát triển và Tài khoản Apple ID..."))
        await Task.yield()

        let certCheck = checkActiveRootCertificate()
        if let rootSerial = certCheck.serialNumber
        {
            setStep(3, .success(certCheck.message))

            setStep(4, .running("Đang quét và đối chiếu chứng chỉ của toàn bộ ứng dụng đã cài..."))
            let appSync = await Task.detached(priority: .userInitiated) {
                await Self.checkInstalledAppsCertificateSyncOffMain(activeRootSerial: rootSerial)
            }.value

            step5Count = appSync.totalCount
            onStep5CountUpdate?(appSync.totalCount)

            if appSync.mismatchedAppNames.isEmpty {
                setStep(4, .success("Đồng bộ ứng dụng: Tất cả \(appSync.totalCount) app đều dùng đúng chứng chỉ hiện tại."))
            } else {
                let listText = appSync.mismatchedAppNames.joined(separator: ", ")
                setStep(4, .warning("Phát hiện lệch chứng chỉ ở ứng dụng: [\(listText)]"))
                remediationTips.append("Ứng dụng [\(listText)] đang dùng chứng chỉ cũ (khác với chứng chỉ gốc hiện tại): Bạn hãy vào tab Ứng dụng, nhấn giữ lâu vào ứng dụng [\(listText)] và chọn Ký lại / Làm mới để nạp lại chứng chỉ mới nhé!")
            }
        }
        else
        {
            setStep(3, .failure(certCheck.message))
            remediationTips.append("Lỗi Chứng chỉ gốc: Chưa có chứng chỉ hợp lệ hoặc bạn chưa đăng nhập Apple ID. Hãy vào tab Cài đặt -> Tài khoản để đăng nhập lại và làm mới ứng dụng.")
            setStep(4, .warning("Không thể đối chiếu do chưa có Chứng chỉ gốc ở Bước 4."))
        }

        // BƯỚC 6: CHUẨN GỘP ID MỞ RỘNG (APP EXTENSIONS)
        setStep(5, .running("Đang kiểm tra cấu trúc ID và Phần mở rộng (App Extensions) của các ứng dụng..."))
        let idProfileCheck = await Task.detached(priority: .userInitiated) {
            await Self.checkInstalledAppsMainProfileStandardOffMain()
        }.value

        if idProfileCheck.legacyMultiIDAppNames.isEmpty {
            if idProfileCheck.checkedCount == 0 {
                setStep(5, .success("Hệ thống đang dùng chuẩn gộp 1 ID chính mới nhất (Tối ưu làm mới & Tiết kiệm App ID)."))
            } else {
                setStep(5, .success("Chuẩn ID mới: Tất cả ứng dụng đều dùng 1 ID chính duy nhất (Giữ mở rộng ăn theo, làm mới siêu ổn định)."))
            }
        } else {
            let legacyListText = idProfileCheck.legacyMultiIDAppNames.joined(separator: ", ")
            setStep(5, .warning("Phát hiện ứng dụng cài theo cấu trúc tách nhiều ID cũ: [\(legacyListText)]"))
            remediationTips.append("Chuẩn hóa cấu trúc ID cho ứng dụng [\(legacyListText)]: Các ứng dụng này có chứa phần mở rộng nhưng được cài từ bản cũ (đăng ký tách nhiều ID riêng), dễ gây lỗi hoặc kẹt hạn mức 10 ID khi Làm mới. Bạn hãy vào tab Ứng dụng, nhấn giữ vào [\(legacyListText)] và chọn Ký lại (hoặc cài đè file .ipa) để chuyển sang chuẩn 1 ID chính mới nhất mà không mất dữ liệu nhé!")
        }

        return FullSystemDiagnosticReport(
            timestamp: Date(),
            stepStates: states,
            step5InstalledAppCount: step5Count,
            remediationTips: remediationTips,
            anisetteSummary: anisetteSummary
        )
    }

    // MARK: - Chi tiết kiểm tra VPN & Minimuxer

    private func checkLocalDevVPNActive() async -> Bool
    {
        #if targetEnvironment(simulator)
        return true
        #else
        if Self.hasActiveLocalDevVPNUtunInterface() {
            return true
        }
        let readyResult = await minimuxer.core.isReady(withNetworkCheck: true)
        if case .success(true) = readyResult {
            return true
        }
        return false
        #endif
    }

    private nonisolated static func hasActiveLocalDevVPNUtunInterface() -> Bool
    {
        let configuredIP = ConnectionConfig.shared.tunnelIfaceIp?.trimmingCharacters(in: .whitespacesAndNewlines)

        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let firstAddr = ifaddr else { return false }
        defer { freeifaddrs(ifaddr) }

        var ptr: UnsafeMutablePointer<ifaddrs>? = firstAddr
        while let current = ptr
        {
            let flags = Int32(current.pointee.ifa_flags)
            let isUp = (flags & IFF_UP) != 0 && (flags & IFF_RUNNING) != 0
            let isPointToPoint = (flags & IFF_POINTOPOINT) != 0

            if isUp && isPointToPoint,
               let namePtr = current.pointee.ifa_name,
               let addr = current.pointee.ifa_addr
            {
                let name = String(cString: namePtr)
                if name.hasPrefix("utun") || name.hasPrefix("tun") || name.hasPrefix("ppp")
                {
                    let family = Int32(addr.pointee.sa_family)
                    if family == AF_INET
                    {
                        let sin = addr.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { $0.pointee }
                        var buffer = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
                        var addrCopy = sin.sin_addr
                        inet_ntop(AF_INET, &addrCopy, &buffer, socklen_t(INET_ADDRSTRLEN))
                        let ipString = String(cString: buffer)
                        if ipString.hasPrefix("10.7.") {
                            return true
                        }
                        if let configuredIP, !configuredIP.isEmpty, configuredIP != "0.0.0.0", ipString == configuredIP {
                            return true
                        }
                    }
                    else if family == AF_INET6, UserDefaults.standard.acceptIPv6ConnectionConfig
                    {
                        let sin6 = addr.withMemoryRebound(to: sockaddr_in6.self, capacity: 1) { $0.pointee }
                        var buffer = [CChar](repeating: 0, count: Int(INET6_ADDRSTRLEN))
                        var addr6Copy = sin6.sin6_addr
                        inet_ntop(AF_INET6, &addr6Copy, &buffer, socklen_t(INET6_ADDRSTRLEN))
                        let ip6String = String(cString: buffer)
                        if let configuredIP, !configuredIP.isEmpty, ip6String.caseInsensitiveCompare(configuredIP) == .orderedSame {
                            return true
                        }
                    }
                }
            }
            ptr = current.pointee.ifa_next
        }
        return false
    }

    private func testMinimuxerLiveLockdownConnection(allowFullReset: Bool) async -> Bool
    {
        #if targetEnvironment(simulator)
        return true
        #else
        await minimuxer.network.refreshEndpoint()
        if let udid = try? await fetchUDID(forceLive: true), !udid.isEmpty {
            return true
        }
        guard allowFullReset else { return false }
        return await CellularRefreshManager.shared.resetAndPrepareMinimuxer(timeout: 5.5)
        #endif
    }

    // MARK: - Chi tiết Kiểm tra & Quét siêu tốc Máy chủ Anisette (Bước 3 & Chạy ngầm)

    private func cancelAnisetteFetchWaiter(id: UUID)
    {
        if let idx = anisetteFetchWaiters.firstIndex(where: { $0.id == id }) {
            let removed = anisetteFetchWaiters.remove(at: idx)
            removed.continuation.resume()
        }
    }

    private func wakeNextAnisetteWaiterIfIdle()
    {
        if !isFetchingAnisetteData, !anisetteFetchWaiters.isEmpty {
            let next = anisetteFetchWaiters.removeFirst()
            next.continuation.resume()
        }
    }

    private func withSerializedAnisetteFetch<T>(
        _ body: () async throws -> T
    ) async throws -> T {
        if Task.isCancelled {
            wakeNextAnisetteWaiterIfIdle()
            throw CancellationError()
        }
        while isFetchingAnisetteData {
            let waiterID = UUID()
            try await withTaskCancellationHandler {
                await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                    if Task.isCancelled {
                        continuation.resume()
                    } else {
                        self.anisetteFetchWaiters.append((id: waiterID, continuation: continuation))
                    }
                }
                if Task.isCancelled {
                    self.wakeNextAnisetteWaiterIfIdle()
                    throw CancellationError()
                }
            } onCancel: { [weak self] in
                Task { @MainActor [weak self] in
                    self?.cancelAnisetteFetchWaiter(id: waiterID)
                }
            }
        }
        if Task.isCancelled {
            wakeNextAnisetteWaiterIfIdle()
            throw CancellationError()
        }
        isFetchingAnisetteData = true
        defer {
            isFetchingAnisetteData = false
            if !anisetteFetchWaiters.isEmpty {
                let next = anisetteFetchWaiters.removeFirst()
                next.continuation.resume()
            }
        }
        return try await body()
    }

    private func runMainActorWithTimeout<Value>(
        seconds: TimeInterval,
        operation: @escaping @MainActor () async throws -> Value
    ) async throws -> Value {
        try Task.checkCancellation()
        let box = MainActorBox<Value>()
        let workTask = Task { @MainActor in
            box.value = try await operation()
        }
        let timeoutTask = Task { @MainActor in
            let ns = UInt64(max(0.1, seconds) * 1_000_000_000)
            try await Task.sleep(nanoseconds: ns)
            workTask.cancel()
        }
        defer {
            timeoutTask.cancel()
            workTask.cancel()
        }
        do {
            try await withTaskCancellationHandler {
                try await workTask.value
            } onCancel: {
                workTask.cancel()
                timeoutTask.cancel()
            }
            if let result = box.value {
                return result
            }
            throw ServerCheckTimeoutError()
        } catch {
            if Task.isCancelled {
                throw CancellationError()
            }
            let nsErr = error as NSError
            if error is CancellationError || (nsErr.domain == NSURLErrorDomain && nsErr.code == NSURLErrorCancelled) {
                throw ServerCheckTimeoutError()
            }
            throw error
        }
    }

    private struct DiscoveredAnisetteServerEntry: Sendable {
        let name: String
        let address: String
        let isHidden: Bool
    }

    private nonisolated static func deduplicateServerEntries(_ entries: [DiscoveredAnisetteServerEntry]) -> [DiscoveredAnisetteServerEntry]
    {
        var seen: Set<String> = []
        var output: [DiscoveredAnisetteServerEntry] = []
        for entry in entries {
            let trimmedAddr = entry.address.trimmingCharacters(in: .whitespacesAndNewlines)
            let key = trimmedAddr.trimmingCharacters(in: CharacterSet(charactersIn: "/")).lowercased()
            guard !key.isEmpty, !seen.contains(key) else { continue }
            seen.insert(key)
            let cleanName = entry.name.trimmingCharacters(in: .whitespacesAndNewlines)
            output.append(
                DiscoveredAnisetteServerEntry(
                    name: cleanName.isEmpty ? (URL(string: trimmedAddr)?.host ?? trimmedAddr) : cleanName,
                    address: trimmedAddr,
                    isHidden: entry.isHidden
                )
            )
        }
        return output
    }

    private nonisolated static func parseAnisetteServerJSONData(_ data: Data) -> [DiscoveredAnisetteServerEntry]
    {
        guard let jsonObj = try? JSONSerialization.jsonObject(with: data, options: []) else {
            return []
        }

        let rawArray: [[String: Any]]
        if let dict = jsonObj as? [String: Any], let arr = dict["servers"] as? [[String: Any]] {
            rawArray = arr
        } else if let arr = jsonObj as? [[String: Any]] {
            rawArray = arr
        } else {
            return []
        }

        var parsed: [DiscoveredAnisetteServerEntry] = []
        for item in rawArray {
            let addr = ((item["address"] as? String) ?? (item["url"] as? String) ?? "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !addr.isEmpty else { continue }
            let name = ((item["name"] as? String) ?? (URL(string: addr)?.host ?? addr))
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let hidden = (item["isHidden"] as? Bool) ?? false
            parsed.append(DiscoveredAnisetteServerEntry(name: name, address: addr, isHidden: hidden))
        }
        return parsed
    }

    private func extractServersFromManagerMirror() -> [DiscoveredAnisetteServerEntry]
    {
        var results: [DiscoveredAnisetteServerEntry] = []
        var mirror: Mirror? = Mirror(reflecting: AnisetteServersManager.shared)

        while let currentMirror = mirror {
            for child in currentMirror.children {
                let unwrappedValue: Any = {
                    let valMirror = Mirror(reflecting: child.value)
                    if valMirror.displayStyle == .optional, let first = valMirror.children.first {
                        return first.value
                    }
                    return child.value
                }()

                if let items = unwrappedValue as? [AnisetteServerItem] {
                    for item in items {
                        results.append(
                            DiscoveredAnisetteServerEntry(
                                name: item.name,
                                address: item.address,
                                isHidden: item.isHidden
                            )
                        )
                    }
                } else if let dict = unwrappedValue as? [String: AnisetteServerItem] {
                    for item in dict.values {
                        results.append(
                            DiscoveredAnisetteServerEntry(
                                name: item.name,
                                address: item.address,
                                isHidden: item.isHidden
                            )
                        )
                    }
                }
            }
            mirror = currentMirror.superclassMirror
        }

        if let jsonURLs = Bundle.main.urls(forResourcesWithExtension: "json", subdirectory: nil) {
            for fileURL in jsonURLs where fileURL.lastPathComponent.lowercased().contains("server") || fileURL.lastPathComponent.lowercased().contains("anisette") {
                if let data = try? Data(contentsOf: fileURL) {
                    results.append(contentsOf: Self.parseAnisetteServerJSONData(data))
                }
            }
        }

        return Self.deduplicateServerEntries(results)
    }

    private nonisolated static func fetchRemoteAnisetteServerEntries() async -> [DiscoveredAnisetteServerEntry]
    {
        let sourceURLStrings = [
            "https://servers.sidestore.io/servers.json",
            "https://raw.githubusercontent.com/SideStore/anisette-servers/main/servers.json"
        ]

        var collected: [DiscoveredAnisetteServerEntry] = []
        for rawURL in sourceURLStrings {
            guard !Task.isCancelled, let url = URL(string: rawURL) else { continue }
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            request.timeoutInterval = 2.5
            request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData

            if let (data, response) = try? await DiagnosticNetworkProbe.session.data(for: request),
               let http = response as? HTTPURLResponse,
               (200...299).contains(http.statusCode) {
                let items = parseAnisetteServerJSONData(data)
                if !items.isEmpty {
                    collected.append(contentsOf: items)
                    break
                }
            }
        }
        return deduplicateServerEntries(collected)
    }

    private func loadAvailableAnisetteServers(refreshRemoteIfNeeded: Bool) async -> [DiscoveredAnisetteServerEntry]
    {
        var combined = extractServersFromManagerMirror()
        if refreshRemoteIfNeeded {
            let remoteItems = await Self.fetchRemoteAnisetteServerEntries()
            combined.append(contentsOf: remoteItems)
        }
        return Self.deduplicateServerEntries(combined)
    }

    private func resolveCurrentAnisetteServer(cachedItems: [DiscoveredAnisetteServerEntry]) -> (name: String, url: URL)?
    {
        let defaults = UserDefaults.standard

        if defaults.textServer,
           let custom = defaults.textInputAnisetteURL?.trimmingCharacters(in: .whitespacesAndNewlines),
           !custom.isEmpty,
           let url = URL(string: custom) {
            let name = cachedItems.first(where: { $0.address == custom })?.name ?? (url.host ?? custom)
            return (name, url)
        }
        if let customURL = defaults.customAnisetteURL?.trimmingCharacters(in: .whitespacesAndNewlines),
           !customURL.isEmpty,
           let url = URL(string: customURL) {
            let name = cachedItems.first(where: { $0.address == customURL })?.name ?? (url.host ?? customURL)
            return (name, url)
        }

        let activeItems = cachedItems.filter { !$0.isHidden }
        let menuURL = defaults.menuAnisetteURL.trimmingCharacters(in: .whitespacesAndNewlines)

        if !menuURL.isEmpty {
            if let matched = activeItems.first(where: { $0.address == menuURL }),
               let url = URL(string: matched.address) {
                return (matched.name, url)
            }
            if let direct = URL(string: menuURL) {
                return (direct.host ?? menuURL, direct)
            }
        }
        if let first = activeItems.first, let url = URL(string: first.address) {
            return (first.name, url)
        }
        if let fallbackURL = URL(string: AppConstants.Anisette.Servers.defaultServerURL) {
            return ("SideStore Official", fallbackURL)
        }
        return nil
    }

    private nonisolated static func probeAnisetteServerReachable(url: URL, timeout: TimeInterval = 1.8) async -> Result<AnisetteProbeInfo, Error>
    {
        let trimmedPath = url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/")).lowercased()
        let v3ClientInfoURL: URL = trimmedPath.hasSuffix("v3")
            ? url.appendingPathComponent("client_info")
            : url.appendingPathComponent("v3").appendingPathComponent("client_info")

        var v3Request = URLRequest(url: v3ClientInfoURL)
        v3Request.httpMethod = "GET"
        v3Request.timeoutInterval = timeout
        v3Request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData

        let v3Start = Date()
        do {
            let (v3Data, v3Response) = try await DiagnosticNetworkProbe.session.data(for: v3Request)
            let v3Status = (v3Response as? HTTPURLResponse)?.statusCode ?? 200
            let v3ElapsedMs = max(1, Int(Date().timeIntervalSince(v3Start) * 1000))

            if (200...299).contains(v3Status),
               let bodyText = String(data: v3Data, encoding: .utf8),
               bodyText.range(of: "client_info", options: .caseInsensitive) != nil {
                return .success(AnisetteProbeInfo(statusCode: v3Status, isLikelyV3: true, elapsedMs: v3ElapsedMs))
            }
            if (502...599).contains(v3Status) {
                return .success(AnisetteProbeInfo(statusCode: v3Status, isLikelyV3: false, elapsedMs: v3ElapsedMs))
            }
        } catch {
            return .failure(error)
        }

        var rootRequest = URLRequest(url: url)
        rootRequest.httpMethod = "GET"
        rootRequest.timeoutInterval = timeout
        rootRequest.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData

        let rootStart = Date()
        do {
            let (_, rootResponse) = try await DiagnosticNetworkProbe.session.data(for: rootRequest)
            let rootStatus = (rootResponse as? HTTPURLResponse)?.statusCode ?? 200
            let rootElapsedMs = max(1, Int(Date().timeIntervalSince(rootStart) * 1000))
            return .success(AnisetteProbeInfo(statusCode: rootStatus, isLikelyV3: false, elapsedMs: rootElapsedMs))
        } catch {
            return .failure(error)
        }
    }

    private nonisolated static func isExpiredAppleSessionError(_ error: Error) -> Bool
    {
        let nsErr = error as NSError
        let code = nsErr.code
        let desc = nsErr.localizedDescription.lowercased()

        let expiredCodes: Set<Int> = [-22411, -22409, 1100, 1102]
        if expiredCodes.contains(code) { return true }

        let expiredKeywords = [
            "session has expired",
            "session expired",
            "please log in",
            "token expired",
            "invalid session",
            "authentication token is invalid",
            "phiên đăng nhập đã hết hạn"
        ]
        return expiredKeywords.contains { desc.contains($0) }
    }

    private nonisolated static func isAppleAccountSpecificError(_ error: Error) -> Bool
    {
        let nsErr = error as NSError
        let code = nsErr.code
        let desc = nsErr.localizedDescription.lowercased()

        let anisetteSpecificCodes: Set<Int> = [-36607, -45061, -22420]
        if anisetteSpecificCodes.contains(code) { return false }

        let accountCodes: Set<Int> = [-22406, -22421, -20101, -20209, -29004, 7460, 9129]
        if accountCodes.contains(code) { return true }

        let accountKeywords = [
            "maximum number of app ids",
            "10 app ids",
            "7 days",
            "sign in again",
            "password",
            "locked",
            "two-factor",
            "maintenance",
            "program license agreement",
            "update your account",
            "account has been disabled",
            "not eligible"
        ]
        return accountKeywords.contains { desc.contains($0) }
    }

    private nonisolated static func extractApplePortalErrorSignature(_ error: Error) -> String?
    {
        if error is CancellationError || error is ServerCheckTimeoutError {
            return nil
        }
        let nsErr = error as NSError
        if nsErr.domain == NSURLErrorDomain || nsErr.domain == "SideStore.AnisetteVerify" {
            return nil
        }
        let anisetteSpecificCodes: Set<Int> = [-36607, -45061, -22420]
        if anisetteSpecificCodes.contains(nsErr.code) {
            return nil
        }
        let descLower = nsErr.localizedDescription.lowercased()
        if descLower.contains("-36607") || descLower.contains("anisette") || descLower.contains("client-info") {
            return nil
        }
        guard nsErr.code != 0 else { return nil }
        return "\(nsErr.domain):\(nsErr.code)"
    }

    /// Chỉ dùng khi người dùng CHƯA đăng nhập Apple ID nào trên máy: luôn gọi thật tới gsa.apple.com/grandslam/GsService2/lookup
    private nonisolated static func verifyAnisetteSnapshotWithAppleGSA(
        _ snapshot: AnisetteHeaderSnapshot,
        timeout: TimeInterval
    ) async throws {
        let otp = snapshot.oneTimePassword.trimmingCharacters(in: .whitespacesAndNewlines)
        let mid = snapshot.machineID.trimmingCharacters(in: .whitespacesAndNewlines)
        let lu = snapshot.localUserID.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !otp.isEmpty,
              let otpData = Data(base64Encoded: otp), otpData.count >= 20,
              !mid.isEmpty,
              let midData = Data(base64Encoded: mid), midData.count >= 16,
              !lu.isEmpty else {
            throw NSError(
                domain: "SideStore.AnisetteVerify",
                code: -1001,
                userInfo: [NSLocalizedDescriptionKey: "Mã Anisette trả về thiếu trường hoặc sai định dạng chuẩn Apple"]
            )
        }

        let clockDrift = abs(snapshot.date.timeIntervalSinceNow)
        guard clockDrift < 300 else {
            throw NSError(
                domain: "SideStore.AnisetteVerify",
                code: -1002,
                userInfo: [NSLocalizedDescriptionKey: "Lệch thời gian hệ thống quá lớn (\(Int(clockDrift))s) khiến Apple từ chối"]
            )
        }

        guard let lookupURL = URL(string: "https://gsa.apple.com/grandslam/GsService2/lookup") else {
            return
        }

        let isoFormatter = ISO8601DateFormatter()
        isoFormatter.formatOptions = [.withInternetDateTime]
        isoFormatter.timeZone = TimeZone(secondsFromGMT: 0)

        let clientTimeHeader = snapshot.clientTimeString ?? isoFormatter.string(from: snapshot.date)

        var request = URLRequest(url: lookupURL)
        request.httpMethod = "GET"
        request.timeoutInterval = max(2.5, min(timeout, 6.0))
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        request.setValue(otp, forHTTPHeaderField: "X-Apple-I-MD")
        request.setValue(mid, forHTTPHeaderField: "X-Apple-I-MD-M")
        request.setValue(lu, forHTTPHeaderField: "X-Apple-I-MD-LU")
        if !snapshot.routingInfo.isEmpty {
            request.setValue(snapshot.routingInfo, forHTTPHeaderField: "X-Apple-I-MD-RINFO")
        }
        request.setValue(clientTimeHeader, forHTTPHeaderField: "X-Apple-I-Client-Time")
        request.setValue("UTC", forHTTPHeaderField: "X-Apple-I-TimeZone")
        request.setValue("en_US", forHTTPHeaderField: "X-Apple-Locale")
        if !snapshot.deviceDescription.isEmpty {
            request.setValue(snapshot.deviceDescription, forHTTPHeaderField: "X-MMe-Client-Info")
        }

        let (data, response) = try await Self.appleGSASession.data(for: request)
        let statusCode = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200...299).contains(statusCode),
              let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
              plist["urls"] != nil else {
            throw NSError(
                domain: "SideStore.AnisetteVerify",
                code: statusCode == 0 ? -1003 : statusCode,
                userInfo: [NSLocalizedDescriptionKey: "Apple GSA từ chối bộ mã Anisette (HTTP \(statusCode))"]
            )
        }
    }

    private static func extractPortalAppIdIdentifier(from appID: ALTAppID) -> String?
    {
        let validLabels: Set<String> = ["identifier", "appidid", "app_id_id", "id"]
        let bundleID = appID.bundleIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)

        func searchMirror(_ mirror: Mirror, depth: Int) -> String? {
            var current: Mirror? = mirror
            while let m = current {
                for child in m.children {
                    if let rawLabel = child.label?.lowercased(),
                       validLabels.contains(rawLabel),
                       let strVal = child.value as? String {
                        let trimmed = strVal.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !trimmed.isEmpty && trimmed != bundleID {
                            return trimmed
                        }
                    }
                }
                if depth < 2 {
                    for child in m.children {
                        if !(child.value is String),
                           let nested = searchMirror(Mirror(reflecting: child.value), depth: depth + 1) {
                            return nested
                        }
                    }
                }
                current = m.superclassMirror
            }
            return nil
        }

        return searchMirror(Mirror(reflecting: appID), depth: 0)
    }

    private static func selectOrderedPortalTargets(
        portalAppIDs: [ALTAppID],
        teamIdentifier: String,
        candidates: [InstalledAppCandidate]
    ) -> [PortalAppTargetInfo] {
        let teamSuffix = ".\(teamIdentifier)"
        var ordered: [PortalAppTargetInfo] = []
        var usedAppIdIds: Set<String> = []

        for cand in candidates {
            let resigned = cand.resignedBundleIdentifier
            let resignedWithTeam = resigned.lowercased().hasSuffix(teamSuffix.lowercased())
                ? resigned
                : (resigned.isEmpty ? "" : "\(resigned)\(teamSuffix)")
            let origWithTeam = "\(cand.bundleIdentifier)\(teamSuffix)"

            if let matchedPortal = portalAppIDs.first(where: {
                (!resigned.isEmpty && $0.bundleIdentifier.caseInsensitiveCompare(resigned) == .orderedSame) ||
                (!resignedWithTeam.isEmpty && $0.bundleIdentifier.caseInsensitiveCompare(resignedWithTeam) == .orderedSame) ||
                $0.bundleIdentifier.caseInsensitiveCompare(origWithTeam) == .orderedSame
            }), let appIdId = extractPortalAppIdIdentifier(from: matchedPortal),
               !usedAppIdIds.contains(appIdId) {
                usedAppIdIds.insert(appIdId)
                ordered.append(
                    PortalAppTargetInfo(
                        displayName: cand.name,
                        bundleIdentifier: matchedPortal.bundleIdentifier,
                        appIdId: appIdId
                    )
                )
            }
        }

        for portalItem in portalAppIDs {
            if let appIdId = extractPortalAppIdIdentifier(from: portalItem),
               !usedAppIdIds.contains(appIdId) {
                usedAppIdIds.insert(appIdId)
                ordered.append(
                    PortalAppTargetInfo(
                        displayName: portalItem.name,
                        bundleIdentifier: portalItem.bundleIdentifier,
                        appIdId: appIdId
                    )
                )
            }
        }

        return ordered
    }

    private nonisolated static func sendAppleDeveloperQH65B2Request(
        action: String,
        extraParams: [String: String],
        teamIdentifier: String,
        adsid: String,
        xcodeToken: String,
        xcodeVersion: String,
        snapshot: AnisetteHeaderSnapshot,
        timeout: TimeInterval
    ) async throws -> [String: Any] {
        guard let url = URL(string: "https://developerservices2.apple.com/QH65B2/ios/\(action)?clientId=XABBG36SBA") else {
            throw NSError(
                domain: "SideStore.AnisetteVerify",
                code: -1004,
                userInfo: [NSLocalizedDescriptionKey: "URL cổng Apple Developer không hợp lệ"]
            )
        }

        var params: [String: Any] = [
            "clientId": "XABBG36SBA",
            "protocolVersion": "QH65B2",
            "requestId": UUID().uuidString.uppercased(),
            "teamId": teamIdentifier
        ]
        for (k, v) in extraParams {
            params[k] = v
        }

        let bodyData = try PropertyListSerialization.data(fromPropertyList: params, format: .xml, options: 0)

        let isoFormatter = ISO8601DateFormatter()
        isoFormatter.formatOptions = [.withInternetDateTime]
        isoFormatter.timeZone = TimeZone(secondsFromGMT: 0)
        let clientTimeHeader = snapshot.clientTimeString ?? isoFormatter.string(from: snapshot.date)

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = bodyData
        request.timeoutInterval = max(4.0, min(timeout, 12.0))
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        request.setValue("text/x-xml-plist", forHTTPHeaderField: "Content-Type")
        request.setValue("text/x-xml-plist", forHTTPHeaderField: "Accept")
        request.setValue("en-us", forHTTPHeaderField: "Accept-Language")
        request.setValue("Xcode", forHTTPHeaderField: "User-Agent")
        request.setValue(xcodeVersion, forHTTPHeaderField: "X-Xcode-Version")
        request.setValue(adsid, forHTTPHeaderField: "X-Apple-I-Identity-Id")
        request.setValue(xcodeToken, forHTTPHeaderField: "X-Apple-GS-Token")
        request.setValue("com.apple.gs.xcode.auth", forHTTPHeaderField: "X-Apple-App-Info")
        request.setValue(snapshot.oneTimePassword, forHTTPHeaderField: "X-Apple-I-MD")
        request.setValue(snapshot.machineID, forHTTPHeaderField: "X-Apple-I-MD-M")
        request.setValue(snapshot.localUserID, forHTTPHeaderField: "X-Apple-I-MD-LU")
        if !snapshot.routingInfo.isEmpty {
            request.setValue(snapshot.routingInfo, forHTTPHeaderField: "X-Apple-I-MD-RINFO")
        }
        request.setValue(clientTimeHeader, forHTTPHeaderField: "X-Apple-I-Client-Time")
        request.setValue("UTC", forHTTPHeaderField: "X-Apple-I-TimeZone")
        request.setValue("en_US", forHTTPHeaderField: "X-Apple-Locale")
        request.setValue("en_US", forHTTPHeaderField: "X-Apple-I-Locale")
        if !snapshot.deviceDescription.isEmpty {
            request.setValue(snapshot.deviceDescription, forHTTPHeaderField: "X-MMe-Client-Info")
        }

        let (data, response) = try await Self.appleDeveloperPortalSession.data(for: request)
        let statusCode = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200...299).contains(statusCode) else {
            throw NSError(
                domain: "SideStore.AnisetteVerify",
                code: statusCode == 0 ? -1005 : statusCode,
                userInfo: [NSLocalizedDescriptionKey: "Cổng Apple Developer từ chối kết nối (HTTP \(statusCode))"]
            )
        }

        guard let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any] else {
            throw NSError(
                domain: "SideStore.AnisetteVerify",
                code: -1006,
                userInfo: [NSLocalizedDescriptionKey: "Phản hồi từ cổng Apple Developer không đúng định dạng XML Plist"]
            )
        }

        let resultCode = (plist["resultCode"] as? NSNumber)?.intValue ?? -1
        if resultCode != 0 {
            let userMsg = (plist["userString"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            let resultMsg = (plist["resultString"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            let errText = (userMsg?.isEmpty == false ? userMsg! : nil)
                ?? (resultMsg?.isEmpty == false ? resultMsg! : nil)
                ?? "Cổng Apple Developer từ chối yêu cầu (Mã \(resultCode))"
            throw NSError(
                domain: "SideStore.ApplePortalQH65B2",
                code: resultCode,
                userInfo: [NSLocalizedDescriptionKey: errText]
            )
        }

        return plist
    }

    /// Tải thử tệp Provisioning Profile (.mobileprovision) THẬT từ Apple cho ứng dụng đang cài để đảm bảo 100% làm mới được app
    private nonisolated static func verifyRealProvisioningProfileFromApple(
        initialTargets: [PortalAppTargetInfo],
        hasPortalAppIDsFromSDK: Bool,
        teamIdentifier: String,
        candidates: [InstalledAppCandidate],
        adsid: String,
        xcodeToken: String,
        xcodeVersion: String,
        snapshot: AnisetteHeaderSnapshot,
        timeout: TimeInterval
    ) async throws -> String {
        var targets = initialTargets

        // Dự phòng nếu đối tượng ALTAppID đóng gói con trỏ ẩn khiến Mirror không đọc được trường appIdId
        if targets.isEmpty && hasPortalAppIDsFromSDK {
            let listPlist = try await sendAppleDeveloperQH65B2Request(
                action: "listAppIds.action",
                extraParams: [:],
                teamIdentifier: teamIdentifier,
                adsid: adsid,
                xcodeToken: xcodeToken,
                xcodeVersion: xcodeVersion,
                snapshot: snapshot,
                timeout: timeout
            )

            if let rawAppIds = listPlist["appIds"] as? [[String: Any]] {
                let teamSuffix = ".\(teamIdentifier)"
                var usedIds: Set<String> = []

                for cand in candidates {
                    let resigned = cand.resignedBundleIdentifier
                    let resignedWithTeam = resigned.lowercased().hasSuffix(teamSuffix.lowercased())
                        ? resigned
                        : (resigned.isEmpty ? "" : "\(resigned)\(teamSuffix)")
                    let origWithTeam = "\(cand.bundleIdentifier)\(teamSuffix)"

                    if let matchedDict = rawAppIds.first(where: { item in
                        guard let bID = item["identifier"] as? String else { return false }
                        return (!resigned.isEmpty && bID.caseInsensitiveCompare(resigned) == .orderedSame) ||
                            (!resignedWithTeam.isEmpty && bID.caseInsensitiveCompare(resignedWithTeam) == .orderedSame) ||
                            bID.caseInsensitiveCompare(origWithTeam) == .orderedSame
                    }),
                       let appIdId = (matchedDict["appIdId"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
                       !appIdId.isEmpty,
                       !usedIds.contains(appIdId) {
                        usedIds.insert(appIdId)
                        let bID = (matchedDict["identifier"] as? String) ?? origWithTeam
                        targets.append(PortalAppTargetInfo(displayName: cand.name, bundleIdentifier: bID, appIdId: appIdId))
                    }
                }

                for item in rawAppIds {
                    if let appIdId = (item["appIdId"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
                       !appIdId.isEmpty,
                       !usedIds.contains(appIdId) {
                        usedIds.insert(appIdId)
                        let name = (item["name"] as? String) ?? "App"
                        let bID = (item["identifier"] as? String) ?? ""
                        targets.append(PortalAppTargetInfo(displayName: name, bundleIdentifier: bID, appIdId: appIdId))
                    }
                }
            }
        }

        // Trường hợp cực hiếm: Tài khoản Apple ID mới tinh chưa từng đăng ký bất kỳ App ID nào trên cổng Apple
        guard !targets.isEmpty else {
            _ = try await sendAppleDeveloperQH65B2Request(
                action: "listAllDevelopmentCerts.action",
                extraParams: [:],
                teamIdentifier: teamIdentifier,
                adsid: adsid,
                xcodeToken: xcodeToken,
                xcodeVersion: xcodeVersion,
                snapshot: snapshot,
                timeout: timeout
            )
            return candidates.first?.name ?? "Apple Developer"
        }

        var lastProfileError: Error?
        for target in targets.prefix(2) {
            try Task.checkCancellation()
            do {
                let profilePlist = try await sendAppleDeveloperQH65B2Request(
                    action: "downloadTeamProvisioningProfile.action",
                    extraParams: ["appIdId": target.appIdId],
                    teamIdentifier: teamIdentifier,
                    adsid: adsid,
                    xcodeToken: xcodeToken,
                    xcodeVersion: xcodeVersion,
                    snapshot: snapshot,
                    timeout: timeout
                )

                guard let profileDict = profilePlist["provisioningProfile"] as? [String: Any] else {
                    throw NSError(
                        domain: "SideStore.AnisetteVerify",
                        code: -1010,
                        userInfo: [NSLocalizedDescriptionKey: "Apple không trả về tệp Provisioning Profile"]
                    )
                }

                let encodedData: Data? = {
                    if let d = profileDict["encodedProfile"] as? Data { return d }
                    if let s = profileDict["encodedProfile"] as? String { return Data(base64Encoded: s) }
                    return nil
                }()

                guard let validProfileData = encodedData, validProfileData.count > 200 else {
                    throw NSError(
                        domain: "SideStore.AnisetteVerify",
                        code: -1011,
                        userInfo: [NSLocalizedDescriptionKey: "Tệp Provisioning Profile nhận về bị rỗng hoặc lỗi"]
                    )
                }

                return target.displayName
            } catch {
                if error is CancellationError ||
                   isExpiredAppleSessionError(error) ||
                   isAppleAccountSpecificError(error) ||
                   (error as NSError).domain == NSURLErrorDomain {
                    throw error
                }
                lastProfileError = error
            }
        }

        throw lastProfileError ?? NSError(
            domain: "SideStore.AnisetteVerify",
            code: -1012,
            userInfo: [NSLocalizedDescriptionKey: "Không xin được tệp Provisioning Profile từ Apple"]
        )
    }

    private nonisolated static func conciseErrorText(_ error: Error) -> String
    {
        let nsErr = error as NSError
        let desc = nsErr.localizedDescription.trimmingCharacters(in: .whitespacesAndNewlines)
        if desc.isEmpty {
            return "Mã lỗi \(nsErr.code)"
        }
        return desc.count > 105 ? "\(desc.prefix(105))..." : desc
    }

    private func loadInstalledAppCandidates(preferredTeamID: String) -> [InstalledAppCandidate]
    {
        let context = DatabaseManager.shared.viewContext
        var list: [InstalledAppCandidate] = []

        context.performAndWait {
            let allApps = InstalledApp.all(in: context)
            for app in allApps {
                let origID = app.bundleIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
                let resignedID = app.resignedBundleIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
                let isSS = (origID == StoreApp.altstoreAppID || origID.isAltStoreAppID)
                list.append(
                    InstalledAppCandidate(
                        name: app.name,
                        bundleIdentifier: origID,
                        resignedBundleIdentifier: resignedID,
                        teamIdentifier: app.team?.identifier,
                        isSideStore: isSS
                    )
                )
            }
        }

        list.sort { lhs, rhs in
            let lhsSameTeam = (lhs.teamIdentifier == preferredTeamID)
            let rhsSameTeam = (rhs.teamIdentifier == preferredTeamID)
            if lhsSameTeam != rhsSameTeam { return lhsSameTeam }
            if lhs.isSideStore != rhs.isSideStore { return !lhs.isSideStore }
            return lhs.name < rhs.name
        }
        return list
    }

    private func evaluateReachableRemoteServer(
        url: URL,
        sessionContext: ScanSessionContext,
        useExistingAdiBlob: Bool = false,
        persistAdiBlobIfFetched: Bool = false,
        probeElapsedMs: Int? = nil,
        anisetteTimeout: TimeInterval,
        appleVerifyTimeout: TimeInterval
    ) async -> SingleServerCheckOutcome
    {
        guard !Task.isCancelled else {
            return .deadServer(detail: "Đã dừng kiểm tra")
        }
        if sessionContext.isBackgroundCheck && self.hasActiveAppRefreshOrInstall(includeStoreApps: true) {
            self.cancelBackgroundStartupCheck()
            return .deadServer(detail: "Đã dừng kiểm tra")
        }

        let fetcher = sessionContext.fetcher

        let overallStart = Date()
        let fetchStart = Date()

        let fetchedBundle: FetchedAnisetteBundle
        do {
            fetchedBundle = try await withSerializedAnisetteFetch {
                try await self.runMainActorWithTimeout(seconds: anisetteTimeout) {
                    try await fetcher(url, useExistingAdiBlob, persistAdiBlobIfFetched)
                }
            }
        } catch is CancellationError {
            return .deadServer(detail: "Đã dừng kiểm tra")
        } catch {
            return .deadServer(detail: "Không cấp được mã bảo mật (\(Self.conciseErrorText(error)))")
        }

        let anisetteData = fetchedBundle.data
        var resolvedAdiBlobBase64 = fetchedBundle.adiBlobBase64
        let resolvedTimestamp = Self.extractAnisetteTimestamp(from: anisetteData)
        let headerSnapshot = AnisetteHeaderSnapshot(
            oneTimePassword: anisetteData.oneTimePassword,
            machineID: anisetteData.machineID,
            localUserID: anisetteData.localUserID,
            routingInfo: "\(anisetteData.routingInfo)",
            deviceDescription: anisetteData.deviceDescription,
            date: resolvedTimestamp.date,
            clientTimeString: resolvedTimestamp.clientTimeString
        )

        let anisetteFetchMs = max(1, Int(Date().timeIntervalSince(fetchStart) * 1000))
        let pingMs: Int = {
            if let probeMs = probeElapsedMs {
                return max(1, min(probeMs, anisetteFetchMs))
            }
            return anisetteFetchMs
        }()

        guard !Task.isCancelled else {
            return .deadServer(detail: "Đã dừng kiểm tra")
        }
        if sessionContext.isBackgroundCheck && self.hasActiveAppRefreshOrInstall(includeStoreApps: true) {
            self.cancelBackgroundStartupCheck()
            return .deadServer(detail: "Đã dừng kiểm tra")
        }

        // TRƯỜNG HỢP 1: Người dùng CHƯA đăng nhập Apple ID nào trên máy -> Xác thực trực tiếp với Apple GSA
        if !sessionContext.hasSignedInAccount {
            do {
                try await Self.verifyAnisetteSnapshotWithAppleGSA(headerSnapshot, timeout: appleVerifyTimeout)
                let totalMs = max(pingMs, Int(Date().timeIntervalSince(overallStart) * 1000))
                return .healthy(
                    pingMs: pingMs,
                    totalMs: totalMs,
                    testedAppName: "Apple GSA",
                    adiBlobBase64: resolvedAdiBlobBase64,
                    isV3: fetchedBundle.isV3,
                    verifiedViaPortalAppID: false
                )
            } catch is CancellationError {
                return .deadServer(detail: "Đã dừng kiểm tra")
            } catch {
                return .fakeOrRejectedServer(
                    pingMs: pingMs,
                    detail: Self.conciseErrorText(error),
                    applePortalErrorSignature: nil,
                    isVerifiedV3GSA: false
                )
            }
        }

        // TRƯỜNG HỢP 2: ĐÃ đăng nhập Apple ID -> Luôn kiểm tra thực chiến xin danh sách App ID & tải thử Provisioning Profile thật từ Apple Developer Portal (QH65B2)
        var authContext: PreparedAppleAuthContext
        if let existingAuth = sessionContext.cachedAuth {
            authContext = existingAuth
        } else {
            do {
                let refreshed = try await self.refreshAppleAuthOnServer(
                    url: url,
                    adiBlobBase64: resolvedAdiBlobBase64,
                    xcodeVersion: sessionContext.xcodeVersion,
                    persistSettings: persistAdiBlobIfFetched,
                    timeout: appleVerifyTimeout
                )
                authContext = refreshed.auth
                sessionContext.cachedAuth = refreshed.auth
                if let newBlob = refreshed.updatedAdiBlobBase64 {
                    resolvedAdiBlobBase64 = newBlob
                }
            } catch is CancellationError {
                return .deadServer(detail: "Đã dừng kiểm tra")
            } catch {
                if Self.isAppleAccountSpecificError(error) || Self.isExpiredAppleSessionError(error) {
                    let gsaValid = (try? await Self.verifyAnisetteSnapshotWithAppleGSA(headerSnapshot, timeout: min(4.5, appleVerifyTimeout))) != nil
                    if gsaValid {
                        return .appleAccountError(pingMs: pingMs, detail: Self.conciseErrorText(error))
                    }
                }
                let sig = Self.extractApplePortalErrorSignature(error)
                let gsaOK = (try? await Self.verifyAnisetteSnapshotWithAppleGSA(headerSnapshot, timeout: 4.0)) != nil
                return .fakeOrRejectedServer(
                    pingMs: pingMs,
                    detail: Self.conciseErrorText(error),
                    applePortalErrorSignature: sig,
                    isVerifiedV3GSA: fetchedBundle.isV3 && gsaOK
                )
            }
        }

        func performPortalVerification(using auth: PreparedAppleAuthContext) async throws -> String {
            let listPlist = try await Self.sendAppleDeveloperQH65B2Request(
                action: "listAppIds.action",
                extraParams: [:],
                teamIdentifier: auth.teamIdentifier,
                adsid: auth.adsid,
                xcodeToken: auth.xcodeToken,
                xcodeVersion: auth.xcodeVersion,
                snapshot: headerSnapshot,
                timeout: appleVerifyTimeout
            )

            var initialTargets: [PortalAppTargetInfo] = []
            var hasPortalAppIDs = false
            if let rawAppIds = listPlist["appIds"] as? [[String: Any]], !rawAppIds.isEmpty {
                hasPortalAppIDs = true
                let teamSuffix = ".\(auth.teamIdentifier)"
                var usedIds: Set<String> = []

                for cand in auth.candidates {
                    let resigned = cand.resignedBundleIdentifier
                    let resignedWithTeam = resigned.lowercased().hasSuffix(teamSuffix.lowercased())
                        ? resigned
                        : (resigned.isEmpty ? "" : "\(resigned)\(teamSuffix)")
                    let origWithTeam = "\(cand.bundleIdentifier)\(teamSuffix)"

                    if let matchedDict = rawAppIds.first(where: { item in
                        guard let bID = item["identifier"] as? String else { return false }
                        return (!resigned.isEmpty && bID.caseInsensitiveCompare(resigned) == .orderedSame) ||
                            (!resignedWithTeam.isEmpty && bID.caseInsensitiveCompare(resignedWithTeam) == .orderedSame) ||
                            bID.caseInsensitiveCompare(origWithTeam) == .orderedSame
                    }),
                       let appIdId = (matchedDict["appIdId"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
                       !appIdId.isEmpty,
                       !usedIds.contains(appIdId) {
                        usedIds.insert(appIdId)
                        let bID = (matchedDict["identifier"] as? String) ?? origWithTeam
                        initialTargets.append(PortalAppTargetInfo(displayName: cand.name, bundleIdentifier: bID, appIdId: appIdId))
                    }
                }

                for item in rawAppIds {
                    if let appIdId = (item["appIdId"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
                       !appIdId.isEmpty,
                       !usedIds.contains(appIdId) {
                        usedIds.insert(appIdId)
                        let name = (item["name"] as? String) ?? "App"
                        let bID = (item["identifier"] as? String) ?? ""
                        initialTargets.append(PortalAppTargetInfo(displayName: name, bundleIdentifier: bID, appIdId: appIdId))
                    }
                }
            }

            return try await Self.verifyRealProvisioningProfileFromApple(
                initialTargets: initialTargets,
                hasPortalAppIDsFromSDK: hasPortalAppIDs,
                teamIdentifier: auth.teamIdentifier,
                candidates: auth.candidates,
                adsid: auth.adsid,
                xcodeToken: auth.xcodeToken,
                xcodeVersion: auth.xcodeVersion,
                snapshot: headerSnapshot,
                timeout: appleVerifyTimeout
            )
        }

        do {
            let verifiedAppName = try await performPortalVerification(using: authContext)
            let totalMs = max(pingMs, Int(Date().timeIntervalSince(overallStart) * 1000))
            return .healthy(
                pingMs: pingMs,
                totalMs: totalMs,
                testedAppName: verifiedAppName,
                adiBlobBase64: resolvedAdiBlobBase64,
                isV3: fetchedBundle.isV3,
                verifiedViaPortalAppID: true
            )
        } catch is CancellationError {
            return .deadServer(detail: "Đã dừng kiểm tra")
        } catch {
            // Nếu Xcode Token lưu sẵn vừa hết hạn -> Tự động gia hạn phiên 1 lần trên chính máy chủ này rồi thử lại
            if Self.isExpiredAppleSessionError(error) {
                do {
                    let refreshed = try await self.refreshAppleAuthOnServer(
                        url: url,
                        adiBlobBase64: resolvedAdiBlobBase64,
                        xcodeVersion: sessionContext.xcodeVersion,
                        persistSettings: persistAdiBlobIfFetched,
                        timeout: appleVerifyTimeout
                    )
                    authContext = refreshed.auth
                    sessionContext.cachedAuth = refreshed.auth
                    if let newBlob = refreshed.updatedAdiBlobBase64 {
                        resolvedAdiBlobBase64 = newBlob
                    }

                    let verifiedAppName = try await performPortalVerification(using: authContext)
                    let totalMs = max(pingMs, Int(Date().timeIntervalSince(overallStart) * 1000))
                    return .healthy(
                        pingMs: pingMs,
                        totalMs: totalMs,
                        testedAppName: verifiedAppName,
                        adiBlobBase64: resolvedAdiBlobBase64,
                        isV3: fetchedBundle.isV3,
                        verifiedViaPortalAppID: true
                    )
                } catch is CancellationError {
                    return .deadServer(detail: "Đã dừng kiểm tra")
                } catch let retryError {
                    if Self.isAppleAccountSpecificError(retryError) || Self.isExpiredAppleSessionError(retryError) {
                        let gsaOK = (try? await Self.verifyAnisetteSnapshotWithAppleGSA(headerSnapshot, timeout: 4.5)) != nil
                        if gsaOK {
                            return .appleAccountError(pingMs: pingMs, detail: Self.conciseErrorText(retryError))
                        }
                    }
                    let sig = Self.extractApplePortalErrorSignature(retryError)
                    let gsaOK = (try? await Self.verifyAnisetteSnapshotWithAppleGSA(headerSnapshot, timeout: 4.0)) != nil
                    return .fakeOrRejectedServer(
                        pingMs: pingMs,
                        detail: Self.conciseErrorText(retryError),
                        applePortalErrorSignature: sig,
                        isVerifiedV3GSA: fetchedBundle.isV3 && gsaOK
                    )
                }
            }

            if Self.isAppleAccountSpecificError(error) {
                let gsaOK = (try? await Self.verifyAnisetteSnapshotWithAppleGSA(headerSnapshot, timeout: 4.5)) != nil
                if gsaOK {
                    return .appleAccountError(pingMs: pingMs, detail: Self.conciseErrorText(error))
                }
            }

            let sig = Self.extractApplePortalErrorSignature(error)
            let gsaOK = (try? await Self.verifyAnisetteSnapshotWithAppleGSA(headerSnapshot, timeout: 4.0)) != nil
            return .fakeOrRejectedServer(
                pingMs: pingMs,
                detail: Self.conciseErrorText(error),
                applePortalErrorSignature: sig,
                isVerifiedV3GSA: fetchedBundle.isV3 && gsaOK
            )
        }
    }

    private func fetchRemoteAnisetteBundle(
        from serverURL: URL,
        useExistingAdiBlob: Bool,
        persistAdiBlobIfFetched: Bool
    ) async throws -> FetchedAnisetteBundle
    {
        let savedSnapshot = self.captureAnisetteSettingsSnapshot()
        var succeeded = false
        defer {
            if !(persistAdiBlobIfFetched && succeeded) {
                self.restoreAnisetteSettingsSnapshot(savedSnapshot)
            }
        }

        let initialBlob: String? = useExistingAdiBlob ? savedSnapshot.anisetteAdiBlob : nil
        let ud = UserDefaults.standard
        ud.useOnDeviceAnisette = false
        ud.textServer = false
        ud.customAnisetteURL = nil
        ud.menuAnisetteURL = serverURL.absoluteString
        AnisetteConfigManager.shared.anisetteAdiBlob = initialBlob
        SideSign.AnisetteDataManager.shared.clearCache()

        let probeInfo = await Self.probeAnisetteServerReachable(url: serverURL, timeout: 2.0)
        var detectedV3 = false
        if case .success(let info) = probeInfo {
            if (502...599).contains(info.statusCode) {
                throw NSError(
                    domain: "SideStore.AnisetteVerify",
                    code: info.statusCode,
                    userInfo: [NSLocalizedDescriptionKey: "Máy chủ phản hồi lỗi HTTP \(info.statusCode)"]
                )
            }
            detectedV3 = info.isLikelyV3
        }

        let anisetteData = try await SideSign.AnisetteDataManager.shared.fetchAnisetteData(identifier: UUID().uuidString)
        let afterBlob = AnisetteConfigManager.shared.anisetteAdiBlob
        let didProvision = (initialBlob == nil && afterBlob != nil) || (afterBlob != nil && afterBlob != initialBlob)
        if afterBlob != nil {
            detectedV3 = true
        }

        succeeded = true
        return FetchedAnisetteBundle(
            data: anisetteData,
            adiBlobBase64: afterBlob,
            isV3: detectedV3,
            didFreshProvisionWithApple: didProvision
        )
    }

    private func buildInitialCachedAppleAuthIfPossible(xcodeVersion: String) -> PreparedAppleAuthContext?
    {
        guard let adsid = AuthManager.shared.adsid?.trimmingCharacters(in: .whitespacesAndNewlines),
              !adsid.isEmpty,
              let xcodeToken = AuthManager.shared.xcodeToken?.trimmingCharacters(in: .whitespacesAndNewlines),
              !xcodeToken.isEmpty else {
            return nil
        }

        let context = DatabaseManager.shared.viewContext
        var activeTeamID: String?
        context.performAndWait {
            if let dbTeam = DatabaseManager.shared.activeTeam(in: context) {
                let trimmed = dbTeam.identifier.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty {
                    activeTeamID = trimmed
                }
            }
        }

        guard let teamIdentifier = activeTeamID else {
            return nil
        }

        let candidates = self.loadInstalledAppCandidates(preferredTeamID: teamIdentifier)
        return PreparedAppleAuthContext(
            adsid: adsid,
            xcodeToken: xcodeToken,
            teamIdentifier: teamIdentifier,
            xcodeVersion: xcodeVersion,
            candidates: candidates
        )
    }

    private func verifyAndScanAnisetteServers(
        isBackgroundCheck: Bool = false,
        scanAlternativesIfCurrentFails: Bool,
        onProgress: ((String) -> Void)?,
        onLiveSummaryUpdate: ((AnisetteScanSummary) -> Void)?
    ) async -> (stepState: DiagnosticCheckState, remediationTip: String?, summary: AnisetteScanSummary)
    {
        // 1. Kiểm tra kết nối Internet trước tiên
        let hasInternet = await DiagnosticNetworkProbe.hasActiveInternetConnection()
        guard hasInternet else {
            return (
                .warning("Đang Mất mạng / Chế độ máy bay: Tạm bỏ qua kiểm tra Máy chủ Anisette từ xa."),
                nil,
                .skippedNoNetwork
            )
        }

        // 2. Nếu người dùng bật chế độ Anisette nội bộ (On-Device Anisette)
        if UserDefaults.standard.useOnDeviceAnisette {
            return (
                .success("Đang sử dụng chế độ Anisette nội bộ trên thiết bị (On-Device Anisette)."),
                nil,
                .currentServerHealthy(serverLabel: "On-Device Anisette", pingMs: 1, totalMs: 1)
            )
        }

        let cachedItems = await self.loadAvailableAnisetteServers(refreshRemoteIfNeeded: false)
        guard let currentServer = resolveCurrentAnisetteServer(cachedItems: cachedItems) else {
            return (
                .failure("Chưa cấu hình địa chỉ Máy chủ Anisette hợp lệ!"),
                "Chưa có địa chỉ Máy chủ Anisette: Vào tab Cài đặt -> Máy chủ Anisette để chọn một máy chủ hoạt động.",
                .allServersFailed(failedServerLabel: "Chưa cấu hình", totalScannedCount: 0, lastErrorDetail: "URL trống")
            )
        }

        let shortCurrentName = DiagnosticSerialHelper.conciseServerName(currentServer.name)
        let hasSignedIn = hasSignedInAppleAccount()
        let xcodeVer = "15.2"
        let initialAuth = hasSignedIn ? buildInitialCachedAppleAuthIfPossible(xcodeVersion: xcodeVer) : nil

        let sessionContext = ScanSessionContext(
            isBackgroundCheck: isBackgroundCheck,
            hasSignedInAccount: hasSignedIn,
            xcodeVersion: xcodeVer,
            cachedAuth: initialAuth,
            fetcher: { [weak self] targetURL, useExistingBlob, persistIfFetched in
                guard let self else { throw CancellationError() }
                return try await self.fetchRemoteAnisetteBundle(
                    from: targetURL,
                    useExistingAdiBlob: useExistingBlob,
                    persistAdiBlobIfFetched: persistIfFetched
                )
            }
        )

        onProgress?("Đang kiểm tra máy chủ hiện tại [\(shortCurrentName)] & xác thực trực tiếp với Apple...")

        var currentProbeMs: Int? = nil
        let currentProbe = await Self.probeAnisetteServerReachable(url: currentServer.url, timeout: 2.2)
        if case .success(let pInfo) = currentProbe {
            currentProbeMs = pInfo.elapsedMs
        }

        var currentOutcome = await evaluateReachableRemoteServer(
            url: currentServer.url,
            sessionContext: sessionContext,
            useExistingAdiBlob: true,
            persistAdiBlobIfFetched: true,
            probeElapsedMs: currentProbeMs,
            anisetteTimeout: 7.0,
            appleVerifyTimeout: 9.0
        )

        // Nếu blob ADI cũ bị lệch máy chủ gây lỗi -> Thử cấp mới ADI sạch 1 lần trên chính máy chủ hiện tại trước khi kết luận hỏng
        if case .fakeOrRejectedServer = currentOutcome,
           AnisetteConfigManager.shared.anisetteAdiBlob != nil,
           !Task.isCancelled {
            currentOutcome = await evaluateReachableRemoteServer(
                url: currentServer.url,
                sessionContext: sessionContext,
                useExistingAdiBlob: false,
                persistAdiBlobIfFetched: true,
                probeElapsedMs: currentProbeMs,
                anisetteTimeout: 7.0,
                appleVerifyTimeout: 9.0
            )
        }

        let shortFailedName = shortCurrentName

        if Task.isCancelled {
            return (
                .idle,
                nil,
                .allServersFailed(failedServerLabel: shortFailedName, totalScannedCount: 0, lastErrorDetail: "Đã dừng kiểm tra")
            )
        }

        let currentFailedReason: String
        switch currentOutcome {
        case .healthy(let pingMs, let totalMs, let testedAppName, _, let isV3, let verifiedViaPortal):
            let badge = isV3 ? " • V3" : " • V1"
            let verifyText = verifiedViaPortal
                ? "Đã xin thử thành công ID '\(testedAppName)'"
                : "Đã xác thực trực tiếp với \(testedAppName)"
            let okSummary = AnisetteScanSummary.currentServerHealthy(
                serverLabel: currentServer.name,
                pingMs: pingMs,
                totalMs: totalMs
            )
            return (
                .success("Máy chủ [\(shortCurrentName)\(badge)] hoạt động tốt (\(pingMs)ms • \(verifyText))."),
                nil,
                okSummary
            )

        case .appleAccountError(_, let detail):
            let accSummary = AnisetteScanSummary.appleAccountIssue(serverLabel: currentServer.name, errorDetail: detail)
            onLiveSummaryUpdate?(accSummary)
            return (
                .failure("Máy chủ [\(shortCurrentName)] sống nhưng Tài khoản Apple ID gặp lỗi: \(detail)"),
                "Tài khoản Apple ID cần đăng nhập lại: Vui lòng vào Cài đặt -> Tài khoản đăng nhập lại Apple ID (\(detail)).",
                accSummary
            )

        case .deadServer(let detail):
            currentFailedReason = detail

        case .fakeOrRejectedServer(_, let detail, _, _):
            currentFailedReason = detail
        }

        guard scanAlternativesIfCurrentFails else {
            let singleFail = AnisetteScanSummary.allServersFailed(
                failedServerLabel: shortFailedName,
                totalScannedCount: 1,
                lastErrorDetail: currentFailedReason
            )
            return (
                .failure("Máy chủ hiện tại [\(shortFailedName)] bị lỗi: \(currentFailedReason)"),
                "Máy chủ Anisette [\(shortFailedName)] đang gặp sự cố (\(currentFailedReason)): Vào Cài đặt -> Máy chủ Anisette để đổi sang máy chủ khác.",
                singleFail
            )
        }

        // 3. Làm mới danh sách máy chủ từ nguồn nếu danh sách lưu sẵn quá ít, sau đó lọc các ứng viên thay thế
        var candidatePool = cachedItems.filter { !$0.isHidden }
        if candidatePool.count <= 1 {
            let refreshedItems = await self.loadAvailableAnisetteServers(refreshRemoteIfNeeded: true)
            candidatePool = refreshedItems.filter { !$0.isHidden }
        }

        let currentNormalized = currentServer.url.absoluteString.trimmingCharacters(in: CharacterSet(charactersIn: "/ ")).lowercased()
        var seenAddresses: Set<String> = [currentNormalized]
        var otherCandidates: [(name: String, address: String, url: URL)] = []

        // Ưu tiên đưa máy chủ chuẩn mặc định (SideStore New V3) lên đầu nếu người dùng đang ở máy chủ khác
        if let defaultURL = URL(string: AppConstants.Anisette.Servers.defaultServerURL) {
            let defNorm = defaultURL.absoluteString.trimmingCharacters(in: CharacterSet(charactersIn: "/ ")).lowercased()
            if !seenAddresses.contains(defNorm) {
                seenAddresses.insert(defNorm)
                let defName = candidatePool.first(where: {
                    $0.address.trimmingCharacters(in: CharacterSet(charactersIn: "/ ")).lowercased() == defNorm
                })?.name ?? "SideStore (New)"
                otherCandidates.append((defName, defaultURL.absoluteString, defaultURL))
            }
        }

        for item in candidatePool {
            let norm = item.address.trimmingCharacters(in: CharacterSet(charactersIn: "/ ")).lowercased()
            guard !norm.isEmpty, !seenAddresses.contains(norm), let itemURL = URL(string: item.address) else { continue }
            seenAddresses.insert(norm)
            otherCandidates.append((item.name, item.address, itemURL))
        }

        // CHẾ ĐỘ CHẠY NGẦM: Nếu máy chủ hiện tại lỗi, thử chuyển êm sang máy chủ chuẩn SideStore (New) V3 trước khi làm phiền người dùng bằng Popup
        if isBackgroundCheck,
           let preferredCandidate = otherCandidates.first(where: {
               $0.address.trimmingCharacters(in: CharacterSet(charactersIn: "/ ")).lowercased() ==
                   AppConstants.Anisette.Servers.defaultServerURL.trimmingCharacters(in: CharacterSet(charactersIn: "/ ")).lowercased()
           }) {
            let quickProbe = await Self.probeAnisetteServerReachable(url: preferredCandidate.url, timeout: 2.0)
            if case .success(let pInfo) = quickProbe, pInfo.isLikelyV3, !(500...599).contains(pInfo.statusCode) {
                let quickEval = await evaluateReachableRemoteServer(
                    url: preferredCandidate.url,
                    sessionContext: sessionContext,
                    useExistingAdiBlob: false,
                    persistAdiBlobIfFetched: false,
                    probeElapsedMs: pInfo.elapsedMs,
                    anisetteTimeout: 6.5,
                    appleVerifyTimeout: 8.5
                )
                if case .healthy(let pingMs, let totalMs, let appName, let adiBlob, let isV3, let viaPortal) = quickEval {
                    let autoInfo = VerifiedAnisetteServerInfo(
                        name: preferredCandidate.name,
                        address: preferredCandidate.address,
                        pingMs: pingMs,
                        totalMs: totalMs,
                        testedAppName: appName,
                        adiBlobBase64: adiBlob,
                        isV3: isV3,
                        verifiedViaPortalAppID: viaPortal
                    )
                    self.switchActiveAnisetteServer(to: autoInfo)
                    let silentSummary = AnisetteScanSummary.currentServerHealthy(
                        serverLabel: autoInfo.name,
                        pingMs: pingMs,
                        totalMs: totalMs
                    )
                    return (
                        .success("Đã tự động chuyển sang máy chủ chuẩn [\(autoInfo.name)\(autoInfo.protocolBadgeText)] (\(pingMs)ms)."),
                        nil,
                        silentSummary
                    )
                }
            }
        }

        let totalOtherCount = otherCandidates.count
        guard totalOtherCount > 0 else {
            let noAltSummary = AnisetteScanSummary.allServersFailed(
                failedServerLabel: shortFailedName,
                totalScannedCount: 1,
                lastErrorDetail: currentFailedReason
            )
            onLiveSummaryUpdate?(noAltSummary)
            return (
                .failure("Máy chủ [\(shortFailedName)] bị lỗi và không có máy chủ dự phòng nào khác trong danh sách."),
                "Máy chủ [\(shortFailedName)] bị lỗi (\(currentFailedReason)): Vui lòng kiểm tra mạng hoặc nhập thêm URL máy chủ dự phòng trong Cài đặt.",
                noAltSummary
            )
        }

        let initialLiveMsg = "Đang ping siêu tốc \(totalOtherCount) máy chủ dự phòng..."
        onProgress?(initialLiveMsg)
        onLiveSummaryUpdate?(
            .scanningAlternativesLive(
                failedServerLabel: shortFailedName,
                failedReason: currentFailedReason,
                progressText: initialLiveMsg,
                foundHealthyServers: [],
                completedCount: 0,
                totalOtherCount: totalOtherCount
            )
        )

        // 4. Ping song song toàn bộ các máy chủ dự phòng để lọc ra những máy chủ phản hồi nhanh nhất (Ưu tiên V3 + Ping thấp)
        struct ReachableCandidate: Sendable {
            let name: String
            let address: String
            let url: URL
            let probeInfo: AnisetteProbeInfo
        }

        var reachableCandidates: [ReachableCandidate] = []
        var lastAltErrorDetail: String = currentFailedReason

        await withTaskGroup(of: (String, String, URL, Result<AnisetteProbeInfo, Error>).self) { group in
            for cand in otherCandidates {
                group.addTask {
                    let res = await Self.probeAnisetteServerReachable(url: cand.url, timeout: 2.0)
                    return (cand.name, cand.address, cand.url, res)
                }
            }
            for await (name, address, url, res) in group {
                if Task.isCancelled { break }
                switch res {
                case .success(let info):
                    if !(500...599).contains(info.statusCode) {
                        reachableCandidates.append(ReachableCandidate(name: name, address: address, url: url, probeInfo: info))
                    } else {
                        lastAltErrorDetail = "HTTP \(info.statusCode)"
                    }
                case .failure(let err):
                    lastAltErrorDetail = Self.conciseErrorText(err)
                }
            }
        }

        reachableCandidates.sort { lhs, rhs in
            if lhs.probeInfo.isLikelyV3 != rhs.probeInfo.isLikelyV3 {
                return lhs.probeInfo.isLikelyV3 && !rhs.probeInfo.isLikelyV3
            }
            return lhs.probeInfo.elapsedMs < rhs.probeInfo.elapsedMs
        }

        let deadCount = max(0, totalOtherCount - reachableCandidates.count)
        var completedCount = deadCount
        var verifiedHealthyServers: [VerifiedAnisetteServerInfo] = []
        var detectedAppleAccountIssue: (serverName: String, detail: String)? = nil
        let maxDesiredHealthyServers = 3

        // 5. Lần lượt xác thực thực chiến với Apple cho các máy chủ phản hồi tốt nhất, dừng sớm ngay khi tìm đủ 3 máy chủ chuẩn tốt nhất
        for candidate in reachableCandidates {
            if Task.isCancelled { break }
            if sessionContext.isBackgroundCheck && self.hasActiveAppRefreshOrInstall(includeStoreApps: true) {
                self.cancelBackgroundStartupCheck()
                break
            }

            let shortCandName = DiagnosticSerialHelper.conciseServerName(candidate.name)
            let checkingText = "Đang thử với Apple (\(completedCount + 1)/\(totalOtherCount)): \(shortCandName)..."
            onProgress?(checkingText)
            onLiveSummaryUpdate?(
                .scanningAlternativesLive(
                    failedServerLabel: shortFailedName,
                    failedReason: currentFailedReason,
                    progressText: checkingText,
                    foundHealthyServers: verifiedHealthyServers,
                    completedCount: completedCount,
                    totalOtherCount: totalOtherCount
                )
            )

            let outcome = await evaluateReachableRemoteServer(
                url: candidate.url,
                sessionContext: sessionContext,
                useExistingAdiBlob: false,
                persistAdiBlobIfFetched: false,
                probeElapsedMs: candidate.probeInfo.elapsedMs,
                anisetteTimeout: 6.5,
                appleVerifyTimeout: 8.5
            )

            completedCount += 1

            switch outcome {
            case .healthy(let pingMs, let totalMs, let testedApp, let adiBlob, let isV3, let viaPortal):
                let verifiedInfo = VerifiedAnisetteServerInfo(
                    name: candidate.name,
                    address: candidate.address,
                    pingMs: pingMs,
                    totalMs: totalMs,
                    testedAppName: testedApp,
                    adiBlobBase64: adiBlob,
                    isV3: isV3,
                    verifiedViaPortalAppID: viaPortal
                )
                verifiedHealthyServers.append(verifiedInfo)
                verifiedHealthyServers.sort { $0.isPreferredBefore($1) }

                let updatedProgressText = "Đã tìm thấy \(verifiedHealthyServers.count)/\(maxDesiredHealthyServers) máy chủ tốt (\(completedCount)/\(totalOtherCount))..."
                onProgress?(updatedProgressText)
                onLiveSummaryUpdate?(
                    .scanningAlternativesLive(
                        failedServerLabel: shortFailedName,
                        failedReason: currentFailedReason,
                        progressText: updatedProgressText,
                        foundHealthyServers: verifiedHealthyServers,
                        completedCount: completedCount,
                        totalOtherCount: totalOtherCount
                    )
                )

            case .appleAccountError(_, let detail):
                detectedAppleAccountIssue = (candidate.name, detail)

            case .deadServer(let detail):
                lastAltErrorDetail = detail

            case .fakeOrRejectedServer(_, let detail, _, _):
                lastAltErrorDetail = detail
            }

            if detectedAppleAccountIssue != nil || verifiedHealthyServers.count >= maxDesiredHealthyServers {
                break
            }
        }

        if Task.isCancelled {
            return (
                .idle,
                nil,
                .allServersFailed(failedServerLabel: shortFailedName, totalScannedCount: 0, lastErrorDetail: "Đã dừng kiểm tra")
            )
        }

        if let accountIssue = detectedAppleAccountIssue {
            let accSummary = AnisetteScanSummary.appleAccountIssue(serverLabel: accountIssue.serverName, errorDetail: accountIssue.detail)
            onLiveSummaryUpdate?(accSummary)
            return (
                .failure("Máy chủ [\(accountIssue.serverName)] sống nhưng Tài khoản Apple ID gặp lỗi: \(accountIssue.detail)"),
                "Tài khoản Apple ID cần đăng nhập lại: Vui lòng vào Cài đặt -> Tài khoản đăng nhập lại Apple ID (\(accountIssue.detail)).",
                accSummary
            )
        }

        // Sắp xếp ưu tiên chuẩn V3 trước, sau đó đến Ping thấp nhất
        verifiedHealthyServers.sort { $0.isPreferredBefore($1) }

        if !verifiedHealthyServers.isEmpty {
            let namesList = verifiedHealthyServers.map { "\($0.name)\($0.protocolBadgeText) (\($0.pingMs)ms)" }.joined(separator: ", ")
            let foundSummary = AnisetteScanSummary.currentFailedFoundAlternatives(
                failedServerLabel: shortFailedName,
                failedReason: currentFailedReason,
                healthyServers: verifiedHealthyServers,
                totalScannedOtherCount: totalOtherCount
            )
            onLiveSummaryUpdate?(foundSummary)
            return (
                .failure("Máy chủ hiện tại [\(shortFailedName)] bị lỗi. Đã ping \(totalOtherCount) máy chủ — Chọn ra \(verifiedHealthyServers.count) máy chủ sống tốt nhất: [\(namesList)]."),
                "Đổi Máy chủ Anisette: Máy chủ hiện tại [\(shortFailedName)] bị lỗi. Đã tìm thấy \(verifiedHealthyServers.count) máy chủ sống tốt nhất: [\(namesList)].",
                foundSummary
            )
        } else {
            let totalScannedAll = totalOtherCount + 1
            let allFailSummary = AnisetteScanSummary.allServersFailed(
                failedServerLabel: shortFailedName,
                totalScannedCount: totalScannedAll,
                lastErrorDetail: lastAltErrorDetail
            )
            onLiveSummaryUpdate?(allFailSummary)
            return (
                .failure("Cả \(totalScannedAll) máy chủ Anisette đều đang lỗi! Không có máy chủ nào vượt qua bước xác thực của Apple."),
                "Tất cả \(totalScannedAll) máy chủ Anisette hiện tại đều không hoạt động (\(lastAltErrorDetail)): Bạn hãy kiểm tra lại kết nối mạng Internet hoặc thử lại sau ít phút!",
                allFailSummary
            )
        }
    }

    // MARK: - Bước 4, 5, 6

    private func checkActiveRootCertificate() -> (serialNumber: String?, message: String)
    {
        let context = DatabaseManager.shared.viewContext
        var hasActiveAccount = false

        context.performAndWait {
            hasActiveAccount = (DatabaseManager.shared.activeAccount(in: context) != nil)
        }

        let activeCertSerial = CertificateManager.shared.activeCertificate?.serialNumber
            ?? CertificateManager.shared.getSigningCertificate(at: Bundle.Info.activeBundleURL)?.serialNumber

        guard let serial = activeCertSerial?.trimmingCharacters(in: .whitespacesAndNewlines),
              !serial.isEmpty else {
            return (nil, "Chứng chỉ lỗi hoặc chưa đăng nhập tài khoản Apple ID!")
        }

        let shortSerial = serial.count > 10 ? "\(serial.prefix(10))..." : serial
        let accountNote = hasActiveAccount ? "Đã đăng nhập Apple ID" : "Chứng chỉ lưu sẵn"
        return (serial, "Hợp lệ (\(accountNote) • Serial: \(shortSerial))")
    }

    private nonisolated static func checkInstalledAppsCertificateSyncOffMain(activeRootSerial: String) async -> (totalCount: Int, mismatchedAppNames: [String])
    {
        let context = DatabaseManager.shared.persistentContainer.newBackgroundContext()
        var total = 0
        var mismatched: [String] = []
        let normalizedRoot = DiagnosticSerialHelper.normalize(activeRootSerial)

        context.performAndWait {
            let allApps = InstalledApp.all(in: context)
            total = allApps.count
            var didRepairDatabase = false

            for app in allApps
            {
                var resolvedSerial = app.certificateSerialNumber?.trimmingCharacters(in: .whitespacesAndNewlines)

                if resolvedSerial == nil || resolvedSerial!.isEmpty {
                    if let signedCert = CertificateManager.shared.getSigningCertificate(for: app) {
                        resolvedSerial = signedCert.serialNumber
                    }
                }

                let resignedProfile = app.customProvisioningProfile
                if resolvedSerial == nil || resolvedSerial!.isEmpty,
                   let profileCerts = resignedProfile?.certificates,
                   !profileCerts.isEmpty
                {
                    if let matched = profileCerts.first(where: { DiagnosticSerialHelper.normalize($0.serialNumber) == normalizedRoot }) {
                        resolvedSerial = matched.serialNumber
                    } else {
                        resolvedSerial = profileCerts.first?.serialNumber
                    }
                }

                let normalizedAppSerial = DiagnosticSerialHelper.normalize(resolvedSerial)
                var isMatchedWithRoot = false

                if !normalizedAppSerial.isEmpty && !normalizedRoot.isEmpty {
                    if normalizedAppSerial == normalizedRoot {
                        isMatchedWithRoot = true
                    } else if let profileCerts = resignedProfile?.certificates,
                              profileCerts.contains(where: { DiagnosticSerialHelper.normalize($0.serialNumber) == normalizedRoot }) {
                        resolvedSerial = activeRootSerial
                        isMatchedWithRoot = true
                    }
                }

                if isMatchedWithRoot {
                    let finalSerial = (resolvedSerial?.isEmpty == false) ? resolvedSerial! : activeRootSerial
                    if app.certificateSerialNumber != finalSerial {
                        app.certificateSerialNumber = finalSerial
                        didRepairDatabase = true
                    }
                } else {
                    mismatched.append(app.name)
                }
            }

            if didRepairDatabase && context.hasChanges {
                try? context.save()
            }
        }

        mismatched.sort()
        return (total, mismatched)
    }

    private nonisolated static func checkInstalledAppsMainProfileStandardOffMain() async -> (checkedCount: Int, legacyMultiIDAppNames: [String])
    {
        let context = DatabaseManager.shared.persistentContainer.newBackgroundContext()
        var checkedCount = 0
        var legacyApps: [String] = []

        context.performAndWait {
            let allApps = InstalledApp.all(in: context)

            for app in allApps
            {
                if app.bundleIdentifier == StoreApp.altstoreAppID || app.bundleIdentifier.isAltStoreAppID {
                    continue
                }

                checkedCount += 1

                let hasExtensionsInBundle: Bool = {
                    if let cachedBundle = ALTApplication(fileURL: app.fileURL) {
                        if cachedBundle.isAltStoreApp { return false }
                        return !cachedBundle.appExtensions.isEmpty
                    }
                    let plugInsURL = app.fileURL.appendingPathComponent("PlugIns")
                    if let items = try? FileManager.default.contentsOfDirectory(at: plugInsURL, includingPropertiesForKeys: nil) {
                        return items.contains { $0.pathExtension.lowercased() == "appex" }
                    }
                    return false
                }()

                if hasExtensionsInBundle && !app.useMainProfile {
                    legacyApps.append(app.name)
                }
            }
        }

        legacyApps.sort()
        return (checkedCount, legacyApps)
    }
}

// MARK: - Helper tạo nút Máy chủ tốt đồng bộ màu nền & màu chữ (Blue + White)

@MainActor
private func makeHealthyServerActionButton(
    index: Int,
    server: VerifiedAnisetteServerInfo,
    prefixTitle: String,
    badgeSuffix: String,
    cornerRadius: CGFloat
) -> UIButton {
    let titleLine = "\(prefixTitle): \(server.name) • \(server.pingMs)ms\(badgeSuffix)"
    let subLine = server.address

    let bgColor = DiagnosticCSSTheme.blue
    let fgColor = DiagnosticCSSTheme.white

    if #available(iOS 15.0, *) {
        var config = UIButton.Configuration.filled()
        config.baseBackgroundColor = bgColor
        config.baseForegroundColor = fgColor
        config.cornerStyle = .fixed
        config.background.cornerRadius = cornerRadius
        config.background.strokeColor = UIColor.white.withAlphaComponent(0.22)
        config.background.strokeWidth = 1.0
        config.contentInsets = NSDirectionalEdgeInsets(top: 11, leading: 13, bottom: 11, trailing: 13)
        config.titleAlignment = .leading
        config.titlePadding = 3

        var titleAttr = AttributedString(titleLine)
        titleAttr.font = UIFont.systemFont(ofSize: 13.5, weight: .heavy)
        titleAttr.foregroundColor = fgColor
        config.attributedTitle = titleAttr

        var subAttr = AttributedString(subLine)
        subAttr.font = UIFont.systemFont(ofSize: 11.5, weight: .medium)
        subAttr.foregroundColor = fgColor.withAlphaComponent(0.88)
        config.attributedSubtitle = subAttr

        let btn = UIButton(configuration: config)
        btn.tag = index
        btn.contentHorizontalAlignment = .leading
        btn.layer.shadowColor = DiagnosticCSSTheme.blue.cgColor
        btn.layer.shadowOffset = CGSize(width: 0, height: 3)
        btn.layer.shadowRadius = 6
        btn.layer.shadowOpacity = 0.20
        return btn
    } else {
        let fullText = "\(titleLine)\n\(subLine)"
        let btn = UIButton(type: .system)
        btn.tag = index
        btn.contentHorizontalAlignment = .left
        btn.titleLabel?.numberOfLines = 2
        btn.titleLabel?.font = UIFont.systemFont(ofSize: 13, weight: .bold)
        btn.setTitle(fullText, for: .normal)
        btn.setTitleColor(fgColor, for: .normal)
        btn.backgroundColor = bgColor
        btn.layer.cornerRadius = cornerRadius
        btn.contentEdgeInsets = UIEdgeInsets(top: 10, left: 13, bottom: 10, right: 13)
        return btn
    }
}

// MARK: - BẢNG THÔNG BÁO KIỂM TRA MÁY CHỦ TỰ ĐỘNG KHI MỞ APP (POPUP DIALOG HỖ TRỢ LIVE SCAN MƯỢT MÀ KHÔNG GIẬT)

@MainActor
private final class SystemDiagnosticStartupPopupViewController: UIViewController
{
    private var summary: AnisetteScanSummary
    private let onSelectServer: (VerifiedAnisetteServerInfo) -> Void
    private let onOpenFullDoctor: () -> Void
    private let onDismissCancelScan: () -> Void

    private let dimView = UIView()
    private let cardView = UIView()
    private let headerSubLabel = UILabel()
    private let bodyStack = UIStackView()
    private let closeBtn = UIButton(type: .system)
    private let primaryActionBtn = UIButton(type: .system)

    // Các thành phần UI giữ cố định (Persistent Subviews) để cập nhật mượt không gây giật layout
    private let failedBannerBox = UIView()
    private let failedBannerLabel = UILabel()

    private let scanContainerBox = UIView()
    private let scanInnerStack = UIStackView()
    private let liveProgressRow = UIStackView()
    private let liveSpinner = UIActivityIndicatorView(style: .medium)
    private let liveStatusLabel = UILabel()
    private let foundHeaderLabel = UILabel()
    private let serverButtonsStack = UIStackView()

    private let specialMessageBox = UIView()
    private let specialMessageLabel = UILabel()

    private var serverButtons: [UIButton] = []
    private var healthyServersList: [VerifiedAnisetteServerInfo] = []
    private var renderedServerSignatures: [String] = []
    private var didSelectServerAndClosing = false

    init(
        summary: AnisetteScanSummary,
        onSelectServer: @escaping (VerifiedAnisetteServerInfo) -> Void,
        onOpenFullDoctor: @escaping () -> Void,
        onDismissCancelScan: @escaping () -> Void
    ) {
        self.summary = summary
        self.onSelectServer = onSelectServer
        self.onOpenFullDoctor = onOpenFullDoctor
        self.onDismissCancelScan = onDismissCancelScan
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad()
    {
        super.viewDidLoad()
        setupPopupUI()
        setupPersistentBodyViews()
        renderCurrentSummaryState(animatedLayout: false)
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?)
    {
        super.traitCollectionDidChange(previousTraitCollection)
        guard previousTraitCollection?.hasDifferentColorAppearance(comparedTo: traitCollection) == true else { return }
        cardView.layer.borderColor = DiagnosticCSSTheme.popupBorder.resolvedColor(with: traitCollection).cgColor
        closeBtn.layer.borderColor = DiagnosticCSSTheme.border.resolvedColor(with: traitCollection).cgColor
        failedBannerBox.layer.borderColor = DiagnosticCSSTheme.red.withAlphaComponent(0.35).resolvedColor(with: traitCollection).cgColor
        renderCurrentSummaryState(animatedLayout: false)
    }

    /// Cập nhật trực tiếp luồng dò máy chủ & danh sách máy chủ tốt tìm thấy theo thời gian thực (Không tạo lại View, không giật khung)
    func updateSummary(_ newSummary: AnisetteScanSummary)
    {
        guard !didSelectServerAndClosing else { return }
        self.summary = newSummary
        guard isViewLoaded else { return }
        renderCurrentSummaryState(animatedLayout: true)
    }

    private func setupPopupUI()
    {
        dimView.translatesAutoresizingMaskIntoConstraints = false
        dimView.backgroundColor = DiagnosticCSSTheme.dimBackdrop
        view.addSubview(dimView)

        cardView.translatesAutoresizingMaskIntoConstraints = false
        cardView.backgroundColor = DiagnosticCSSTheme.cardBackground
        cardView.layer.cornerRadius = 22
        cardView.layer.masksToBounds = true
        cardView.layer.borderWidth = 1.2
        cardView.layer.borderColor = DiagnosticCSSTheme.popupBorder.resolvedColor(with: traitCollection).cgColor
        view.addSubview(cardView)

        let headerBox = DiagnosticHeroGradientView()
        headerBox.translatesAutoresizingMaskIntoConstraints = false

        let doctorIconContainer = UIView()
        doctorIconContainer.translatesAutoresizingMaskIntoConstraints = false
        doctorIconContainer.backgroundColor = UIColor.white.withAlphaComponent(0.22)
        doctorIconContainer.layer.cornerRadius = 15
        doctorIconContainer.layer.borderWidth = 1.0
        doctorIconContainer.layer.borderColor = UIColor.white.withAlphaComponent(0.45).cgColor

        let doctorIconView = UIImageView()
        doctorIconView.translatesAutoresizingMaskIntoConstraints = false
        let docSymCfg = UIImage.SymbolConfiguration(pointSize: 15, weight: .bold)
        doctorIconView.image = UIImage(systemName: "stethoscope", withConfiguration: docSymCfg)
        doctorIconView.tintColor = .white
        doctorIconView.contentMode = .scaleAspectFit
        doctorIconContainer.addSubview(doctorIconView)

        let headerTitle = UILabel()
        headerTitle.translatesAutoresizingMaskIntoConstraints = false
        headerTitle.text = "Kiểm Tra Máy Chủ Anisette"
        headerTitle.font = UIFont.systemFont(ofSize: 17.5, weight: .heavy)
        headerTitle.textColor = .white
        headerTitle.textAlignment = .left
        headerTitle.numberOfLines = 1
        headerTitle.adjustsFontSizeToFitWidth = true
        headerTitle.minimumScaleFactor = 0.82
        headerTitle.setContentCompressionResistancePriority(.required, for: .horizontal)
        headerTitle.setContentCompressionResistancePriority(.required, for: .vertical)

        let titleRow = UIStackView(arrangedSubviews: [doctorIconContainer, headerTitle])
        titleRow.translatesAutoresizingMaskIntoConstraints = false
        titleRow.axis = .horizontal
        titleRow.alignment = .center
        titleRow.spacing = 9

        headerSubLabel.translatesAutoresizingMaskIntoConstraints = false
        headerSubLabel.font = UIFont.monospacedDigitSystemFont(ofSize: 12.5, weight: .semibold)
        headerSubLabel.textColor = UIColor.white.withAlphaComponent(0.95)
        headerSubLabel.textAlignment = .center
        headerSubLabel.numberOfLines = 1
        headerSubLabel.lineBreakMode = .byTruncatingTail
        headerSubLabel.adjustsFontSizeToFitWidth = true
        headerSubLabel.minimumScaleFactor = 0.84
        headerSubLabel.setContentCompressionResistancePriority(.required, for: .vertical)

        headerBox.addSubview(titleRow)
        headerBox.addSubview(headerSubLabel)
        cardView.addSubview(headerBox)

        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.showsVerticalScrollIndicator = true
        cardView.addSubview(scroll)

        bodyStack.translatesAutoresizingMaskIntoConstraints = false
        bodyStack.axis = .vertical
        bodyStack.spacing = 10
        scroll.addSubview(bodyStack)

        let footerStack = UIStackView()
        footerStack.translatesAutoresizingMaskIntoConstraints = false
        footerStack.axis = .horizontal
        footerStack.spacing = 10
        footerStack.distribution = .fillEqually

        closeBtn.setTitle("Để sau", for: .normal)
        closeBtn.titleLabel?.font = UIFont.systemFont(ofSize: 14.5, weight: .bold)
        closeBtn.setTitleColor(DiagnosticCSSTheme.pureBlack, for: .normal)
        closeBtn.backgroundColor = DiagnosticCSSTheme.light
        closeBtn.layer.cornerRadius = 12
        closeBtn.layer.borderWidth = 1.0
        closeBtn.layer.borderColor = DiagnosticCSSTheme.border.resolvedColor(with: traitCollection).cgColor
        closeBtn.heightAnchor.constraint(equalToConstant: 44).isActive = true
        closeBtn.addTarget(self, action: #selector(handleDismissTapped), for: .touchUpInside)

        primaryActionBtn.titleLabel?.font = UIFont.systemFont(ofSize: 14.5, weight: .heavy)
        primaryActionBtn.setTitleColor(DiagnosticCSSTheme.white, for: .normal)
        primaryActionBtn.backgroundColor = DiagnosticCSSTheme.blue
        primaryActionBtn.layer.cornerRadius = 12
        primaryActionBtn.layer.shadowColor = DiagnosticCSSTheme.blue.cgColor
        primaryActionBtn.layer.shadowOffset = CGSize(width: 0, height: 3)
        primaryActionBtn.layer.shadowRadius = 6
        primaryActionBtn.layer.shadowOpacity = 0.25
        primaryActionBtn.heightAnchor.constraint(equalToConstant: 44).isActive = true
        primaryActionBtn.addTarget(self, action: #selector(handlePrimaryActionTapped(_:)), for: .touchUpInside)

        footerStack.addArrangedSubview(closeBtn)
        footerStack.addArrangedSubview(primaryActionBtn)
        cardView.addSubview(footerStack)

        let scrollHeightConstraint = scroll.heightAnchor.constraint(equalTo: bodyStack.heightAnchor)
        scrollHeightConstraint.priority = .defaultHigh

        NSLayoutConstraint.activate([
            dimView.topAnchor.constraint(equalTo: view.topAnchor),
            dimView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            dimView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            dimView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            cardView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            cardView.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            cardView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            cardView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            cardView.heightAnchor.constraint(lessThanOrEqualTo: view.safeAreaLayoutGuide.heightAnchor, multiplier: 0.82),

            headerBox.topAnchor.constraint(equalTo: cardView.topAnchor),
            headerBox.leadingAnchor.constraint(equalTo: cardView.leadingAnchor),
            headerBox.trailingAnchor.constraint(equalTo: cardView.trailingAnchor),

            doctorIconContainer.widthAnchor.constraint(equalToConstant: 30),
            doctorIconContainer.heightAnchor.constraint(equalToConstant: 30),
            doctorIconView.centerXAnchor.constraint(equalTo: doctorIconContainer.centerXAnchor),
            doctorIconView.centerYAnchor.constraint(equalTo: doctorIconContainer.centerYAnchor),

            titleRow.topAnchor.constraint(equalTo: headerBox.topAnchor, constant: 15),
            titleRow.centerXAnchor.constraint(equalTo: headerBox.centerXAnchor),
            titleRow.leadingAnchor.constraint(greaterThanOrEqualTo: headerBox.leadingAnchor, constant: 14),
            titleRow.trailingAnchor.constraint(lessThanOrEqualTo: headerBox.trailingAnchor, constant: -14),

            headerSubLabel.topAnchor.constraint(equalTo: titleRow.bottomAnchor, constant: 5),
            headerSubLabel.leadingAnchor.constraint(equalTo: headerBox.leadingAnchor, constant: 14),
            headerSubLabel.trailingAnchor.constraint(equalTo: headerBox.trailingAnchor, constant: -14),
            headerSubLabel.heightAnchor.constraint(equalToConstant: 18),
            headerSubLabel.bottomAnchor.constraint(equalTo: headerBox.bottomAnchor, constant: -13),

            scroll.topAnchor.constraint(equalTo: headerBox.bottomAnchor, constant: 14),
            scroll.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 14),
            scroll.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -14),
            scroll.bottomAnchor.constraint(equalTo: footerStack.topAnchor, constant: -14),

            bodyStack.topAnchor.constraint(equalTo: scroll.topAnchor),
            bodyStack.leadingAnchor.constraint(equalTo: scroll.leadingAnchor),
            bodyStack.trailingAnchor.constraint(equalTo: scroll.trailingAnchor),
            bodyStack.bottomAnchor.constraint(equalTo: scroll.bottomAnchor),
            bodyStack.widthAnchor.constraint(equalTo: scroll.widthAnchor),
            scrollHeightConstraint,

            footerStack.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 14),
            footerStack.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -14),
            footerStack.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -14)
        ])

        cardView.transform = CGAffineTransform(scaleX: 0.93, y: 0.93)
        cardView.alpha = 0
        UIView.animate(withDuration: 0.26, delay: 0, usingSpringWithDamping: 0.84, initialSpringVelocity: 0.5, options: .curveEaseOut) {
            self.cardView.transform = .identity
            self.cardView.alpha = 1
        }
    }

    private func setupPersistentBodyViews()
    {
        // 1. Khung báo máy chủ hiện tại bị lỗi (gọn 1 câu duy nhất)
        failedBannerBox.translatesAutoresizingMaskIntoConstraints = false
        failedBannerBox.backgroundColor = DiagnosticCSSTheme.red.withAlphaComponent(0.10)
        failedBannerBox.layer.cornerRadius = 13
        failedBannerBox.layer.borderWidth = 1.1
        failedBannerBox.layer.borderColor = DiagnosticCSSTheme.red.withAlphaComponent(0.35).resolvedColor(with: traitCollection).cgColor

        failedBannerLabel.translatesAutoresizingMaskIntoConstraints = false
        failedBannerLabel.numberOfLines = 0
        failedBannerLabel.font = UIFont.systemFont(ofSize: 13.5, weight: .bold)
        failedBannerLabel.textColor = DiagnosticCSSTheme.red
        failedBannerBox.addSubview(failedBannerLabel)

        NSLayoutConstraint.activate([
            failedBannerLabel.topAnchor.constraint(equalTo: failedBannerBox.topAnchor, constant: 10),
            failedBannerLabel.leadingAnchor.constraint(equalTo: failedBannerBox.leadingAnchor, constant: 12),
            failedBannerLabel.trailingAnchor.constraint(equalTo: failedBannerBox.trailingAnchor, constant: -12),
            failedBannerLabel.bottomAnchor.constraint(equalTo: failedBannerBox.bottomAnchor, constant: -10)
        ])

        // 2. Khung tiến trình dò máy chủ & danh sách nút máy chủ tốt
        scanContainerBox.translatesAutoresizingMaskIntoConstraints = false
        scanContainerBox.backgroundColor = DiagnosticCSSTheme.light
        scanContainerBox.layer.cornerRadius = 15
        scanContainerBox.layer.borderWidth = 1.1
        scanContainerBox.layer.borderColor = DiagnosticCSSTheme.blue.withAlphaComponent(0.30).resolvedColor(with: traitCollection).cgColor

        scanInnerStack.translatesAutoresizingMaskIntoConstraints = false
        scanInnerStack.axis = .vertical
        scanInnerStack.spacing = 9
        scanContainerBox.addSubview(scanInnerStack)

        liveSpinner.color = DiagnosticCSSTheme.blue
        liveSpinner.hidesWhenStopped = true
        liveSpinner.setContentHuggingPriority(.required, for: .horizontal)
        liveSpinner.setContentCompressionResistancePriority(.required, for: .horizontal)

        // Khóa cố định 1 dòng + font số đều nhau để khi tên máy chủ dài/ngắn thay đổi sẽ KHÔNG nhảy dòng gây giật bên dưới
        liveStatusLabel.numberOfLines = 1
        liveStatusLabel.lineBreakMode = .byTruncatingTail
        liveStatusLabel.font = UIFont.monospacedDigitSystemFont(ofSize: 13, weight: .bold)
        liveStatusLabel.textColor = DiagnosticCSSTheme.blue
        liveStatusLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)
        liveStatusLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        liveProgressRow.translatesAutoresizingMaskIntoConstraints = false
        liveProgressRow.axis = .horizontal
        liveProgressRow.alignment = .center
        liveProgressRow.spacing = 9
        liveProgressRow.addArrangedSubview(liveSpinner)
        liveProgressRow.addArrangedSubview(liveStatusLabel)
        liveProgressRow.heightAnchor.constraint(equalToConstant: 22).isActive = true

        foundHeaderLabel.numberOfLines = 0
        foundHeaderLabel.font = UIFont.systemFont(ofSize: 13, weight: .heavy)
        foundHeaderLabel.textColor = DiagnosticCSSTheme.green

        serverButtonsStack.axis = .vertical
        serverButtonsStack.spacing = 9

        scanInnerStack.addArrangedSubview(liveProgressRow)
        scanInnerStack.addArrangedSubview(foundHeaderLabel)
        scanInnerStack.addArrangedSubview(serverButtonsStack)

        NSLayoutConstraint.activate([
            scanInnerStack.topAnchor.constraint(equalTo: scanContainerBox.topAnchor, constant: 12),
            scanInnerStack.leadingAnchor.constraint(equalTo: scanContainerBox.leadingAnchor, constant: 12),
            scanInnerStack.trailingAnchor.constraint(equalTo: scanContainerBox.trailingAnchor, constant: -12),
            scanInnerStack.bottomAnchor.constraint(equalTo: scanContainerBox.bottomAnchor, constant: -12)
        ])

        // 3. Khung thông báo đặc biệt (Tất cả máy chủ đều lỗi / Lỗi tài khoản Apple ID)
        specialMessageBox.translatesAutoresizingMaskIntoConstraints = false
        specialMessageBox.layer.cornerRadius = 14
        specialMessageBox.layer.borderWidth = 1.2

        specialMessageLabel.translatesAutoresizingMaskIntoConstraints = false
        specialMessageLabel.numberOfLines = 0
        specialMessageLabel.font = UIFont.systemFont(ofSize: 13.5, weight: .bold)
        specialMessageBox.addSubview(specialMessageLabel)

        NSLayoutConstraint.activate([
            specialMessageLabel.topAnchor.constraint(equalTo: specialMessageBox.topAnchor, constant: 12),
            specialMessageLabel.leadingAnchor.constraint(equalTo: specialMessageBox.leadingAnchor, constant: 12),
            specialMessageLabel.trailingAnchor.constraint(equalTo: specialMessageBox.trailingAnchor, constant: -12),
            specialMessageLabel.bottomAnchor.constraint(equalTo: specialMessageBox.bottomAnchor, constant: -12)
        ])

        bodyStack.addArrangedSubview(failedBannerBox)
        bodyStack.addArrangedSubview(scanContainerBox)
        bodyStack.addArrangedSubview(specialMessageBox)
    }

    private func setView(_ target: UIView, hidden: Bool) -> Bool
    {
        if target.isHidden != hidden {
            target.isHidden = hidden
            return true
        }
        return false
    }

    private func syncHealthyServerButtonsIfNeeded(_ sortedHealthy: [VerifiedAnisetteServerInfo]) -> Bool
    {
        self.healthyServersList = sortedHealthy
        let newSignatures = sortedHealthy.map { "\($0.address)|\($0.pingMs)|\($0.isV3)" }
        guard newSignatures != renderedServerSignatures else {
            return false
        }

        renderedServerSignatures = newSignatures
        serverButtons.removeAll()
        serverButtonsStack.arrangedSubviews.forEach {
            serverButtonsStack.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        for (idx, srv) in sortedHealthy.enumerated() {
            let fastTag = (idx == 0) ? "\(srv.protocolBadgeText) • Tốt nhất" : srv.protocolBadgeText
            let btn = makeHealthyServerActionButton(
                index: idx,
                server: srv,
                prefixTitle: "⚡ Chọn",
                badgeSuffix: fastTag,
                cornerRadius: 12
            )
            btn.addTarget(self, action: #selector(handleQuickSwitchServer(_:)), for: .touchUpInside)
            serverButtons.append(btn)
            serverButtonsStack.addArrangedSubview(btn)
        }
        return true
    }

    private func renderCurrentSummaryState(animatedLayout: Bool)
    {
        headerSubLabel.text = makeHeadlineSummaryText()
        var structuralChanged = false

        switch summary
        {
        case .currentServerHealthy, .skippedNotSignedIn, .skippedNoNetwork:
            structuralChanged = setView(failedBannerBox, hidden: true) || structuralChanged
            structuralChanged = setView(scanContainerBox, hidden: true) || structuralChanged
            structuralChanged = setView(specialMessageBox, hidden: true) || structuralChanged
            _ = syncHealthyServerButtonsIfNeeded([])

            primaryActionBtn.setTitle("Khám Toàn Diện", for: .normal)
            primaryActionBtn.isEnabled = true
            primaryActionBtn.alpha = 1.0
            primaryActionBtn.backgroundColor = DiagnosticCSSTheme.blue

        case .scanningAlternativesLive(let failedName, _, let progressText, let foundHealthy, _, _):
            let shortName = DiagnosticSerialHelper.conciseServerName(failedName)
            failedBannerLabel.text = "⚠️ Máy chủ hiện tại [\(shortName)] bị lỗi."

            structuralChanged = setView(failedBannerBox, hidden: false) || structuralChanged
            structuralChanged = setView(scanContainerBox, hidden: false) || structuralChanged
            structuralChanged = setView(specialMessageBox, hidden: true) || structuralChanged

            scanContainerBox.layer.borderColor = DiagnosticCSSTheme.blue.withAlphaComponent(0.30).resolvedColor(with: traitCollection).cgColor

            structuralChanged = setView(liveProgressRow, hidden: false) || structuralChanged
            if !liveSpinner.isAnimating {
                liveSpinner.startAnimating()
            }
            // Chỉ đổi text trên label 1 dòng cố định -> tuyệt đối không gây nhảy / giật các nút bên dưới
            liveStatusLabel.text = progressText

            let sortedHealthy = foundHealthy.sorted { $0.isPreferredBefore($1) }

            if sortedHealthy.isEmpty {
                structuralChanged = setView(foundHeaderLabel, hidden: true) || structuralChanged
                structuralChanged = setView(serverButtonsStack, hidden: true) || structuralChanged
                _ = syncHealthyServerButtonsIfNeeded([])

                primaryActionBtn.setTitle("Đang dò máy chủ...", for: .normal)
                primaryActionBtn.isEnabled = false
                primaryActionBtn.alpha = 0.65
                primaryActionBtn.backgroundColor = DiagnosticCSSTheme.blue
            } else {
                foundHeaderLabel.textColor = DiagnosticCSSTheme.green
                foundHeaderLabel.text = "✅ Đã tìm thấy \(sortedHealthy.count)/3 máy chủ chuẩn tốt nhất (có thể chọn ngay):"
                structuralChanged = setView(foundHeaderLabel, hidden: false) || structuralChanged
                structuralChanged = setView(serverButtonsStack, hidden: false) || structuralChanged
                if syncHealthyServerButtonsIfNeeded(sortedHealthy) {
                    structuralChanged = true
                }

                primaryActionBtn.setTitle("Đổi Máy Chủ", for: .normal)
                primaryActionBtn.isEnabled = true
                primaryActionBtn.alpha = 1.0
                primaryActionBtn.backgroundColor = DiagnosticCSSTheme.blue
            }

        case .currentFailedFoundAlternatives(let failedName, _, let healthyList, let scannedCount):
            let shortName = DiagnosticSerialHelper.conciseServerName(failedName)
            failedBannerLabel.text = "⚠️ Máy chủ hiện tại [\(shortName)] bị lỗi."

            structuralChanged = setView(failedBannerBox, hidden: false) || structuralChanged
            structuralChanged = setView(scanContainerBox, hidden: false) || structuralChanged
            structuralChanged = setView(specialMessageBox, hidden: true) || structuralChanged

            scanContainerBox.layer.borderColor = DiagnosticCSSTheme.innerBorder.resolvedColor(with: traitCollection).cgColor

            liveSpinner.stopAnimating()
            structuralChanged = setView(liveProgressRow, hidden: true) || structuralChanged

            let sortedHealthy = healthyList.sorted { $0.isPreferredBefore($1) }

            foundHeaderLabel.textColor = DiagnosticCSSTheme.pureBlack
            foundHeaderLabel.text = "✅ Đã ping \(scannedCount) máy chủ — Chọn ra \(sortedHealthy.count) máy chủ chuẩn V3 ping thấp nhất:"
            structuralChanged = setView(foundHeaderLabel, hidden: false) || structuralChanged
            structuralChanged = setView(serverButtonsStack, hidden: sortedHealthy.isEmpty) || structuralChanged
            if syncHealthyServerButtonsIfNeeded(sortedHealthy) {
                structuralChanged = true
            }

            primaryActionBtn.setTitle(!sortedHealthy.isEmpty ? "Đổi Máy Chủ" : "Khám Toàn Diện", for: .normal)
            primaryActionBtn.isEnabled = true
            primaryActionBtn.alpha = 1.0
            primaryActionBtn.backgroundColor = DiagnosticCSSTheme.blue

        case .allServersFailed(let failedName, let totalCount, _):
            let shortName = DiagnosticSerialHelper.conciseServerName(failedName)
            failedBannerLabel.text = "⚠️ Máy chủ hiện tại [\(shortName)] bị lỗi."

            liveSpinner.stopAnimating()
            _ = syncHealthyServerButtonsIfNeeded([])

            specialMessageBox.backgroundColor = DiagnosticCSSTheme.red.withAlphaComponent(0.10)
            specialMessageBox.layer.borderColor = DiagnosticCSSTheme.red.withAlphaComponent(0.38).resolvedColor(with: traitCollection).cgColor
            specialMessageLabel.textColor = DiagnosticCSSTheme.red
            specialMessageLabel.text = "Đã quét toàn bộ \(totalCount) máy chủ nhưng hiện chưa có máy chủ nào phản hồi tốt."

            structuralChanged = setView(failedBannerBox, hidden: false) || structuralChanged
            structuralChanged = setView(scanContainerBox, hidden: true) || structuralChanged
            structuralChanged = setView(specialMessageBox, hidden: false) || structuralChanged

            primaryActionBtn.setTitle("Khám Toàn Diện", for: .normal)
            primaryActionBtn.isEnabled = true
            primaryActionBtn.alpha = 1.0
            primaryActionBtn.backgroundColor = DiagnosticCSSTheme.blue

        case .appleAccountIssue(let srv, let detail):
            let shortName = DiagnosticSerialHelper.conciseServerName(srv)
            liveSpinner.stopAnimating()
            _ = syncHealthyServerButtonsIfNeeded([])

            specialMessageBox.backgroundColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.12)
            specialMessageBox.layer.borderColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.40).resolvedColor(with: traitCollection).cgColor
            specialMessageLabel.textColor = DiagnosticCSSTheme.pureBlack
            specialMessageLabel.text = "🔑 Máy chủ [\(shortName)] vẫn sống, nhưng Tài khoản Apple ID cần đăng nhập lại: \(detail)"

            structuralChanged = setView(failedBannerBox, hidden: true) || structuralChanged
            structuralChanged = setView(scanContainerBox, hidden: true) || structuralChanged
            structuralChanged = setView(specialMessageBox, hidden: false) || structuralChanged

            primaryActionBtn.setTitle("Khám Toàn Diện", for: .normal)
            primaryActionBtn.isEnabled = true
            primaryActionBtn.alpha = 1.0
            primaryActionBtn.backgroundColor = DiagnosticCSSTheme.blue
        }

        // Chỉ chạy animation mở rộng bảng khi thực sự có thêm nút máy chủ mới hoặc khi kết thúc dò
        if animatedLayout && structuralChanged {
            UIView.animate(withDuration: 0.18, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction, .curveEaseOut]) {
                self.cardView.layoutIfNeeded()
            }
        }
    }

    private func makeHeadlineSummaryText() -> String
    {
        switch summary {
        case .scanningAlternativesLive(let failedLabel, _, _, let foundHealthy, let completed, let total):
            let shortFailed = DiagnosticSerialHelper.conciseServerName(failedLabel)
            if let best = foundHealthy.min(by: { $0.isPreferredBefore($1) }) {
                return "Đã thấy \(foundHealthy.count)/3 máy chủ tốt • Ưu tiên: \(best.name)\(best.protocolBadgeText) (\(best.pingMs)ms)"
            }
            if total > 0 {
                return "Máy chủ \(shortFailed) lỗi • Đang tự động dò (\(completed)/\(total))..."
            }
            return "Máy chủ \(shortFailed) lỗi • Đang dò máy chủ tốt..."
        case .currentFailedFoundAlternatives(_, _, let healthy, _):
            if let best = healthy.min(by: { $0.isPreferredBefore($1) }) {
                return "Gợi ý tốt nhất: \(best.name)\(best.protocolBadgeText) (\(best.pingMs)ms)"
            }
            return "Tìm thấy \(healthy.count) máy chủ hoạt động ổn định"
        case .allServersFailed(_, let total, _):
            return "Cả \(total) máy chủ Anisette đều đang gián đoạn"
        case .appleAccountIssue:
            return "Máy chủ vẫn hoạt động • Cần kiểm tra Apple ID"
        case .currentServerHealthy, .skippedNotSignedIn, .skippedNoNetwork:
            return "Máy chủ Anisette đang hoạt động ổn định"
        }
    }

    private func applyServerSwitchAndDismiss(chosen: VerifiedAnisetteServerInfo, tappedButton: UIButton?)
    {
        guard !didSelectServerAndClosing else { return }
        didSelectServerAndClosing = true

        #if !os(tvOS)
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
        #endif

        onSelectServer(chosen)

        if let sender = tappedButton {
            let selectedText = "✅ Đã đổi sang: \(chosen.name)\(chosen.protocolBadgeText) (\(chosen.pingMs)ms)"
            if #available(iOS 15.0, *), var cfg = sender.configuration {
                var attr = AttributedString(selectedText)
                attr.font = UIFont.systemFont(ofSize: 13.5, weight: .heavy)
                attr.foregroundColor = .white
                cfg.attributedTitle = attr
                cfg.baseBackgroundColor = DiagnosticCSSTheme.green
                sender.configuration = cfg
            } else {
                sender.setTitle(selectedText, for: .normal)
                sender.backgroundColor = DiagnosticCSSTheme.green
            }
            for btn in serverButtons where btn !== sender {
                btn.alpha = 0.55
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self] in
            self?.dismiss(animated: true)
        }
    }

    @objc private func handleQuickSwitchServer(_ sender: UIButton)
    {
        let idx = sender.tag
        guard idx >= 0 && idx < healthyServersList.count else { return }
        let chosen = healthyServersList[idx]
        applyServerSwitchAndDismiss(chosen: chosen, tappedButton: sender)
    }

    @objc private func handleDismissTapped()
    {
        onDismissCancelScan()
        self.dismiss(animated: true)
    }

    @objc private func handlePrimaryActionTapped(_ sender: UIButton)
    {
        if let lowestPingServer = healthyServersList.min(by: { $0.isPreferredBefore($1) }) {
            let matchedIdx = healthyServersList.firstIndex(of: lowestPingServer) ?? 0
            let targetBtn = (matchedIdx < serverButtons.count) ? serverButtons[matchedIdx] : nil

            sender.setTitle("✓ Đã Đổi", for: .normal)
            sender.backgroundColor = DiagnosticCSSTheme.green
            sender.isEnabled = false

            applyServerSwitchAndDismiss(chosen: lowestPingServer, tappedButton: targetBtn)
        } else {
            let action = self.onOpenFullDoctor
            self.dismiss(animated: true) {
                action()
            }
        }
    }
}

// MARK: - MÀN HÌNH CHÍNH: BÁC SĨ HỆ THỐNG (SYSTEM DIAGNOSTIC VIEW CONTROLLER)

@MainActor
final class SystemDiagnosticViewController: UIViewController
{
    private struct StepSpec
    {
        let title: String
        let symbol: String
        let accentColor: UIColor
    }

    private struct StepCardViews
    {
        let container: UIView
        let badgeBox: UIView
        let symbolImageView: UIImageView
        let spinner: UIActivityIndicatorView
        let titleLabel: UILabel
        let pillView: UIView
        let pillLabel: UILabel
        let statusBox: UIView
        let statusIconView: UIImageView
        let statusLabel: UILabel
        let accentColor: UIColor
    }

    private let backgroundView = DiagnosticGradientBackgroundView(frame: .zero)
    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()

    private let heroCard = DiagnosticHeroGradientView()
    private let closeButton = UIButton(type: .system)
    private let networkPillView = UIView()
    private let networkBadgeLabel = UILabel()

    private let startButton = UIButton(type: .system)
    private let startButtonGradientLayer = CAGradientLayer()

    private var stepCards: [StepCardViews] = []

    private let quickServersWrapper = UIView()
    private let quickServersContainer = UIView()
    private let quickServersSummaryLabel = UILabel()
    private let quickServersStack = UIStackView()
    private var displayedHealthyServers: [VerifiedAnisetteServerInfo] = []

    private let remediationSectionWrapper = UIView()
    private let remediationContainer = UIView()
    private let remediationTextLabel = UILabel()

    private var isRunningDiagnostic = false
    private var wasNavigationBarHiddenOnEnter: Bool?

    private let stepSpecs: [StepSpec] = [
        StepSpec(title: "1. Kết nối LocalDevVPN", symbol: "network.badge.shield.half.filled", accentColor: DiagnosticCSSTheme.blue),
        StepSpec(title: "2. Đường truyền ngầm & File Pairing", symbol: "cable.connector.horizontal", accentColor: DiagnosticCSSTheme.purple),
        StepSpec(title: "3. Máy chủ Anisette (Tự dò & Xin thử ID)", symbol: "server.rack", accentColor: DiagnosticCSSTheme.teal),
        StepSpec(title: "4. Chứng chỉ gốc (Certificate)", symbol: "checkmark.seal.fill", accentColor: DiagnosticCSSTheme.purple),
        StepSpec(title: "5. Đồng bộ Chứng chỉ các App đang cài", symbol: "square.stack.3d.up.badge.a.fill", accentColor: DiagnosticCSSTheme.indigo),
        StepSpec(title: "6. Chuẩn Gộp ID Mở rộng (Tối ưu Làm mới)", symbol: "puzzlepiece.extension.fill", accentColor: DiagnosticCSSTheme.orange)
    ]

    #if !os(tvOS)
    override var preferredStatusBarStyle: UIStatusBarStyle {
        return traitCollection.userInterfaceStyle == .dark ? .lightContent : .darkContent
    }
    #endif

    override func viewDidLoad()
    {
        super.viewDidLoad()
        self.navigationItem.title = nil

        setupUI()
        resetAllStepsToIdle()
        applyExternalReportIfAvailable()

        (self.tabBarController as? TabBarController)?.applyVietnameseTabBarItems()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?)
    {
        super.traitCollectionDidChange(previousTraitCollection)
        guard previousTraitCollection?.hasDifferentColorAppearance(comparedTo: traitCollection) == true else { return }

        #if !os(tvOS)
        setNeedsStatusBarAppearanceUpdate()
        #endif

        let borderCG = DiagnosticCSSTheme.border.resolvedColor(with: traitCollection).cgColor
        let shadowCG = DiagnosticCSSTheme.cardShadow.resolvedColor(with: traitCollection).cgColor

        for card in stepCards {
            card.container.layer.borderColor = borderCG
            card.container.layer.shadowColor = shadowCG
            card.badgeBox.layer.borderColor = card.accentColor.withAlphaComponent(0.28).resolvedColor(with: traitCollection).cgColor
        }

        quickServersContainer.layer.borderColor = DiagnosticCSSTheme.blue.withAlphaComponent(0.38).resolvedColor(with: traitCollection).cgColor
        quickServersContainer.layer.shadowColor = shadowCG

        remediationContainer.layer.borderColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.55).resolvedColor(with: traitCollection).cgColor
        remediationContainer.layer.shadowColor = shadowCG

        if !isRunningDiagnostic {
            if SystemDiagnosticEngine.shared.latestReport != nil {
                applyExternalReportIfAvailable()
            } else {
                for i in 0..<stepCards.count {
                    updateStep(i, state: .idle)
                }
            }
        }
    }

    override func viewWillAppear(_ animated: Bool)
    {
        super.viewWillAppear(animated)
        if wasNavigationBarHiddenOnEnter == nil {
            wasNavigationBarHiddenOnEnter = self.navigationController?.isNavigationBarHidden
        }
        self.navigationController?.setNavigationBarHidden(true, animated: animated)
        updateCloseButtonVisibility()
        updateNetworkBadge()
        applyExternalReportIfAvailable()
        (self.tabBarController as? TabBarController)?.applyVietnameseTabBarItems()
    }

    override func viewWillDisappear(_ animated: Bool)
    {
        super.viewWillDisappear(animated)
        if let nav = self.navigationController, nav.viewControllers.count > 1, wasNavigationBarHiddenOnEnter == false {
            nav.setNavigationBarHidden(false, animated: animated)
        }
    }

    override func viewDidLayoutSubviews()
    {
        super.viewDidLayoutSubviews()
        startButtonGradientLayer.frame = startButton.bounds
    }

    func applyExternalReportIfAvailable()
    {
        guard !isRunningDiagnostic, !stepCards.isEmpty else { return }

        if let report = SystemDiagnosticEngine.shared.latestReport {
            for i in 0..<min(stepCards.count, report.stepStates.count) {
                updateStep(i, state: report.stepStates[i])
            }
            if let count = report.step5InstalledAppCount {
                stepCards[4].titleLabel.text = "5. App đang cài (\(count) ứng dụng)"
            }
            renderQuickServersBox(from: report.anisetteSummary)
            showRemediation(report.remediationTips)
        } else if let startupSummary = SystemDiagnosticEngine.shared.latestStartupAnisetteSummary {
            renderQuickServersBox(from: startupSummary)
        }
    }

    private func updateCloseButtonVisibility()
    {
        let isModal = (self.presentingViewController != nil) || (self.navigationController?.presentingViewController != nil)
        let isPushed = (self.navigationController?.viewControllers.count ?? 0) > 1
        closeButton.isHidden = !(isModal || isPushed)
    }

    @objc private func handleCloseButtonTapped()
    {
        if let nav = self.navigationController, nav.viewControllers.count > 1 {
            nav.popViewController(animated: true)
        } else {
            self.dismiss(animated: true)
        }
    }

    private func loadSideStoreAppIcon() -> UIImage?
    {
        if let icons = Bundle.main.infoDictionary?["CFBundleIcons"] as? [String: Any],
           let primary = icons["CFBundlePrimaryIcon"] as? [String: Any],
           let files = primary["CFBundleIconFiles"] as? [String],
           let lastIcon = files.last,
           let image = UIImage(named: lastIcon) {
            return image
        }
        if let image = UIImage(named: "AppIcon60x60") ?? UIImage(named: "AppIcon") {
            return image
        }
        return nil
    }

    private func setupUI()
    {
        backgroundView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(backgroundView)

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.alwaysBounceVertical = true
        scrollView.showsVerticalScrollIndicator = false
        scrollView.backgroundColor = .clear
        scrollView.contentInset = UIEdgeInsets(top: 4, left: 0, bottom: 36, right: 0)
        view.addSubview(scrollView)

        contentStack.axis = .vertical
        contentStack.spacing = 14
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentStack)

        NSLayoutConstraint.activate([
            backgroundView.topAnchor.constraint(equalTo: view.topAnchor),
            backgroundView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            backgroundView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            backgroundView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            contentStack.topAnchor.constraint(equalTo: scrollView.topAnchor, constant: 4),
            contentStack.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor, constant: 16),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor, constant: -16),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor, constant: -24),
            contentStack.widthAnchor.constraint(equalTo: scrollView.widthAnchor, constant: -32)
        ])

        setupHeroBanner()
        setupStartActionCard()

        let checklistHeader = makeSectionHeader(
            title: "KẾT QUẢ CHẨN ĐOÁN 6 HẠNG MỤC",
            icon: "stethoscope",
            accentColor: DiagnosticCSSTheme.blue
        )
        contentStack.addArrangedSubview(checklistHeader)

        let cardsStack = UIStackView()
        cardsStack.axis = .vertical
        cardsStack.spacing = 10
        cardsStack.translatesAutoresizingMaskIntoConstraints = false

        for spec in stepSpecs
        {
            let card = makeStepCard(spec: spec)
            stepCards.append(card)
            cardsStack.addArrangedSubview(card.container)
        }
        contentStack.addArrangedSubview(cardsStack)

        setupQuickServersSection()
        setupRemediationSection()
    }

    private func setupHeroBanner()
    {
        heroCard.translatesAutoresizingMaskIntoConstraints = false
        heroCard.layer.cornerRadius = DiagnosticCSSTheme.cornerRadius
        heroCard.layer.masksToBounds = false
        heroCard.layer.borderWidth = 1.2
        heroCard.layer.borderColor = UIColor.white.withAlphaComponent(0.32).cgColor
        heroCard.layer.shadowColor = DiagnosticCSSTheme.blue.cgColor
        heroCard.layer.shadowOffset = CGSize(width: 0, height: 7)
        heroCard.layer.shadowRadius = 16
        heroCard.layer.shadowOpacity = 0.28

        let iconBadge = UIView()
        iconBadge.translatesAutoresizingMaskIntoConstraints = false
        iconBadge.backgroundColor = UIColor.white.withAlphaComponent(0.20)
        iconBadge.layer.cornerRadius = 11
        iconBadge.layer.borderWidth = 1.0
        iconBadge.layer.borderColor = UIColor.white.withAlphaComponent(0.45).cgColor

        let iconImageView = UIImageView()
        iconImageView.translatesAutoresizingMaskIntoConstraints = false
        iconImageView.contentMode = .scaleAspectFit
        if let appIcon = loadSideStoreAppIcon() {
            iconImageView.image = appIcon
            iconImageView.layer.cornerRadius = 8
            iconImageView.clipsToBounds = true
        } else {
            let symConfig = UIImage.SymbolConfiguration(pointSize: 18, weight: .bold)
            iconImageView.image = UIImage(systemName: "stethoscope", withConfiguration: symConfig)
            iconImageView.tintColor = .white
        }
        iconBadge.addSubview(iconImageView)

        let titleLabel = UILabel()
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = "Bác Sĩ Hệ Thống"
        titleLabel.font = UIFont.systemFont(ofSize: 22, weight: .heavy)
        titleLabel.textColor = DiagnosticCSSTheme.white
        titleLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        titleLabel.layer.shadowColor = UIColor.black.cgColor
        titleLabel.layer.shadowOffset = CGSize(width: 0, height: 2)
        titleLabel.layer.shadowRadius = 4
        titleLabel.layer.shadowOpacity = 0.28

        let verifiedIcon = UIImageView()
        verifiedIcon.translatesAutoresizingMaskIntoConstraints = false
        let verifiedConfig = UIImage.SymbolConfiguration(pointSize: 15, weight: .bold)
        verifiedIcon.image = UIImage(systemName: "cross.case.fill", withConfiguration: verifiedConfig)
        verifiedIcon.tintColor = UIColor(red: 140/255, green: 255/255, blue: 195/255, alpha: 1.0)

        let titleStack = UIStackView(arrangedSubviews: [iconBadge, titleLabel, verifiedIcon])
        titleStack.translatesAutoresizingMaskIntoConstraints = false
        titleStack.axis = .horizontal
        titleStack.alignment = .center
        titleStack.spacing = 8

        let subLabel = UILabel()
        subLabel.translatesAutoresizingMaskIntoConstraints = false
        subLabel.text = "✨ Tự dò Máy chủ Anisette ngầm khi mở App • Kiểm tra toàn diện VPN, Pairing, Chứng chỉ & Chuẩn ID"
        subLabel.font = UIFont.systemFont(ofSize: 12.5, weight: .semibold)
        subLabel.textColor = DiagnosticCSSTheme.white.withAlphaComponent(0.96)
        subLabel.textAlignment = .center
        subLabel.numberOfLines = 2

        networkPillView.translatesAutoresizingMaskIntoConstraints = false
        networkPillView.backgroundColor = UIColor.white.withAlphaComponent(0.18)
        networkPillView.layer.cornerRadius = 12
        networkPillView.layer.borderWidth = 1.0
        networkPillView.layer.borderColor = UIColor.white.withAlphaComponent(0.38).cgColor

        networkBadgeLabel.translatesAutoresizingMaskIntoConstraints = false
        networkBadgeLabel.font = UIFont.systemFont(ofSize: 11.5, weight: .bold)
        networkBadgeLabel.textColor = DiagnosticCSSTheme.white
        networkBadgeLabel.textAlignment = .center
        networkBadgeLabel.numberOfLines = 1
        networkBadgeLabel.adjustsFontSizeToFitWidth = true
        networkBadgeLabel.minimumScaleFactor = 0.8
        networkPillView.addSubview(networkBadgeLabel)

        let heroStack = UIStackView(arrangedSubviews: [titleStack, subLabel, networkPillView])
        heroStack.translatesAutoresizingMaskIntoConstraints = false
        heroStack.axis = .vertical
        heroStack.alignment = .center
        heroStack.spacing = 7
        heroCard.addSubview(heroStack)

        closeButton.translatesAutoresizingMaskIntoConstraints = false
        let closeSymCfg = UIImage.SymbolConfiguration(pointSize: 13, weight: .heavy)
        closeButton.setImage(UIImage(systemName: "xmark", withConfiguration: closeSymCfg), for: .normal)
        closeButton.tintColor = DiagnosticCSSTheme.white
        closeButton.backgroundColor = UIColor.white.withAlphaComponent(0.20)
        closeButton.layer.cornerRadius = 15
        closeButton.layer.borderWidth = 1.0
        closeButton.layer.borderColor = UIColor.white.withAlphaComponent(0.42).cgColor
        closeButton.addTarget(self, action: #selector(handleCloseButtonTapped), for: .touchUpInside)
        heroCard.addSubview(closeButton)

        NSLayoutConstraint.activate([
            iconBadge.widthAnchor.constraint(equalToConstant: 32),
            iconBadge.heightAnchor.constraint(equalToConstant: 32),

            iconImageView.centerXAnchor.constraint(equalTo: iconBadge.centerXAnchor),
            iconImageView.centerYAnchor.constraint(equalTo: iconBadge.centerYAnchor),
            iconImageView.widthAnchor.constraint(equalToConstant: 24),
            iconImageView.heightAnchor.constraint(equalToConstant: 24),

            closeButton.topAnchor.constraint(equalTo: heroCard.topAnchor, constant: 12),
            closeButton.trailingAnchor.constraint(equalTo: heroCard.trailingAnchor, constant: -12),
            closeButton.widthAnchor.constraint(equalToConstant: 30),
            closeButton.heightAnchor.constraint(equalToConstant: 30),

            heroStack.topAnchor.constraint(equalTo: heroCard.topAnchor, constant: 14),
            heroStack.leadingAnchor.constraint(equalTo: heroCard.leadingAnchor, constant: 14),
            heroStack.trailingAnchor.constraint(equalTo: heroCard.trailingAnchor, constant: -14),
            heroStack.bottomAnchor.constraint(equalTo: heroCard.bottomAnchor, constant: -12),

            subLabel.widthAnchor.constraint(equalTo: heroStack.widthAnchor),

            networkPillView.heightAnchor.constraint(equalToConstant: 24),
            networkPillView.widthAnchor.constraint(lessThanOrEqualTo: heroStack.widthAnchor),

            networkBadgeLabel.leadingAnchor.constraint(equalTo: networkPillView.leadingAnchor, constant: 10),
            networkBadgeLabel.trailingAnchor.constraint(equalTo: networkPillView.trailingAnchor, constant: -10),
            networkBadgeLabel.centerYAnchor.constraint(equalTo: networkPillView.centerYAnchor)
        ])

        contentStack.addArrangedSubview(heroCard)
    }

    private func setupStartActionCard()
    {
        startButton.translatesAutoresizingMaskIntoConstraints = false
        startButton.setTitle("🩺 NHẤP VÀO ĐÂY ĐỂ KHÁM BỆNH", for: .normal)
        startButton.titleLabel?.font = UIFont.systemFont(ofSize: 15.5, weight: .heavy)
        startButton.titleLabel?.adjustsFontSizeToFitWidth = true
        startButton.titleLabel?.minimumScaleFactor = 0.82
        startButton.setTitleColor(DiagnosticCSSTheme.white, for: .normal)
        startButton.layer.cornerRadius = 15
        startButton.layer.masksToBounds = false
        startButton.layer.shadowColor = DiagnosticCSSTheme.blue.cgColor
        startButton.layer.shadowOffset = CGSize(width: 0, height: 5)
        startButton.layer.shadowRadius = 12
        startButton.layer.shadowOpacity = 0.32

        startButtonGradientLayer.colors = [DiagnosticCSSTheme.heroStart, DiagnosticCSSTheme.heroEnd]
        startButtonGradientLayer.startPoint = CGPoint(x: 0, y: 0.5)
        startButtonGradientLayer.endPoint = CGPoint(x: 1, y: 0.5)
        startButtonGradientLayer.cornerRadius = 15
        startButtonGradientLayer.borderWidth = 1.1
        startButtonGradientLayer.borderColor = UIColor.white.withAlphaComponent(0.35).cgColor
        startButton.layer.insertSublayer(startButtonGradientLayer, at: 0)

        startButton.heightAnchor.constraint(equalToConstant: 50).isActive = true
        startButton.addTarget(self, action: #selector(handleStartButtonTouchDown), for: .touchDown)
        startButton.addTarget(self, action: #selector(handleStartButtonTouchUp), for: [.touchUpOutside, .touchCancel])
        startButton.addTarget(self, action: #selector(handleStartButtonTapped), for: .touchUpInside)

        contentStack.addArrangedSubview(startButton)
    }

    private func setupQuickServersSection()
    {
        quickServersWrapper.translatesAutoresizingMaskIntoConstraints = false
        quickServersWrapper.backgroundColor = .clear
        quickServersWrapper.isHidden = true

        let header = makeSectionHeader(
            title: "ĐỔI NHANH SANG MÁY CHỦ ANISETTE TỐT",
            icon: "bolt.horizontal.circle.fill",
            accentColor: DiagnosticCSSTheme.blue
        )

        let container = quickServersContainer
        container.translatesAutoresizingMaskIntoConstraints = false
        container.backgroundColor = DiagnosticCSSTheme.cardBackground
        container.layer.cornerRadius = DiagnosticCSSTheme.cornerRadius
        container.layer.borderWidth = 1.2
        container.layer.borderColor = DiagnosticCSSTheme.blue.withAlphaComponent(0.38).resolvedColor(with: traitCollection).cgColor
        container.layer.shadowColor = DiagnosticCSSTheme.cardShadow.resolvedColor(with: traitCollection).cgColor
        container.layer.shadowOffset = CGSize(width: 0, height: 6)
        container.layer.shadowRadius = 14
        container.layer.shadowOpacity = 1.0

        quickServersSummaryLabel.translatesAutoresizingMaskIntoConstraints = false
        quickServersSummaryLabel.font = UIFont.systemFont(ofSize: 13.5, weight: .bold)
        quickServersSummaryLabel.textColor = DiagnosticCSSTheme.pureBlack
        quickServersSummaryLabel.numberOfLines = 0

        quickServersStack.translatesAutoresizingMaskIntoConstraints = false
        quickServersStack.axis = .vertical
        quickServersStack.spacing = 9

        let innerVStack = UIStackView(arrangedSubviews: [quickServersSummaryLabel, quickServersStack])
        innerVStack.translatesAutoresizingMaskIntoConstraints = false
        innerVStack.axis = .vertical
        innerVStack.spacing = 10
        container.addSubview(innerVStack)

        let vStack = UIStackView(arrangedSubviews: [header, container])
        vStack.translatesAutoresizingMaskIntoConstraints = false
        vStack.axis = .vertical
        vStack.spacing = 8
        quickServersWrapper.addSubview(vStack)

        NSLayoutConstraint.activate([
            vStack.topAnchor.constraint(equalTo: quickServersWrapper.topAnchor),
            vStack.leadingAnchor.constraint(equalTo: quickServersWrapper.leadingAnchor),
            vStack.trailingAnchor.constraint(equalTo: quickServersWrapper.trailingAnchor),
            vStack.bottomAnchor.constraint(equalTo: quickServersWrapper.bottomAnchor),

            innerVStack.topAnchor.constraint(equalTo: container.topAnchor, constant: 13),
            innerVStack.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 13),
            innerVStack.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -13),
            innerVStack.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -13)
        ])

        contentStack.addArrangedSubview(quickServersWrapper)
    }

    private func renderQuickServersBox(from summary: AnisetteScanSummary?)
    {
        quickServersStack.arrangedSubviews.forEach {
            quickServersStack.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }
        displayedHealthyServers = []

        let resolvedData: (failedLabel: String, healthyServers: [VerifiedAnisetteServerInfo], scannedCount: Int)? = {
            guard let summary else { return nil }
            switch summary {
            case .currentFailedFoundAlternatives(let failedLabel, _, let healthyServers, let scannedCount):
                return (failedLabel, healthyServers, scannedCount)
            case .scanningAlternativesLive(let failedLabel, _, _, let foundHealthy, let completed, _):
                return (failedLabel, foundHealthy, completed)
            default:
                return nil
            }
        }()

        guard let data = resolvedData, !data.healthyServers.isEmpty else {
            quickServersWrapper.isHidden = true
            return
        }

        let sortedServers = data.healthyServers.sorted { $0.isPreferredBefore($1) }
        displayedHealthyServers = sortedServers

        let shortFailed = DiagnosticSerialHelper.conciseServerName(data.failedLabel)
        quickServersSummaryLabel.text = "Máy chủ hiện tại [\(shortFailed)] bị lỗi. Đã ping \(data.scannedCount) máy chủ — Top \(sortedServers.count) máy chủ chuẩn V3 sống tốt nhất:"

        for (idx, srv) in sortedServers.enumerated() {
            let bestBadge = (idx == 0) ? "\(srv.protocolBadgeText) • Tốt nhất" : srv.protocolBadgeText
            let btn = makeHealthyServerActionButton(
                index: idx,
                server: srv,
                prefixTitle: "⚡ Đổi sang",
                badgeSuffix: bestBadge,
                cornerRadius: 12
            )
            btn.addTarget(self, action: #selector(handleSelectHealthyServer(_:)), for: .touchUpInside)
            quickServersStack.addArrangedSubview(btn)
        }
        quickServersWrapper.isHidden = false
    }

    @objc private func handleSelectHealthyServer(_ sender: UIButton)
    {
        let idx = sender.tag
        guard idx >= 0 && idx < displayedHealthyServers.count else { return }
        let chosen = displayedHealthyServers[idx]

        #if !os(tvOS)
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
        #endif

        SystemDiagnosticEngine.shared.switchActiveAnisetteServer(to: chosen)
        SystemDiagnosticEngine.shared.latestStartupAnisetteSummary = .currentServerHealthy(
            serverLabel: chosen.name,
            pingMs: chosen.pingMs,
            totalMs: chosen.totalMs
        )
        let verifyNote = chosen.verifiedViaPortalAppID
            ? "Đã xin thử thành công ID '\(chosen.testedAppName)'"
            : "Đã xác thực trực tiếp với \(chosen.testedAppName)"
        updateStep(2, state: .success("Đã đổi sang máy chủ TỐT [\(chosen.name)\(chosen.protocolBadgeText)] (\(chosen.pingMs)ms • \(verifyNote))."))
        quickServersWrapper.isHidden = true
    }

    private func makeSectionHeader(title: String, icon: String, accentColor: UIColor) -> UIView
    {
        let wrapper = UIView()
        wrapper.translatesAutoresizingMaskIntoConstraints = false
        wrapper.backgroundColor = .clear

        let iconBox = UIView()
        iconBox.translatesAutoresizingMaskIntoConstraints = false
        iconBox.backgroundColor = accentColor.withAlphaComponent(0.14)
        iconBox.layer.cornerRadius = 6.5

        let iconView = UIImageView()
        iconView.translatesAutoresizingMaskIntoConstraints = false
        let cfg = UIImage.SymbolConfiguration(pointSize: 11.5, weight: .heavy)
        iconView.image = UIImage(systemName: icon, withConfiguration: cfg)
        iconView.tintColor = accentColor
        iconBox.addSubview(iconView)

        let titleLabel = UILabel()
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = title
        titleLabel.font = UIFont.systemFont(ofSize: 14, weight: .heavy)
        titleLabel.textColor = accentColor

        let underline = UIView()
        underline.translatesAutoresizingMaskIntoConstraints = false
        underline.backgroundColor = accentColor
        underline.layer.cornerRadius = 1.75

        wrapper.addSubview(iconBox)
        wrapper.addSubview(titleLabel)
        wrapper.addSubview(underline)

        NSLayoutConstraint.activate([
            iconBox.leadingAnchor.constraint(equalTo: wrapper.leadingAnchor, constant: 4),
            iconBox.topAnchor.constraint(equalTo: wrapper.topAnchor, constant: 2),
            iconBox.widthAnchor.constraint(equalToConstant: 22),
            iconBox.heightAnchor.constraint(equalToConstant: 22),

            iconView.centerXAnchor.constraint(equalTo: iconBox.centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: iconBox.centerYAnchor),

            titleLabel.leadingAnchor.constraint(equalTo: iconBox.trailingAnchor, constant: 8),
            titleLabel.centerYAnchor.constraint(equalTo: iconBox.centerYAnchor),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: wrapper.trailingAnchor, constant: -4),

            underline.leadingAnchor.constraint(equalTo: iconBox.leadingAnchor),
            underline.topAnchor.constraint(equalTo: iconBox.bottomAnchor, constant: 4),
            underline.widthAnchor.constraint(equalToConstant: 38),
            underline.heightAnchor.constraint(equalToConstant: 3.5),
            underline.bottomAnchor.constraint(equalTo: wrapper.bottomAnchor, constant: -2)
        ])

        return wrapper
    }

    private func makeStepCard(spec: StepSpec) -> StepCardViews
    {
        let container = UIView()
        container.translatesAutoresizingMaskIntoConstraints = false
        container.backgroundColor = DiagnosticCSSTheme.cardBackground
        container.layer.cornerRadius = DiagnosticCSSTheme.cornerRadius
        container.layer.borderWidth = 1.1
        container.layer.borderColor = DiagnosticCSSTheme.border.resolvedColor(with: traitCollection).cgColor
        container.layer.shadowColor = DiagnosticCSSTheme.cardShadow.resolvedColor(with: traitCollection).cgColor
        container.layer.shadowOffset = CGSize(width: 0, height: 6)
        container.layer.shadowRadius = 14
        container.layer.shadowOpacity = 1.0

        let badgeBox = UIView()
        badgeBox.translatesAutoresizingMaskIntoConstraints = false
        badgeBox.backgroundColor = spec.accentColor.withAlphaComponent(0.14)
        badgeBox.layer.cornerRadius = 8.5
        badgeBox.layer.borderWidth = 1.0
        badgeBox.layer.borderColor = spec.accentColor.withAlphaComponent(0.28).resolvedColor(with: traitCollection).cgColor

        let symbolImageView = UIImageView()
        symbolImageView.translatesAutoresizingMaskIntoConstraints = false
        let symCfg = UIImage.SymbolConfiguration(pointSize: 14, weight: .bold)
        symbolImageView.image = UIImage(systemName: spec.symbol, withConfiguration: symCfg)
        symbolImageView.tintColor = spec.accentColor
        symbolImageView.contentMode = .scaleAspectFit
        badgeBox.addSubview(symbolImageView)

        let spinner = UIActivityIndicatorView(style: .medium)
        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.color = spec.accentColor
        spinner.hidesWhenStopped = true
        badgeBox.addSubview(spinner)

        let titleLabel = UILabel()
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = spec.title
        titleLabel.font = UIFont.systemFont(ofSize: 15, weight: .bold)
        titleLabel.textColor = DiagnosticCSSTheme.pureBlack
        titleLabel.numberOfLines = 2

        let pillView = UIView()
        pillView.translatesAutoresizingMaskIntoConstraints = false
        pillView.backgroundColor = DiagnosticCSSTheme.light
        pillView.layer.cornerRadius = 10
        pillView.layer.borderWidth = 1.0
        pillView.layer.borderColor = DiagnosticCSSTheme.innerBorder.resolvedColor(with: traitCollection).cgColor

        let pillLabel = UILabel()
        pillLabel.translatesAutoresizingMaskIntoConstraints = false
        pillLabel.text = "Chờ khám"
        pillLabel.font = UIFont.systemFont(ofSize: 11, weight: .bold)
        pillLabel.textColor = DiagnosticCSSTheme.blue
        pillLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        pillView.addSubview(pillLabel)

        let statusBox = UIView()
        statusBox.translatesAutoresizingMaskIntoConstraints = false
        statusBox.backgroundColor = DiagnosticCSSTheme.light
        statusBox.layer.cornerRadius = 12
        statusBox.layer.borderWidth = 1.0
        statusBox.layer.borderColor = DiagnosticCSSTheme.innerBorder.resolvedColor(with: traitCollection).cgColor

        let statusIconView = UIImageView()
        statusIconView.translatesAutoresizingMaskIntoConstraints = false
        let stCfg = UIImage.SymbolConfiguration(pointSize: 14, weight: .bold)
        statusIconView.image = UIImage(systemName: "circle.dashed", withConfiguration: stCfg)
        statusIconView.tintColor = DiagnosticCSSTheme.blue.withAlphaComponent(0.6)
        statusIconView.contentMode = .scaleAspectFit

        let statusLabel = UILabel()
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        statusLabel.text = "Chưa kiểm tra"
        statusLabel.font = UIFont.systemFont(ofSize: 13, weight: .semibold)
        statusLabel.textColor = DiagnosticCSSTheme.subText
        statusLabel.numberOfLines = 0

        statusBox.addSubview(statusIconView)
        statusBox.addSubview(statusLabel)

        container.addSubview(badgeBox)
        container.addSubview(titleLabel)
        container.addSubview(pillView)
        container.addSubview(statusBox)

        NSLayoutConstraint.activate([
            badgeBox.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 13),
            badgeBox.topAnchor.constraint(equalTo: container.topAnchor, constant: 13),
            badgeBox.widthAnchor.constraint(equalToConstant: 30),
            badgeBox.heightAnchor.constraint(equalToConstant: 30),

            symbolImageView.centerXAnchor.constraint(equalTo: badgeBox.centerXAnchor),
            symbolImageView.centerYAnchor.constraint(equalTo: badgeBox.centerYAnchor),

            spinner.centerXAnchor.constraint(equalTo: badgeBox.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: badgeBox.centerYAnchor),

            pillView.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -13),
            pillView.centerYAnchor.constraint(equalTo: badgeBox.centerYAnchor),
            pillView.heightAnchor.constraint(equalToConstant: 22),

            pillLabel.leadingAnchor.constraint(equalTo: pillView.leadingAnchor, constant: 8),
            pillLabel.trailingAnchor.constraint(equalTo: pillView.trailingAnchor, constant: -8),
            pillLabel.centerYAnchor.constraint(equalTo: pillView.centerYAnchor),

            titleLabel.leadingAnchor.constraint(equalTo: badgeBox.trailingAnchor, constant: 10),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: pillView.leadingAnchor, constant: -8),
            titleLabel.centerYAnchor.constraint(equalTo: badgeBox.centerYAnchor),

            statusBox.topAnchor.constraint(equalTo: badgeBox.bottomAnchor, constant: 10),
            statusBox.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 13),
            statusBox.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -13),
            statusBox.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -12),

            statusIconView.leadingAnchor.constraint(equalTo: statusBox.leadingAnchor, constant: 10),
            statusIconView.centerYAnchor.constraint(equalTo: statusBox.centerYAnchor),
            statusIconView.widthAnchor.constraint(equalToConstant: 18),
            statusIconView.heightAnchor.constraint(equalToConstant: 18),

            statusLabel.topAnchor.constraint(equalTo: statusBox.topAnchor, constant: 9),
            statusLabel.leadingAnchor.constraint(equalTo: statusIconView.trailingAnchor, constant: 8),
            statusLabel.trailingAnchor.constraint(equalTo: statusBox.trailingAnchor, constant: -10),
            statusLabel.bottomAnchor.constraint(equalTo: statusBox.bottomAnchor, constant: -9)
        ])

        return StepCardViews(
            container: container,
            badgeBox: badgeBox,
            symbolImageView: symbolImageView,
            spinner: spinner,
            titleLabel: titleLabel,
            pillView: pillView,
            pillLabel: pillLabel,
            statusBox: statusBox,
            statusIconView: statusIconView,
            statusLabel: statusLabel,
            accentColor: spec.accentColor
        )
    }

    private func setupRemediationSection()
    {
        remediationSectionWrapper.translatesAutoresizingMaskIntoConstraints = false
        remediationSectionWrapper.backgroundColor = .clear
        remediationSectionWrapper.isHidden = true

        let header = makeSectionHeader(
            title: "PHÁC ĐỒ KHẮC PHỤC LỖI PHÁT HIỆN",
            icon: "cross.vial.fill",
            accentColor: DiagnosticCSSTheme.magenta
        )

        remediationContainer.translatesAutoresizingMaskIntoConstraints = false
        remediationContainer.backgroundColor = DiagnosticCSSTheme.cardBackground
        remediationContainer.layer.cornerRadius = DiagnosticCSSTheme.cornerRadius
        remediationContainer.layer.borderWidth = 1.3
        remediationContainer.layer.borderColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.55).resolvedColor(with: traitCollection).cgColor
        remediationContainer.layer.shadowColor = DiagnosticCSSTheme.cardShadow.resolvedColor(with: traitCollection).cgColor
        remediationContainer.layer.shadowOffset = CGSize(width: 0, height: 6)
        remediationContainer.layer.shadowRadius = 14
        remediationContainer.layer.shadowOpacity = 1.0

        let innerBox = UIView()
        innerBox.translatesAutoresizingMaskIntoConstraints = false
        innerBox.backgroundColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.10)
        innerBox.layer.cornerRadius = 13
        innerBox.layer.borderWidth = 1.0
        innerBox.layer.borderColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.30).resolvedColor(with: traitCollection).cgColor

        remediationTextLabel.translatesAutoresizingMaskIntoConstraints = false
        remediationTextLabel.font = UIFont.systemFont(ofSize: 13.5, weight: .semibold)
        remediationTextLabel.textColor = DiagnosticCSSTheme.pureBlack
        remediationTextLabel.numberOfLines = 0

        innerBox.addSubview(remediationTextLabel)
        remediationContainer.addSubview(innerBox)

        let vStack = UIStackView(arrangedSubviews: [header, remediationContainer])
        vStack.translatesAutoresizingMaskIntoConstraints = false
        vStack.axis = .vertical
        vStack.spacing = 8
        remediationSectionWrapper.addSubview(vStack)

        NSLayoutConstraint.activate([
            vStack.topAnchor.constraint(equalTo: remediationSectionWrapper.topAnchor),
            vStack.leadingAnchor.constraint(equalTo: remediationSectionWrapper.leadingAnchor),
            vStack.trailingAnchor.constraint(equalTo: remediationSectionWrapper.trailingAnchor),
            vStack.bottomAnchor.constraint(equalTo: remediationSectionWrapper.bottomAnchor),

            innerBox.topAnchor.constraint(equalTo: remediationContainer.topAnchor, constant: 12),
            innerBox.leadingAnchor.constraint(equalTo: remediationContainer.leadingAnchor, constant: 12),
            innerBox.trailingAnchor.constraint(equalTo: remediationContainer.trailingAnchor, constant: -12),
            innerBox.bottomAnchor.constraint(equalTo: remediationContainer.bottomAnchor, constant: -12),

            remediationTextLabel.topAnchor.constraint(equalTo: innerBox.topAnchor, constant: 12),
            remediationTextLabel.leadingAnchor.constraint(equalTo: innerBox.leadingAnchor, constant: 12),
            remediationTextLabel.trailingAnchor.constraint(equalTo: innerBox.trailingAnchor, constant: -12),
            remediationTextLabel.bottomAnchor.constraint(equalTo: innerBox.bottomAnchor, constant: -12)
        ])

        contentStack.addArrangedSubview(remediationSectionWrapper)
    }

    private func updateNetworkBadge()
    {
        Task { @MainActor [weak self] in
            guard let self else { return }
            let hasInternet = await DiagnosticNetworkProbe.hasActiveInternetConnection()
            if !hasInternet {
                self.networkPillView.isHidden = false
                self.networkBadgeLabel.text = "✈️ Mạng hiện tại: Mất mạng / Chế độ máy bay"
                self.networkPillView.backgroundColor = DiagnosticCSSTheme.red.withAlphaComponent(0.32)
                return
            }
            let hasWifi = minimuxer.network.isWifiSatisfied
            if hasWifi {
                self.networkPillView.isHidden = false
                self.networkBadgeLabel.text = "🛜 Mạng hiện tại: Wi-Fi (Kiểm tra trực tiếp không cần tắt 4G)"
                self.networkPillView.backgroundColor = DiagnosticCSSTheme.green.withAlphaComponent(0.28)
            } else {
                self.networkPillView.isHidden = false
                self.networkBadgeLabel.text = "📶 Mạng hiện tại: Dữ liệu di động (4G/5G)"
                self.networkPillView.backgroundColor = UIColor.white.withAlphaComponent(0.18)
            }
        }
    }

    private func updateStep(_ index: Int, state: DiagnosticCheckState)
    {
        guard index >= 0 && index < stepCards.count else { return }
        let card = stepCards[index]
        let stCfg = UIImage.SymbolConfiguration(pointSize: 14.5, weight: .bold)

        switch state
        {
        case .idle:
            card.spinner.stopAnimating()
            card.symbolImageView.isHidden = false
            card.pillLabel.text = "Chờ khám"
            card.pillLabel.textColor = card.accentColor
            card.pillView.backgroundColor = card.accentColor.withAlphaComponent(0.14)
            card.pillView.layer.borderColor = card.accentColor.withAlphaComponent(0.28).resolvedColor(with: traitCollection).cgColor

            card.statusBox.backgroundColor = DiagnosticCSSTheme.light
            card.statusBox.layer.borderColor = DiagnosticCSSTheme.innerBorder.resolvedColor(with: traitCollection).cgColor
            card.statusIconView.image = UIImage(systemName: "clock.badge.questionmark", withConfiguration: stCfg)
            card.statusIconView.tintColor = card.accentColor
            card.statusLabel.text = "Bấm nút Khám bệnh phía trên để bắt đầu kiểm tra..."
            card.statusLabel.textColor = DiagnosticCSSTheme.subText

        case .running(let msg):
            card.symbolImageView.isHidden = true
            card.spinner.startAnimating()
            card.pillLabel.text = "Đang khám..."
            card.pillLabel.textColor = DiagnosticCSSTheme.blue
            card.pillView.backgroundColor = DiagnosticCSSTheme.blue.withAlphaComponent(0.15)
            card.pillView.layer.borderColor = DiagnosticCSSTheme.blue.withAlphaComponent(0.35).resolvedColor(with: traitCollection).cgColor

            card.statusBox.backgroundColor = DiagnosticCSSTheme.blue.withAlphaComponent(0.10)
            card.statusBox.layer.borderColor = DiagnosticCSSTheme.blue.withAlphaComponent(0.30).resolvedColor(with: traitCollection).cgColor
            card.statusIconView.image = UIImage(systemName: "waveform.path.ecg", withConfiguration: stCfg)
            card.statusIconView.tintColor = DiagnosticCSSTheme.blue
            card.statusLabel.text = msg
            card.statusLabel.textColor = DiagnosticCSSTheme.blue

        case .success(let msg):
            card.spinner.stopAnimating()
            card.symbolImageView.isHidden = false
            card.pillLabel.text = "Tốt • Ổn định"
            card.pillLabel.textColor = DiagnosticCSSTheme.green
            card.pillView.backgroundColor = DiagnosticCSSTheme.green.withAlphaComponent(0.16)
            card.pillView.layer.borderColor = DiagnosticCSSTheme.green.withAlphaComponent(0.35).resolvedColor(with: traitCollection).cgColor

            card.statusBox.backgroundColor = DiagnosticCSSTheme.green.withAlphaComponent(0.11)
            card.statusBox.layer.borderColor = DiagnosticCSSTheme.green.withAlphaComponent(0.32).resolvedColor(with: traitCollection).cgColor
            card.statusIconView.image = UIImage(systemName: "checkmark.circle.fill", withConfiguration: stCfg)
            card.statusIconView.tintColor = DiagnosticCSSTheme.green
            card.statusLabel.text = msg
            card.statusLabel.textColor = DiagnosticCSSTheme.pureBlack

        case .warning(let msg):
            card.spinner.stopAnimating()
            card.symbolImageView.isHidden = false
            card.pillLabel.text = "Cần chú ý"
            card.pillLabel.textColor = DiagnosticCSSTheme.orange
            card.pillView.backgroundColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.16)
            card.pillView.layer.borderColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.38).resolvedColor(with: traitCollection).cgColor

            card.statusBox.backgroundColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.12)
            card.statusBox.layer.borderColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.36).resolvedColor(with: traitCollection).cgColor
            card.statusIconView.image = UIImage(systemName: "exclamationmark.triangle.fill", withConfiguration: stCfg)
            card.statusIconView.tintColor = DiagnosticCSSTheme.orange
            card.statusLabel.text = msg
            card.statusLabel.textColor = DiagnosticCSSTheme.pureBlack

        case .failure(let msg):
            card.spinner.stopAnimating()
            card.symbolImageView.isHidden = false
            card.pillLabel.text = "Phát hiện lỗi"
            card.pillLabel.textColor = DiagnosticCSSTheme.red
            card.pillView.backgroundColor = DiagnosticCSSTheme.red.withAlphaComponent(0.16)
            card.pillView.layer.borderColor = DiagnosticCSSTheme.red.withAlphaComponent(0.38).resolvedColor(with: traitCollection).cgColor

            card.statusBox.backgroundColor = DiagnosticCSSTheme.red.withAlphaComponent(0.11)
            card.statusBox.layer.borderColor = DiagnosticCSSTheme.red.withAlphaComponent(0.34).resolvedColor(with: traitCollection).cgColor
            card.statusIconView.image = UIImage(systemName: "xmark.octagon.fill", withConfiguration: stCfg)
            card.statusIconView.tintColor = DiagnosticCSSTheme.red
            card.statusLabel.text = msg
            card.statusLabel.textColor = DiagnosticCSSTheme.pureBlack
        }
    }

    private func resetAllStepsToIdle()
    {
        for i in 0..<stepCards.count {
            stepCards[i].titleLabel.text = stepSpecs[i].title
            updateStep(i, state: .idle)
        }
        quickServersWrapper.isHidden = true
        remediationSectionWrapper.isHidden = true
        remediationTextLabel.text = nil
    }

    private func showRemediation(_ tips: [String])
    {
        guard !tips.isEmpty else {
            remediationSectionWrapper.isHidden = true
            return
        }

        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 4.5
        let formatted = tips.map { "💊 \($0)" }.joined(separator: "\n\n")
        remediationTextLabel.attributedText = NSAttributedString(
            string: formatted,
            attributes: [
                .font: UIFont.systemFont(ofSize: 13.5, weight: .bold),
                .foregroundColor: DiagnosticCSSTheme.pureBlack,
                .paragraphStyle: paragraph
            ]
        )
        remediationSectionWrapper.isHidden = false
    }

    @objc private func handleStartButtonTouchDown()
    {
        UIView.animate(withDuration: 0.12) {
            self.startButton.transform = CGAffineTransform(translationX: 3, y: -1).scaledBy(x: 0.97, y: 0.97)
        }
    }

    @objc private func handleStartButtonTouchUp()
    {
        UIView.animate(withDuration: 0.28, delay: 0, usingSpringWithDamping: 0.62, initialSpringVelocity: 0.5, options: .curveEaseOut) {
            self.startButton.transform = .identity
        }
    }

    @objc private func handleStartButtonTapped()
    {
        handleStartButtonTouchUp()

        // Dừng ngay tiến trình kiểm tra máy chủ chạy ngầm (nếu đang chạy)
        SystemDiagnosticEngine.shared.cancelBackgroundStartupCheck()

        guard !isRunningDiagnostic && !SystemDiagnosticEngine.shared.isRunningFullDiagnostic else { return }
        isRunningDiagnostic = true
        startButton.isEnabled = false
        startButton.alpha = 0.75
        startButton.setTitle("⏳ BÁC SĨ ĐANG KHÁM & DÒ MÁY CHỦ...", for: .normal)

        resetAllStepsToIdle()
        updateNetworkBadge()

        Task { @MainActor [weak self] in
            let report = await SystemDiagnosticEngine.shared.executeDiagnosticFlow(
                allowCellularShortcutToggle: true,
                scanAlternativeServersOnFailure: true,
                onStepUpdate: { [weak self] stepIdx, state in
                    self?.updateStep(stepIdx, state: state)
                },
                onStep5CountUpdate: { [weak self] appCount in
                    self?.stepCards[4].titleLabel.text = "5. App đang cài (\(appCount) ứng dụng)"
                }
            )

            SystemDiagnosticEngine.shared.latestReport = report
            guard let self else { return }

            self.renderQuickServersBox(from: report.anisetteSummary)
            self.showRemediation(report.remediationTips)

            self.isRunningDiagnostic = false
            self.startButton.isEnabled = true
            self.startButton.alpha = 1.0
            self.startButton.setTitle("🩺 NHẤP VÀO ĐÂY ĐỂ KHÁM BỆNH", for: .normal)
            self.updateNetworkBadge()
        }
    }
}
