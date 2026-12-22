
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
        var adsid: String
        var xcodeToken: String
        var team: ALTTeam
        let xcodeVersion: String
        let candidates: [InstalledAppCandidate]
    }

    private enum DiagnosticV3ProbeStatus: Sendable {
        case healthyV3(pingMs: Int, clientInfo: String, userAgent: String)
        case outdatedV1
        case clockSkewed(skewSeconds: Int)
        case invalidOrDown(reason: String)
    }

    private struct DiagnosticServerHealthRecord: Codable, Sendable {
        var ewmaPingMs: Double
        var healthScore: Double
        var isLegacyV1: Bool
        var lastUpdated: TimeInterval
    }

    private enum DoctorGoldenSlot: String, Codable, Sendable, CaseIterable {
        case primary
        case backup
    }

    private struct DoctorPortableGoldenKey: Codable, Sendable, Equatable {
        var identifier: String
        var adiBlobBase64: String
        var clientInfoSignature: String
        var sourceServerKey: String?
        var updatedAt: Date
        var lastAppleVerifiedAt: Date?
        var cooldownUntil: Date?

        var parsedUUID: UUID? { UUID(uuidString: identifier) }
        var decodedAdiBlob: Data? { Data(base64Encoded: adiBlobBase64) }
        var isCoolingDown: Bool {
            guard let until = cooldownUntil else { return false }
            return until > Date()
        }
    }

    private struct DoctorPerServerKeyRecord: Codable, Sendable, Equatable {
        var identifier: String
        var adiBlobBase64: String?
        var clientInfoSignature: String?
        var updatedAt: Date
        var lastAppleVerifiedAt: Date?
        var cooldownUntil: Date?

        var parsedUUID: UUID? { UUID(uuidString: identifier) }
        var decodedAdiBlob: Data? { adiBlobBase64.flatMap { Data(base64Encoded: $0) } }
        var isCoolingDown: Bool {
            guard let until = cooldownUntil else { return false }
            return until > Date()
        }
    }

    private final class AutoDoctorIsolatedIdentityVault: @unchecked Sendable {
        static let shared = AutoDoctorIsolatedIdentityVault()

        private struct VaultPayload: Codable {
            var primaryGoldenBySig: [String: DoctorPortableGoldenKey] = [:]
            var backupGoldenBySig: [String: DoctorPortableGoldenKey] = [:]
            var perServerRecords: [String: DoctorPerServerKeyRecord] = [:]
            var clientInfoByServer: [String: String] = [:]
        }

        private let lock = NSLock()
        private var memoryCache: VaultPayload?
        private let maxServerRecords = 48

        private var vaultFileURL: URL {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            let dir = appSupport.appendingPathComponent("SideStore", isDirectory: true)
            AnisetteBackgroundFileProtection.ensureUnlockedAccessibleDirectory(dir)
            return dir.appendingPathComponent("autodoctor-anisette-identity-vault.json")
        }

        private static func normalizeSig(_ rawClientInfo: String?) -> String {
            let trimmed = (rawClientInfo ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? "default-v3-client" : trimmed.lowercased()
        }

        private func loadUnlocked() -> VaultPayload {
            if let cached = memoryCache {
                return cached
            }
            guard let data = try? Data(contentsOf: vaultFileURL),
                  let decoded = try? JSONDecoder().decode(VaultPayload.self, from: data) else {
                let empty = VaultPayload()
                memoryCache = empty
                return empty
            }
            memoryCache = decoded
            return decoded
        }

        private func persistUnlocked(_ payload: VaultPayload) {
            memoryCache = payload
            guard let encoded = try? JSONEncoder().encode(payload) else { return }
            let url = vaultFileURL
            try? encoded.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            try? FileManager.default.setAttributes(
                [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
                ofItemAtPath: url.path
            )
        }

        private func pruneServerRecordsIfNeeded(_ map: inout [String: DoctorPerServerKeyRecord], keepKey: String?) {
            guard map.count > maxServerRecords else { return }
            let sortedKeys = map.keys.sorted { lhs, rhs in
                if lhs == keepKey { return false }
                if rhs == keepKey { return true }
                let lDate = map[lhs]?.lastAppleVerifiedAt ?? map[lhs]?.updatedAt ?? .distantPast
                let rDate = map[rhs]?.lastAppleVerifiedAt ?? map[rhs]?.updatedAt ?? .distantPast
                return lDate < rDate
            }
            let overflow = map.count - maxServerRecords
            for k in sortedKeys.prefix(max(0, overflow)) where k != keepKey {
                map.removeValue(forKey: k)
            }
        }

        func saveServerClientInfo(_ clientInfo: String, forServerAddress rawAddress: String) {
            let serverKey = SystemDiagnosticEngine.normalizedServerKey(rawAddress)
            let trimmed = clientInfo.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !serverKey.isEmpty, !trimmed.isEmpty else { return }
            lock.lock()
            defer { lock.unlock() }
            var payload = loadUnlocked()
            if payload.clientInfoByServer[serverKey] != trimmed {
                payload.clientInfoByServer[serverKey] = trimmed
                persistUnlocked(payload)
            }
        }

        func cachedClientInfo(forServerAddress rawAddress: String) -> String? {
            let serverKey = SystemDiagnosticEngine.normalizedServerKey(rawAddress)
            guard !serverKey.isEmpty else { return nil }
            lock.lock()
            defer { lock.unlock() }
            return loadUnlocked().clientInfoByServer[serverKey]
        }

        func hasDistinctBackupKey(clientInfo: String?) -> Bool {
            let sig = Self.normalizeSig(clientInfo)
            lock.lock()
            defer { lock.unlock() }
            let payload = loadUnlocked()
            let primaryIDs = Set(payload.primaryGoldenBySig.values.map { $0.identifier.lowercased() })

            if let exact = payload.backupGoldenBySig[sig],
               !exact.isCoolingDown,
               exact.decodedAdiBlob != nil,
               exact.parsedUUID != nil,
               !primaryIDs.contains(exact.identifier.lowercased()) {
                return true
            }
            if payload.backupGoldenBySig.values.contains(where: {
                !$0.isCoolingDown && $0.decodedAdiBlob != nil && $0.parsedUUID != nil && !primaryIDs.contains($0.identifier.lowercased())
            }) {
                return true
            }
            return payload.perServerRecords.values.contains { rec in
                !rec.isCoolingDown && rec.decodedAdiBlob != nil && rec.parsedUUID != nil && !primaryIDs.contains(rec.identifier.lowercased())
            }
        }

        func resolveIdentity(
            forServerAddress rawAddress: String,
            clientInfo: String?,
            slot: DoctorGoldenSlot,
            forceFresh: Bool
        ) -> (identifier: UUID, adiBlob: Data?, isFreshProvision: Bool) {
            if forceFresh {
                return (UUID(), nil, true)
            }

            let serverKey = SystemDiagnosticEngine.normalizedServerKey(rawAddress)
            lock.lock()
            defer { lock.unlock() }
            var payload = loadUnlocked()
            let resolvedClientInfo = clientInfo ?? payload.clientInfoByServer[serverKey]
            let sig = Self.normalizeSig(resolvedClientInfo)

            let coolingIDs: Set<String> = {
                var set = Set<String>()
                for item in payload.primaryGoldenBySig.values where item.isCoolingDown {
                    set.insert(item.identifier.lowercased())
                }
                for item in payload.backupGoldenBySig.values where item.isCoolingDown {
                    set.insert(item.identifier.lowercased())
                }
                for rec in payload.perServerRecords.values where rec.isCoolingDown {
                    set.insert(rec.identifier.lowercased())
                }
                return set
            }()

            let pickGolden: ([String: DoctorPortableGoldenKey]) -> DoctorPortableGoldenKey? = { map in
                if let exact = map[sig],
                   !exact.isCoolingDown,
                   !coolingIDs.contains(exact.identifier.lowercased()),
                   exact.parsedUUID != nil,
                   exact.decodedAdiBlob != nil {
                    return exact
                }
                if let def = map["default-v3-client"],
                   !def.isCoolingDown,
                   !coolingIDs.contains(def.identifier.lowercased()),
                   def.parsedUUID != nil,
                   def.decodedAdiBlob != nil {
                    return def
                }
                return map.values
                    .filter { !$0.isCoolingDown && !coolingIDs.contains($0.identifier.lowercased()) && $0.parsedUUID != nil && $0.decodedAdiBlob != nil }
                    .sorted { ($0.lastAppleVerifiedAt ?? $0.updatedAt) > ($1.lastAppleVerifiedAt ?? $1.updatedAt) }
                    .first
            }

            let primaryActiveLower = pickGolden(payload.primaryGoldenBySig)?.identifier.lowercased()

            if slot == .backup {
                if let backupHit = pickGolden(payload.backupGoldenBySig),
                   backupHit.identifier.lowercased() != primaryActiveLower,
                   let uuid = backupHit.parsedUUID,
                   let blob = backupHit.decodedAdiBlob {
                    return (uuid, blob, false)
                }
                if let donor = payload.perServerRecords.values
                    .filter({ rec in
                        guard !rec.isCoolingDown, let uuid = rec.parsedUUID, rec.decodedAdiBlob != nil else { return false }
                        let lower = uuid.uuidString.lowercased()
                        return lower != primaryActiveLower && !coolingIDs.contains(lower)
                    })
                    .sorted(by: { ($0.lastAppleVerifiedAt ?? $0.updatedAt) > ($1.lastAppleVerifiedAt ?? $1.updatedAt) })
                    .first,
                   let uuid = donor.parsedUUID,
                   let blob = donor.decodedAdiBlob {
                    return (uuid, blob, false)
                }
                return (UUID(), nil, true)
            }

            if let primaryHit = pickGolden(payload.primaryGoldenBySig),
               let uuid = primaryHit.parsedUUID,
               let blob = primaryHit.decodedAdiBlob {
                return (uuid, blob, false)
            }

            if !serverKey.isEmpty,
               let serverRec = payload.perServerRecords[serverKey],
               !serverRec.isCoolingDown,
               !coolingIDs.contains(serverRec.identifier.lowercased()),
               let uuid = serverRec.parsedUUID,
               let blob = serverRec.decodedAdiBlob {
                return (uuid, blob, false)
            }

            if let donor = payload.perServerRecords.values
                .filter({ !$0.isCoolingDown && !coolingIDs.contains($0.identifier.lowercased()) && $0.parsedUUID != nil && $0.decodedAdiBlob != nil })
                .sorted(by: { ($0.lastAppleVerifiedAt ?? $0.updatedAt) > ($1.lastAppleVerifiedAt ?? $1.updatedAt) })
                .first,
               let uuid = donor.parsedUUID,
               let blob = donor.decodedAdiBlob {
                return (uuid, blob, false)
            }

            if !serverKey.isEmpty,
               let existing = payload.perServerRecords[serverKey],
               !existing.isCoolingDown,
               let uuid = existing.parsedUUID {
                return (uuid, nil, true)
            }

            let freshUUID = UUID()
            if !serverKey.isEmpty {
                payload.perServerRecords[serverKey] = DoctorPerServerKeyRecord(
                    identifier: freshUUID.uuidString,
                    adiBlobBase64: nil,
                    clientInfoSignature: sig,
                    updatedAt: Date(),
                    lastAppleVerifiedAt: nil,
                    cooldownUntil: nil
                )
                pruneServerRecordsIfNeeded(&payload.perServerRecords, keepKey: serverKey)
                persistUnlocked(payload)
            }
            return (freshUUID, nil, true)
        }

        func storeProvisionedIdentity(
            slot: DoctorGoldenSlot,
            identifier: UUID,
            adiBlob: Data,
            clientInfo: String?,
            serverAddress: String,
            appleVerified: Bool
        ) {
            let blobBase64 = adiBlob.base64EncodedString()
            guard !blobBase64.isEmpty else { return }
            let serverKey = SystemDiagnosticEngine.normalizedServerKey(serverAddress)
            let now = Date()

            lock.lock()
            defer { lock.unlock() }
            var payload = loadUnlocked()

            if let ci = clientInfo?.trimmingCharacters(in: .whitespacesAndNewlines), !ci.isEmpty, !serverKey.isEmpty {
                payload.clientInfoByServer[serverKey] = ci
            }
            let effectiveClientInfo = clientInfo ?? payload.clientInfoByServer[serverKey]
            let sig = Self.normalizeSig(effectiveClientInfo)
            let idStr = identifier.uuidString

            if !serverKey.isEmpty {
                var rec = payload.perServerRecords[serverKey] ?? DoctorPerServerKeyRecord(
                    identifier: idStr,
                    adiBlobBase64: blobBase64,
                    clientInfoSignature: sig,
                    updatedAt: now,
                    lastAppleVerifiedAt: appleVerified ? now : nil,
                    cooldownUntil: nil
                )
                rec.identifier = idStr
                rec.adiBlobBase64 = blobBase64
                rec.clientInfoSignature = sig
                rec.updatedAt = now
                if appleVerified {
                    rec.lastAppleVerifiedAt = now
                    rec.cooldownUntil = nil
                }
                payload.perServerRecords[serverKey] = rec
                pruneServerRecordsIfNeeded(&payload.perServerRecords, keepKey: serverKey)
            }

            let goldenEntry = DoctorPortableGoldenKey(
                identifier: idStr,
                adiBlobBase64: blobBase64,
                clientInfoSignature: sig,
                sourceServerKey: serverKey.isEmpty ? nil : serverKey,
                updatedAt: now,
                lastAppleVerifiedAt: appleVerified ? now : nil,
                cooldownUntil: nil
            )

            switch slot {
            case .primary:
                if let existingPrimary = payload.primaryGoldenBySig[sig] {
                    if existingPrimary.identifier.lowercased() == idStr.lowercased() {
                        var updated = existingPrimary
                        updated.adiBlobBase64 = blobBase64
                        updated.updatedAt = now
                        if !serverKey.isEmpty { updated.sourceServerKey = serverKey }
                        if appleVerified {
                            updated.lastAppleVerifiedAt = now
                            updated.cooldownUntil = nil
                        }
                        payload.primaryGoldenBySig[sig] = updated
                    } else if existingPrimary.isCoolingDown || appleVerified {
                        if !existingPrimary.isCoolingDown && payload.backupGoldenBySig[sig] == nil {
                            payload.backupGoldenBySig[sig] = existingPrimary
                        }
                        payload.primaryGoldenBySig[sig] = goldenEntry
                    } else if payload.backupGoldenBySig[sig] == nil || payload.backupGoldenBySig[sig]?.isCoolingDown == true {
                        payload.backupGoldenBySig[sig] = goldenEntry
                    }
                } else {
                    payload.primaryGoldenBySig[sig] = goldenEntry
                }

            case .backup:
                payload.backupGoldenBySig[sig] = goldenEntry
            }

            persistUnlocked(payload)
        }

        func markIdentityAppleVerified(
            slot: DoctorGoldenSlot,
            identifier: UUID,
            adiBlob: Data?,
            clientInfo: String?,
            serverAddress: String
        ) {
            if let adiBlob {
                storeProvisionedIdentity(
                    slot: slot,
                    identifier: identifier,
                    adiBlob: adiBlob,
                    clientInfo: clientInfo,
                    serverAddress: serverAddress,
                    appleVerified: true
                )
                return
            }

            let serverKey = SystemDiagnosticEngine.normalizedServerKey(serverAddress)
            let now = Date()
            let idLower = identifier.uuidString.lowercased()

            lock.lock()
            defer { lock.unlock() }
            var payload = loadUnlocked()
            let sig = Self.normalizeSig(clientInfo ?? payload.clientInfoByServer[serverKey])

            if !serverKey.isEmpty, var rec = payload.perServerRecords[serverKey] {
                rec.lastAppleVerifiedAt = now
                rec.cooldownUntil = nil
                payload.perServerRecords[serverKey] = rec
            }
            if var p = payload.primaryGoldenBySig[sig], p.identifier.lowercased() == idLower {
                p.lastAppleVerifiedAt = now
                p.cooldownUntil = nil
                payload.primaryGoldenBySig[sig] = p
            }
            if var b = payload.backupGoldenBySig[sig], b.identifier.lowercased() == idLower {
                b.lastAppleVerifiedAt = now
                b.cooldownUntil = nil
                payload.backupGoldenBySig[sig] = b
            }
            persistUnlocked(payload)
        }

        func markSlotAndIdentityCooldown(
            slot: DoctorGoldenSlot,
            identifier: UUID?,
            clientInfo: String?,
            serverAddress: String?,
            durationSeconds: TimeInterval = 1800
        ) {
            let until = Date().addingTimeInterval(min(max(60, durationSeconds), 2700))
            let serverKey = serverAddress.map { SystemDiagnosticEngine.normalizedServerKey($0) } ?? ""
            let idLower = identifier?.uuidString.lowercased()

            lock.lock()
            defer { lock.unlock() }
            var payload = loadUnlocked()
            let sig = Self.normalizeSig(clientInfo ?? payload.clientInfoByServer[serverKey])

            switch slot {
            case .primary:
                if var target = payload.primaryGoldenBySig[sig],
                   idLower == nil || target.identifier.lowercased() == idLower {
                    target.cooldownUntil = until
                    payload.primaryGoldenBySig[sig] = target
                }
            case .backup:
                if var target = payload.backupGoldenBySig[sig],
                   idLower == nil || target.identifier.lowercased() == idLower {
                    target.cooldownUntil = until
                    payload.backupGoldenBySig[sig] = target
                }
            }

            if let idLower {
                for (k, var rec) in payload.perServerRecords where rec.identifier.lowercased() == idLower {
                    rec.cooldownUntil = until
                    payload.perServerRecords[k] = rec
                }
            } else if !serverKey.isEmpty, var rec = payload.perServerRecords[serverKey] {
                rec.cooldownUntil = until
                payload.perServerRecords[serverKey] = rec
            }

            persistUnlocked(payload)
        }
    }

    private struct DoctorFetchedAnisetteBundle: @unchecked Sendable {
        let data: ALTAnisetteData
        let identifier: UUID
        let effectiveAdiBlob: Data?
        let slot: DoctorGoldenSlot
        let clientInfo: String?
        let serverURL: URL
        let isFreshProvision: Bool
    }

    private struct WarmV3Candidate: Sendable {
        let item: AnisetteServerItem
        let url: URL
        let pingMs: Int
        let clientInfo: String
    }

    private actor WarmParallelV3Scout {
        private var readyWinners: [WarmV3Candidate] = []
        private var seenKeys = Set<String>()
        private var completedCount = 0
        private let totalCount: Int
        private let targetFastCount: Int
        private var isFinished = false
        private var lastFailureReason: String = "Không phản hồi chuẩn V3"
        private var reachedAnyHTTP = false
        private var waiters: [CheckedContinuation<Void, Never>] = []
        private var workerTask: Task<Void, Never>?

        init(totalCount: Int, targetFastCount: Int) {
            self.totalCount = totalCount
            self.targetFastCount = max(1, min(targetFastCount, max(1, totalCount)))
        }

        func start(
            rankedCandidates: [AnisetteServerItem],
            probeHeaders: [String: String],
            enableBounceGuardOnFirstTier: Bool
        ) {
            guard workerTask == nil else { return }
            let targetLimit = self.targetFastCount
            workerTask = Task.detached(priority: .userInitiated) { [weak self] in
                guard let self else { return }
                guard !rankedCandidates.isEmpty else {
                    await self.markFinished()
                    return
                }

                await withTaskGroup(of: (AnisetteServerItem, URL?, DiagnosticV3ProbeStatus).self) { group in
                    for (idx, item) in rankedCandidates.enumerated() {
                        let tierDelayNs: UInt64 = {
                            if idx < 4 { return 0 }
                            if idx < 8 { return 350_000_000 }
                            return 900_000_000
                        }()

                        group.addTask {
                            if tierDelayNs > 0 {
                                do {
                                    try await Task.sleep(nanoseconds: tierDelayNs)
                                } catch {
                                    return (item, nil, .invalidOrDown(reason: "Đã dừng kiểm tra"))
                                }
                            }
                            if Task.isCancelled {
                                return (item, nil, .invalidOrDown(reason: "Đã dừng kiểm tra"))
                            }
                            let trimmed = item.address.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard let url = URL(string: trimmed) else {
                                return (item, nil, .invalidOrDown(reason: "URL không hợp lệ"))
                            }
                            let status = await SystemDiagnosticEngine.probeAnisetteV3ClientInfo(
                                baseURL: url,
                                headers: probeHeaders,
                                timeout: 2.2,
                                enableBounceGuard: enableBounceGuardOnFirstTier && idx < 4
                            )
                            return (item, url, status)
                        }
                    }

                    for await (item, maybeURL, status) in group {
                        if Task.isCancelled {
                            group.cancelAll()
                            break
                        }
                        let shouldCutEarly = await self.recordProbeResult(item: item, url: maybeURL, status: status, cutLimit: targetLimit)
                        if shouldCutEarly {
                            group.cancelAll()
                            break
                        }
                    }
                }

                await self.markFinished()
            }
        }

        private func recordProbeResult(
            item: AnisetteServerItem,
            url: URL?,
            status: DiagnosticV3ProbeStatus,
            cutLimit: Int
        ) -> Bool {
            completedCount += 1
            let key = SystemDiagnosticEngine.normalizedServerKey(item.address)

            switch status {
            case .healthyV3(let pingMs, let cInfo, _):
                reachedAnyHTTP = true
                AutoDoctorIsolatedIdentityVault.shared.saveServerClientInfo(cInfo, forServerAddress: item.address)
                if let url, !key.isEmpty, seenKeys.insert(key).inserted {
                    readyWinners.append(WarmV3Candidate(item: item, url: url, pingMs: pingMs, clientInfo: cInfo))
                    readyWinners.sort { $0.pingMs < $1.pingMs }
                }
            case .outdatedV1:
                reachedAnyHTTP = true
                lastFailureReason = "Máy chủ dùng chuẩn V1 cũ"
            case .clockSkewed(let skew):
                reachedAnyHTTP = true
                lastFailureReason = "Lệch múi giờ \(skew)s"
            case .invalidOrDown(let reason):
                if reason != "Đã dừng kiểm tra" {
                    lastFailureReason = reason
                }
            }

            if readyWinners.count >= cutLimit || completedCount >= totalCount {
                resumeAllWaiters()
            }
            return readyWinners.count >= cutLimit
        }

        private func markFinished() {
            isFinished = true
            resumeAllWaiters()
        }

        private func resumeAllWaiters() {
            let pending = waiters
            waiters.removeAll()
            for w in pending {
                w.resume()
            }
        }

        func waitUntilReadyOrFinished(maxWaitSeconds: TimeInterval) async -> (winners: [WarmV3Candidate], lastReason: String, anyHTTP: Bool) {
            if !isFinished && readyWinners.count < targetFastCount && maxWaitSeconds > 0.05 {
                let gateTask = Task<Void, Never> { [weak self] in
                    try? await Task.sleep(nanoseconds: UInt64(maxWaitSeconds * 1_000_000_000))
                    await self?.resumeAllWaiters()
                }
                defer { gateTask.cancel() }

                await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
                    if self.isFinished || self.readyWinners.count >= self.targetFastCount {
                        cont.resume()
                    } else {
                        self.waiters.append(cont)
                    }
                }
            }
            return (readyWinners, lastFailureReason, reachedAnyHTTP)
        }

        func cancel() {
            isFinished = true
            workerTask?.cancel()
            workerTask = nil
            resumeAllWaiters()
        }
    }

    @MainActor
    private final class ScanSessionContext {
        let isBackgroundCheck: Bool
        var auth: PreparedAppleAuthContext
        var didRefreshExpiredSessionOnce: Bool = false
        var standbyWarmCandidates: [WarmV3Candidate] = []
        let fetcher: @MainActor (URL, DoctorGoldenSlot, String?, Bool) async throws -> DoctorFetchedAnisetteBundle

        init(
            isBackgroundCheck: Bool,
            auth: PreparedAppleAuthContext,
            fetcher: @escaping @MainActor (URL, DoctorGoldenSlot, String?, Bool) async throws -> DoctorFetchedAnisetteBundle
        ) {
            self.isBackgroundCheck = isBackgroundCheck
            self.auth = auth
            self.fetcher = fetcher
        }
    }

    private enum SingleServerCheckOutcome: Sendable {
        case healthy(pingMs: Int, totalMs: Int, testedAppName: String)
        case appleAccountError(pingMs: Int, detail: String)
        case identityRejected(pingMs: Int, detail: String, rejectedIdentifier: UUID?)
        case deadServer(detail: String)
        case fakeOrRejectedServer(pingMs: Int, detail: String)
    }

    private static let diagnosticHealthStorageKey = "SideStore.AutoDoctor.AnisetteV3HealthRecords.v1"

    private init() {}

    private func isShortcutOrCellularAutomationBusy() -> Bool
    {
        let ud = UserDefaults.standard
        let shortcutPhaseKeys = [
            "SideStore.TwoStageShortcut.PendingStage2",
            "SideStore.CellularRefresh.IsRunning",
            "SideStore.ShortcutAutomation.Active",
            "com.sidestore.cellularRefresh.inProgress"
        ]
        for key in shortcutPhaseKeys where ud.bool(forKey: key) {
            return true
        }
        return false
    }

    private func hasActiveAppRefreshOrInstall(includeStoreApps: Bool = true) -> Bool
    {
        if isShortcutOrCellularAutomationBusy() {
            return true
        }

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

    func switchActiveAnisetteServer(to server: VerifiedAnisetteServerInfo, previousServerName: String? = nil)
    {
        let cleanedAddress = server.address.trimmingCharacters(in: .whitespacesAndNewlines)
        let ud = UserDefaults.standard

        let oldRawAddress: String = {
            if ud.textServer, let t = ud.textInputAnisetteURL?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty {
                return t
            }
            if let c = ud.customAnisetteURL?.trimmingCharacters(in: .whitespacesAndNewlines), !c.isEmpty {
                return c
            }
            return ud.menuAnisetteURL.trimmingCharacters(in: .whitespacesAndNewlines)
        }()
        let didActuallyChange = Self.normalizedServerKey(oldRawAddress) != Self.normalizedServerKey(cleanedAddress)

        ud.useOnDeviceAnisette = false
        ud.textServer = false
        ud.customAnisetteURL = nil
        ud.menuAnisetteURL = cleanedAddress
        ud.synchronize()

        recordDiagnosticServerSuccess(
            address: cleanedAddress,
            pingMs: server.pingMs,
            appleApproved: true
        )

        SideSign.AnisetteDataManager.shared.clearCache()
        NotificationCenter.default.post(
            name: .anisetteActiveServerDidChange,
            object: nil,
            userInfo: ["address": cleanedAddress, "name": server.name]
        )
        debugLog("[AutoDoctor] Switched active primary Anisette server to: \(server.name) (\(cleanedAddress))")

        if didActuallyChange || previousServerName != nil {
            AnisetteServerSwitchToastBanner.shared.show(
                newServer: server,
                previousServerName: previousServerName,
                duration: 4.0
            )
        }
    }

    private func loadPreparedAppleAuthContext(xcodeVersion: String) async -> PreparedAppleAuthContext?
    {
        guard !Task.isCancelled,
              let adsid = AuthManager.shared.adsid, !adsid.isEmpty,
              let xcodeToken = AuthManager.shared.xcodeToken, !xcodeToken.isEmpty,
              let team = try? await AuthManager.shared.getAuthenticatedTeam() else {
            return nil
        }
        let cands = self.loadInstalledAppCandidates(preferredTeamID: team.identifier)
        return PreparedAppleAuthContext(
            adsid: adsid,
            xcodeToken: xcodeToken,
            team: team,
            xcodeVersion: xcodeVersion,
            candidates: cands
        )
    }

    private func refreshAppleSessionIfTokenExpired(
        in sessionContext: ScanSessionContext,
        initialBundle: DoctorFetchedAnisetteBundle
    ) async -> Bool
    {
        guard !sessionContext.didRefreshExpiredSessionOnce else { return false }
        sessionContext.didRefreshExpiredSessionOnce = true

        guard !Task.isCancelled else { return false }
        if sessionContext.isBackgroundCheck && self.hasActiveAppRefreshOrInstall(includeStoreApps: false) {
            return false
        }

        let previousToken = sessionContext.auth.xcodeToken

        if let latestAdsid = AuthManager.shared.adsid, !latestAdsid.isEmpty,
           let latestToken = AuthManager.shared.xcodeToken, !latestToken.isEmpty,
           latestToken != previousToken {
            let refreshedTeam = (try? await AuthManager.shared.getAuthenticatedTeam()) ?? sessionContext.auth.team
            sessionContext.auth = PreparedAppleAuthContext(
                adsid: latestAdsid,
                xcodeToken: latestToken,
                team: refreshedTeam,
                xcodeVersion: sessionContext.auth.xcodeVersion,
                candidates: sessionContext.auth.candidates
            )
            return true
        }

        guard let appleID = AuthManager.shared.currentAppleID?.trimmingCharacters(in: .whitespacesAndNewlines),
              !appleID.isEmpty,
              let password = AuthManager.shared.password,
              !password.isEmpty else {
            debugLog("[AutoDoctor] Silent SRP session renewal skipped: No stored Apple ID / password available.")
            return false
        }

        let xcodeVersion = sessionContext.auth.xcodeVersion
        var currentBundle: DoctorFetchedAnisetteBundle? = initialBundle
        var triedServerKeys = Set<String>([Self.normalizedServerKey(initialBundle.serverURL.absoluteString)])
        let maxSRPAttempts = UserDefaults.standard.disableAnisetteRotation ? 1 : 3

        for srpAttempt in 0..<maxSRPAttempts {
            guard !Task.isCancelled else { return false }
            if sessionContext.isBackgroundCheck && self.hasActiveAppRefreshOrInstall(includeStoreApps: false) {
                return false
            }
            guard let activeBundle = currentBundle else { break }

            do {
                let (_, renewedSession) = try await runMainActorWithTimeout(seconds: 11.5) {
                    try await AuthManager.shared.signIn(
                        appleID: appleID,
                        password: password,
                        anisetteData: activeBundle.data,
                        xcodeVersion: xcodeVersion,
                        verificationHandler: nil
                    )
                }

                let freshDSID = renewedSession.dsid.isEmpty ? (AuthManager.shared.adsid ?? sessionContext.auth.adsid) : renewedSession.dsid
                let freshToken = renewedSession.authToken.isEmpty ? (AuthManager.shared.xcodeToken ?? "") : renewedSession.authToken
                guard !freshDSID.isEmpty, !freshToken.isEmpty else { return false }

                AuthManager.shared.adsid = freshDSID
                AuthManager.shared.xcodeToken = freshToken

                AutoDoctorIsolatedIdentityVault.shared.markIdentityAppleVerified(
                    slot: activeBundle.slot,
                    identifier: activeBundle.identifier,
                    adiBlob: activeBundle.effectiveAdiBlob,
                    clientInfo: activeBundle.clientInfo,
                    serverAddress: activeBundle.serverURL.absoluteString
                )

                let refreshedTeam = (try? await AuthManager.shared.getAuthenticatedTeam()) ?? sessionContext.auth.team
                sessionContext.auth = PreparedAppleAuthContext(
                    adsid: freshDSID,
                    xcodeToken: freshToken,
                    team: refreshedTeam,
                    xcodeVersion: xcodeVersion,
                    candidates: sessionContext.auth.candidates
                )
                debugLog("[AutoDoctor] Silently renewed expired Apple API session via real SRP sign-in (attempt #\(srpAttempt + 1)).")
                return true
            } catch {
                if Task.isCancelled { return false }
                let nsErr = error as NSError
                let isTimeout = (error is ServerCheckTimeoutError) || (nsErr.domain == NSURLErrorDomain && nsErr.code == NSURLErrorTimedOut)
                let isAnisetteRejected = Self.isAnisetteIdentityRejectionError(error)

                debugLog("[AutoDoctor] Silent SRP Apple session renewal attempt #\(srpAttempt + 1) failed: \(Self.conciseErrorText(error))")

                guard (isAnisetteRejected || isTimeout), srpAttempt + 1 < maxSRPAttempts else {
                    break
                }

                if isAnisetteRejected {
                    AutoDoctorIsolatedIdentityVault.shared.markSlotAndIdentityCooldown(
                        slot: activeBundle.slot,
                        identifier: activeBundle.identifier,
                        clientInfo: activeBundle.clientInfo,
                        serverAddress: activeBundle.serverURL.absoluteString,
                        durationSeconds: 1800
                    )
                }

                let nextSlot: DoctorGoldenSlot = (srpAttempt == 0 && AutoDoctorIsolatedIdentityVault.shared.hasDistinctBackupKey(clientInfo: activeBundle.clientInfo))
                    ? .backup
                    : .primary
                let shouldForceFresh = isAnisetteRejected && (nextSlot == .primary || srpAttempt >= 1)

                var nextFetched: DoctorFetchedAnisetteBundle? = nil
                if let warmAlt = sessionContext.standbyWarmCandidates.first(where: {
                    !triedServerKeys.contains(Self.normalizedServerKey($0.url.absoluteString))
                }) {
                    triedServerKeys.insert(Self.normalizedServerKey(warmAlt.url.absoluteString))
                    nextFetched = try? await withSerializedAnisetteFetch {
                        try await self.runMainActorWithTimeout(seconds: 4.5) {
                            try await sessionContext.fetcher(warmAlt.url, nextSlot, warmAlt.clientInfo, shouldForceFresh)
                        }
                    }
                }

                if nextFetched == nil {
                    nextFetched = try? await withSerializedAnisetteFetch {
                        try await self.runMainActorWithTimeout(seconds: 4.8) {
                            try await sessionContext.fetcher(activeBundle.serverURL, nextSlot, activeBundle.clientInfo, true)
                        }
                    }
                }

                currentBundle = nextFetched
            }
        }

        return false
    }

    func runBackgroundStartupCheckIfNeeded(on tabBarController: TabBarController)
    {
        cancelBackgroundStartupCheck()
        let taskID = UUID()
        backgroundStartupTaskID = taskID

        backgroundStartupTask = Task { @MainActor [weak self, weak tabBarController] in
            guard let self else { return }

            try? await Task.sleep(nanoseconds: 300_000_000)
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

            guard let adsid = AuthManager.shared.adsid, !adsid.isEmpty,
                  let xcodeToken = AuthManager.shared.xcodeToken, !xcodeToken.isEmpty else {
                debugLog("[AutoDoctor] Apple ID not signed in. Stopping startup Anisette check.")
                self.backgroundStartupTask = nil
                self.backgroundStartupTaskID = nil
                return
            }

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
                applyBounceGuard: false,
                onProgress: { _ in },
                onLiveSummaryUpdate: nil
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
                debugLog("[AutoDoctor] Anisette server is healthy or silently auto-switched to a working V3 server. Staying silent.")
                if let diagVC = tabBarController.selectedViewController as? SystemDiagnosticViewController {
                    diagVC.applyExternalReportIfAvailable()
                } else if let nav = tabBarController.selectedViewController as? UINavigationController,
                          let diagVC = nav.visibleViewController as? SystemDiagnosticViewController {
                    diagVC.applyExternalReportIfAvailable()
                }
                return
            }

            debugLog("[AutoDoctor] All Anisette servers failed or Apple ID requires attention. Presenting startup alert...")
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

        var didJustRecoverCellular = false
        if didToggleOffCellularInStep2 {
            setStep(2, .running("Đang gọi Phím tắt BẬT LẠI 4G để kiểm tra Máy chủ Anisette..."))
            _ = await CellularRefreshManager.shared.turnOnDataIfNeeded(addOnDelay: 1.2)
            didToggleOffCellularInStep2 = false
            didJustRecoverCellular = true
            try? await Task.sleep(nanoseconds: 550_000_000)
        }

        let anisetteResult = await verifyAndScanAnisetteServers(
            scanAlternativesIfCurrentFails: scanAlternativeServersOnFailure,
            applyBounceGuard: didJustRecoverCellular || !isWifi,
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

    private func resolveCurrentAnisetteServer(cachedItems: [AnisetteServerItem]) -> (name: String, url: URL)?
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


    private nonisolated static func normalizedServerKey(_ raw: String) -> String
    {
        return raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            .lowercased()
    }

    private func loadDiagnosticHealthRecords() -> [String: DiagnosticServerHealthRecord]
    {
        guard let data = UserDefaults.standard.data(forKey: Self.diagnosticHealthStorageKey),
              let decoded = try? JSONDecoder().decode([String: DiagnosticServerHealthRecord].self, from: data) else {
            return [:]
        }
        return decoded
    }

    private func saveDiagnosticHealthRecords(_ records: [String: DiagnosticServerHealthRecord])
    {
        if let encoded = try? JSONEncoder().encode(records) {
            UserDefaults.standard.set(encoded, forKey: Self.diagnosticHealthStorageKey)
        }
    }

    private func recordDiagnosticServerSuccess(address: String, pingMs: Int, appleApproved: Bool)
    {
        let key = Self.normalizedServerKey(address)
        guard !key.isEmpty else { return }
        var records = loadDiagnosticHealthRecords()
        let clampedPing = Double(max(1, min(pingMs, 5000)))
        var rec = records[key] ?? DiagnosticServerHealthRecord(
            ewmaPingMs: clampedPing,
            healthScore: 70.0,
            isLegacyV1: false,
            lastUpdated: Date().timeIntervalSince1970
        )
        rec.ewmaPingMs = (rec.ewmaPingMs * 0.65) + (clampedPing * 0.35)
        rec.healthScore = min(100.0, rec.healthScore + (appleApproved ? 18.0 : 8.0))
        rec.isLegacyV1 = false
        rec.lastUpdated = Date().timeIntervalSince1970
        records[key] = rec
        saveDiagnosticHealthRecords(records)
    }

    private func recordDiagnosticServerFailure(address: String, isLegacyV1: Bool)
    {
        let key = Self.normalizedServerKey(address)
        guard !key.isEmpty else { return }
        var records = loadDiagnosticHealthRecords()
        var rec = records[key] ?? DiagnosticServerHealthRecord(
            ewmaPingMs: 950.0,
            healthScore: 55.0,
            isLegacyV1: isLegacyV1,
            lastUpdated: Date().timeIntervalSince1970
        )
        rec.healthScore = max(5.0, rec.healthScore - (isLegacyV1 ? 28.0 : 14.0))
        if isLegacyV1 {
            rec.isLegacyV1 = true
        }
        rec.lastUpdated = Date().timeIntervalSince1970
        records[key] = rec
        saveDiagnosticHealthRecords(records)
    }

    private func rankCandidateServersForHedgedRace(_ items: [AnisetteServerItem]) -> [AnisetteServerItem]
    {
        let records = loadDiagnosticHealthRecords()
        let preferredNewKey = Self.normalizedServerKey("https://new.ani.sidestore.io")
        let defaultOfficialKey = Self.normalizedServerKey(AppConstants.Anisette.Servers.defaultServerURL)

        return items.enumerated().sorted { lhs, rhs in
            let lhsKey = Self.normalizedServerKey(lhs.element.address)
            let rhsKey = Self.normalizedServerKey(rhs.element.address)
            let lhsRec = records[lhsKey]
            let rhsRec = records[rhsKey]

            let lhsV1 = lhsRec?.isLegacyV1 ?? false
            let rhsV1 = rhsRec?.isLegacyV1 ?? false
            if lhsV1 != rhsV1 {
                return !lhsV1
            }

            func compositeRank(key: String, rec: DiagnosticServerHealthRecord?, originalIndex: Int) -> Double {
                if let rec {
                    let latencyBonus = max(0.0, (1200.0 - min(rec.ewmaPingMs, 1200.0)) / 24.0)
                    return rec.healthScore + latencyBonus
                }
                if key == preferredNewKey { return 88.0 }
                if key == defaultOfficialKey { return 84.0 }
                return max(45.0, 74.0 - Double(originalIndex) * 1.5)
            }

            let lhsRank = compositeRank(key: lhsKey, rec: lhsRec, originalIndex: lhs.offset)
            let rhsRank = compositeRank(key: rhsKey, rec: rhsRec, originalIndex: rhs.offset)
            if abs(lhsRank - rhsRank) > 0.5 {
                return lhsRank > rhsRank
            }
            return lhs.offset < rhs.offset
        }.map { $0.element }
    }

    private nonisolated static func makeV3ClientInfoURL(from baseURL: URL) -> URL?
    {
        var raw = baseURL.absoluteString.trimmingCharacters(in: .whitespacesAndNewlines)
        while raw.hasSuffix("/") {
            raw.removeLast()
        }
        guard !raw.isEmpty else { return nil }
        if raw.lowercased().hasSuffix("/v3/client_info") {
            return URL(string: raw)
        }
        return URL(string: "\(raw)/v3/client_info")
    }

    private nonisolated static func parseHTTPDateHeader(_ rawDate: String?) -> Date?
    {
        guard let rawDate = rawDate?.trimmingCharacters(in: .whitespacesAndNewlines), !rawDate.isEmpty else {
            return nil
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        let formats = [
            "EEE, dd MMM yyyy HH:mm:ss zzz",
            "EEEE, dd-MMM-yy HH:mm:ss zzz",
            "EEE MMM d HH:mm:ss yyyy"
        ]
        for fmt in formats {
            formatter.dateFormat = fmt
            if let parsed = formatter.date(from: rawDate) {
                return parsed
            }
        }
        return nil
    }

    private nonisolated static func probeAnisetteV3ClientInfo(
        baseURL: URL,
        headers: [String: String],
        timeout: TimeInterval = 2.1,
        enableBounceGuard: Bool = false
    ) async -> DiagnosticV3ProbeStatus
    {
        guard let clientInfoURL = makeV3ClientInfoURL(from: baseURL) else {
            return .invalidOrDown(reason: "URL không hợp lệ")
        }

        func singleAttempt() async -> (status: DiagnosticV3ProbeStatus, elapsedMs: Int, isFastNetworkGlitch: Bool) {
            var request = URLRequest(url: clientInfoURL)
            request.httpMethod = "GET"
            request.timeoutInterval = timeout
            request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
            for (k, v) in headers {
                request.setValue(v, forHTTPHeaderField: k)
            }

            let start = Date()
            do {
                let (data, response) = try await DiagnosticNetworkProbe.session.data(for: request)
                let elapsedMs = max(1, Int(Date().timeIntervalSince(start) * 1000))
                guard let http = response as? HTTPURLResponse else {
                    return (.invalidOrDown(reason: "Phản hồi không hợp lệ"), elapsedMs, false)
                }

                let code = http.statusCode
                if code == 404 || code == 405 || code == 501 {
                    return (.outdatedV1, elapsedMs, false)
                }
                guard (200...299).contains(code) else {
                    return (.invalidOrDown(reason: "Lỗi HTTP \(code)"), elapsedMs, false)
                }

                if let dateHeader = http.value(forHTTPHeaderField: "Date"),
                   let serverDate = parseHTTPDateHeader(dateHeader) {
                    let skew = Int(abs(serverDate.timeIntervalSinceNow))
                    if skew > 120 {
                        return (.clockSkewed(skewSeconds: skew), elapsedMs, false)
                    }
                }

                guard !data.isEmpty,
                      let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                    return (.invalidOrDown(reason: "JSON /v3/client_info rỗng hoặc hỏng"), elapsedMs, false)
                }

                let clientInfo = (json["client_info"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                let userAgent = (json["user_agent"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                if clientInfo.isEmpty && userAgent.isEmpty {
                    if json["X-Apple-I-MD"] != nil || json["X-Apple-I-MD-M"] != nil {
                        return (.outdatedV1, elapsedMs, false)
                    }
                    return (.invalidOrDown(reason: "Thiếu trường chuẩn V3 client_info"), elapsedMs, false)
                }

                let resolvedClientInfo = clientInfo.isEmpty ? AppConstants.Anisette.defaultClientInfo : clientInfo
                let resolvedUserAgent = userAgent.isEmpty ? AppConstants.Anisette.defaultUserAgent : userAgent
                return (.healthyV3(pingMs: elapsedMs, clientInfo: resolvedClientInfo, userAgent: resolvedUserAgent), elapsedMs, false)
            } catch {
                let elapsedMs = max(1, Int(Date().timeIntervalSince(start) * 1000))
                let nsErr = error as NSError
                if error is CancellationError || (nsErr.domain == NSURLErrorDomain && nsErr.code == NSURLErrorCancelled) {
                    return (.invalidOrDown(reason: "Đã dừng kiểm tra"), elapsedMs, false)
                }
                let fastGlitchCodes: Set<Int> = [
                    NSURLErrorNotConnectedToInternet,
                    NSURLErrorCannotFindHost,
                    NSURLErrorDNSLookupFailed,
                    NSURLErrorNetworkConnectionLost,
                    NSURLErrorCannotConnectToHost
                ]
                let isFastGlitch = (elapsedMs < 350) &&
                    (nsErr.domain == NSURLErrorDomain) &&
                    fastGlitchCodes.contains(nsErr.code)
                return (.invalidOrDown(reason: conciseErrorText(error)), elapsedMs, isFastGlitch)
            }
        }

        let first = await singleAttempt()
        if enableBounceGuard, first.isFastNetworkGlitch, !Task.isCancelled {
            try? await Task.sleep(nanoseconds: 450_000_000)
            if !Task.isCancelled {
                return (await singleAttempt()).status
            }
        }
        return first.status
    }

    private nonisolated static func isSessionTokenExpiredError(_ error: Error) -> Bool
    {
        let nsErr = error as NSError
        let code = nsErr.code
        if code == 1100 || code == -22406 {
            return true
        }
        let combined = "\(nsErr.localizedDescription) \(String(describing: error))".lowercased()
        return combined.contains("session has expired")
            || combined.contains("session expired")
            || combined.contains("invalidsession")
            || combined.contains("invalid session")
            || combined.contains("please log in")
            || combined.contains("please sign in")
            || combined.contains("sign in again")
            || combined.contains("phiên đăng nhập")
            || (combined.contains("phiên") && combined.contains("hết hạn"))
    }

    private nonisolated static func isAdiNotProvisionedError(_ error: Error) -> Bool
    {
        let lower = "\(error.localizedDescription) \(String(describing: error))".lowercased()
        return lower.contains("-45061")
            || lower.contains("not provisioned")
            || lower.contains("adiexception")
            || lower.contains("provision.adi")
    }

    private nonisolated static func isAnisetteIdentityRejectionError(_ error: Error) -> Bool
    {
        let nsErr = error as NSError
        let rejectionCodes: Set<Int> = [-22410, -22411, -36607, -29004, -45061]
        if rejectionCodes.contains(nsErr.code) {
            return true
        }
        let desc = nsErr.localizedDescription.lowercased()
        return desc.contains("-29004") ||
               desc.contains("-45061") ||
               desc.contains("-22411") ||
               desc.contains("-36607") ||
               desc.contains("anisette")
    }

    private nonisolated static func isAppleAccountSpecificError(_ error: Error) -> Bool
    {
        if isAnisetteIdentityRejectionError(error) {
            return false
        }

        let nsErr = error as NSError
        let code = nsErr.code
        let desc = nsErr.localizedDescription.lowercased()

        let accountCodes: Set<Int> = [-22406, -22421, -20101, -20209, 1100, 7460, 9129]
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
            "update your account"
        ]
        return accountKeywords.contains { desc.contains($0) }
    }

    private nonisolated static func isValidAnisettePayload(_ data: ALTAnisetteData) -> Bool
    {
        let otp = data.oneTimePassword.trimmingCharacters(in: .whitespacesAndNewlines)
        let mid = data.machineID.trimmingCharacters(in: .whitespacesAndNewlines)
        return !otp.isEmpty && !mid.isEmpty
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

    private static func resolveMatchedAppDisplayName(
        portalAppIDs: [ALTAppID],
        teamIdentifier: String,
        candidates: [InstalledAppCandidate]
    ) -> String {
        let teamSuffix = ".\(teamIdentifier)"

        for cand in candidates {
            let resigned = cand.resignedBundleIdentifier
            let resignedWithTeam = resigned.lowercased().hasSuffix(teamSuffix.lowercased())
                ? resigned
                : (resigned.isEmpty ? "" : "\(resigned)\(teamSuffix)")
            let origWithTeam = "\(cand.bundleIdentifier)\(teamSuffix)"

            if portalAppIDs.contains(where: {
                (!resigned.isEmpty && $0.bundleIdentifier.caseInsensitiveCompare(resigned) == .orderedSame) ||
                (!resignedWithTeam.isEmpty && $0.bundleIdentifier.caseInsensitiveCompare(resignedWithTeam) == .orderedSame) ||
                $0.bundleIdentifier.caseInsensitiveCompare(origWithTeam) == .orderedSame
            }) {
                return cand.name
            }
        }

        if let firstPortalID = portalAppIDs.first {
            return firstPortalID.name
        }
        return candidates.first?.name ?? "Apple Developer"
    }

    private func evaluateReachableRemoteServer(
        url: URL,
        sessionContext: ScanSessionContext,
        preferredSlot: DoctorGoldenSlot = .primary,
        detectedClientInfo: String? = nil,
        forceFreshIdentityProvision: Bool = false,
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

        let fetchedBundle: DoctorFetchedAnisetteBundle
        do {
            fetchedBundle = try await withSerializedAnisetteFetch {
                do {
                    return try await self.runMainActorWithTimeout(seconds: anisetteTimeout) {
                        try await fetcher(url, preferredSlot, detectedClientInfo, forceFreshIdentityProvision)
                    }
                } catch {
                    if !forceFreshIdentityProvision && Self.isAdiNotProvisionedError(error) && !Task.isCancelled {
                        return try await self.runMainActorWithTimeout(seconds: max(4.5, anisetteTimeout)) {
                            try await fetcher(url, preferredSlot, detectedClientInfo, true)
                        }
                    }
                    throw error
                }
            }
        } catch is CancellationError {
            return .deadServer(detail: "Đã dừng kiểm tra")
        } catch {
            return .deadServer(detail: "Không cấp được mã bảo mật (\(Self.conciseErrorText(error)))")
        }

        let anisetteData = fetchedBundle.data
        guard Self.isValidAnisettePayload(anisetteData) else {
            return .fakeOrRejectedServer(pingMs: probeElapsedMs ?? 999, detail: "Máy chủ trả về OTP / MachineID rỗng")
        }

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
        if sessionContext.isBackgroundCheck && self.hasActiveAppRefreshOrInstall(includeStoreApps: false) {
            self.cancelBackgroundStartupCheck()
            return .deadServer(detail: "Đã dừng kiểm tra")
        }

        func attemptPortalFetchAppIDs() async throws -> [ALTAppID] {
            let currentAuth = sessionContext.auth
            let testSession = ALTAppleAPISession(
                dsid: currentAuth.adsid,
                authToken: currentAuth.xcodeToken,
                anisetteData: anisetteData,
                xcodeVersion: currentAuth.xcodeVersion
            )
            return try await runMainActorWithTimeout(seconds: appleVerifyTimeout) {
                try await ALTAppleAPI.shared.fetchAppIDs(for: currentAuth.team, session: testSession)
            }
        }

        do {
            let portalAppIDs: [ALTAppID]
            do {
                portalAppIDs = try await attemptPortalFetchAppIDs()
            } catch {
                if Self.isSessionTokenExpiredError(error),
                   await self.refreshAppleSessionIfTokenExpired(in: sessionContext, initialBundle: fetchedBundle) {
                    portalAppIDs = try await attemptPortalFetchAppIDs()
                } else {
                    throw error
                }
            }

            AutoDoctorIsolatedIdentityVault.shared.markIdentityAppleVerified(
                slot: fetchedBundle.slot,
                identifier: fetchedBundle.identifier,
                adiBlob: fetchedBundle.effectiveAdiBlob,
                clientInfo: fetchedBundle.clientInfo,
                serverAddress: url.absoluteString
            )

            let auth = sessionContext.auth
            let matchedDisplayName = Self.resolveMatchedAppDisplayName(
                portalAppIDs: portalAppIDs,
                teamIdentifier: auth.team.identifier,
                candidates: auth.candidates
            )
            let verifyElapsedMs = max(1, Int(Date().timeIntervalSince(overallStart) * 1000)) + (probeElapsedMs ?? 0)
            let totalMs = max(pingMs, verifyElapsedMs)
            return .healthy(pingMs: pingMs, totalMs: totalMs, testedAppName: matchedDisplayName)
        } catch is CancellationError {
            return .deadServer(detail: "Đã dừng kiểm tra")
        } catch is ServerCheckTimeoutError {
            return .fakeOrRejectedServer(pingMs: pingMs, detail: "Quá thời gian xác thực với Apple")
        } catch {
            let errDetail = Self.conciseErrorText(error)
            if Self.isAnisetteIdentityRejectionError(error) {
                return .identityRejected(pingMs: pingMs, detail: errDetail, rejectedIdentifier: fetchedBundle.identifier)
            }
            if Self.isAppleAccountSpecificError(error) {
                return .appleAccountError(pingMs: pingMs, detail: errDetail)
            }
            return .fakeOrRejectedServer(pingMs: pingMs, detail: errDetail)
        }
    }

    private func verifyAndScanAnisetteServers(
        isBackgroundCheck: Bool = false,
        scanAlternativesIfCurrentFails: Bool,
        applyBounceGuard: Bool = false,
        onProgress: @escaping (String) -> Void,
        onLiveSummaryUpdate: ((AnisetteScanSummary) -> Void)?
    ) async -> (stepState: DiagnosticCheckState, remediationTip: String?, summary: AnisetteScanSummary)
    {
        if Task.isCancelled {
            return (
                .idle,
                nil,
                .allServersFailed(failedServerLabel: "Đã hủy", totalScannedCount: 0, lastErrorDetail: "Đã dừng kiểm tra")
            )
        }

        if isBackgroundCheck && self.hasActiveAppRefreshOrInstall(includeStoreApps: true) {
            self.cancelBackgroundStartupCheck()
            return (.idle, nil, .skippedNoNetwork)
        }

        let hasInternet = await DiagnosticNetworkProbe.hasActiveInternetConnection()
        guard hasInternet else {
            return (
                .warning("Thiết bị đang Mất mạng hoặc ở Chế độ máy bay — Bỏ qua kiểm tra máy chủ Anisette."),
                nil,
                .skippedNoNetwork
            )
        }

        async let xcodeVersionTask = AnisetteConfigManager.shared.resolvedXcodeVersion()
        async let headersTask = AnisetteConfigManager.shared.makeRequestHeaders()
        async let configTask = AnisetteConfigManager.shared.loadConfig()
        async let localServersTask = AnisetteServersManager.shared.loadLocalServers()

        let (xcodeVersion, headers, anisetteConfig, initialServerItems) = await (
            xcodeVersionTask,
            headersTask,
            configTask,
            localServersTask
        )

        let resolvedUA = anisetteConfig.userAgent.trimmingCharacters(in: .whitespacesAndNewlines)
        let probeHeaders: [String: String] = [
            "Accept": "application/json",
            "User-Agent": resolvedUA.isEmpty ? AppConstants.Anisette.defaultUserAgent : resolvedUA
        ]

        guard let appleAuthContext = await loadPreparedAppleAuthContext(xcodeVersion: xcodeVersion) else {
            return (
                .warning("Chưa đăng nhập Apple ID — Tạm dừng kiểm tra máy chủ Anisette để đảm bảo độ chính xác."),
                "Chưa đăng nhập Apple ID: Hãy đăng nhập tài khoản Apple ID trong tab Cài đặt -> Tài khoản trước khi kiểm tra máy chủ Anisette.",
                .skippedNotSignedIn
            )
        }

        let scanContext = ScanSessionContext(
            isBackgroundCheck: isBackgroundCheck,
            auth: appleAuthContext,
            fetcher: { @MainActor [weak self] url, slot, clientInfoHint, forceFreshIdentity in
                try Task.checkCancellation()
                guard let self else { throw CancellationError() }
                if isBackgroundCheck && self.hasActiveAppRefreshOrInstall(includeStoreApps: true) {
                    self.cancelBackgroundStartupCheck()
                    throw CancellationError()
                }

                let serverAddr = url.absoluteString
                let resolvedIdentity = AutoDoctorIsolatedIdentityVault.shared.resolveIdentity(
                    forServerAddress: serverAddr,
                    clientInfo: clientInfoHint,
                    slot: slot,
                    forceFresh: forceFreshIdentity
                )

                SideSign.AnisetteDataManager.shared.clearCache()
                let (fetchedData, newAdiBlob) = try await SideSign.AnisetteDataManager.shared.fetchAnisetteDataWithFailover(
                    servers: [url],
                    startIndex: 0,
                    identifier: resolvedIdentity.identifier,
                    existingAdiBlob: resolvedIdentity.adiBlob,
                    headers: headers,
                    onError: { _ in
                        return false
                    },
                    onSuccess: { _ in }
                )

                try Task.checkCancellation()
                if isBackgroundCheck && self.hasActiveAppRefreshOrInstall(includeStoreApps: false) {
                    self.cancelBackgroundStartupCheck()
                    throw CancellationError()
                }

                let effectiveBlob = newAdiBlob ?? resolvedIdentity.adiBlob
                if let newlyProvisionedBlob = newAdiBlob {
                    AutoDoctorIsolatedIdentityVault.shared.storeProvisionedIdentity(
                        slot: slot,
                        identifier: resolvedIdentity.identifier,
                        adiBlob: newlyProvisionedBlob,
                        clientInfo: clientInfoHint,
                        serverAddress: serverAddr,
                        appleVerified: false
                    )
                }

                return DoctorFetchedAnisetteBundle(
                    data: fetchedData,
                    identifier: resolvedIdentity.identifier,
                    effectiveAdiBlob: effectiveBlob,
                    slot: slot,
                    clientInfo: clientInfoHint ?? AutoDoctorIsolatedIdentityVault.shared.cachedClientInfo(forServerAddress: serverAddr),
                    serverURL: url,
                    isFreshProvision: resolvedIdentity.isFreshProvision
                )
            }
        )

        if Task.isCancelled {
            return (
                .idle,
                nil,
                .allServersFailed(failedServerLabel: "Đã hủy", totalScannedCount: 0, lastErrorDetail: "Đã dừng kiểm tra")
            )
        }

        let resolvedCurrent = resolveCurrentAnisetteServer(cachedItems: initialServerItems)
        let currentTestedURLKey: String? = resolvedCurrent.map { Self.normalizedServerKey($0.url.absoluteString) }

        var allServerItems = initialServerItems
        if allServerItems.count <= 1 && scanAlternativesIfCurrentFails {
            if let synced = try? await runMainActorWithTimeout(seconds: 1.8, operation: {
                try await AnisetteServersManager.shared.syncWithRemote()
            }), !synced.isEmpty {
                allServerItems = synced
            }
        }

        var seenKeys = Set<String>()
        if let currentTestedURLKey, !currentTestedURLKey.isEmpty {
            seenKeys.insert(currentTestedURLKey)
        }

        var rawCandidates: [AnisetteServerItem] = []
        for item in allServerItems where !item.isHidden {
            let key = Self.normalizedServerKey(item.address)
            guard !key.isEmpty, !seenKeys.contains(key) else { continue }
            seenKeys.insert(key)
            rawCandidates.append(item)
        }

        let builtInFallbacks: [(name: String, address: String)] = [
            ("SideStore (New)", "https://new.ani.sidestore.io"),
            ("SideStore Official", AppConstants.Anisette.Servers.defaultServerURL)
        ]
        for fb in builtInFallbacks {
            let fbKey = Self.normalizedServerKey(fb.address)
            if !fbKey.isEmpty && !seenKeys.contains(fbKey) {
                seenKeys.insert(fbKey)
                rawCandidates.append(AnisetteServerItem(name: fb.name, address: fb.address, isHidden: false))
            }
        }

        let rankedCandidates = rankCandidateServersForHedgedRace(rawCandidates)
        let maxFastV3Winners = min(4, max(1, rankedCandidates.count))
        let warmScout: WarmParallelV3Scout? = (scanAlternativesIfCurrentFails && !rankedCandidates.isEmpty)
            ? WarmParallelV3Scout(totalCount: rankedCandidates.count, targetFastCount: maxFastV3Winners)
            : nil

        if let warmScout {
            await warmScout.start(
                rankedCandidates: rankedCandidates,
                probeHeaders: probeHeaders,
                enableBounceGuardOnFirstTier: applyBounceGuard
            )
        }

        var currentFailedLabel: String = ""
        var currentFailedReason: String = ""
        var currentServerWasReachableV3AndRejectedKey = false

        if let current = resolvedCurrent {
            let currentAddress = current.url.absoluteString
            let hostLabel = "\(current.name) (\(current.url.host ?? currentAddress))"
            onProgress("Đang kiểm tra chuẩn V3 máy chủ [\(current.name)]...")

            let v3Probe = await Self.probeAnisetteV3ClientInfo(
                baseURL: current.url,
                headers: probeHeaders,
                timeout: 2.5,
                enableBounceGuard: applyBounceGuard
            )

            if Task.isCancelled {
                await warmScout?.cancel()
                return (
                    .idle,
                    nil,
                    .allServersFailed(failedServerLabel: current.name, totalScannedCount: 0, lastErrorDetail: "Đã dừng kiểm tra")
                )
            }

            if !(await DiagnosticNetworkProbe.hasActiveInternetConnection()) {
                await warmScout?.cancel()
                return (
                    .warning("Thiết bị vừa mất kết nối mạng — Dừng kiểm tra máy chủ Anisette."),
                    nil,
                    .skippedNoNetwork
                )
            }

            switch v3Probe {
            case .outdatedV1:
                recordDiagnosticServerFailure(address: currentAddress, isLegacyV1: true)
                currentFailedLabel = current.name
                currentFailedReason = "Máy chủ dùng chuẩn V1 cũ (thiếu /v3/client_info)"

            case .clockSkewed(let skewSec):
                recordDiagnosticServerFailure(address: currentAddress, isLegacyV1: false)
                currentFailedLabel = current.name
                currentFailedReason = "Máy chủ bị lệch múi giờ \(skewSec)s (> 120s)"

            case .invalidOrDown(let reason):
                recordDiagnosticServerFailure(address: currentAddress, isLegacyV1: false)
                currentFailedLabel = current.name
                currentFailedReason = "Máy chủ không phản hồi chuẩn V3 (\(reason))"

            case .healthyV3(let v3PingMs, let currentClientInfo, _):
                AutoDoctorIsolatedIdentityVault.shared.saveServerClientInfo(currentClientInfo, forServerAddress: currentAddress)
                if let warmSnap = await warmScout?.waitUntilReadyOrFinished(maxWaitSeconds: 0.0) {
                    scanContext.standbyWarmCandidates = warmSnap.winners
                }
                onProgress("Máy chủ [\(current.name)] (\(v3PingMs)ms) phản hồi V3 tốt • Đang xin thử ID từ Apple...")

                var outcome = await evaluateReachableRemoteServer(
                    url: current.url,
                    sessionContext: scanContext,
                    preferredSlot: .primary,
                    detectedClientInfo: currentClientInfo,
                    forceFreshIdentityProvision: false,
                    probeElapsedMs: v3PingMs,
                    anisetteTimeout: 4.5,
                    appleVerifyTimeout: 7.2
                )

                if case .identityRejected(_, _, let rejectedID1) = outcome, !Task.isCancelled {
                    AutoDoctorIsolatedIdentityVault.shared.markSlotAndIdentityCooldown(
                        slot: .primary,
                        identifier: rejectedID1,
                        clientInfo: currentClientInfo,
                        serverAddress: currentAddress,
                        durationSeconds: 1800
                    )

                    if AutoDoctorIsolatedIdentityVault.shared.hasDistinctBackupKey(clientInfo: currentClientInfo) {
                        onProgress("Đang xoay sang Chìa khóa Vàng dự phòng trên [\(current.name)]...")
                        outcome = await evaluateReachableRemoteServer(
                            url: current.url,
                            sessionContext: scanContext,
                            preferredSlot: .backup,
                            detectedClientInfo: currentClientInfo,
                            forceFreshIdentityProvision: false,
                            probeElapsedMs: v3PingMs,
                            anisetteTimeout: 4.5,
                            appleVerifyTimeout: 7.2
                        )
                    }

                    if case .identityRejected(_, _, let rejectedID2) = outcome, !Task.isCancelled {
                        if rejectedID2 != rejectedID1 {
                            AutoDoctorIsolatedIdentityVault.shared.markSlotAndIdentityCooldown(
                                slot: .backup,
                                identifier: rejectedID2,
                                clientInfo: currentClientInfo,
                                serverAddress: currentAddress,
                                durationSeconds: 1800
                            )
                        }
                        onProgress("Đang tạo mới & lưu khóa Anisette V3 sạch trên [\(current.name)]...")
                        outcome = await evaluateReachableRemoteServer(
                            url: current.url,
                            sessionContext: scanContext,
                            preferredSlot: .primary,
                            detectedClientInfo: currentClientInfo,
                            forceFreshIdentityProvision: true,
                            probeElapsedMs: v3PingMs,
                            anisetteTimeout: 5.0,
                            appleVerifyTimeout: 7.2
                        )
                    }
                }

                if Task.isCancelled {
                    await warmScout?.cancel()
                    return (
                        .idle,
                        nil,
                        .allServersFailed(failedServerLabel: current.name, totalScannedCount: 0, lastErrorDetail: "Đã dừng kiểm tra")
                    )
                }

                if !(await DiagnosticNetworkProbe.hasActiveInternetConnection()) {
                    await warmScout?.cancel()
                    return (
                        .warning("Thiết bị vừa mất kết nối mạng — Dừng kiểm tra máy chủ Anisette."),
                        nil,
                        .skippedNoNetwork
                    )
                }

                switch outcome {
                case .healthy(let pingMs, let totalMs, let appName):
                    await warmScout?.cancel()
                    recordDiagnosticServerSuccess(address: currentAddress, pingMs: pingMs, appleApproved: true)
                    return (
                        .success("Máy chủ TỐT [\(current.name)]: Chuẩn V3 (\(pingMs)ms) & Đã xin thử thành công ID '\(appName)' từ Apple (Tổng \(totalMs)ms)."),
                        nil,
                        .currentServerHealthy(serverLabel: hostLabel, pingMs: pingMs, totalMs: totalMs)
                    )

                case .appleAccountError(_, let detail):
                    await warmScout?.cancel()
                    recordDiagnosticServerSuccess(address: currentAddress, pingMs: v3PingMs, appleApproved: false)
                    let accountSummary = AnisetteScanSummary.appleAccountIssue(serverLabel: current.name, errorDetail: detail)
                    onLiveSummaryUpdate?(accountSummary)
                    return (
                        .failure("Máy chủ [\(current.name)] vẫn sống, nhưng Tài khoản Apple ID báo lỗi: \(detail)"),
                        "Lỗi Phiên đăng nhập / Hạn mức Apple ID: Máy chủ Anisette vẫn hoạt động bình thường nhưng Apple từ chối tài khoản (\(detail)). Hãy vào Cài đặt -> Tài khoản đăng nhập lại Apple ID nhé!",
                        accountSummary
                    )

                case .identityRejected(_, let detail, _):
                    currentServerWasReachableV3AndRejectedKey = true
                    recordDiagnosticServerFailure(address: currentAddress, isLegacyV1: false)
                    currentFailedLabel = current.name
                    currentFailedReason = "Apple từ chối IP/định danh của máy chủ (\(detail))"

                case .deadServer(let detail):
                    recordDiagnosticServerFailure(address: currentAddress, isLegacyV1: false)
                    currentFailedLabel = current.name
                    currentFailedReason = "Không cấp được OTP (\(detail))"

                case .fakeOrRejectedServer(_, let detail):
                    recordDiagnosticServerFailure(address: currentAddress, isLegacyV1: false)
                    currentFailedLabel = current.name
                    currentFailedReason = "Apple từ chối cấp ID (\(detail))"
                }
            }
        } else {
            currentFailedLabel = "Chưa cấu hình"
            currentFailedReason = "Địa chỉ máy chủ Anisette trống hoặc không hợp lệ"
        }

        let shortFailedName = DiagnosticSerialHelper.conciseServerName(currentFailedLabel)

        guard scanAlternativesIfCurrentFails else {
            await warmScout?.cancel()
            return (
                .failure("Máy chủ hiện tại [\(shortFailedName)] bị lỗi."),
                "Máy chủ Anisette [\(shortFailedName)] bị lỗi: Vui lòng vào Cài đặt -> Máy chủ Anisette đổi sang máy chủ khác.",
                .allServersFailed(failedServerLabel: shortFailedName, totalScannedCount: 1, lastErrorDetail: currentFailedReason)
            )
        }

        if Task.isCancelled {
            await warmScout?.cancel()
            return (
                .idle,
                nil,
                .allServersFailed(failedServerLabel: shortFailedName, totalScannedCount: 0, lastErrorDetail: "Đã dừng kiểm tra")
            )
        }

        Task {
            await AnisetteServersManager.shared.syncOnFailureIfNeeded()
        }

        guard !rankedCandidates.isEmpty else {
            await warmScout?.cancel()
            let finalFail = AnisetteScanSummary.allServersFailed(
                failedServerLabel: shortFailedName,
                totalScannedCount: 1,
                lastErrorDetail: currentFailedReason
            )
            onLiveSummaryUpdate?(finalFail)
            return (
                .failure("Máy chủ hiện tại [\(shortFailedName)] bị lỗi và không có máy chủ dự phòng nào khác trong danh sách!"),
                "Tất cả máy chủ Anisette đều không khả dụng: Hãy kiểm tra kết nối mạng Wi-Fi/4G hoặc vào Cài đặt -> Máy chủ Anisette nạp lại danh sách máy chủ mới.",
                finalFail
            )
        }

        let totalOtherCount = rankedCandidates.count
        var lastAltErrorDetail = currentFailedReason

        onProgress("Máy chủ [\(shortFailedName)] lỗi • Đang lấy kết quả đua tốc độ V3 trên \(totalOtherCount) máy chủ...")

        var fastV3Queue: [WarmV3Candidate] = []
        if let warmScout {
            let scoutOutcome = await warmScout.waitUntilReadyOrFinished(maxWaitSeconds: 2.3)
            await warmScout.cancel()
            fastV3Queue = scoutOutcome.winners
            if fastV3Queue.isEmpty {
                lastAltErrorDetail = scoutOutcome.lastReason
            }
            for w in fastV3Queue {
                self.recordDiagnosticServerSuccess(address: w.item.address, pingMs: w.pingMs, appleApproved: false)
            }
        }

        if Task.isCancelled {
            return (
                .idle,
                nil,
                .allServersFailed(failedServerLabel: shortFailedName, totalScannedCount: 0, lastErrorDetail: "Đã dừng kiểm tra")
            )
        }

        if !(await DiagnosticNetworkProbe.hasActiveInternetConnection()) {
            return (
                .warning("Thiết bị vừa mất kết nối mạng — Dừng kiểm tra máy chủ Anisette."),
                nil,
                .skippedNoNetwork
            )
        }

        if fastV3Queue.isEmpty {
            onProgress("Mạng phản hồi chậm • Đang ngâm dò kỹ lại các máy chủ dự phòng...")
            await withTaskGroup(of: (AnisetteServerItem, URL?, DiagnosticV3ProbeStatus).self) { group in
                for item in rankedCandidates.prefix(8) {
                    group.addTask {
                        if Task.isCancelled {
                            return (item, nil, .invalidOrDown(reason: "Đã dừng kiểm tra"))
                        }
                        guard let url = URL(string: item.address.trimmingCharacters(in: .whitespacesAndNewlines)) else {
                            return (item, nil, .invalidOrDown(reason: "URL không hợp lệ"))
                        }
                        let status = await Self.probeAnisetteV3ClientInfo(
                            baseURL: url,
                            headers: probeHeaders,
                            timeout: 3.8,
                            enableBounceGuard: true
                        )
                        return (item, url, status)
                    }
                }

                for await (item, maybeURL, status) in group {
                    if Task.isCancelled {
                        group.cancelAll()
                        break
                    }
                    if case .healthyV3(let pingMs, let cInfo, _) = status, let url = maybeURL {
                        AutoDoctorIsolatedIdentityVault.shared.saveServerClientInfo(cInfo, forServerAddress: item.address)
                        self.recordDiagnosticServerSuccess(address: item.address, pingMs: pingMs, appleApproved: false)
                        fastV3Queue.append(WarmV3Candidate(item: item, url: url, pingMs: pingMs, clientInfo: cInfo))
                        if fastV3Queue.count >= 2 {
                            group.cancelAll()
                            break
                        }
                    } else if case .outdatedV1 = status {
                        self.recordDiagnosticServerFailure(address: item.address, isLegacyV1: true)
                    }
                }
            }
        }

        guard !fastV3Queue.isEmpty else {
            let totalScannedAll = totalOtherCount + 1
            let allDeadSummary = AnisetteScanSummary.allServersFailed(
                failedServerLabel: shortFailedName,
                totalScannedCount: totalScannedAll,
                lastErrorDetail: lastAltErrorDetail
            )
            onLiveSummaryUpdate?(allDeadSummary)
            return (
                .failure("Cả \(totalScannedAll) máy chủ Anisette đều không phản hồi chuẩn V3!"),
                "Tất cả \(totalScannedAll) máy chủ Anisette hiện tại đều không hoạt động (\(lastAltErrorDetail)): Bạn hãy kiểm tra lại kết nối mạng Internet hoặc thử lại sau ít phút!",
                allDeadSummary
            )
        }

        fastV3Queue.sort { $0.pingMs < $1.pingMs }
        scanContext.standbyWarmCandidates = fastV3Queue

        let fastKeys = Set(fastV3Queue.map { Self.normalizedServerKey($0.item.address) })
        let remainingItems = rankedCandidates.filter { !fastKeys.contains(Self.normalizedServerKey($0.address)) }

        var chosenWinner: VerifiedAnisetteServerInfo? = nil
        var detectedAppleAccountIssue: (serverName: String, detail: String)? = nil
        _ = currentServerWasReachableV3AndRejectedKey

        func verifyCandidatesSequentiallyWithGoldenKeys(_ candidates: [WarmV3Candidate]) async {
            var rejectedServersInPhaseA: [WarmV3Candidate] = []

            for cand in candidates {
                guard !Task.isCancelled, chosenWinner == nil, detectedAppleAccountIssue == nil else { return }
                let shortCandName = DiagnosticSerialHelper.conciseServerName(cand.item.name)
                onProgress("Máy chủ [\(shortFailedName)] lỗi • Đang xin thử ID trên [\(shortCandName)] (\(cand.pingMs)ms)...")

                let outcome = await self.evaluateReachableRemoteServer(
                    url: cand.url,
                    sessionContext: scanContext,
                    preferredSlot: .primary,
                    detectedClientInfo: cand.clientInfo,
                    forceFreshIdentityProvision: false,
                    probeElapsedMs: cand.pingMs,
                    anisetteTimeout: 4.2,
                    appleVerifyTimeout: 6.8
                )

                switch outcome {
                case .healthy(let pingMs, let totalMs, let testedAppName):
                    chosenWinner = VerifiedAnisetteServerInfo(
                        name: cand.item.name,
                        address: cand.item.address,
                        pingMs: pingMs,
                        totalMs: totalMs,
                        testedAppName: testedAppName
                    )
                    return

                case .appleAccountError(_, let detail):
                    detectedAppleAccountIssue = (cand.item.name, detail)
                    return

                case .identityRejected(_, let detail, _):
                    lastAltErrorDetail = detail
                    rejectedServersInPhaseA.append(cand)

                case .fakeOrRejectedServer(_, let detail):
                    self.recordDiagnosticServerFailure(address: cand.item.address, isLegacyV1: false)
                    lastAltErrorDetail = detail

                case .deadServer(let detail):
                    if detail != "Đã dừng kiểm tra" {
                        self.recordDiagnosticServerFailure(address: cand.item.address, isLegacyV1: false)
                        lastAltErrorDetail = detail
                    }
                }
            }

            guard !rejectedServersInPhaseA.isEmpty, !Task.isCancelled, chosenWinner == nil, detectedAppleAccountIssue == nil else {
                return
            }

            AutoDoctorIsolatedIdentityVault.shared.markSlotAndIdentityCooldown(
                slot: .primary,
                identifier: nil,
                clientInfo: rejectedServersInPhaseA.first?.clientInfo,
                serverAddress: nil,
                durationSeconds: 1800
            )

            for cand in rejectedServersInPhaseA.prefix(2) {
                guard !Task.isCancelled, chosenWinner == nil, detectedAppleAccountIssue == nil else { return }
                guard AutoDoctorIsolatedIdentityVault.shared.hasDistinctBackupKey(clientInfo: cand.clientInfo) else { break }

                let shortCandName = DiagnosticSerialHelper.conciseServerName(cand.item.name)
                onProgress("Đang xoay Chìa khóa Vàng #2 trên [\(shortCandName)] (\(cand.pingMs)ms)...")

                let outcome = await self.evaluateReachableRemoteServer(
                    url: cand.url,
                    sessionContext: scanContext,
                    preferredSlot: .backup,
                    detectedClientInfo: cand.clientInfo,
                    forceFreshIdentityProvision: false,
                    probeElapsedMs: cand.pingMs,
                    anisetteTimeout: 4.5,
                    appleVerifyTimeout: 6.8
                )

                switch outcome {
                case .healthy(let pingMs, let totalMs, let testedAppName):
                    chosenWinner = VerifiedAnisetteServerInfo(
                        name: cand.item.name,
                        address: cand.item.address,
                        pingMs: pingMs,
                        totalMs: totalMs,
                        testedAppName: testedAppName
                    )
                    return

                case .appleAccountError(_, let detail):
                    detectedAppleAccountIssue = (cand.item.name, detail)
                    return

                case .identityRejected(_, let detail, let rejectedBackupID):
                    AutoDoctorIsolatedIdentityVault.shared.markSlotAndIdentityCooldown(
                        slot: .backup,
                        identifier: rejectedBackupID,
                        clientInfo: cand.clientInfo,
                        serverAddress: cand.item.address,
                        durationSeconds: 1800
                    )
                    lastAltErrorDetail = detail

                case .fakeOrRejectedServer(_, let detail), .deadServer(let detail):
                    lastAltErrorDetail = detail
                }
            }

            for cand in rejectedServersInPhaseA.prefix(2) {
                guard !Task.isCancelled, chosenWinner == nil, detectedAppleAccountIssue == nil else { return }
                let shortCandName = DiagnosticSerialHelper.conciseServerName(cand.item.name)
                onProgress("Đang tạo mới & lưu khóa adi.pb sạch trên [\(shortCandName)]...")

                let outcome = await self.evaluateReachableRemoteServer(
                    url: cand.url,
                    sessionContext: scanContext,
                    preferredSlot: .primary,
                    detectedClientInfo: cand.clientInfo,
                    forceFreshIdentityProvision: true,
                    probeElapsedMs: cand.pingMs,
                    anisetteTimeout: 5.0,
                    appleVerifyTimeout: 6.8
                )

                switch outcome {
                case .healthy(let pingMs, let totalMs, let testedAppName):
                    chosenWinner = VerifiedAnisetteServerInfo(
                        name: cand.item.name,
                        address: cand.item.address,
                        pingMs: pingMs,
                        totalMs: totalMs,
                        testedAppName: testedAppName
                    )
                    return

                case .appleAccountError(_, let detail):
                    detectedAppleAccountIssue = (cand.item.name, detail)
                    return

                case .identityRejected(_, let detail, _), .fakeOrRejectedServer(_, let detail):
                    self.recordDiagnosticServerFailure(address: cand.item.address, isLegacyV1: false)
                    lastAltErrorDetail = detail

                case .deadServer(let detail):
                    if detail != "Đã dừng kiểm tra" {
                        self.recordDiagnosticServerFailure(address: cand.item.address, isLegacyV1: false)
                        lastAltErrorDetail = detail
                    }
                }
            }
        }

        await verifyCandidatesSequentiallyWithGoldenKeys(fastV3Queue)

        if chosenWinner == nil && detectedAppleAccountIssue == nil && !remainingItems.isEmpty && !Task.isCancelled {
            var remainingV3: [WarmV3Candidate] = []
            await withTaskGroup(of: (AnisetteServerItem, URL?, DiagnosticV3ProbeStatus).self) { group in
                for item in remainingItems {
                    group.addTask {
                        if Task.isCancelled {
                            return (item, nil, .invalidOrDown(reason: "Đã dừng kiểm tra"))
                        }
                        guard let url = URL(string: item.address.trimmingCharacters(in: .whitespacesAndNewlines)) else {
                            return (item, nil, .invalidOrDown(reason: "URL không hợp lệ"))
                        }
                        let st = await Self.probeAnisetteV3ClientInfo(
                            baseURL: url,
                            headers: probeHeaders,
                            timeout: 2.6,
                            enableBounceGuard: false
                        )
                        return (item, url, st)
                    }
                }
                for await (item, maybeURL, st) in group {
                    if case .healthyV3(let ms, let cInfo, _) = st, let url = maybeURL {
                        AutoDoctorIsolatedIdentityVault.shared.saveServerClientInfo(cInfo, forServerAddress: item.address)
                        remainingV3.append(WarmV3Candidate(item: item, url: url, pingMs: ms, clientInfo: cInfo))
                    } else if case .outdatedV1 = st {
                        self.recordDiagnosticServerFailure(address: item.address, isLegacyV1: true)
                    }
                }
            }
            remainingV3.sort { $0.pingMs < $1.pingMs }
            if !remainingV3.isEmpty {
                await verifyCandidatesSequentiallyWithGoldenKeys(remainingV3)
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

        if let winner = chosenWinner {
            self.switchActiveAnisetteServer(to: winner, previousServerName: shortFailedName)
            let winnerHost = URL(string: winner.address)?.host ?? winner.address
            let hostLabel = "\(winner.name) (\(winnerHost))"
            let healthySummary = AnisetteScanSummary.currentServerHealthy(
                serverLabel: hostLabel,
                pingMs: winner.pingMs,
                totalMs: winner.totalMs
            )
            debugLog("[AutoDoctor] Server [\(shortFailedName)] failed -> Automatically promoted first Apple-verified V3 server [\(winner.name)] (\(winner.pingMs)ms) as primary & stopped scanning.")
            return (
                .success("Máy chủ [\(shortFailedName)] lỗi • Đã tự động chuyển sang máy chủ chính [\(winner.name)] (\(winner.pingMs)ms) & xin thành công ID '\(winner.testedAppName)' (Tổng \(winner.totalMs)ms)!"),
                nil,
                healthySummary
            )
        }

        let totalScannedAll = totalOtherCount + 1
        let allFailSummary = AnisetteScanSummary.allServersFailed(
            failedServerLabel: shortFailedName,
            totalScannedCount: totalScannedAll,
            lastErrorDetail: lastAltErrorDetail
        )
        onLiveSummaryUpdate?(allFailSummary)
        return (
            .failure("Cả \(totalScannedAll) máy chủ Anisette đều đang lỗi! Không có máy chủ nào xin được ID từ Apple."),
            "Tất cả \(totalScannedAll) máy chủ Anisette hiện tại đều không hoạt động (\(lastAltErrorDetail)): Bạn hãy kiểm tra lại kết nối mạng Internet hoặc thử lại sau ít phút!",
            allFailSummary
        )
    }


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


@MainActor
private final class AnisetteServerSwitchToastBanner
{
    static let shared = AnisetteServerSwitchToastBanner()

    private weak var currentContainer: UIView?
    private var autoHideWorkItem: DispatchWorkItem?

    private init() {}

    func show(
        newServer: VerifiedAnisetteServerInfo,
        previousServerName: String? = nil,
        duration: TimeInterval = 4.0
    ) {
        guard UIApplication.shared.applicationState == .active else { return }
        guard let hostWindow = Self.resolveActiveKeyWindow() else { return }

        autoHideWorkItem?.cancel()
        if let existing = currentContainer {
            existing.layer.removeAllAnimations()
            existing.removeFromSuperview()
            currentContainer = nil
        }

        let trait = hostWindow.traitCollection
        let container = UIControl()
        container.translatesAutoresizingMaskIntoConstraints = false
        container.backgroundColor = DiagnosticCSSTheme.cardBackground.withAlphaComponent(0.97)
        container.layer.cornerRadius = 17
        container.layer.borderWidth = 1.15
        container.layer.borderColor = DiagnosticCSSTheme.green.withAlphaComponent(0.45).resolvedColor(with: trait).cgColor
        container.layer.shadowColor = UIColor.black.cgColor
        container.layer.shadowOffset = CGSize(width: 0, height: 6)
        container.layer.shadowRadius = 14
        container.layer.shadowOpacity = (trait.userInterfaceStyle == .dark) ? 0.38 : 0.16
        container.addTarget(self, action: #selector(handleToastTapped), for: .touchUpInside)

        let iconBox = UIView()
        iconBox.translatesAutoresizingMaskIntoConstraints = false
        iconBox.isUserInteractionEnabled = false
        iconBox.backgroundColor = DiagnosticCSSTheme.green.withAlphaComponent(0.16)
        iconBox.layer.cornerRadius = 11
        iconBox.layer.borderWidth = 1.0
        iconBox.layer.borderColor = DiagnosticCSSTheme.green.withAlphaComponent(0.34).resolvedColor(with: trait).cgColor

        let iconView = UIImageView()
        iconView.translatesAutoresizingMaskIntoConstraints = false
        let symCfg = UIImage.SymbolConfiguration(pointSize: 15, weight: .bold)
        iconView.image = UIImage(systemName: "checkmark.shield.fill", withConfiguration: symCfg)
        iconView.tintColor = DiagnosticCSSTheme.green
        iconView.contentMode = .scaleAspectFit
        iconBox.addSubview(iconView)

        let conciseNew = DiagnosticSerialHelper.conciseServerName(newServer.name)
        let titleLabel = UILabel()
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.isUserInteractionEnabled = false
        titleLabel.font = UIFont.systemFont(ofSize: 13.5, weight: .heavy)
        titleLabel.textColor = DiagnosticCSSTheme.pureBlack
        titleLabel.numberOfLines = 1
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.text = "Đã đồng bộ máy chủ: \(conciseNew)"

        let subLabel = UILabel()
        subLabel.translatesAutoresizingMaskIntoConstraints = false
        subLabel.isUserInteractionEnabled = false
        subLabel.font = UIFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .semibold)
        subLabel.textColor = DiagnosticCSSTheme.subText
        subLabel.numberOfLines = 1
        subLabel.lineBreakMode = .byTruncatingTail

        let hostStr = URL(string: newServer.address)?.host ?? newServer.address
        if let prev = previousServerName?.trimmingCharacters(in: .whitespacesAndNewlines),
           !prev.isEmpty,
           prev != "Chưa cấu hình" {
            let shortPrev = DiagnosticSerialHelper.conciseServerName(prev)
            subLabel.text = "Thay cho \(shortPrev) • Chuẩn V3 (\(newServer.pingMs)ms)"
        } else {
            subLabel.text = "\(hostStr) • Chuẩn V3 (\(newServer.pingMs)ms)"
        }

        let textStack = UIStackView(arrangedSubviews: [titleLabel, subLabel])
        textStack.translatesAutoresizingMaskIntoConstraints = false
        textStack.isUserInteractionEnabled = false
        textStack.axis = .vertical
        textStack.spacing = 2

        let pingBadge = UIView()
        pingBadge.translatesAutoresizingMaskIntoConstraints = false
        pingBadge.isUserInteractionEnabled = false
        pingBadge.backgroundColor = DiagnosticCSSTheme.green.withAlphaComponent(0.15)
        pingBadge.layer.cornerRadius = 9
        pingBadge.layer.borderWidth = 1.0
        pingBadge.layer.borderColor = DiagnosticCSSTheme.green.withAlphaComponent(0.32).resolvedColor(with: trait).cgColor
        pingBadge.setContentHuggingPriority(.required, for: .horizontal)
        pingBadge.setContentCompressionResistancePriority(.required, for: .horizontal)

        let pingLabel = UILabel()
        pingLabel.translatesAutoresizingMaskIntoConstraints = false
        pingLabel.font = UIFont.monospacedDigitSystemFont(ofSize: 11, weight: .bold)
        pingLabel.textColor = DiagnosticCSSTheme.green
        pingLabel.text = "⚡ \(newServer.pingMs)ms"
        pingLabel.setContentHuggingPriority(.required, for: .horizontal)
        pingLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        pingBadge.addSubview(pingLabel)

        let progressTrack = UIView()
        progressTrack.translatesAutoresizingMaskIntoConstraints = false
        progressTrack.isUserInteractionEnabled = false
        progressTrack.backgroundColor = DiagnosticCSSTheme.green.withAlphaComponent(0.85)
        progressTrack.layer.cornerRadius = 1.5
        progressTrack.clipsToBounds = true

        container.addSubview(iconBox)
        container.addSubview(textStack)
        container.addSubview(pingBadge)
        container.addSubview(progressTrack)
        hostWindow.addSubview(container)

        let progressWidthConstraint = progressTrack.widthAnchor.constraint(equalTo: container.widthAnchor, constant: -28)

        NSLayoutConstraint.activate([
            container.topAnchor.constraint(equalTo: hostWindow.safeAreaLayoutGuide.topAnchor, constant: 8),
            container.centerXAnchor.constraint(equalTo: hostWindow.centerXAnchor),
            container.leadingAnchor.constraint(greaterThanOrEqualTo: hostWindow.leadingAnchor, constant: 14),
            container.trailingAnchor.constraint(lessThanOrEqualTo: hostWindow.trailingAnchor, constant: -14),
            container.widthAnchor.constraint(lessThanOrEqualToConstant: 420),

            iconBox.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 11),
            iconBox.centerYAnchor.constraint(equalTo: container.centerYAnchor, constant: -1),
            iconBox.widthAnchor.constraint(equalToConstant: 34),
            iconBox.heightAnchor.constraint(equalToConstant: 34),

            iconView.centerXAnchor.constraint(equalTo: iconBox.centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: iconBox.centerYAnchor),

            pingBadge.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -11),
            pingBadge.centerYAnchor.constraint(equalTo: iconBox.centerYAnchor),
            pingBadge.heightAnchor.constraint(equalToConstant: 22),

            pingLabel.leadingAnchor.constraint(equalTo: pingBadge.leadingAnchor, constant: 7),
            pingLabel.trailingAnchor.constraint(equalTo: pingBadge.trailingAnchor, constant: -7),
            pingLabel.centerYAnchor.constraint(equalTo: pingBadge.centerYAnchor),

            textStack.topAnchor.constraint(equalTo: container.topAnchor, constant: 10),
            textStack.leadingAnchor.constraint(equalTo: iconBox.trailingAnchor, constant: 10),
            textStack.trailingAnchor.constraint(equalTo: pingBadge.leadingAnchor, constant: -8),
            textStack.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -12),

            progressTrack.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 14),
            progressTrack.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -3.5),
            progressTrack.heightAnchor.constraint(equalToConstant: 2.5),
            progressWidthConstraint
        ])

        hostWindow.layoutIfNeeded()
        currentContainer = container

        #if !os(tvOS)
        let feedback = UINotificationFeedbackGenerator()
        feedback.notificationOccurred(.success)
        #endif

        container.alpha = 0
        container.transform = CGAffineTransform(translationX: 0, y: -26).scaledBy(x: 0.96, y: 0.96)

        UIView.animate(
            withDuration: 0.34,
            delay: 0,
            usingSpringWithDamping: 0.80,
            initialSpringVelocity: 0.6,
            options: [.curveEaseOut, .allowUserInteraction]
        ) {
            container.alpha = 1
            container.transform = .identity
        }

        progressWidthConstraint.isActive = false
        let zeroWidth = progressTrack.widthAnchor.constraint(equalToConstant: 0)
        zeroWidth.isActive = true
        UIView.animate(withDuration: duration, delay: 0, options: [.curveLinear, .allowUserInteraction]) {
            container.layoutIfNeeded()
        }

        let workItem = DispatchWorkItem { [weak self, weak container] in
            guard let self, let target = container else { return }
            self.dismissBanner(target)
        }
        autoHideWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + duration, execute: workItem)
    }

    @objc private func handleToastTapped()
    {
        autoHideWorkItem?.cancel()
        autoHideWorkItem = nil
        if let target = currentContainer {
            dismissBanner(target)
        }
    }

    private func dismissBanner(_ target: UIView)
    {
        guard target.superview != nil else { return }
        if currentContainer === target {
            currentContainer = nil
        }
        UIView.animate(
            withDuration: 0.24,
            delay: 0,
            options: [.curveEaseIn, .beginFromCurrentState]
        ) {
            target.alpha = 0
            target.transform = CGAffineTransform(translationX: 0, y: -22).scaledBy(x: 0.96, y: 0.96)
        } completion: { _ in
            target.removeFromSuperview()
        }
    }

    private static func resolveActiveKeyWindow() -> UIWindow?
    {
        let scenes = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .sorted { lhs, rhs in
                let lActive = (lhs.activationState == .foregroundActive) ? 0 : 1
                let rActive = (rhs.activationState == .foregroundActive) ? 0 : 1
                return lActive < rActive
            }

        for scene in scenes {
            if let keyWin = scene.windows.first(where: { $0.isKeyWindow && !$0.isHidden }) {
                return keyWin
            }
            if let normalWin = scene.windows.first(where: { !$0.isHidden && $0.windowLevel == .normal }) {
                return normalWin
            }
        }
        return nil
    }
}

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
        let newSignatures = sortedHealthy.map { "\($0.address)|\($0.pingMs)" }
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
            let fastTag = (idx == 0) ? " • Ping thấp nhất" : ""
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
            liveStatusLabel.text = progressText

            let sortedHealthy = foundHealthy.sorted {
                if $0.pingMs != $1.pingMs { return $0.pingMs < $1.pingMs }
                return $0.totalMs < $1.totalMs
            }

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
                foundHeaderLabel.text = "✅ Đã tìm thấy \(sortedHealthy.count)/3 máy chủ tốt ping thấp (có thể chọn ngay):"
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

            let sortedHealthy = healthyList.sorted {
                if $0.pingMs != $1.pingMs { return $0.pingMs < $1.pingMs }
                return $0.totalMs < $1.totalMs
            }

            foundHeaderLabel.textColor = DiagnosticCSSTheme.pureBlack
            foundHeaderLabel.text = "✅ Đã ping \(scannedCount) máy chủ — Chọn ra \(sortedHealthy.count) máy chủ tốt ping thấp nhất:"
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
            if let best = foundHealthy.min(by: { $0.pingMs < $1.pingMs }) {
                return "Đã thấy \(foundHealthy.count)/3 máy chủ tốt • Nhanh nhất: \(best.name) (\(best.pingMs)ms)"
            }
            if total > 0 {
                return "Máy chủ \(shortFailed) lỗi • Đang tự động dò (\(completed)/\(total))..."
            }
            return "Máy chủ \(shortFailed) lỗi • Đang dò máy chủ tốt..."
        case .currentFailedFoundAlternatives(_, _, let healthy, _):
            if let best = healthy.min(by: { $0.pingMs < $1.pingMs }) {
                return "Gợi ý tốt nhất: \(best.name) (\(best.pingMs)ms)"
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
            let selectedText = "✅ Đã đổi sang: \(chosen.name) (\(chosen.pingMs)ms)"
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
        if let lowestPingServer = healthyServersList.min(by: { $0.pingMs < $1.pingMs }) {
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

        let sortedServers = data.healthyServers.sorted { $0.pingMs < $1.pingMs }
        displayedHealthyServers = sortedServers

        let shortFailed = DiagnosticSerialHelper.conciseServerName(data.failedLabel)
        quickServersSummaryLabel.text = "Máy chủ hiện tại [\(shortFailed)] bị lỗi. Đã ping \(data.scannedCount) máy chủ — Top \(sortedServers.count) máy chủ sống tốt ping thấp nhất:"

        for (idx, srv) in sortedServers.enumerated() {
            let bestBadge = (idx == 0) ? " • Ping thấp nhất" : ""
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
        updateStep(2, state: .success("Đã đổi sang máy chủ TỐT [\(chosen.name)] (\(chosen.pingMs)ms • Đã xin thử thành công ID '\(chosen.testedAppName)')."))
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
