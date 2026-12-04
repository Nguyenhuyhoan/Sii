
//  AltStore/TabBarController.swift
//  TabBarController.swift
//  AltStore
//

@preconcurrency import UIKit
import CoreData
import Darwin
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
        config.httpMaximumConnectionsPerHost = 2
        return URLSession(configuration: config)
    }()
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
    static let pureBlack = UIColor.black
    static let light = UIColor(red: 245/255, green: 248/255, blue: 255/255, alpha: 1.0)
    static let border = UIColor(red: 220/255, green: 226/255, blue: 236/255, alpha: 1.0)
    static let innerBorder = UIColor(red: 222/255, green: 229/255, blue: 240/255, alpha: 1.0)
    static let blue = UIColor(red: 0/255, green: 123/255, blue: 255/255, alpha: 1.0)
    static let bluePressed = UIColor(red: 0/255, green: 98/255, blue: 214/255, alpha: 1.0)
    static let purple = UIColor(red: 111/255, green: 66/255, blue: 193/255, alpha: 1.0)
    static let indigo = UIColor(red: 88/255, green: 86/255, blue: 214/255, alpha: 1.0)
    static let teal = UIColor(red: 23/255, green: 162/255, blue: 184/255, alpha: 1.0)
    static let orange = UIColor(red: 253/255, green: 126/255, blue: 20/255, alpha: 1.0)
    static let green = UIColor(red: 40/255, green: 167/255, blue: 69/255, alpha: 1.0)
    static let red = UIColor(red: 220/255, green: 53/255, blue: 69/255, alpha: 1.0)
    static let magenta = UIColor(red: 232/255, green: 30/255, blue: 99/255, alpha: 1.0)

    static let bgGradientStart = UIColor(red: 243/255, green: 224/255, blue: 255/255, alpha: 1.0).cgColor
    static let bgGradientEnd = UIColor(red: 224/255, green: 247/255, blue: 255/255, alpha: 1.0).cgColor

    static let heroStart = UIColor(red: 0/255, green: 123/255, blue: 255/255, alpha: 0.96).cgColor
    static let heroEnd = UIColor(red: 111/255, green: 66/255, blue: 193/255, alpha: 0.94).cgColor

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

    private func setupGradient() {
        guard let gradientLayer = self.layer as? CAGradientLayer else { return }
        gradientLayer.colors = [DiagnosticCSSTheme.bgGradientStart, DiagnosticCSSTheme.bgGradientEnd]
        gradientLayer.startPoint = CGPoint(x: 0.0, y: 0.0)
        gradientLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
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
        grad.colors = [DiagnosticCSSTheme.heroStart, DiagnosticCSSTheme.heroEnd]
        grad.startPoint = CGPoint(x: 0.0, y: 0.0)
        grad.endPoint = CGPoint(x: 1.0, y: 1.0)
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
    let appleIDVerified: Bool

    init(
        name: String,
        address: String,
        pingMs: Int,
        totalMs: Int,
        testedAppName: String,
        appleIDVerified: Bool = true
    ) {
        self.name = name
        self.address = address
        self.pingMs = pingMs
        self.totalMs = totalMs
        self.testedAppName = testedAppName
        self.appleIDVerified = appleIDVerified
    }
}

enum AnisetteScanSummary: Sendable {
    case currentServerHealthy(serverLabel: String, pingMs: Int, totalMs: Int)
    case currentServerAliveNeedsAppleAuth(serverLabel: String, pingMs: Int)
    case appleAccountIssue(serverLabel: String, errorDetail: String)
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
        case .currentServerHealthy, .currentServerAliveNeedsAppleAuth:
            return true
        case .appleAccountIssue, .currentFailedFoundAlternatives, .allServersFailed:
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

    override func viewDidLoad()
    {
        super.viewDidLoad()
        debugLog("[TabBarController] viewDidLoad()")

        self.overrideUserInterfaceStyle = .light
        self.tabBar.overrideUserInterfaceStyle = .light
        self.delegate = self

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

    override func viewWillAppear(_ animated: Bool)
    {
        super.viewWillAppear(animated)
        self.applyVietnameseTabBarItems()
    }

    override func viewDidAppear(_ animated: Bool)
    {
        super.viewDidAppear(animated)
        debugLog("[TabBarController] viewDidAppear() — TabBarController is now visible")

        self.view.window?.overrideUserInterfaceStyle = .light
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
    private var backgroundStartupTaskID: UUID?

    private var isFetchingAnisetteData = false
    private var anisetteFetchWaiters: [CheckedContinuation<Void, Never>] = []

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
        let team: ALTTeam
        let xcodeVersion: String
        let candidates: [InstalledAppCandidate]
    }

    /// Bộ nhớ đệm xác thực ngắn hạn (Cooldown Cache) để tránh gọi Apple ID lặp lại liên tục trên cùng 1 máy chủ tốt
    private struct VerifiedServerCacheEntry: Sendable {
        let serverKey: String
        let accountDSID: String
        let serverDisplayName: String
        let hostLabel: String
        let pingMs: Int
        let totalMs: Int
        let testedAppName: String
        let verifiedAt: Date
    }

    private enum SingleServerCheckOutcome: Sendable {
        case healthy(pingMs: Int, totalMs: Int, testedAppName: String, appleIDVerified: Bool)
        case aliveButNoAppleAccount(pingMs: Int)
        case appleAccountError(pingMs: Int, detail: String)
        case deadServer(detail: String)
        case fakeOrRejectedServer(pingMs: Int, detail: String)
    }

    private static let verifiedServerCooldownSeconds: TimeInterval = 180.0
    private var verifiedServerCache: VerifiedServerCacheEntry?

    private var activeScanAuthContext: PreparedAppleAuthContext?
    private var activeAnisetteFetcher: (@MainActor (_ url: URL, _ commitAdiBlob: Bool) async throws -> ALTAnisetteData)?

    private init() {}

    /// Dừng ngay lập tức tiến trình kiểm tra máy chủ Anisette chạy ngầm (khi người dùng chủ động nhấn Khám bệnh)
    func cancelBackgroundStartupCheck()
    {
        backgroundStartupTaskID = nil
        if let task = backgroundStartupTask {
            debugLog("[AutoDoctor] Stopping background startup Anisette server check immediately.")
            task.cancel()
            backgroundStartupTask = nil
        }
        isRunningBackgroundCheck = false
        isRunning = isRunningFullDiagnostic
    }

    func switchActiveAnisetteServer(to server: VerifiedAnisetteServerInfo)
    {
        let ud = UserDefaults.standard
        ud.useOnDeviceAnisette = false
        ud.textServer = false
        ud.customAnisetteURL = nil
        ud.menuAnisetteURL = server.address
        ud.synchronize()

        // Nếu máy chủ mới đã được xác thực Apple ID trong phiên quét vừa rồi, lưu luôn vào Cooldown Cache để khỏi thử lại ID
        if server.appleIDVerified, let adsid = AuthManager.shared.adsid, !adsid.isEmpty {
            let host = URL(string: server.address)?.host ?? server.address
            verifiedServerCache = VerifiedServerCacheEntry(
                serverKey: server.address.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
                accountDSID: adsid,
                serverDisplayName: server.name,
                hostLabel: "\(server.name) (\(host))",
                pingMs: server.pingMs,
                totalMs: server.totalMs,
                testedAppName: server.testedAppName,
                verifiedAt: Date()
            )
        } else {
            verifiedServerCache = nil
        }

        SideSign.AnisetteDataManager.shared.clearCache()
        NotificationCenter.default.post(
            name: .anisetteActiveServerDidChange,
            object: nil,
            userInfo: ["address": server.address, "name": server.name]
        )
        debugLog("[AutoDoctor] Switched active Anisette server to: \(server.name) (\(server.address))")
    }

    /// Chạy ngầm khi mở App: Chỉ kiểm tra chuyên biệt Máy chủ Anisette (tốc độ cao, có thể hủy tức thì)
    func runBackgroundStartupCheckIfNeeded(on tabBarController: TabBarController)
    {
        cancelBackgroundStartupCheck()
        let taskID = UUID()
        backgroundStartupTaskID = taskID

        backgroundStartupTask = Task { @MainActor [weak self, weak tabBarController] in
            guard let self else { return }

            try? await Task.sleep(nanoseconds: 350_000_000)
            guard !Task.isCancelled, self.backgroundStartupTaskID == taskID, !self.isRunningFullDiagnostic else { return }
            guard let tabBarController else { return }

            var waitCycles = 0
            while (tabBarController.presentedViewController != nil || AppBootManager.shared.needsPairingPrompt) && waitCycles < 45 {
                try? await Task.sleep(nanoseconds: 600_000_000)
                guard !Task.isCancelled, self.backgroundStartupTaskID == taskID, !self.isRunningFullDiagnostic else { return }
                waitCycles += 1
            }

            guard !Task.isCancelled, self.backgroundStartupTaskID == taskID, !self.isRunningFullDiagnostic else { return }

            debugLog("[AutoDoctor] Starting fast silent background Anisette server check...")
            self.isRunningBackgroundCheck = true
            self.isRunning = true

            let anisetteCheck = await self.verifyAndScanAnisetteServers(
                scanAlternativesIfCurrentFails: true,
                onProgress: { _ in }
            )

            guard !Task.isCancelled, self.backgroundStartupTaskID == taskID, !self.isRunningFullDiagnostic else {
                if self.backgroundStartupTaskID == taskID {
                    self.backgroundStartupTask = nil
                    self.backgroundStartupTaskID = nil
                    self.isRunningBackgroundCheck = false
                    self.isRunning = self.isRunningFullDiagnostic
                }
                debugLog("[AutoDoctor] Background Anisette server check stopped because manual diagnostic took over or cancelled.")
                return
            }

            self.backgroundStartupTask = nil
            self.backgroundStartupTaskID = nil
            self.isRunningBackgroundCheck = false
            self.isRunning = self.isRunningFullDiagnostic

            let summary = anisetteCheck.summary
            self.latestStartupAnisetteSummary = summary

            if summary.isAnisetteHealthy {
                debugLog("[AutoDoctor] Current Anisette server is healthy. Staying silent.")
                return
            }

            debugLog("[AutoDoctor] Anisette server issue detected during startup check. Presenting server switch popup...")
            self.presentStartupAlertIfAppropriate(summary: summary, on: tabBarController)
        }
    }

    private func presentStartupAlertIfAppropriate(summary: AnisetteScanSummary, on tabBarController: TabBarController)
    {
        guard !isRunningFullDiagnostic else { return }
        guard UIApplication.shared.applicationState == .active else { return }

        let presenter = tabBarController.topMostPresenter()
        if presenter is SystemDiagnosticViewController || presenter is SystemDiagnosticStartupPopupViewController || presenter is UIAlertController {
            return
        }
        if tabBarController.selectedViewController is SystemDiagnosticViewController {
            return
        }
        if let selectedNav = tabBarController.selectedViewController as? UINavigationController,
           selectedNav.visibleViewController is SystemDiagnosticViewController {
            return
        }

        let popup = SystemDiagnosticStartupPopupViewController(
            summary: summary,
            onSelectServer: { [weak self, weak tabBarController] chosenServer in
                guard let self else { return }
                self.switchActiveAnisetteServer(to: chosenServer)
                self.latestStartupAnisetteSummary = .currentServerHealthy(
                    serverLabel: chosenServer.name,
                    pingMs: chosenServer.pingMs,
                    totalMs: chosenServer.totalMs
                )
                if let nav = tabBarController?.selectedViewController as? UINavigationController,
                   let diagVC = nav.visibleViewController as? SystemDiagnosticViewController {
                    diagVC.applyExternalReportIfAvailable()
                }
            },
            onOpenFullDoctor: { [weak tabBarController] in
                tabBarController?.navigateToSystemDiagnostic()
            }
        )
        popup.modalPresentationStyle = .overFullScreen
        popup.modalTransitionStyle = .crossDissolve
        presenter.present(popup, animated: true)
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

        // BƯỚC 3: MÁY CHỦ ANISETTE (PHỄU LỌC 4 TẦNG THÔNG MINH - HẠN CHẾ TỐI ĐA GỌI APPLE ID)
        let anisetteResult = await verifyAndScanAnisetteServers(
            scanAlternativesIfCurrentFails: scanAlternativeServersOnFailure,
            onProgress: { progressText in
                setStep(2, .running(progressText))
            }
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

    // MARK: - Phễu Lọc Thông Minh 4 Tầng cho Máy chủ Anisette (Bảo vệ Apple ID & Tối ưu tốc độ)

    private func withSerializedAnisetteFetch<T>(
        _ body: () async throws -> T
    ) async throws -> T {
        while isFetchingAnisetteData {
            if Task.isCancelled {
                throw CancellationError()
            }
            await withCheckedContinuation { continuation in
                anisetteFetchWaiters.append(continuation)
            }
        }
        isFetchingAnisetteData = true
        defer {
            isFetchingAnisetteData = false
            if !anisetteFetchWaiters.isEmpty {
                let next = anisetteFetchWaiters.removeFirst()
                next.resume()
            }
        }
        try Task.checkCancellation()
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

    /// TẦNG 1: Đo tốc độ kết nối HTTP thô (0 dùng Anisette, 0 dùng Apple ID)
    private nonisolated static func probeAnisetteServerReachable(url: URL, timeout: TimeInterval = 1.5) async -> Result<Int, Error>
    {
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = timeout
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData

        do {
            let (_, response) = try await DiagnosticNetworkProbe.session.data(for: request)
            let statusCode = (response as? HTTPURLResponse)?.statusCode ?? 200
            return .success(statusCode)
        } catch {
            return .failure(error)
        }
    }

    /// TẦNG 2B: Kiểm tra chất lượng gói dữ liệu Anisette cục bộ ngay trên máy (0 dùng Apple ID)
    /// Loại bỏ ngay các máy chủ giả mạo, thiếu trường OTP/MID hoặc lệch đồng hồ hệ thống quá 15 phút
    private nonisolated static func validateAnisettePayloadLocally(_ data: ALTAnisetteData) -> Result<Void, String>
    {
        let otp = data.oneTimePassword.trimmingCharacters(in: .whitespacesAndNewlines)
        let mid = data.machineID.trimmingCharacters(in: .whitespacesAndNewlines)
        let localUID = data.localUserID.trimmingCharacters(in: .whitespacesAndNewlines)
        let deviceID = data.deviceUniqueIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !otp.isEmpty, otp.count >= 16 else {
            return .failure("Mã OTP rỗng hoặc sai định dạng")
        }
        guard !mid.isEmpty, mid.count >= 12 else {
            return .failure("Machine ID không hợp lệ")
        }
        guard !localUID.isEmpty, !deviceID.isEmpty else {
            return .failure("Thiếu định danh thiết bị trong gói Anisette")
        }

        // Nếu đồng hồ trên máy chủ Anisette lệch quá 15 phút (900 giây), Apple chắc chắn sẽ từ chối gói xác thực
        let clockDriftSeconds = abs(data.date.timeIntervalSinceNow)
        if clockDriftSeconds > 900 {
            return .failure("Đồng hồ máy chủ lệch \(Int(clockDriftSeconds / 60)) phút")
        }

        return .success(())
    }

    private nonisolated static func isAppleAccountSpecificError(_ error: Error) -> Bool
    {
        let nsErr = error as NSError
        let code = nsErr.code
        let desc = nsErr.localizedDescription.lowercased()

        let accountCodes: Set<Int> = [-22406, -22421, -20101, -20209, -29004, 1100, 7460, 9129]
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

    /// Đánh giá máy chủ theo từng bậc:
    /// - Luôn kiểm tra gói Anisette + định dạng OTP/MID/Clock cục bộ trước.
    /// - Chỉ gọi lên Apple Developer bằng Apple ID khi `verifyWithAppleID == true`.
    /// - Chỉ ghi nhận `adiBlob` mới khi `commitAdiBlob == true` (tránh làm hỏng Blob của máy khi quét dò dự phòng).
    private func evaluateReachableRemoteServer(
        url: URL,
        probeElapsedMs: Int? = nil,
        anisetteTimeout: TimeInterval,
        appleVerifyTimeout: TimeInterval,
        verifyWithAppleID: Bool,
        commitAdiBlob: Bool
    ) async -> SingleServerCheckOutcome
    {
        guard !Task.isCancelled else {
            return .deadServer(detail: "Đã dừng kiểm tra")
        }
        guard let fetcher = activeAnisetteFetcher else {
            return .deadServer(detail: "Thiếu cấu hình kiểm tra")
        }

        let overallStart = Date()
        let fetchStart = Date()

        // TẦNG 2A: Lấy gói dữ liệu Anisette từ máy chủ
        let anisetteData: ALTAnisetteData
        do {
            anisetteData = try await withSerializedAnisetteFetch {
                try await self.runMainActorWithTimeout(seconds: anisetteTimeout) {
                    try await fetcher(url, commitAdiBlob)
                }
            }
        } catch is CancellationError {
            return .deadServer(detail: "Đã dừng kiểm tra")
        } catch {
            return .deadServer(detail: "Không cấp được mã bảo mật (\(Self.conciseErrorText(error)))")
        }

        let anisetteFetchMs = max(1, Int(Date().timeIntervalSince(fetchStart) * 1000))
        let pingMs: Int = {
            if let probeMs = probeElapsedMs {
                return max(1, min(probeMs, anisetteFetchMs))
            }
            return anisetteFetchMs
        }()

        // TẦNG 2B: Xác thực định dạng OTP / MachineID / Lệch giờ ngay trên iPhone (0 dùng Apple ID)
        if case .failure(let localInvalidReason) = Self.validateAnisettePayloadLocally(anisetteData) {
            return .fakeOrRejectedServer(pingMs: pingMs, detail: localInvalidReason)
        }

        guard !Task.isCancelled else {
            return .deadServer(detail: "Đã dừng kiểm tra")
        }

        guard let auth = activeScanAuthContext else {
            return .aliveButNoAppleAccount(pingMs: pingMs)
        }

        // Nếu đã tìm được 1 máy chủ chính chuẩn 100% trước đó -> Không đem Apple ID ra thử thêm nữa!
        guard verifyWithAppleID else {
            let localTotalMs = max(pingMs, anisetteFetchMs + (probeElapsedMs ?? 0))
            return .healthy(
                pingMs: pingMs,
                totalMs: localTotalMs,
                testedAppName: "OTP chuẩn • Sẵn sàng",
                appleIDVerified: false
            )
        }

        // TẦNG 3: Xác thực thật với Apple Developer (Chỉ thực thi tối đa 1-2 lần cho ứng viên tốt nhất)
        let testSession = ALTAppleAPISession(
            dsid: auth.adsid,
            authToken: auth.xcodeToken,
            anisetteData: anisetteData,
            xcodeVersion: auth.xcodeVersion
        )

        do {
            let portalAppIDs = try await runMainActorWithTimeout(seconds: appleVerifyTimeout) {
                try await ALTAppleAPI.shared.fetchAppIDs(for: auth.team, session: testSession)
            }
            let matchedDisplayName = Self.resolveMatchedAppDisplayName(
                portalAppIDs: portalAppIDs,
                teamIdentifier: auth.team.identifier,
                candidates: auth.candidates
            )
            let verifyElapsedMs = max(1, Int(Date().timeIntervalSince(overallStart) * 1000)) + (probeElapsedMs ?? 0)
            let totalMs = max(pingMs, verifyElapsedMs)
            return .healthy(
                pingMs: pingMs,
                totalMs: totalMs,
                testedAppName: matchedDisplayName,
                appleIDVerified: true
            )
        } catch is CancellationError {
            return .deadServer(detail: "Đã dừng kiểm tra")
        } catch is ServerCheckTimeoutError {
            return .fakeOrRejectedServer(pingMs: pingMs, detail: "Quá thời gian xác thực với Apple")
        } catch {
            let errDetail = Self.conciseErrorText(error)
            if Self.isAppleAccountSpecificError(error) {
                return .appleAccountError(pingMs: pingMs, detail: errDetail)
            }
            return .fakeOrRejectedServer(pingMs: pingMs, detail: errDetail)
        }
    }

    private func verifyAndScanAnisetteServers(
        scanAlternativesIfCurrentFails: Bool,
        onProgress: @escaping (String) -> Void
    ) async -> (stepState: DiagnosticCheckState, remediationTip: String?, summary: AnisetteScanSummary)
    {
        if Task.isCancelled {
            return (
                .idle,
                nil,
                .allServersFailed(failedServerLabel: "Đã hủy", totalScannedCount: 0, lastErrorDetail: "Đã dừng kiểm tra")
            )
        }

        // Chuẩn bị song song toàn bộ cấu hình cần thiết 1 lần duy nhất
        async let xcodeVersionTask = AnisetteConfigManager.shared.resolvedXcodeVersion()
        async let identifierTask = AnisetteConfigManager.shared.resolveDeviceIdentifier()
        async let headersTask = AnisetteConfigManager.shared.makeRequestHeaders()
        async let localServersTask = AnisetteServersManager.shared.loadLocalServers()

        let (xcodeVersion, identifier, headers, initialServerItems) = await (
            xcodeVersionTask,
            identifierTask,
            headersTask,
            localServersTask
        )

        let appleAuthContext: PreparedAppleAuthContext? = await {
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
        }()

        activeAnisetteFetcher = { @MainActor url, commitAdiBlob in
            SideSign.AnisetteDataManager.shared.clearCache()
            let existingBlob = AnisetteConfigManager.shared.anisetteAdiBlob.flatMap { Data(base64Encoded: $0) }
            let (fetchedData, newAdiBlob) = try await SideSign.AnisetteDataManager.shared.fetchAnisetteDataWithFailover(
                servers: [url],
                startIndex: 0,
                identifier: identifier,
                existingAdiBlob: existingBlob,
                headers: headers,
                onError: { error in
                    if let anisetteError = error as? SideSign.AnisetteError,
                       case .outdatedV1Server = anisetteError {
                        return true
                    }
                    return false
                },
                onSuccess: { _ in }
            )
            // Bảo vệ ADI Blob gốc: chỉ lưu Blob mới khi kiểm tra máy chủ đang chọn thật
            if commitAdiBlob, let freshBlob = newAdiBlob {
                AnisetteConfigManager.shared.anisetteAdiBlob = freshBlob.base64EncodedString()
            }
            return fetchedData
        }
        activeScanAuthContext = appleAuthContext
        defer {
            activeAnisetteFetcher = nil
            activeScanAuthContext = nil
        }

        if Task.isCancelled {
            return (
                .idle,
                nil,
                .allServersFailed(failedServerLabel: "Đã hủy", totalScannedCount: 0, lastErrorDetail: "Đã dừng kiểm tra")
            )
        }

        let useODA = UserDefaults.standard.useOnDeviceAnisette

        var currentFailedLabel: String = ""
        var currentFailedReason: String = ""
        var currentTestedURLString: String? = nil

        if useODA {
            let label = "Anisette Nội bộ (On-Device)"
            let odaCacheKey = "oda://on-device-anisette"

            // TẦNG 0 (ODA): Kiểm tra Cooldown Cache để tránh gọi Apple ID lặp lại liên tục trong 3 phút
            if let auth = appleAuthContext,
               let cached = verifiedServerCache,
               cached.serverKey == odaCacheKey,
               cached.accountDSID == auth.adsid,
               Date().timeIntervalSince(cached.verifiedAt) < Self.verifiedServerCooldownSeconds {
                onProgress("Đang kiểm tra nhanh \(label)...")
                let start = Date()
                if let odaData = try? await runMainActorWithTimeout(seconds: 3.0, operation: {
                    try await OnDeviceAnisetteManager.shared.fetchAnisetteData()
                }), case .success = Self.validateAnisettePayloadLocally(odaData) {
                    let freshPing = max(1, Int(Date().timeIntervalSince(start) * 1000))
                    return (
                        .success("Máy chủ TỐT [\(label)]: Sống khỏe (\(freshPing)ms) & Đã xác thực chuẩn ID '\(cached.testedAppName)' (Tiết kiệm lượt thử ID)."),
                        nil,
                        .currentServerHealthy(serverLabel: label, pingMs: freshPing, totalMs: max(freshPing, cached.totalMs))
                    )
                }
            }

            onProgress("Đang kiểm tra nhanh \(label)...")
            let start = Date()
            do {
                let odaData = try await runMainActorWithTimeout(seconds: 3.5) {
                    try await OnDeviceAnisetteManager.shared.fetchAnisetteData()
                }
                let pingMs = max(1, Int(Date().timeIntervalSince(start) * 1000))

                if case .failure(let localErr) = Self.validateAnisettePayloadLocally(odaData) {
                    verifiedServerCache = nil
                    currentFailedLabel = label
                    currentFailedReason = localErr
                } else if let auth = appleAuthContext {
                    let session = ALTAppleAPISession(
                        dsid: auth.adsid,
                        authToken: auth.xcodeToken,
                        anisetteData: odaData,
                        xcodeVersion: auth.xcodeVersion
                    )
                    let portalAppIDs = try await runMainActorWithTimeout(seconds: 4.0) {
                        try await ALTAppleAPI.shared.fetchAppIDs(for: auth.team, session: session)
                    }
                    let appName = Self.resolveMatchedAppDisplayName(
                        portalAppIDs: portalAppIDs,
                        teamIdentifier: auth.team.identifier,
                        candidates: auth.candidates
                    )
                    let totalMs = max(pingMs, Int(Date().timeIntervalSince(start) * 1000))
                    verifiedServerCache = VerifiedServerCacheEntry(
                        serverKey: odaCacheKey,
                        accountDSID: auth.adsid,
                        serverDisplayName: label,
                        hostLabel: label,
                        pingMs: pingMs,
                        totalMs: totalMs,
                        testedAppName: appName,
                        verifiedAt: Date()
                    )
                    return (
                        .success("Máy chủ TỐT [\(label)]: Sống khỏe (\(pingMs)ms) & Đã xin thử thành công ID '\(appName)' từ Apple (Tổng \(totalMs)ms)."),
                        nil,
                        .currentServerHealthy(serverLabel: label, pingMs: pingMs, totalMs: totalMs)
                    )
                } else {
                    return (
                        .warning("[\(label)] hoạt động (\(pingMs)ms), nhưng chưa đăng nhập Apple ID để kiểm chứng Tầng 3."),
                        "Chưa đăng nhập Apple ID: Hãy đăng nhập tài khoản trong tab Cài đặt -> Tài khoản.",
                        .currentServerAliveNeedsAppleAuth(serverLabel: label, pingMs: pingMs)
                    )
                }
            } catch {
                verifiedServerCache = nil
                if Task.isCancelled {
                    return (
                        .idle,
                        nil,
                        .allServersFailed(failedServerLabel: label, totalScannedCount: 0, lastErrorDetail: "Đã dừng kiểm tra")
                    )
                }
                if Self.isAppleAccountSpecificError(error) {
                    let detail = Self.conciseErrorText(error)
                    return (
                        .failure("Lỗi Tài khoản Apple ID trên [\(label)]: \(detail)"),
                        "Tài khoản Apple ID cần đăng nhập lại hoặc đã chạm hạn mức: Vui lòng vào Cài đặt -> Tài khoản đăng nhập lại Apple ID (\(detail)).",
                        .appleAccountIssue(serverLabel: label, errorDetail: detail)
                    )
                }
                currentFailedLabel = label
                currentFailedReason = Self.conciseErrorText(error)
            }
        } else if let current = resolveCurrentAnisetteServer(cachedItems: initialServerItems) {
            let hostLabel = "\(current.name) (\(current.url.host ?? current.url.absoluteString))"
            let normalizedCurrentKey = current.url.absoluteString.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            currentTestedURLString = current.url.absoluteString

            onProgress("Đang kiểm tra kết nối máy chủ [\(current.name)]...")

            // TẦNG 1 CHO MÁY CHỦ HIỆN TẠI: Ping HTTP nhẹ trước, nếu sập mạng/502 thì không tốn công gọi Anisette
            let currentProbeStart = Date()
            let currentProbeResult = await Self.probeAnisetteServerReachable(url: current.url, timeout: 1.8)
            var currentProbeMs: Int? = nil
            var isCurrentHttpAlive = false

            switch currentProbeResult {
            case .failure(let err):
                verifiedServerCache = nil
                currentFailedLabel = current.name
                currentFailedReason = "Máy chủ chết — Không phản hồi (\(Self.conciseErrorText(err)))"
            case .success(let code) where (502...599).contains(code):
                verifiedServerCache = nil
                currentFailedLabel = current.name
                currentFailedReason = "Máy chủ chết — Sập cổng HTTP \(code)"
            case .success:
                isCurrentHttpAlive = true
                currentProbeMs = max(1, Int(Date().timeIntervalSince(currentProbeStart) * 1000))
            }

            if Task.isCancelled {
                return (
                    .idle,
                    nil,
                    .allServersFailed(failedServerLabel: current.name, totalScannedCount: 0, lastErrorDetail: "Đã dừng kiểm tra")
                )
            }

            if isCurrentHttpAlive {
                // TẦNG 0 (COOLDOWN CACHE): Nếu máy chủ này vừa mới xác thực Apple ID thành công trong 3 phút gần đây
                // và HTTP Ping hiện tại vẫn sống khỏe -> Trả kết quả ngay, 0 tốn thêm lượt thử Apple ID!
                if let auth = appleAuthContext,
                   let cached = verifiedServerCache,
                   cached.serverKey == normalizedCurrentKey,
                   cached.accountDSID == auth.adsid,
                   Date().timeIntervalSince(cached.verifiedAt) < Self.verifiedServerCooldownSeconds,
                   let freshPing = currentProbeMs {
                    return (
                        .success("Máy chủ TỐT [\(current.name)]: Sống khỏe (\(freshPing)ms) & Đã xác thực chuẩn ID '\(cached.testedAppName)' (Bảo vệ hạn mức ID)."),
                        nil,
                        .currentServerHealthy(serverLabel: hostLabel, pingMs: freshPing, totalMs: max(freshPing, cached.totalMs))
                    )
                }

                onProgress("Đang kiểm tra mã OTP & xác thực máy chủ [\(current.name)]...")
                let outcome = await evaluateReachableRemoteServer(
                    url: current.url,
                    probeElapsedMs: currentProbeMs,
                    anisetteTimeout: 2.6,
                    appleVerifyTimeout: 4.0,
                    verifyWithAppleID: true,
                    commitAdiBlob: true
                )

                if Task.isCancelled {
                    return (
                        .idle,
                        nil,
                        .allServersFailed(failedServerLabel: current.name, totalScannedCount: 0, lastErrorDetail: "Đã dừng kiểm tra")
                    )
                }

                switch outcome {
                case .healthy(let pingMs, let totalMs, let appName, _):
                    if let auth = appleAuthContext {
                        verifiedServerCache = VerifiedServerCacheEntry(
                            serverKey: normalizedCurrentKey,
                            accountDSID: auth.adsid,
                            serverDisplayName: current.name,
                            hostLabel: hostLabel,
                            pingMs: pingMs,
                            totalMs: totalMs,
                            testedAppName: appName,
                            verifiedAt: Date()
                        )
                    }
                    return (
                        .success("Máy chủ TỐT [\(current.name)]: Sống khỏe (\(pingMs)ms) & Đã xin thử thành công ID '\(appName)' từ Apple (Tổng \(totalMs)ms)."),
                        nil,
                        .currentServerHealthy(serverLabel: hostLabel, pingMs: pingMs, totalMs: totalMs)
                    )

                case .aliveButNoAppleAccount(let pingMs):
                    return (
                        .warning("Máy chủ [\(current.name)] đang sống (\(pingMs)ms • OTP hợp lệ), nhưng chưa đăng nhập Apple ID nên chưa xin thử ID."),
                        "Chưa đăng nhập Apple ID: Hãy đăng nhập tài khoản Apple ID trong tab Cài đặt -> Tài khoản để Bác sĩ kiểm chứng toàn diện nhé!",
                        .currentServerAliveNeedsAppleAuth(serverLabel: hostLabel, pingMs: pingMs)
                    )

                case .appleAccountError(_, let detail):
                    verifiedServerCache = nil
                    return (
                        .failure("Máy chủ [\(current.name)] vẫn sống, nhưng Tài khoản Apple ID báo lỗi: \(detail)"),
                        "Lỗi Phiên đăng nhập / Hạn mức Apple ID: Máy chủ Anisette vẫn hoạt động bình thường nhưng Apple từ chối tài khoản (\(detail)). Hãy vào Cài đặt -> Tài khoản đăng nhập lại Apple ID nhé!",
                        .appleAccountIssue(serverLabel: current.name, errorDetail: detail)
                    )

                case .deadServer(let detail):
                    verifiedServerCache = nil
                    currentFailedLabel = current.name
                    currentFailedReason = "Máy chủ chết — \(detail)"

                case .fakeOrRejectedServer(_, let detail):
                    verifiedServerCache = nil
                    currentFailedLabel = current.name
                    currentFailedReason = "Máy chủ lỗi OTP / Apple từ chối — \(detail)"
                }
            }
        } else {
            verifiedServerCache = nil
            currentFailedLabel = "Chưa cấu hình"
            currentFailedReason = "Địa chỉ máy chủ Anisette trống hoặc không hợp lệ"
        }

        guard scanAlternativesIfCurrentFails else {
            return (
                .failure("Máy chủ [\(currentFailedLabel)] lỗi: \(currentFailedReason)"),
                "Máy chủ Anisette [\(currentFailedLabel)] đang lỗi: Vui lòng vào Cài đặt -> Máy chủ Anisette đổi sang máy chủ khác.",
                .allServersFailed(failedServerLabel: currentFailedLabel, totalScannedCount: 1, lastErrorDetail: currentFailedReason)
            )
        }

        if Task.isCancelled {
            return (
                .idle,
                nil,
                .allServersFailed(failedServerLabel: currentFailedLabel, totalScannedCount: 0, lastErrorDetail: "Đã dừng kiểm tra")
            )
        }

        // =========================================================================
        // QUÉT DỰ PHÒNG THÔNG MINH PHÂN TẦNG (TIẾT KIỆM TỐI ĐA LƯỢT THỬ APPLE ID)
        // =========================================================================
        onProgress("Máy chủ [\(currentFailedLabel)] lỗi! Đang chuẩn bị phễu lọc máy chủ dự phòng...")

        var allServerItems = initialServerItems
        if allServerItems.count <= 1 {
            if let synced = try? await runMainActorWithTimeout(seconds: 1.8, operation: {
                try await AnisetteServersManager.shared.syncWithRemote()
            }), !synced.isEmpty {
                allServerItems = synced
            }
        } else {
            Task {
                await AnisetteServersManager.shared.syncOnFailureIfNeeded()
            }
        }

        let normalizedTestedURL = currentTestedURLString?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        var seenAddresses = Set<String>()
        if let normalizedTestedURL {
            seenAddresses.insert(normalizedTestedURL)
        }

        var candidateItems: [AnisetteServerItem] = []
        for item in allServerItems where !item.isHidden {
            let key = item.address.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if !key.isEmpty && !seenAddresses.contains(key) {
                seenAddresses.insert(key)
                candidateItems.append(item)
            }
        }

        if candidateItems.isEmpty {
            let fallbackAddr = AppConstants.Anisette.Servers.defaultServerURL
            let fallbackKey = fallbackAddr.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if !seenAddresses.contains(fallbackKey) {
                candidateItems = [AnisetteServerItem(name: "SideStore Official", address: fallbackAddr, isHidden: false)]
            }
        }

        guard !candidateItems.isEmpty else {
            return (
                .failure("Máy chủ [\(currentFailedLabel)] lỗi (\(currentFailedReason)) và không có máy chủ dự phòng nào khác trong danh sách!"),
                "Tất cả máy chủ Anisette đều không khả dụng: Hãy kiểm tra kết nối mạng Wi-Fi/4G hoặc vào Cài đặt -> Máy chủ Anisette nạp lại danh sách máy chủ mới.",
                .allServersFailed(failedServerLabel: currentFailedLabel, totalScannedCount: 1, lastErrorDetail: currentFailedReason)
            )
        }

        let totalOtherCount = candidateItems.count
        onProgress("Bước 1/3: Đang đo Ping song song \(totalOtherCount) máy chủ (Không dùng Apple ID)...")

        struct ReachableCandidate: Sendable {
            let item: AnisetteServerItem
            let url: URL
            let pingMs: Int
        }

        var reachableCandidates: [ReachableCandidate] = []
        var lastAltErrorDetail: String = currentFailedReason

        // GIAI ĐOẠN 1: Đua tốc độ HTTP Ping đồng thời cho toàn bộ danh sách (0 gọi Anisette, 0 gọi Apple ID)
        await withTaskGroup(of: (AnisetteServerItem, Result<(URL, Int), String>).self) { group in
            for item in candidateItems {
                group.addTask {
                    if Task.isCancelled {
                        return (item, .failure("Đã dừng kiểm tra"))
                    }
                    guard let url = URL(string: item.address.trimmingCharacters(in: .whitespacesAndNewlines)) else {
                        return (item, .failure("URL không hợp lệ"))
                    }

                    let probeStart = Date()
                    switch await Self.probeAnisetteServerReachable(url: url, timeout: 1.5) {
                    case .failure(let err):
                        return (item, .failure("Không phản hồi (\(Self.conciseErrorText(err)))"))
                    case .success(let code) where (502...599).contains(code):
                        return (item, .failure("Sập cổng máy chủ (HTTP \(code))"))
                    case .success:
                        let probeMs = max(1, Int(Date().timeIntervalSince(probeStart) * 1000))
                        return (item, .success((url, probeMs)))
                    }
                }
            }

            for await (_, result) in group {
                if Task.isCancelled {
                    group.cancelAll()
                    break
                }
                switch result {
                case .success(let (url, ms)):
                    if let matchedItem = candidateItems.first(where: {
                        $0.address.trimmingCharacters(in: .whitespacesAndNewlines).caseInsensitiveCompare(url.absoluteString) == .orderedSame
                    }) {
                        reachableCandidates.append(ReachableCandidate(item: matchedItem, url: url, pingMs: ms))
                    } else {
                        reachableCandidates.append(
                            ReachableCandidate(
                                item: AnisetteServerItem(name: url.host ?? url.absoluteString, address: url.absoluteString, isHidden: false),
                                url: url,
                                pingMs: ms
                            )
                        )
                    }
                case .failure(let detail):
                    lastAltErrorDetail = detail
                }
            }
        }

        if Task.isCancelled {
            return (
                .idle,
                nil,
                .allServersFailed(failedServerLabel: currentFailedLabel, totalScannedCount: 0, lastErrorDetail: "Đã dừng kiểm tra")
            )
        }

        // Sắp xếp từ Ping thấp nhất đến cao nhất và chỉ chọn tối đa Top 5 máy chủ phản hồi nhanh nhất để lọc sâu
        reachableCandidates.sort { $0.pingMs < $1.pingMs }
        let topCandidates = Array(reachableCandidates.prefix(5))

        var verifiedHealthyServers: [VerifiedAnisetteServerInfo] = []
        var detectedAppleAccountIssue: (serverName: String, detail: String)? = nil

        // QUY TẮC BẢO VỆ APPLE ID:
        // - Chỉ dùng Apple ID để xác thực cho ứng viên NHANH NHẤT đầu tiên vượt qua kiểm tra OTP cục bộ.
        // - Ngay khi có 1 máy chủ vượt qua cửa Apple (`hasVerifiedOneWithApple = true`), NGỪNG HOÀN TOÀN việc gọi Apple ID!
        // - Dù gặp máy chủ xạo liên tiếp, tối đa cũng chỉ cho phép thử Apple ID không quá 2 lần (`maxAppleIDAttempts = 2`).
        var hasVerifiedOneWithApple = false
        var appleIDAttemptsUsed = 0
        let maxAppleIDAttempts = 2
        let hasLoggedInAppleAccount = (appleAuthContext != nil)

        for (idx, cand) in topCandidates.enumerated() {
            if Task.isCancelled { break }

            let allowAppleIDTest = hasLoggedInAppleAccount && !hasVerifiedOneWithApple && (appleIDAttemptsUsed < maxAppleIDAttempts)

            if allowAppleIDTest {
                onProgress("Bước 2/3: Đang xác thực thử ứng viên số 1 [\(cand.item.name) • \(cand.pingMs)ms]...")
            } else {
                onProgress("Bước 3/3: Kiểm tra gói OTP cục bộ (\(idx + 1)/\(topCandidates.count)): \(cand.item.name)...")
            }

            let outcome = await evaluateReachableRemoteServer(
                url: cand.url,
                probeElapsedMs: cand.pingMs,
                anisetteTimeout: 2.2,
                appleVerifyTimeout: 3.5,
                verifyWithAppleID: allowAppleIDTest,
                commitAdiBlob: false
            )

            switch outcome {
            case .healthy(let pingMs, let totalMs, let testedAppName, let appleVerified):
                if appleVerified {
                    appleIDAttemptsUsed += 1
                    hasVerifiedOneWithApple = true
                }
                verifiedHealthyServers.append(
                    VerifiedAnisetteServerInfo(
                        name: cand.item.name,
                        address: cand.item.address,
                        pingMs: pingMs,
                        totalMs: totalMs,
                        testedAppName: testedAppName,
                        appleIDVerified: appleVerified
                    )
                )

            case .aliveButNoAppleAccount(let pingMs):
                verifiedHealthyServers.append(
                    VerifiedAnisetteServerInfo(
                        name: cand.item.name,
                        address: cand.item.address,
                        pingMs: pingMs,
                        totalMs: pingMs,
                        testedAppName: "OTP chuẩn • Chưa đăng nhập ID",
                        appleIDVerified: false
                    )
                )

            case .appleAccountError(_, let detail):
                appleIDAttemptsUsed += 1
                detectedAppleAccountIssue = (cand.item.name, detail)

            case .fakeOrRejectedServer(_, let detail):
                // Nếu rớt ở bước Apple từ chối (tức đã qua bước local validate và có dùng lượt thử ID), tính 1 lượt thử
                if allowAppleIDTest {
                    appleIDAttemptsUsed += 1
                }
                lastAltErrorDetail = detail

            case .deadServer(let detail):
                lastAltErrorDetail = detail
            }

            if detectedAppleAccountIssue != nil {
                break
            }

            // Dừng sớm ngay khi đã gom đủ Top 3 máy chủ khỏe nhất cho người dùng chọn
            if verifiedHealthyServers.count >= 3 {
                break
            }
        }

        if Task.isCancelled {
            return (
                .idle,
                nil,
                .allServersFailed(failedServerLabel: currentFailedLabel, totalScannedCount: 0, lastErrorDetail: "Đã dừng kiểm tra")
            )
        }

        if let accountIssue = detectedAppleAccountIssue {
            return (
                .failure("Máy chủ [\(accountIssue.serverName)] sống nhưng Tài khoản Apple ID gặp lỗi: \(accountIssue.detail)"),
                "Tài khoản Apple ID cần đăng nhập lại: Vui lòng vào Cài đặt -> Tài khoản đăng nhập lại Apple ID (\(accountIssue.detail)).",
                .appleAccountIssue(serverLabel: accountIssue.serverName, errorDetail: accountIssue.detail)
            )
        }

        // Nếu đang đăng nhập Apple ID nhưng tất cả ứng viên đem thử ID đều bị Apple từ chối (chưa có server nào verified thật),
        // không đưa các server chưa kiểm chứng lên làm lựa chọn chính nếu quota thử ID đã hết do lỗi từ phía Apple.
        if hasLoggedInAppleAccount && !hasVerifiedOneWithApple && appleIDAttemptsUsed >= maxAppleIDAttempts {
            // Giữ lại các server đã pass OTP cục bộ nếu có, nhưng ưu tiên xếp loại rõ ràng
            verifiedHealthyServers.sort { $0.pingMs < $1.pingMs }
        } else {
            // Ưu tiên máy chủ Đã xác thực Apple ID lên đầu tiên, sau đó sắp xếp theo Ping thấp nhất
            verifiedHealthyServers.sort {
                if $0.appleIDVerified != $1.appleIDVerified {
                    return $0.appleIDVerified && !$1.appleIDVerified
                }
                if $0.pingMs != $1.pingMs { return $0.pingMs < $1.pingMs }
                return $0.totalMs < $1.totalMs
            }
        }

        let shortFailedName = DiagnosticSerialHelper.conciseServerName(currentFailedLabel)

        if !verifiedHealthyServers.isEmpty {
            let namesList = verifiedHealthyServers.map { "\($0.name) (\($0.pingMs)ms)" }.joined(separator: ", ")
            return (
                .failure("Máy chủ \(shortFailedName) đang lỗi . Đã quét \(totalOtherCount) máy chủ khác - Có \(verifiedHealthyServers.count) máy chủ tốt: [\(namesList)]."),
                "Đổi Máy chủ Anisette: Máy chủ đang chọn \(shortFailedName) đang lỗi. Đã lọc thông minh \(totalOtherCount) máy chủ khác và chọn ra \(verifiedHealthyServers.count) máy chủ tốt nhất: [\(namesList)].",
                .currentFailedFoundAlternatives(
                    failedServerLabel: shortFailedName,
                    failedReason: currentFailedReason,
                    healthyServers: verifiedHealthyServers,
                    totalScannedOtherCount: totalOtherCount
                )
            )
        } else {
            let totalScannedAll = totalOtherCount + 1
            return (
                .failure("Cả \(totalScannedAll) máy chủ Anisette đều đang lỗi! Không có máy chủ nào cấp được mã hợp lệ."),
                "Tất cả \(totalScannedAll) máy chủ Anisette hiện tại đều không hoạt động (\(lastAltErrorDetail)): Bạn hãy kiểm tra lại kết nối mạng Internet, bật chế độ Anisette Nội bộ (On-Device) trong Cài đặt, hoặc thử lại sau ít phút!",
                .allServersFailed(
                    failedServerLabel: shortFailedName,
                    totalScannedCount: totalScannedAll,
                    lastErrorDetail: lastAltErrorDetail
                )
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

@MainActor
private func sortVerifiedServersForDisplay(_ list: [VerifiedAnisetteServerInfo]) -> [VerifiedAnisetteServerInfo] {
    return list.sorted {
        if $0.appleIDVerified != $1.appleIDVerified {
            return $0.appleIDVerified && !$1.appleIDVerified
        }
        if $0.pingMs != $1.pingMs { return $0.pingMs < $1.pingMs }
        return $0.totalMs < $1.totalMs
    }
}

@MainActor
private func badgeSuffixForServer(_ srv: VerifiedAnisetteServerInfo, index: Int) -> String {
    if index == 0 {
        return srv.appleIDVerified ? " • Đã xác thực ID" : " • Ping thấp nhất"
    }
    return srv.appleIDVerified ? " • Đã xác thực ID" : " • OTP chuẩn"
}

// MARK: - BẢNG THÔNG BÁO KIỂM TRA MÁY CHỦ TỰ ĐỘNG KHI MỞ APP (POPUP DIALOG)

@MainActor
private final class SystemDiagnosticStartupPopupViewController: UIViewController
{
    private let summary: AnisetteScanSummary
    private let onSelectServer: (VerifiedAnisetteServerInfo) -> Void
    private let onOpenFullDoctor: () -> Void

    private let dimView = UIView()
    private let cardView = UIView()
    private var serverButtons: [UIButton] = []
    private var healthyServersList: [VerifiedAnisetteServerInfo] = []

    init(
        summary: AnisetteScanSummary,
        onSelectServer: @escaping (VerifiedAnisetteServerInfo) -> Void,
        onOpenFullDoctor: @escaping () -> Void
    ) {
        self.summary = summary
        self.onSelectServer = onSelectServer
        self.onOpenFullDoctor = onOpenFullDoctor
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad()
    {
        super.viewDidLoad()
        overrideUserInterfaceStyle = .light
        setupPopupUI()
    }

    private func setupPopupUI()
    {
        dimView.translatesAutoresizingMaskIntoConstraints = false
        dimView.backgroundColor = UIColor.black.withAlphaComponent(0.48)
        view.addSubview(dimView)

        cardView.translatesAutoresizingMaskIntoConstraints = false
        cardView.backgroundColor = DiagnosticCSSTheme.white
        cardView.layer.cornerRadius = 22
        cardView.layer.masksToBounds = true
        cardView.layer.borderWidth = 1.2
        cardView.layer.borderColor = UIColor.white.withAlphaComponent(0.88).cgColor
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

        let headerSub = UILabel()
        headerSub.translatesAutoresizingMaskIntoConstraints = false
        headerSub.text = makeHeadlineSummaryText()
        headerSub.font = UIFont.systemFont(ofSize: 12.5, weight: .semibold)
        headerSub.textColor = UIColor.white.withAlphaComponent(0.95)
        headerSub.textAlignment = .center
        headerSub.numberOfLines = 2
        headerSub.setContentCompressionResistancePriority(.required, for: .vertical)

        headerBox.addSubview(titleRow)
        headerBox.addSubview(headerSub)
        cardView.addSubview(headerBox)

        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.showsVerticalScrollIndicator = true
        cardView.addSubview(scroll)

        let bodyStack = UIStackView()
        bodyStack.translatesAutoresizingMaskIntoConstraints = false
        bodyStack.axis = .vertical
        bodyStack.spacing = 10
        scroll.addSubview(bodyStack)

        if let anisetteCard = makeAnisetteScanHighlightView() {
            bodyStack.addArrangedSubview(anisetteCard)
        }

        let footerStack = UIStackView()
        footerStack.translatesAutoresizingMaskIntoConstraints = false
        footerStack.axis = .horizontal
        footerStack.spacing = 10
        footerStack.distribution = .fillEqually

        let closeBtn = UIButton(type: .system)
        closeBtn.setTitle("Để sau", for: .normal)
        closeBtn.titleLabel?.font = UIFont.systemFont(ofSize: 14.5, weight: .bold)
        closeBtn.setTitleColor(DiagnosticCSSTheme.pureBlack, for: .normal)
        closeBtn.backgroundColor = DiagnosticCSSTheme.light
        closeBtn.layer.cornerRadius = 12
        closeBtn.layer.borderWidth = 1.0
        closeBtn.layer.borderColor = DiagnosticCSSTheme.border.cgColor
        closeBtn.heightAnchor.constraint(equalToConstant: 44).isActive = true
        closeBtn.addTarget(self, action: #selector(handleDismissTapped), for: .touchUpInside)

        let primaryActionBtn = UIButton(type: .system)
        let hasHealthyAlternative: Bool = {
            if case .currentFailedFoundAlternatives(_, _, let list, _) = summary, !list.isEmpty {
                return true
            }
            return false
        }()

        primaryActionBtn.setTitle(hasHealthyAlternative ? "Đổi Máy Chủ" : "Khám Toàn Diện", for: .normal)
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

            headerSub.topAnchor.constraint(equalTo: titleRow.bottomAnchor, constant: 5),
            headerSub.leadingAnchor.constraint(equalTo: headerBox.leadingAnchor, constant: 14),
            headerSub.trailingAnchor.constraint(equalTo: headerBox.trailingAnchor, constant: -14),
            headerSub.bottomAnchor.constraint(equalTo: headerBox.bottomAnchor, constant: -13),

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

    private func makeHeadlineSummaryText() -> String
    {
        switch summary {
        case .currentFailedFoundAlternatives(_, _, let healthy, _):
            let sorted = sortVerifiedServersForDisplay(healthy)
            if let best = sorted.first {
                return "Khuyên dùng: \(best.name) (\(best.pingMs)ms)"
            }
            return "Tìm thấy \(healthy.count) máy chủ hoạt động ổn định"
        case .allServersFailed(_, let total, _):
            return "Cả \(total) máy chủ Anisette đều đang gián đoạn"
        case .appleAccountIssue:
            return "Máy chủ vẫn hoạt động • Cần kiểm tra Apple ID"
        case .currentServerHealthy, .currentServerAliveNeedsAppleAuth:
            return "Máy chủ Anisette đang hoạt động ổn định"
        }
    }

    private func makeAnisetteScanHighlightView() -> UIView?
    {
        switch summary
        {
        case .currentServerHealthy, .currentServerAliveNeedsAppleAuth:
            return nil

        case .currentFailedFoundAlternatives(let failedName, _, let healthyList, let scannedCount):
            let sortedHealthy = sortVerifiedServersForDisplay(healthyList)
            self.healthyServersList = sortedHealthy

            let box = UIView()
            box.translatesAutoresizingMaskIntoConstraints = false
            box.backgroundColor = DiagnosticCSSTheme.light
            box.layer.cornerRadius = 15
            box.layer.borderWidth = 1.1
            box.layer.borderColor = DiagnosticCSSTheme.innerBorder.cgColor

            let vStack = UIStackView()
            vStack.translatesAutoresizingMaskIntoConstraints = false
            vStack.axis = .vertical
            vStack.spacing = 9
            box.addSubview(vStack)

            let shortName = DiagnosticSerialHelper.conciseServerName(failedName)
            let titleLbl = UILabel()
            titleLbl.numberOfLines = 0
            titleLbl.font = UIFont.systemFont(ofSize: 13.5, weight: .bold)
            titleLbl.textColor = DiagnosticCSSTheme.pureBlack
            titleLbl.text = "Máy chủ \(shortName) đang lỗi . Đã lọc thông minh \(scannedCount) máy chủ khác - Có \(sortedHealthy.count) máy chủ tốt:"
            vStack.addArrangedSubview(titleLbl)

            for (idx, srv) in sortedHealthy.enumerated() {
                let tagSuffix = badgeSuffixForServer(srv, index: idx)
                let btn = makeHealthyServerActionButton(
                    index: idx,
                    server: srv,
                    prefixTitle: "⚡ Chọn",
                    badgeSuffix: tagSuffix,
                    cornerRadius: 12
                )
                btn.addTarget(self, action: #selector(handleQuickSwitchServer(_:)), for: .touchUpInside)
                serverButtons.append(btn)
                vStack.addArrangedSubview(btn)
            }

            NSLayoutConstraint.activate([
                vStack.topAnchor.constraint(equalTo: box.topAnchor, constant: 12),
                vStack.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 12),
                vStack.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -12),
                vStack.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -12)
            ])
            return box

        case .allServersFailed(let failedName, let totalCount, let lastDetail):
            let shortName = DiagnosticSerialHelper.conciseServerName(failedName)
            let box = UIView()
            box.translatesAutoresizingMaskIntoConstraints = false
            box.backgroundColor = DiagnosticCSSTheme.red.withAlphaComponent(0.08)
            box.layer.cornerRadius = 14
            box.layer.borderWidth = 1.2
            box.layer.borderColor = DiagnosticCSSTheme.red.withAlphaComponent(0.38).cgColor

            let lbl = UILabel()
            lbl.translatesAutoresizingMaskIntoConstraints = false
            lbl.numberOfLines = 0
            lbl.font = UIFont.systemFont(ofSize: 13.5, weight: .bold)
            lbl.textColor = DiagnosticCSSTheme.red
            lbl.text = "Máy chủ \(shortName) đang lỗi . Đã quét toàn bộ \(totalCount) máy chủ nhưng hiện chưa có máy chủ nào phản hồi tốt.\nChi tiết: \(lastDetail)"
            box.addSubview(lbl)

            NSLayoutConstraint.activate([
                lbl.topAnchor.constraint(equalTo: box.topAnchor, constant: 12),
                lbl.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 12),
                lbl.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -12),
                lbl.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -12)
            ])
            return box

        case .appleAccountIssue(let srv, let detail):
            let shortName = DiagnosticSerialHelper.conciseServerName(srv)
            let box = UIView()
            box.translatesAutoresizingMaskIntoConstraints = false
            box.backgroundColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.10)
            box.layer.cornerRadius = 14
            box.layer.borderWidth = 1.1
            box.layer.borderColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.4).cgColor

            let lbl = UILabel()
            lbl.translatesAutoresizingMaskIntoConstraints = false
            lbl.numberOfLines = 0
            lbl.font = UIFont.systemFont(ofSize: 13, weight: .bold)
            lbl.textColor = DiagnosticCSSTheme.pureBlack
            lbl.text = "🔑 Máy chủ \(shortName) vẫn sống, nhưng Tài khoản Apple ID cần đăng nhập lại: \(detail)"
            box.addSubview(lbl)

            NSLayoutConstraint.activate([
                lbl.topAnchor.constraint(equalTo: box.topAnchor, constant: 11),
                lbl.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 12),
                lbl.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -12),
                lbl.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -11)
            ])
            return box
        }
    }

    private func applyServerSwitchAndDismiss(chosen: VerifiedAnisetteServerInfo, tappedButton: UIButton?)
    {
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
        self.dismiss(animated: true)
    }

    @objc private func handlePrimaryActionTapped(_ sender: UIButton)
    {
        if let bestServer = healthyServersList.first {
            let targetBtn = serverButtons.first

            sender.setTitle("✓ Đã Đổi", for: .normal)
            sender.backgroundColor = DiagnosticCSSTheme.green
            sender.isEnabled = false

            applyServerSwitchAndDismiss(chosen: bestServer, tappedButton: targetBtn)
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
        StepSpec(title: "3. Máy chủ Anisette (Phễu lọc thông minh)", symbol: "server.rack", accentColor: DiagnosticCSSTheme.teal),
        StepSpec(title: "4. Chứng chỉ gốc (Certificate)", symbol: "checkmark.seal.fill", accentColor: DiagnosticCSSTheme.purple),
        StepSpec(title: "5. Đồng bộ Chứng chỉ các App đang cài", symbol: "square.stack.3d.up.badge.a.fill", accentColor: DiagnosticCSSTheme.indigo),
        StepSpec(title: "6. Chuẩn Gộp ID Mở rộng (Tối ưu Làm mới)", symbol: "puzzlepiece.extension.fill", accentColor: DiagnosticCSSTheme.orange)
    ]

    #if !os(tvOS)
    override var preferredStatusBarStyle: UIStatusBarStyle {
        return .darkContent
    }
    #endif

    override func viewDidLoad()
    {
        super.viewDidLoad()
        self.overrideUserInterfaceStyle = .light
        self.navigationItem.title = nil

        setupUI()
        resetAllStepsToIdle()
        applyExternalReportIfAvailable()

        (self.tabBarController as? TabBarController)?.applyVietnameseTabBarItems()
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
        subLabel.text = "✨ Dò Máy chủ Anisette phân tầng (Bảo vệ Apple ID) • Kiểm tra VPN, Pairing, Chứng chỉ & Chuẩn ID"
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

        let container = UIView()
        container.translatesAutoresizingMaskIntoConstraints = false
        container.backgroundColor = DiagnosticCSSTheme.white
        container.layer.cornerRadius = DiagnosticCSSTheme.cornerRadius
        container.layer.borderWidth = 1.2
        container.layer.borderColor = DiagnosticCSSTheme.blue.withAlphaComponent(0.38).cgColor
        container.layer.shadowColor = DiagnosticCSSTheme.blue.cgColor
        container.layer.shadowOffset = CGSize(width: 0, height: 4)
        container.layer.shadowRadius = 10
        container.layer.shadowOpacity = 0.08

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

        guard let summary,
              case .currentFailedFoundAlternatives(let failedLabel, _, let healthyServers, let scannedCount) = summary,
              !healthyServers.isEmpty else {
            quickServersWrapper.isHidden = true
            return
        }

        let sortedServers = sortVerifiedServersForDisplay(healthyServers)
        displayedHealthyServers = sortedServers

        let shortFailed = DiagnosticSerialHelper.conciseServerName(failedLabel)
        quickServersSummaryLabel.text = "Máy chủ \(shortFailed) đang lỗi . Đã lọc thông minh \(scannedCount) máy chủ khác - Có \(sortedServers.count) máy chủ tốt:"

        for (idx, srv) in sortedServers.enumerated() {
            let bestBadge = badgeSuffixForServer(srv, index: idx)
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
        let detailNote = chosen.appleIDVerified
            ? "Đã xác thực thành công ID '\(chosen.testedAppName)'"
            : "OTP chuẩn • Sẵn sàng sử dụng"
        updateStep(2, state: .success("Đã đổi sang máy chủ TỐT [\(chosen.name)] (\(chosen.pingMs)ms • \(detailNote))."))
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
        container.backgroundColor = DiagnosticCSSTheme.white
        container.layer.cornerRadius = DiagnosticCSSTheme.cornerRadius
        container.layer.borderWidth = 1.1
        container.layer.borderColor = DiagnosticCSSTheme.border.cgColor
        container.layer.shadowColor = DiagnosticCSSTheme.blue.cgColor
        container.layer.shadowOffset = CGSize(width: 0, height: 5)
        container.layer.shadowRadius = 11
        container.layer.shadowOpacity = 0.08

        let badgeBox = UIView()
        badgeBox.translatesAutoresizingMaskIntoConstraints = false
        badgeBox.backgroundColor = spec.accentColor.withAlphaComponent(0.14)
        badgeBox.layer.cornerRadius = 8.5
        badgeBox.layer.borderWidth = 1.0
        badgeBox.layer.borderColor = spec.accentColor.withAlphaComponent(0.28).cgColor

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
        pillView.layer.borderColor = DiagnosticCSSTheme.innerBorder.cgColor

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
        statusBox.layer.borderColor = DiagnosticCSSTheme.innerBorder.cgColor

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
        statusLabel.textColor = DiagnosticCSSTheme.pureBlack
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
        remediationContainer.backgroundColor = DiagnosticCSSTheme.white
        remediationContainer.layer.cornerRadius = DiagnosticCSSTheme.cornerRadius
        remediationContainer.layer.borderWidth = 1.3
        remediationContainer.layer.borderColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.55).cgColor
        remediationContainer.layer.shadowColor = DiagnosticCSSTheme.orange.cgColor
        remediationContainer.layer.shadowOffset = CGSize(width: 0, height: 5)
        remediationContainer.layer.shadowRadius = 12
        remediationContainer.layer.shadowOpacity = 0.12

        let innerBox = UIView()
        innerBox.translatesAutoresizingMaskIntoConstraints = false
        innerBox.backgroundColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.08)
        innerBox.layer.cornerRadius = 13
        innerBox.layer.borderWidth = 1.0
        innerBox.layer.borderColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.28).cgColor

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
        let hasWifi = minimuxer.network.isWifiSatisfied
        if hasWifi {
            networkPillView.isHidden = false
            networkBadgeLabel.text = "🛜 Mạng hiện tại: Wi-Fi (Kiểm tra trực tiếp không cần tắt 4G)"
            networkPillView.backgroundColor = DiagnosticCSSTheme.green.withAlphaComponent(0.28)
        } else {
            networkPillView.isHidden = false
            networkBadgeLabel.text = "📶 Mạng hiện tại: Dữ liệu di động (4G/5G)"
            networkPillView.backgroundColor = UIColor.white.withAlphaComponent(0.18)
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
            card.pillView.backgroundColor = card.accentColor.withAlphaComponent(0.12)
            card.pillView.layer.borderColor = card.accentColor.withAlphaComponent(0.25).cgColor

            card.statusBox.backgroundColor = DiagnosticCSSTheme.light
            card.statusBox.layer.borderColor = DiagnosticCSSTheme.innerBorder.cgColor
            card.statusIconView.image = UIImage(systemName: "clock.badge.questionmark", withConfiguration: stCfg)
            card.statusIconView.tintColor = card.accentColor
            card.statusLabel.text = "Bấm nút Khám bệnh phía trên để bắt đầu kiểm tra..."
            card.statusLabel.textColor = DiagnosticCSSTheme.pureBlack

        case .running(let msg):
            card.symbolImageView.isHidden = true
            card.spinner.startAnimating()
            card.pillLabel.text = "Đang khám..."
            card.pillLabel.textColor = DiagnosticCSSTheme.blue
            card.pillView.backgroundColor = DiagnosticCSSTheme.blue.withAlphaComponent(0.14)
            card.pillView.layer.borderColor = DiagnosticCSSTheme.blue.withAlphaComponent(0.35).cgColor

            card.statusBox.backgroundColor = DiagnosticCSSTheme.blue.withAlphaComponent(0.08)
            card.statusBox.layer.borderColor = DiagnosticCSSTheme.blue.withAlphaComponent(0.28).cgColor
            card.statusIconView.image = UIImage(systemName: "waveform.path.ecg", withConfiguration: stCfg)
            card.statusIconView.tintColor = DiagnosticCSSTheme.blue
            card.statusLabel.text = msg
            card.statusLabel.textColor = DiagnosticCSSTheme.blue

        case .success(let msg):
            card.spinner.stopAnimating()
            card.symbolImageView.isHidden = false
            card.pillLabel.text = "Tốt • Ổn định"
            card.pillLabel.textColor = DiagnosticCSSTheme.green
            card.pillView.backgroundColor = DiagnosticCSSTheme.green.withAlphaComponent(0.15)
            card.pillView.layer.borderColor = DiagnosticCSSTheme.green.withAlphaComponent(0.35).cgColor

            card.statusBox.backgroundColor = DiagnosticCSSTheme.green.withAlphaComponent(0.09)
            card.statusBox.layer.borderColor = DiagnosticCSSTheme.green.withAlphaComponent(0.30).cgColor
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
            card.pillView.layer.borderColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.38).cgColor

            card.statusBox.backgroundColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.10)
            card.statusBox.layer.borderColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.35).cgColor
            card.statusIconView.image = UIImage(systemName: "exclamationmark.triangle.fill", withConfiguration: stCfg)
            card.statusIconView.tintColor = DiagnosticCSSTheme.orange
            card.statusLabel.text = msg
            card.statusLabel.textColor = DiagnosticCSSTheme.pureBlack

        case .failure(let msg):
            card.spinner.stopAnimating()
            card.symbolImageView.isHidden = false
            card.pillLabel.text = "Phát hiện lỗi"
            card.pillLabel.textColor = DiagnosticCSSTheme.red
            card.pillView.backgroundColor = DiagnosticCSSTheme.red.withAlphaComponent(0.15)
            card.pillView.layer.borderColor = DiagnosticCSSTheme.red.withAlphaComponent(0.38).cgColor

            card.statusBox.backgroundColor = DiagnosticCSSTheme.red.withAlphaComponent(0.09)
            card.statusBox.layer.borderColor = DiagnosticCSSTheme.red.withAlphaComponent(0.32).cgColor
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
