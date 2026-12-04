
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
        config.timeoutIntervalForRequest = 3.0
        config.timeoutIntervalForResource = 3.4
        config.waitsForConnectivity = false
        config.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        config.urlCache = nil
        config.httpCookieStorage = nil
        config.httpMaximumConnectionsPerHost = 4
        return URLSession(configuration: config)
    }()

    /// Максимально chính xác độ lệch đồng hồ tối đa cho phép với Apple Anisette (giây)
    static let maxAllowedClockSkewSeconds: TimeInterval = 90.0

    private static let dateParserLock = NSLock()
    private nonisolated(unsafe) static let httpDateFormatters: [DateFormatter] = {
        let formats = [
            "EEE, dd MMM yyyy HH:mm:ss zzz",
            "EEEE, dd-MMM-yy HH:mm:ss zzz",
            "EEE MMM dd HH:mm:ss yyyy",
            "EEE MMM  d HH:mm:ss yyyy"
        ]
        return formats.map { fmt in
            let df = DateFormatter()
            df.locale = Locale(identifier: "en_US_POSIX")
            df.timeZone = TimeZone(secondsFromGMT: 0)
            df.dateFormat = fmt
            return df
        }
    }()

    private nonisolated(unsafe) static let isoFormatterFractional: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private nonisolated(unsafe) static let isoFormatterStandard: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    static func parseHTTPDate(_ raw: String?) -> Date? {
        guard let raw = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
            return nil
        }
        dateParserLock.lock()
        defer { dateParserLock.unlock() }
        for formatter in httpDateFormatters {
            if let date = formatter.date(from: raw) {
                return date
            }
        }
        return nil
    }

    static func parseISO8601Date(_ raw: String?) -> Date? {
        guard let raw = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
            return nil
        }
        dateParserLock.lock()
        defer { dateParserLock.unlock() }
        if let d = isoFormatterFractional.date(from: raw) {
            return d
        }
        return isoFormatterStandard.date(from: raw)
    }

    static func buildV3ClientInfoURL(from baseURL: URL) -> URL? {
        var str = baseURL.absoluteString.trimmingCharacters(in: .whitespacesAndNewlines)
        while str.hasSuffix("/") {
            str.removeLast()
        }
        let lower = str.lowercased()
        if lower.hasSuffix("/v3/client_info") {
            return URL(string: str)
        } else if lower.hasSuffix("/v3") {
            return URL(string: str + "/client_info")
        } else {
            return URL(string: str + "/v3/client_info")
        }
    }

    static func looksLikeHTMLPayload(data: Data, response: HTTPURLResponse) -> Bool {
        if let contentType = response.value(forHTTPHeaderField: "Content-Type")?.lowercased(),
           contentType.contains("text/html") {
            return true
        }
        let prefixData = data.prefix(256)
        if let text = String(data: prefixData, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased() {
            if text.hasPrefix("<!doctype html") || text.hasPrefix("<html") || text.hasPrefix("<head") {
                return true
            }
        }
        return false
    }
}

/// Theo dõi đường truyền mạng thực tế để phân biệt Mất mạng / Chế độ máy bay với việc Sập máy chủ
private final class DiagnosticConnectivityMonitor: @unchecked Sendable {
    static let shared = DiagnosticConnectivityMonitor()

    struct PathSnapshot: Sendable {
        let status: NWPath.Status
        let hasWifi: Bool
        let hasCellular: Bool
        let hasWiredEthernet: Bool

        var hasPhysicalRoute: Bool {
            #if targetEnvironment(simulator)
            return status == .satisfied
            #else
            return hasWifi || hasCellular || hasWiredEthernet
            #endif
        }
    }

    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "com.sidestore.diagnostic.pathmonitor", qos: .utility)
    private let lock = NSLock()
    private var latestSnapshot: PathSnapshot?

    private init() {
        monitor.pathUpdateHandler = { [weak self] path in
            guard let self else { return }
            let snap = PathSnapshot(
                status: path.status,
                hasWifi: path.usesInterfaceType(.wifi),
                hasCellular: path.usesInterfaceType(.cellular),
                hasWiredEthernet: path.usesInterfaceType(.wiredEthernet)
            )
            self.lock.lock()
            self.latestSnapshot = snap
            self.lock.unlock()
        }
        monitor.start(queue: queue)
    }

    func currentSnapshot() async -> PathSnapshot {
        lock.lock()
        if let existing = latestSnapshot {
            lock.unlock()
            return existing
        }
        lock.unlock()

        try? await Task.sleep(nanoseconds: 70_000_000)

        lock.lock()
        let updated = latestSnapshot
        lock.unlock()

        if let updated {
            return updated
        }
        let path = monitor.currentPath
        return PathSnapshot(
            status: path.status,
            hasWifi: path.usesInterfaceType(.wifi),
            hasCellular: path.usesInterfaceType(.cellular),
            hasWiredEthernet: path.usesInterfaceType(.wiredEthernet)
        )
    }

    nonisolated static func isDefiniteOfflineError(_ error: Error) -> Bool {
        let nsErr = error as NSError
        guard nsErr.domain == NSURLErrorDomain else { return false }
        let offlineCodes: Set<Int> = [
            NSURLErrorNotConnectedToInternet,
            NSURLErrorDataNotAllowed,
            NSURLErrorInternationalRoamingOff,
            NSURLErrorCallIsActive
        ]
        return offlineCodes.contains(nsErr.code)
    }

    /// Kiểm chứng nhanh với hạ tầng Apple để chắc chắn thiết bị thực sự có/mất Internet (kể cả khi đang bật VPN utun)
    func canReachAppleInternetCheck(timeout: TimeInterval = 1.5) async -> Bool {
        guard let url = URL(string: "https://captive.apple.com/hotspot-detect.html") else {
            return true
        }
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.timeoutInterval = timeout
        req.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData

        do {
            let (_, resp) = try await DiagnosticNetworkProbe.session.data(for: req)
            if let http = resp as? HTTPURLResponse {
                return (200...499).contains(http.statusCode)
            }
            return true
        } catch {
            return false
        }
    }

    /// Trả về mô tả lỗi nếu thiết bị đang Mất mạng / Chế độ máy bay, ngược lại trả về `nil` nếu có Internet
    func detectOfflineReasonIfAny(triggerError: Error? = nil) async -> String? {
        if let triggerError {
            let nsErr = triggerError as NSError
            if nsErr.domain == NSURLErrorDomain && nsErr.code == NSURLErrorDataNotAllowed {
                let reachable = await canReachAppleInternetCheck(timeout: 1.2)
                if !reachable {
                    return "Chế độ máy bay, đã tắt Dữ liệu di động hoặc đã tắt quyền mạng của ứng dụng"
                }
            }
            if Self.isDefiniteOfflineError(triggerError) {
                let reachable = await canReachAppleInternetCheck(timeout: 1.2)
                if !reachable {
                    return "Thiết bị đang bật Chế độ máy bay hoặc không có kết nối Wi-Fi / 4G"
                }
            }
        }

        let snap = await currentSnapshot()
        if snap.status == .unsatisfied || !snap.hasPhysicalRoute {
            let reachable = await canReachAppleInternetCheck(timeout: 1.3)
            if !reachable {
                return "Thiết bị đang bật Chế độ máy bay hoặc chưa bật mạng Wi-Fi / Dữ liệu di động"
            }
        }
        return nil
    }

    func waitForInternetRestore(maxWaitSeconds: TimeInterval) async {
        let deadline = Date().addingTimeInterval(maxWaitSeconds)
        while Date() < deadline && !Task.isCancelled {
            let snap = await currentSnapshot()
            if snap.status == .satisfied && snap.hasPhysicalRoute {
                return
            }
            try? await Task.sleep(nanoseconds: 250_000_000)
        }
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
    let provisionedAdiBlobBase64: String?

    init(
        name: String,
        address: String,
        pingMs: Int,
        totalMs: Int,
        testedAppName: String,
        provisionedAdiBlobBase64: String? = nil
    ) {
        self.name = name
        self.address = address
        self.pingMs = pingMs
        self.totalMs = totalMs
        self.testedAppName = testedAppName
        self.provisionedAdiBlobBase64 = provisionedAdiBlobBase64
    }
}

enum AnisetteScanSummary: Sendable {
    case currentServerHealthy(serverLabel: String, pingMs: Int, totalMs: Int)
    case currentServerAliveNeedsAppleAuth(serverLabel: String, pingMs: Int)
    case offlineNoInternet(detail: String)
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
        case .offlineNoInternet, .appleAccountIssue, .currentFailedFoundAlternatives, .allServersFailed:
            return false
        }
    }
}

/// Sự kiện phát trực tiếp luồng dò máy chủ để cập nhật UI ngay lập tức khi máy chủ hiện tại lỗi
enum AnisetteLiveScanStage: Sendable {
    case currentServerFailedStartScan(
        failedServerLabel: String,
        failedReason: String,
        totalCandidates: Int
    )
    case step1PingProgress(
        completed: Int,
        total: Int,
        passedCount: Int,
        skippedCount: Int,
        detailLine: String
    )
    case step2ParallelStart(
        passedCount: Int,
        skippedCount: Int
    )
    case step2ParallelProgress(
        completed: Int,
        totalPassed: Int,
        detailLine: String,
        healthyServersSoFar: [VerifiedAnisetteServerInfo]
    )
    case finished(summary: AnisetteScanSummary)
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

        _ = DiagnosticConnectivityMonitor.shared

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
    private weak var activeStartupPopup: SystemDiagnosticStartupPopupViewController?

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

    private enum Step1ProbeResult: Sendable {
        case passed(pingMs: Int, isV3: Bool)
        case wrongTime(skewSeconds: Int)
        case dead(detail: String)
        case offline(detail: String)
    }

    private enum SingleServerCheckOutcome: Sendable {
        case healthy(pingMs: Int, totalMs: Int, testedAppName: String, provisionedAdiBlobBase64: String?)
        case aliveButNoAppleAccount(pingMs: Int, provisionedAdiBlobBase64: String?)
        case appleAccountError(pingMs: Int, detail: String)
        case deadServer(detail: String)
        case fakeOrRejectedServer(pingMs: Int, detail: String)
        case offlineDevice(detail: String)
    }

    private var activeScanAuthContext: PreparedAppleAuthContext?
    /// Fetcher song song: chỉ đọc snapshot `anisetteAdiBlob`, KHÔNG tự ý ghi đè vào `AnisetteConfigManager`
    private var activeAnisetteFetcher: (@MainActor (URL) async throws -> (data: ALTAnisetteData, newAdiBlobBase64: String?))?

    private init() {}

    /// Dừng ngay lập tức tiến trình kiểm tra máy chủ Anisette chạy ngầm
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

        // Chỉ lưu ADI Blob đã được xác thực của đúng máy chủ người dùng chọn (chống ghi đè loạn xạ khi quét)
        if let verifiedBlobBase64 = server.provisionedAdiBlobBase64, !verifiedBlobBase64.isEmpty {
            AnisetteConfigManager.shared.anisetteAdiBlob = verifiedBlobBase64
        }

        SideSign.AnisetteDataManager.shared.clearCache()
        NotificationCenter.default.post(
            name: .anisetteActiveServerDidChange,
            object: nil,
            userInfo: ["address": server.address, "name": server.name]
        )
        debugLog("[AutoDoctor] Switched active Anisette server to: \(server.name) (\(server.address))")
    }

    /// Chạy ngầm khi mở App: Máy chủ hiện tại lỗi thì bung bảng ngay và truyền trực tiếp luồng dò + máy chủ tốt bên dưới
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

            // Chặn sớm nếu đang Chế độ máy bay / Mất mạng để tránh báo động giả lúc vừa mở App
            if let offlineNote = await DiagnosticConnectivityMonitor.shared.detectOfflineReasonIfAny() {
                debugLog("[AutoDoctor] Device is offline (\(offlineNote)). Skipping startup server popup to avoid false alarm.")
                self.latestStartupAnisetteSummary = .offlineNoInternet(detail: offlineNote)
                self.backgroundStartupTask = nil
                self.backgroundStartupTaskID = nil
                return
            }

            debugLog("[AutoDoctor] Starting fast background Anisette server check...")
            self.isRunningBackgroundCheck = true
            self.isRunning = true

            let anisetteCheck = await self.verifyAndScanAnisetteServers(
                scanAlternativesIfCurrentFails: true,
                onProgress: { _ in },
                onLiveStage: { [weak self, weak tabBarController] stage in
                    guard let self, let tabBarController else { return }
                    guard !Task.isCancelled, self.backgroundStartupTaskID == taskID, !self.isRunningFullDiagnostic else { return }
                    self.handleBackgroundLiveScanStage(stage, on: tabBarController)
                }
            )

            guard !Task.isCancelled, self.backgroundStartupTaskID == taskID, !self.isRunningFullDiagnostic else {
                if self.backgroundStartupTaskID == taskID {
                    self.backgroundStartupTask = nil
                    self.backgroundStartupTaskID = nil
                    self.isRunningBackgroundCheck = false
                    self.isRunning = self.isRunningFullDiagnostic
                }
                debugLog("[AutoDoctor] Background Anisette server check stopped because manual diagnostic took over or user acted.")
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

            // Không báo động giả khi mất mạng / chế độ máy bay
            if case .offlineNoInternet(let offlineDetail) = summary {
                debugLog("[AutoDoctor] Offline detected (\(offlineDetail)). Suppressing false 'all servers down' popup.")
                if let popup = self.activeStartupPopup, popup.presentingViewController != nil {
                    popup.applyLiveStage(.finished(summary: summary))
                }
                return
            }

            // Nếu bảng đã hiện sẵn ngay từ lúc máy chủ hiện tại lỗi, chỉ cần cập nhật trạng thái hoàn tất
            if let popup = self.activeStartupPopup, popup.presentingViewController != nil {
                popup.applyLiveStage(.finished(summary: summary))
                return
            }

            debugLog("[AutoDoctor] Anisette issue detected during startup check. Presenting popup...")
            self.presentStartupPopupIfAppropriate(initialStage: .finished(summary: summary), on: tabBarController)
        }
    }

    private func handleBackgroundLiveScanStage(_ stage: AnisetteLiveScanStage, on tabBarController: TabBarController)
    {
        switch stage {
        case .currentServerFailedStartScan:
            if let popup = activeStartupPopup, popup.presentingViewController != nil {
                popup.applyLiveStage(stage)
            } else {
                presentStartupPopupIfAppropriate(initialStage: stage, on: tabBarController)
            }

        case .step1PingProgress, .step2ParallelStart, .step2ParallelProgress, .finished:
            if let popup = activeStartupPopup, popup.presentingViewController != nil {
                popup.applyLiveStage(stage)
            }
        }
    }

    private func presentStartupPopupIfAppropriate(initialStage: AnisetteLiveScanStage, on tabBarController: TabBarController)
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
            initialStage: initialStage,
            onSelectServer: { [weak self, weak tabBarController] chosenServer in
                guard let self else { return }
                self.cancelBackgroundStartupCheck()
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
            onCancelScan: { [weak self] in
                self?.cancelBackgroundStartupCheck()
            },
            onOpenFullDoctor: { [weak self, weak tabBarController] in
                self?.cancelBackgroundStartupCheck()
                tabBarController?.navigateToSystemDiagnostic()
            }
        )
        self.activeStartupPopup = popup
        popup.modalPresentationStyle = .overFullScreen
        popup.modalTransitionStyle = .crossDissolve
        presenter.present(popup, animated: true)
    }

    func executeDiagnosticFlow(
        allowCellularShortcutToggle: Bool,
        scanAlternativeServersOnFailure: Bool,
        onStepUpdate: ((Int, DiagnosticCheckState) -> Void)?,
        onStep5CountUpdate: ((Int) -> Void)?,
        onAnisetteLiveStage: ((AnisetteLiveScanStage) -> Void)? = nil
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
        let pathSnap = await DiagnosticConnectivityMonitor.shared.currentSnapshot()
        let isWifi = minimuxer.network.isWifiSatisfied || pathSnap.hasWifi

        if vpnActive {
            let netNote: String = {
                if isWifi { return "Đang dùng Wi-Fi" }
                if pathSnap.hasCellular { return "Đang dùng 4G/5G" }
                return "Chưa bật Wi-Fi/4G"
            }()
            setStep(0, .success("Đã bật LocalDevVPN (\(netNote))"))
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
            if !isWifi && allowCellularShortcutToggle && pathSnap.hasCellular {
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
            await DiagnosticConnectivityMonitor.shared.waitForInternetRestore(maxWaitSeconds: 2.5)
        }

        // BƯỚC 3: MÁY CHỦ ANISETTE (2 BƯỚC: PING LỌC ĐỒNG THỜI -> QUÉT SONG SONG & PHÁT TRỰC TIẾP)
        let anisetteResult = await verifyAndScanAnisetteServers(
            scanAlternativesIfCurrentFails: scanAlternativeServersOnFailure,
            onProgress: { progressText in
                setStep(2, .running(progressText))
            },
            onLiveStage: { stage in
                onAnisetteLiveStage?(stage)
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

    // MARK: - Chi tiết Kiểm tra & Quét song song Máy chủ Anisette (Bước 3 & Chạy ngầm)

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

    /// Bước 1 Probe chuẩn V3 + Kiểm tra độ lệch thời gian máy chủ
    private nonisolated static func probeAnisetteServerStep1(
        url: URL,
        headers: [String: String],
        timeout: TimeInterval = 2.8
    ) async -> Step1ProbeResult {
        func buildRequest(targetURL: URL, reqTimeout: TimeInterval) -> URLRequest {
            var req = URLRequest(url: targetURL)
            req.httpMethod = "GET"
            req.timeoutInterval = reqTimeout
            req.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
            for (k, v) in headers {
                req.setValue(v, forHTTPHeaderField: k)
            }
            if req.value(forHTTPHeaderField: "Accept") == nil {
                req.setValue("application/json, */*", forHTTPHeaderField: "Accept")
            }
            return req
        }

        func checkServerClockSkew(response: HTTPURLResponse, bodyData: Data?) -> Int? {
            let now = Date()
            if let serverDate = DiagnosticNetworkProbe.parseHTTPDate(response.value(forHTTPHeaderField: "Date")) {
                let diff = abs(serverDate.timeIntervalSince(now))
                if diff > DiagnosticNetworkProbe.maxAllowedClockSkewSeconds {
                    return Int(diff)
                }
            }
            if let bodyData,
               let json = try? JSONSerialization.jsonObject(with: bodyData) as? [String: Any],
               let clientTimeStr = json["X-Apple-I-Client-Time"] as? String,
               let v1Date = DiagnosticNetworkProbe.parseISO8601Date(clientTimeStr) {
                let diff = abs(v1Date.timeIntervalSince(now))
                if diff > DiagnosticNetworkProbe.maxAllowedClockSkewSeconds {
                    return Int(diff)
                }
            }
            return nil
        }

        // 1. Ưu tiên dò endpoint chuẩn Anisette V3 `/v3/client_info` (nhẹ, nhanh, không hiểu nhầm root `/` của V3)
        if let v3URL = DiagnosticNetworkProbe.buildV3ClientInfoURL(from: url) {
            let t0 = CFAbsoluteTimeGetCurrent()
            do {
                let (data, resp) = try await DiagnosticNetworkProbe.session.data(for: buildRequest(targetURL: v3URL, reqTimeout: timeout))
                let elapsedMs = max(1, Int((CFAbsoluteTimeGetCurrent() - t0) * 1000))

                if let http = resp as? HTTPURLResponse {
                    if let skewSec = checkServerClockSkew(response: http, bodyData: data) {
                        return .wrongTime(skewSeconds: skewSec)
                    }

                    let code = http.statusCode
                    if (200...299).contains(code) {
                        if DiagnosticNetworkProbe.looksLikeHTMLPayload(data: data, response: http) {
                            return .dead(detail: "Trả về trang chặn HTML thay vì API V3")
                        }
                        return .passed(pingMs: elapsedMs, isV3: true)
                    } else if (500...599).contains(code) {
                        return .dead(detail: "Lỗi máy chủ HTTP \(code)")
                    } else if code == 429 {
                        return .dead(detail: "Giới hạn truy cập (HTTP 429)")
                    } else if code == 408 {
                        return .dead(detail: "Quá thời gian (HTTP 408)")
                    }
                    // Nếu 404/405/400/403 (có thể URL tùy chỉnh hoặc máy chủ cấu trúc riêng) -> thử fallback xuống URL gốc bên dưới
                } else {
                    return .passed(pingMs: elapsedMs, isV3: true)
                }
            } catch {
                if DiagnosticConnectivityMonitor.isDefiniteOfflineError(error) {
                    return .offline(detail: conciseErrorText(error))
                }
                return .dead(detail: "Không phản hồi (\(conciseErrorText(error)))")
            }
        }

        // 2. Nhánh dự phòng cho URL tùy chỉnh hoặc máy chủ không đặt tại `/v3/client_info`
        let t1 = CFAbsoluteTimeGetCurrent()
        do {
            let (data2, resp2) = try await DiagnosticNetworkProbe.session.data(for: buildRequest(targetURL: url, reqTimeout: min(2.2, timeout)))
            let elapsedMs2 = max(1, Int((CFAbsoluteTimeGetCurrent() - t1) * 1000))

            guard let http2 = resp2 as? HTTPURLResponse else {
                return .passed(pingMs: elapsedMs2, isV3: false)
            }

            if let skewSec = checkServerClockSkew(response: http2, bodyData: data2) {
                return .wrongTime(skewSeconds: skewSec)
            }

            let code2 = http2.statusCode
            if (500...599).contains(code2) {
                return .dead(detail: "Lỗi máy chủ HTTP \(code2)")
            }
            if code2 == 404 || code2 == 429 || code2 == 408 || code2 == 403 {
                return .dead(detail: "Không có dịch vụ Anisette (HTTP \(code2))")
            }
            if (200...299).contains(code2) {
                // Nếu `/v3/client_info` đã lỗi mà gốc `/` lại chỉ trả về trang web HTML tĩnh -> không phải API Anisette sống
                if DiagnosticNetworkProbe.looksLikeHTMLPayload(data: data2, response: http2) {
                    return .dead(detail: "Chỉ phản hồi trang web tĩnh, API Anisette không hoạt động")
                }
                return .passed(pingMs: elapsedMs2, isV3: false)
            }
            return .dead(detail: "Phản hồi không hợp lệ (HTTP \(code2))")
        } catch {
            if DiagnosticConnectivityMonitor.isDefiniteOfflineError(error) {
                return .offline(detail: conciseErrorText(error))
            }
            return .dead(detail: "Không phản hồi (\(conciseErrorText(error)))")
        }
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

    /// Thực thi song song Tầng Anisette + Tầng xác thực Apple (KHÔNG khóa tuần tự, KHÔNG ghi đè anisetteAdiBlob)
    private func evaluateReachableRemoteServer(
        url: URL,
        probeElapsedMs: Int? = nil,
        anisetteTimeout: TimeInterval,
        appleVerifyTimeout: TimeInterval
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

        let anisetteData: ALTAnisetteData
        let newAdiBlobBase64: String?
        do {
            let fetched = try await self.runMainActorWithTimeout(seconds: anisetteTimeout) {
                try await fetcher(url)
            }
            anisetteData = fetched.data
            newAdiBlobBase64 = fetched.newAdiBlobBase64
        } catch is CancellationError {
            return .deadServer(detail: "Đã dừng kiểm tra")
        } catch {
            if let offlineReason = await DiagnosticConnectivityMonitor.shared.detectOfflineReasonIfAny(triggerError: error) {
                return .offlineDevice(detail: offlineReason)
            }
            return .deadServer(detail: "Không cấp được mã bảo mật (\(Self.conciseErrorText(error)))")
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

        guard let auth = activeScanAuthContext else {
            return .aliveButNoAppleAccount(pingMs: pingMs, provisionedAdiBlobBase64: newAdiBlobBase64)
        }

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
                provisionedAdiBlobBase64: newAdiBlobBase64
            )
        } catch is CancellationError {
            return .deadServer(detail: "Đã dừng kiểm tra")
        } catch is ServerCheckTimeoutError {
            if let offlineReason = await DiagnosticConnectivityMonitor.shared.detectOfflineReasonIfAny() {
                return .offlineDevice(detail: offlineReason)
            }
            return .fakeOrRejectedServer(pingMs: pingMs, detail: "Quá thời gian xác thực với Apple")
        } catch {
            if let offlineReason = await DiagnosticConnectivityMonitor.shared.detectOfflineReasonIfAny(triggerError: error) {
                return .offlineDevice(detail: offlineReason)
            }
            let errDetail = Self.conciseErrorText(error)
            if Self.isAppleAccountSpecificError(error) {
                return .appleAccountError(pingMs: pingMs, detail: errDetail)
            }
            return .fakeOrRejectedServer(pingMs: pingMs, detail: errDetail)
        }
    }

    private func verifyAndScanAnisetteServers(
        scanAlternativesIfCurrentFails: Bool,
        onProgress: @escaping (String) -> Void,
        onLiveStage: ((AnisetteLiveScanStage) -> Void)? = nil
    ) async -> (stepState: DiagnosticCheckState, remediationTip: String?, summary: AnisetteScanSummary)
    {
        if Task.isCancelled {
            return (
                .idle,
                nil,
                .allServersFailed(failedServerLabel: "Đã hủy", totalScannedCount: 0, lastErrorDetail: "Đã dừng kiểm tra")
            )
        }

        // 0. Kiểm tra sớm trạng thái Mất mạng / Chế độ máy bay (tránh báo động giả "Sập toàn bộ máy chủ")
        let useODA = UserDefaults.standard.useOnDeviceAnisette
        if let offlineReason = await DiagnosticConnectivityMonitor.shared.detectOfflineReasonIfAny() {
            let summary = AnisetteScanSummary.offlineNoInternet(detail: offlineReason)
            onLiveStage?(.finished(summary: summary))
            return (
                .warning("Thiết bị đang mất kết nối Internet (\(offlineReason)) — Chưa thể kiểm tra máy chủ Anisette (Không phải lỗi sập máy chủ)."),
                "Mất kết nối Internet: \(offlineReason). Bạn hãy tắt Chế độ máy bay, kết nối Wi-Fi hoặc bật Dữ liệu di động (4G/5G) rồi kiểm tra lại nhé!",
                summary
            )
        }

        // Chuẩn bị song song toàn bộ cấu hình 1 lần duy nhất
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

        // Chụp bản đọc (read-only snapshot) của `anisetteAdiBlob` trước khi quét:
        // Tuyệt đối không cho các luồng quét song song tự ý ghi đè vào `AnisetteConfigManager.shared.anisetteAdiBlob`!
        let snapshotAdiBlobData: Data? = AnisetteConfigManager.shared.anisetteAdiBlob.flatMap { Data(base64Encoded: $0) }

        activeAnisetteFetcher = { @MainActor url in
            SideSign.AnisetteDataManager.shared.clearCache()
            let (fetchedData, newAdiBlob) = try await SideSign.AnisetteDataManager.shared.fetchAnisetteDataWithFailover(
                servers: [url],
                startIndex: 0,
                identifier: identifier,
                existingAdiBlob: snapshotAdiBlobData,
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
            SideSign.AnisetteDataManager.shared.clearCache()
            return (fetchedData, newAdiBlob?.base64EncodedString())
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

        var currentFailedLabel: String = ""
        var currentFailedReason: String = ""
        var currentTestedURLString: String? = nil

        // KIỂM TRA MÁY CHỦ ĐANG DÙNG HIỆN TẠI
        if useODA {
            let label = "Anisette Nội bộ (On-Device)"
            onProgress("Đang kiểm tra nhanh \(label)...")
            let start = Date()
            do {
                let odaData = try await runMainActorWithTimeout(seconds: 3.5) {
                    try await OnDeviceAnisetteManager.shared.fetchAnisetteData()
                }
                let pingMs = max(1, Int(Date().timeIntervalSince(start) * 1000))

                if let auth = appleAuthContext {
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
                    let summary = AnisetteScanSummary.currentServerHealthy(serverLabel: label, pingMs: pingMs, totalMs: totalMs)
                    onLiveStage?(.finished(summary: summary))
                    return (
                        .success("Máy chủ TỐT [\(label)]: Sống khỏe (\(pingMs)ms) & Đã xin thử thành công ID '\(appName)' từ Apple (Tổng \(totalMs)ms)."),
                        nil,
                        summary
                    )
                } else {
                    let summary = AnisetteScanSummary.currentServerAliveNeedsAppleAuth(serverLabel: label, pingMs: pingMs)
                    onLiveStage?(.finished(summary: summary))
                    return (
                        .warning("[\(label)] hoạt động (\(pingMs)ms), nhưng chưa đăng nhập Apple ID để kiểm chứng Tầng 2."),
                        "Chưa đăng nhập Apple ID: Hãy đăng nhập tài khoản trong tab Cài đặt -> Tài khoản.",
                        summary
                    )
                }
            } catch {
                if Task.isCancelled {
                    return (
                        .idle,
                        nil,
                        .allServersFailed(failedServerLabel: label, totalScannedCount: 0, lastErrorDetail: "Đã dừng kiểm tra")
                    )
                }
                if let offlineReason = await DiagnosticConnectivityMonitor.shared.detectOfflineReasonIfAny(triggerError: error) {
                    let summary = AnisetteScanSummary.offlineNoInternet(detail: offlineReason)
                    onLiveStage?(.finished(summary: summary))
                    return (
                        .warning("Thiết bị đang mất kết nối Internet (\(offlineReason)) — Không thể xác thực với Apple."),
                        "Mất kết nối Internet: \(offlineReason). Hãy bật mạng Wi-Fi hoặc 4G/5G rồi thử lại.",
                        summary
                    )
                }
                if Self.isAppleAccountSpecificError(error) {
                    let detail = Self.conciseErrorText(error)
                    let summary = AnisetteScanSummary.appleAccountIssue(serverLabel: label, errorDetail: detail)
                    onLiveStage?(.finished(summary: summary))
                    return (
                        .failure("Lỗi Tài khoản Apple ID trên [\(label)]: \(detail)"),
                        "Tài khoản Apple ID cần đăng nhập lại hoặc đã chạm hạn mức: Vui lòng vào Cài đặt -> Tài khoản đăng nhập lại Apple ID (\(detail)).",
                        summary
                    )
                }
                currentFailedLabel = label
                currentFailedReason = Self.conciseErrorText(error)
            }
        } else if let current = resolveCurrentAnisetteServer(cachedItems: initialServerItems) {
            let hostLabel = "\(current.name) (\(current.url.host ?? current.url.absoluteString))"
            currentTestedURLString = current.url.absoluteString
            onProgress("Đang kiểm tra tốc độ cao máy chủ [\(current.name)]...")

            // Bước 1 cho máy chủ hiện tại: Ping V3 + kiểm tra lệch giờ nhanh trước
            let currentStep1 = await Self.probeAnisetteServerStep1(url: current.url, headers: headers, timeout: 2.6)

            if Task.isCancelled {
                return (
                    .idle,
                    nil,
                    .allServersFailed(failedServerLabel: current.name, totalScannedCount: 0, lastErrorDetail: "Đã dừng kiểm tra")
                )
            }

            switch currentStep1 {
            case .offline(let detail):
                if let offlineReason = await DiagnosticConnectivityMonitor.shared.detectOfflineReasonIfAny() {
                    let summary = AnisetteScanSummary.offlineNoInternet(detail: offlineReason)
                    onLiveStage?(.finished(summary: summary))
                    return (
                        .warning("Thiết bị đang mất mạng Internet (\(offlineReason)) — Không phải lỗi máy chủ [\(current.name)]."),
                        "Mất kết nối Internet: \(offlineReason). Hãy kết nối Wi-Fi hoặc bật 4G/5G rồi thử lại nhé!",
                        summary
                    )
                }
                currentFailedLabel = current.name
                currentFailedReason = "Không thể kết nối (\(detail))"

            case .wrongTime(let skewSec):
                currentFailedLabel = current.name
                currentFailedReason = "Sai lệch thời gian (\(skewSec)s)"

            case .dead(let detail):
                if let offlineReason = await DiagnosticConnectivityMonitor.shared.detectOfflineReasonIfAny() {
                    let summary = AnisetteScanSummary.offlineNoInternet(detail: offlineReason)
                    onLiveStage?(.finished(summary: summary))
                    return (
                        .warning("Thiết bị đang mất mạng Internet (\(offlineReason)) — Không phải lỗi máy chủ [\(current.name)]."),
                        "Mất kết nối Internet: \(offlineReason). Hãy kết nối Wi-Fi hoặc bật 4G/5G rồi thử lại nhé!",
                        summary
                    )
                }
                currentFailedLabel = current.name
                currentFailedReason = "Máy chủ chết — \(detail)"

            case .passed(let probeMs, _):
                let outcome = await evaluateReachableRemoteServer(
                    url: current.url,
                    probeElapsedMs: probeMs,
                    anisetteTimeout: 3.0,
                    appleVerifyTimeout: 4.0
                )

                if Task.isCancelled {
                    return (
                        .idle,
                        nil,
                        .allServersFailed(failedServerLabel: current.name, totalScannedCount: 0, lastErrorDetail: "Đã dừng kiểm tra")
                    )
                }

                switch outcome {
                case .healthy(let pingMs, let totalMs, let appName, let newBlobBase64):
                    // Máy chủ đang dùng thực sự sống khỏe -> lưu ADI Blob mới (nếu có) một cách an toàn
                    if let newBlobBase64, !newBlobBase64.isEmpty {
                        AnisetteConfigManager.shared.anisetteAdiBlob = newBlobBase64
                    }
                    let summary = AnisetteScanSummary.currentServerHealthy(serverLabel: hostLabel, pingMs: pingMs, totalMs: totalMs)
                    onLiveStage?(.finished(summary: summary))
                    return (
                        .success("Máy chủ TỐT [\(current.name)]: Sống khỏe (\(pingMs)ms) & Đã xin thử thành công ID '\(appName)' từ Apple (Tổng \(totalMs)ms)."),
                        nil,
                        summary
                    )

                case .aliveButNoAppleAccount(let pingMs, let newBlobBase64):
                    if let newBlobBase64, !newBlobBase64.isEmpty {
                        AnisetteConfigManager.shared.anisetteAdiBlob = newBlobBase64
                    }
                    let summary = AnisetteScanSummary.currentServerAliveNeedsAppleAuth(serverLabel: hostLabel, pingMs: pingMs)
                    onLiveStage?(.finished(summary: summary))
                    return (
                        .warning("Máy chủ [\(current.name)] đang sống (\(pingMs)ms), nhưng chưa đăng nhập Apple ID nên chưa thể xin thử ID từ Apple."),
                        "Chưa đăng nhập Apple ID: Hãy đăng nhập tài khoản Apple ID trong tab Cài đặt -> Tài khoản để Bác sĩ kiểm chứng toàn diện nhé!",
                        summary
                    )

                case .offlineDevice(let offlineReason):
                    let summary = AnisetteScanSummary.offlineNoInternet(detail: offlineReason)
                    onLiveStage?(.finished(summary: summary))
                    return (
                        .warning("Thiết bị đang mất mạng Internet (\(offlineReason)) — Không phải lỗi sập máy chủ."),
                        "Mất kết nối Internet: \(offlineReason). Hãy bật mạng Wi-Fi hoặc Dữ liệu di động rồi thử lại!",
                        summary
                    )

                case .appleAccountError(_, let detail):
                    let summary = AnisetteScanSummary.appleAccountIssue(serverLabel: current.name, errorDetail: detail)
                    onLiveStage?(.finished(summary: summary))
                    return (
                        .failure("Máy chủ [\(current.name)] vẫn sống, nhưng Tài khoản Apple ID báo lỗi: \(detail)"),
                        "Lỗi Phiên đăng nhập / Hạn mức Apple ID: Máy chủ Anisette vẫn hoạt động bình thường nhưng Apple từ chối tài khoản (\(detail)). Hãy vào Cài đặt -> Tài khoản đăng nhập lại Apple ID nhé!",
                        summary
                    )

                case .deadServer(let detail):
                    currentFailedLabel = current.name
                    currentFailedReason = "Máy chủ chết — \(detail)"

                case .fakeOrRejectedServer(_, let detail):
                    currentFailedLabel = current.name
                    currentFailedReason = "Máy chủ lỗi / Apple từ chối cấp ID — \(detail)"
                }
            }
        } else {
            currentFailedLabel = "Chưa cấu hình"
            currentFailedReason = "Địa chỉ máy chủ Anisette trống hoặc không hợp lệ"
        }

        let shortFailedName = DiagnosticSerialHelper.conciseServerName(currentFailedLabel)

        guard scanAlternativesIfCurrentFails else {
            let summary = AnisetteScanSummary.allServersFailed(
                failedServerLabel: shortFailedName,
                totalScannedCount: 1,
                lastErrorDetail: currentFailedReason
            )
            onLiveStage?(.finished(summary: summary))
            return (
                .failure("Máy chủ [\(currentFailedLabel)] lỗi: \(currentFailedReason)"),
                "Máy chủ Anisette [\(currentFailedLabel)] đang lỗi: Vui lòng vào Cài đặt -> Máy chủ Anisette đổi sang máy chủ khác.",
                summary
            )
        }

        if Task.isCancelled {
            return (
                .idle,
                nil,
                .allServersFailed(failedServerLabel: shortFailedName, totalScannedCount: 0, lastErrorDetail: "Đã dừng kiểm tra")
            )
        }

        // Chuẩn bị danh sách máy chủ dự phòng để dò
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

        var candidateItems = allServerItems.filter { !$0.isHidden && $0.address != currentTestedURLString }
        if candidateItems.isEmpty {
            let fallbackAddr = AppConstants.Anisette.Servers.defaultServerURL
            if fallbackAddr != currentTestedURLString {
                candidateItems = [AnisetteServerItem(name: "SideStore Official", address: fallbackAddr, isHidden: false)]
            }
        }

        guard !candidateItems.isEmpty else {
            let summary = AnisetteScanSummary.allServersFailed(
                failedServerLabel: shortFailedName,
                totalScannedCount: 1,
                lastErrorDetail: currentFailedReason
            )
            onLiveStage?(.finished(summary: summary))
            return (
                .failure("Máy chủ [\(currentFailedLabel)] lỗi (\(currentFailedReason)) và không có máy chủ dự phòng nào khác trong danh sách!"),
                "Tất cả máy chủ Anisette đều không khả dụng: Hãy kiểm tra kết nối mạng Wi-Fi/4G hoặc vào Cài đặt -> Máy chủ Anisette nạp lại danh sách máy chủ mới.",
                summary
            )
        }

        let totalOtherCount = candidateItems.count

        // PHÁT SỰ KIỆN MỞ BẢNG NGAY LẬP TỨC KHI MÁY CHỦ HIỆN TẠI LỖI!
        onLiveStage?(
            .currentServerFailedStartScan(
                failedServerLabel: shortFailedName,
                failedReason: currentFailedReason,
                totalCandidates: totalOtherCount
            )
        )
        onProgress("Máy chủ [\(shortFailedName)] lỗi! Bước 1/2: Đang ping đồng thời \(totalOtherCount) máy chủ...")

        // =========================================================================
        // BƯỚC 1: PING ĐỒNG THỜI TẤT CẢ MÁY CHỦ — CHẾT HOẶC SAI THỜI GIAN THÌ BỎ QUA
        // =========================================================================
        struct Step1PassedCandidate: Sendable {
            let item: AnisetteServerItem
            let url: URL
            let pingMs: Int
        }

        var passedStep1Candidates: [Step1PassedCandidate] = []
        var skippedStep1Count = 0
        var wrongTimeCount = 0
        var lastAltErrorDetail: String = currentFailedReason

        await withTaskGroup(of: (AnisetteServerItem, URL?, Step1ProbeResult).self) { group in
            for item in candidateItems {
                group.addTask {
                    if Task.isCancelled {
                        return (item, nil, .dead(detail: "Đã dừng kiểm tra"))
                    }
                    let trimmedAddr = item.address.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard let url = URL(string: trimmedAddr) else {
                        return (item, nil, .dead(detail: "URL không hợp lệ"))
                    }
                    let probeRes = await Self.probeAnisetteServerStep1(url: url, headers: headers, timeout: 3.0)
                    return (item, url, probeRes)
                }
            }

            var step1Done = 0
            for await (item, parsedURL, res) in group {
                if Task.isCancelled {
                    group.cancelAll()
                    break
                }
                step1Done += 1
                let detailLine: String

                switch res {
                case .passed(let pingMs, _):
                    if let parsedURL {
                        passedStep1Candidates.append(Step1PassedCandidate(item: item, url: parsedURL, pingMs: pingMs))
                    }
                    detailLine = "✓ \(item.name): \(pingMs)ms (Giờ chuẩn)"

                case .wrongTime(let skewSec):
                    skippedStep1Count += 1
                    wrongTimeCount += 1
                    lastAltErrorDetail = "Sai lệch thời gian (\(skewSec)s)"
                    detailLine = "⏭ Bỏ qua \(item.name): Sai thời gian (\(skewSec)s)"

                case .dead(let reason):
                    skippedStep1Count += 1
                    lastAltErrorDetail = reason
                    detailLine = "⏭ Bỏ qua \(item.name): \(reason)"

                case .offline(let reason):
                    skippedStep1Count += 1
                    lastAltErrorDetail = reason
                    detailLine = "📴 \(item.name): Không có mạng"
                }

                onProgress("Bước 1/2: Đang ping (\(step1Done)/\(totalOtherCount)) • Qua vòng 1: \(passedStep1Candidates.count) • Bỏ qua: \(skippedStep1Count)")
                onLiveStage?(
                    .step1PingProgress(
                        completed: step1Done,
                        total: totalOtherCount,
                        passedCount: passedStep1Candidates.count,
                        skippedCount: skippedStep1Count,
                        detailLine: detailLine
                    )
                )
            }
        }

        if Task.isCancelled {
            return (
                .idle,
                nil,
                .allServersFailed(failedServerLabel: shortFailedName, totalScannedCount: 0, lastErrorDetail: "Đã dừng kiểm tra")
            )
        }

        // Nếu không có máy chủ nào qua Bước 1 -> Kiểm chứng ngay xem có phải mất mạng Internet không!
        if passedStep1Candidates.isEmpty {
            let appleReachable = await DiagnosticConnectivityMonitor.shared.canReachAppleInternetCheck(timeout: 1.5)
            if !appleReachable {
                let offlineMsg = "Thiết bị đang mất kết nối Internet hoặc bật Chế độ máy bay"
                let summary = AnisetteScanSummary.offlineNoInternet(detail: offlineMsg)
                onLiveStage?(.finished(summary: summary))
                return (
                    .warning("Thiết bị đang mất kết nối Internet / Chế độ máy bay! Không phải lỗi sập toàn bộ máy chủ Anisette."),
                    "Mất kết nối Internet: Thiết bị đang bật Chế độ máy bay hoặc Wi-Fi/4G không có Internet. Hãy kiểm tra lại mạng rồi thử lại nhé!",
                    summary
                )
            }

            if wrongTimeCount == totalOtherCount && wrongTimeCount > 0 {
                let clockMsg = "Giờ hệ thống trên iPhone đang bị lệch so với giờ chuẩn quốc tế (\(lastAltErrorDetail))"
                let summary = AnisetteScanSummary.allServersFailed(
                    failedServerLabel: shortFailedName,
                    totalScannedCount: totalOtherCount + 1,
                    lastErrorDetail: clockMsg
                )
                onLiveStage?(.finished(summary: summary))
                return (
                    .failure("Sai lệch Ngày & Giờ trên thiết bị! Tất cả máy chủ bị từ chối do lệch thời gian."),
                    "Sai Ngày & Giờ trên iPhone/iPad: Hãy mở Cài đặt iOS -> Cài đặt chung -> Ngày & Giờ -> Bật 'Đặt tự động' rồi kiểm tra lại!",
                    summary
                )
            }

            let totalScannedAll = totalOtherCount + 1
            let summary = AnisetteScanSummary.allServersFailed(
                failedServerLabel: shortFailedName,
                totalScannedCount: totalScannedAll,
                lastErrorDetail: lastAltErrorDetail
            )
            onLiveStage?(.finished(summary: summary))
            return (
                .failure("Cả \(totalScannedAll) máy chủ Anisette đều không phản hồi hoặc sai thời gian!"),
                "Tất cả \(totalScannedAll) máy chủ Anisette hiện tại đều không hoạt động (\(lastAltErrorDetail)): Bạn hãy bật chế độ Anisette Nội bộ (On-Device) trong Cài đặt hoặc thử lại sau ít phút!",
                summary
            )
        }

        // Sắp xếp các máy chủ vượt qua Bước 1 theo Ping tăng dần để máy chủ nhanh nhất hiện kết quả đầu tiên
        passedStep1Candidates.sort { $0.pingMs < $1.pingMs }
        let totalPassedStep1 = passedStep1Candidates.count

        // =========================================================================
        // BƯỚC 2: QUÉT SONG SONG CÁC MÁY CHỦ ĐÃ QUA BƯỚC 1 (KHÔNG NGHẼN TUẦN TỰ)
        // =========================================================================
        onProgress("Bước 2/2: Đang quét song song \(totalPassedStep1) máy chủ sống (Đã bỏ qua \(skippedStep1Count) chết/sai giờ)...")
        onLiveStage?(
            .step2ParallelStart(
                passedCount: totalPassedStep1,
                skippedCount: skippedStep1Count
            )
        )

        var verifiedHealthyServers: [VerifiedAnisetteServerInfo] = []
        var detectedAppleAccountIssue: (serverName: String, detail: String)? = nil

        await withTaskGroup(of: (Step1PassedCandidate, SingleServerCheckOutcome).self) { group in
            for cand in passedStep1Candidates {
                group.addTask { [weak self] in
                    if Task.isCancelled {
                        return (cand, .deadServer(detail: "Đã dừng kiểm tra"))
                    }
                    guard let self else {
                        return (cand, .deadServer(detail: "Đã dừng kiểm tra"))
                    }
                    let outcome = await self.evaluateReachableRemoteServer(
                        url: cand.url,
                        probeElapsedMs: cand.pingMs,
                        anisetteTimeout: 3.2,
                        appleVerifyTimeout: 4.0
                    )
                    return (cand, outcome)
                }
            }

            var step2Done = 0
            for await (cand, outcome) in group {
                if Task.isCancelled {
                    group.cancelAll()
                    break
                }

                step2Done += 1
                var step2DetailLine = ""

                switch outcome {
                case .healthy(let pingMs, let totalMs, let testedAppName, let blobBase64):
                    verifiedHealthyServers.append(
                        VerifiedAnisetteServerInfo(
                            name: cand.item.name,
                            address: cand.item.address,
                            pingMs: pingMs,
                            totalMs: totalMs,
                            testedAppName: testedAppName,
                            provisionedAdiBlobBase64: blobBase64
                        )
                    )
                    step2DetailLine = "✅ Máy chủ tốt: \(cand.item.name) (\(pingMs)ms)"

                case .aliveButNoAppleAccount(let pingMs, let blobBase64):
                    verifiedHealthyServers.append(
                        VerifiedAnisetteServerInfo(
                            name: cand.item.name,
                            address: cand.item.address,
                            pingMs: pingMs,
                            totalMs: pingMs,
                            testedAppName: "Đã phản hồi mã bảo mật",
                            provisionedAdiBlobBase64: blobBase64
                        )
                    )
                    step2DetailLine = "✅ Máy chủ sống: \(cand.item.name) (\(pingMs)ms)"

                case .appleAccountError(_, let detail):
                    if detectedAppleAccountIssue == nil {
                        detectedAppleAccountIssue = (cand.item.name, detail)
                    }
                    step2DetailLine = "🔑 \(cand.item.name): Lỗi tài khoản Apple ID"

                case .offlineDevice(let detail):
                    lastAltErrorDetail = detail
                    step2DetailLine = "📴 Mất kết nối mạng"

                case .deadServer(let detail), .fakeOrRejectedServer(_, let detail):
                    lastAltErrorDetail = detail
                    step2DetailLine = "✗ Loại \(cand.item.name): \(detail)"
                }

                verifiedHealthyServers.sort {
                    if $0.pingMs != $1.pingMs { return $0.pingMs < $1.pingMs }
                    return $0.totalMs < $1.totalMs
                }

                onProgress("Bước 2/2: Quét song song (\(step2Done)/\(totalPassedStep1)) • Tìm thấy \(verifiedHealthyServers.count) máy chủ tốt...")
                onLiveStage?(
                    .step2ParallelProgress(
                        completed: step2Done,
                        totalPassed: totalPassedStep1,
                        detailLine: step2DetailLine,
                        healthyServersSoFar: verifiedHealthyServers
                    )
                )
            }
        }

        if Task.isCancelled {
            return (
                .idle,
                nil,
                .allServersFailed(failedServerLabel: shortFailedName, totalScannedCount: 0, lastErrorDetail: "Đã dừng kiểm tra")
            )
        }

        if !verifiedHealthyServers.isEmpty {
            let namesList = verifiedHealthyServers.map { "\($0.name) (\($0.pingMs)ms)" }.joined(separator: ", ")
            let summary = AnisetteScanSummary.currentFailedFoundAlternatives(
                failedServerLabel: shortFailedName,
                failedReason: currentFailedReason,
                healthyServers: verifiedHealthyServers,
                totalScannedOtherCount: totalOtherCount
            )
            onLiveStage?(.finished(summary: summary))
            return (
                .failure("Máy chủ \(shortFailedName) đang lỗi . Đã quét \(totalOtherCount) máy chủ khác - Có \(verifiedHealthyServers.count) máy chủ tốt: [\(namesList)]."),
                "Đổi Máy chủ Anisette: Máy chủ đang chọn \(shortFailedName) đang lỗi. Đã quét \(totalOtherCount) máy chủ khác và tìm thấy \(verifiedHealthyServers.count) máy chủ tốt: [\(namesList)].",
                summary
            )
        }

        if let accountIssue = detectedAppleAccountIssue {
            let summary = AnisetteScanSummary.appleAccountIssue(
                serverLabel: accountIssue.serverName,
                errorDetail: accountIssue.detail
            )
            onLiveStage?(.finished(summary: summary))
            return (
                .failure("Máy chủ [\(accountIssue.serverName)] sống nhưng Tài khoản Apple ID gặp lỗi: \(accountIssue.detail)"),
                "Tài khoản Apple ID cần đăng nhập lại: Vui lòng vào Cài đặt -> Tài khoản đăng nhập lại Apple ID (\(accountIssue.detail)).",
                summary
            )
        }

        if let offlineReason = await DiagnosticConnectivityMonitor.shared.detectOfflineReasonIfAny() {
            let summary = AnisetteScanSummary.offlineNoInternet(detail: offlineReason)
            onLiveStage?(.finished(summary: summary))
            return (
                .warning("Thiết bị vừa mất kết nối Internet (\(offlineReason)) trong lúc kiểm tra!"),
                "Mất kết nối Internet: \(offlineReason). Hãy kiểm tra lại Wi-Fi / 4G rồi thử lại.",
                summary
            )
        }

        let totalScannedAll = totalOtherCount + 1
        let summary = AnisetteScanSummary.allServersFailed(
            failedServerLabel: shortFailedName,
            totalScannedCount: totalScannedAll,
            lastErrorDetail: lastAltErrorDetail
        )
        onLiveStage?(.finished(summary: summary))
        return (
            .failure("Cả \(totalScannedAll) máy chủ Anisette đều đang lỗi! Không có máy chủ nào xin được ID từ Apple."),
            "Tất cả \(totalScannedAll) máy chủ Anisette hiện tại đều không hoạt động (\(lastAltErrorDetail)): Bạn hãy kiểm tra lại kết nối mạng Internet, bật chế độ Anisette Nội bộ (On-Device) trong Cài đặt, hoặc thử lại sau ít phút!",
            summary
        )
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

// MARK: - BẢNG THÔNG BÁO KIỂM TRA MÁY CHỦ TỰ ĐỘNG KHI MỞ APP (HIỆN NGAY + STREAM TRỰC TIẾP)

@MainActor
private final class SystemDiagnosticStartupPopupViewController: UIViewController
{
    private var initialStage: AnisetteLiveScanStage
    private let onSelectServer: (VerifiedAnisetteServerInfo) -> Void
    private let onCancelScan: () -> Void
    private let onOpenFullDoctor: () -> Void

    private let dimView = UIView()
    private let cardView = UIView()
    private let headerSubLabel = UILabel()

    private let mainBox = UIView()
    private let statusHeaderLabel = UILabel()

    private let liveStreamBox = UIView()
    private let liveSpinner = UIActivityIndicatorView(style: .medium)
    private let liveStreamLabel = UILabel()

    private let serversStack = UIStackView()
    private let primaryActionBtn = UIButton(type: .system)

    private var serverButtons: [UIButton] = []
    private var healthyServersList: [VerifiedAnisetteServerInfo] = []
    private var currentFailedShortName: String = ""
    private var currentFailedReason: String = ""
    private var didUserPickServer = false

    init(
        initialStage: AnisetteLiveScanStage,
        onSelectServer: @escaping (VerifiedAnisetteServerInfo) -> Void,
        onCancelScan: @escaping () -> Void,
        onOpenFullDoctor: @escaping () -> Void
    ) {
        self.initialStage = initialStage
        self.onSelectServer = onSelectServer
        self.onCancelScan = onCancelScan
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
        applyLiveStage(initialStage)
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

        headerSubLabel.translatesAutoresizingMaskIntoConstraints = false
        headerSubLabel.text = "Đang dò máy chủ phản hồi tốt..."
        headerSubLabel.font = UIFont.systemFont(ofSize: 12.5, weight: .semibold)
        headerSubLabel.textColor = UIColor.white.withAlphaComponent(0.95)
        headerSubLabel.textAlignment = .center
        headerSubLabel.numberOfLines = 2
        headerSubLabel.setContentCompressionResistancePriority(.required, for: .vertical)

        headerBox.addSubview(titleRow)
        headerBox.addSubview(headerSubLabel)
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

        mainBox.translatesAutoresizingMaskIntoConstraints = false
        mainBox.backgroundColor = DiagnosticCSSTheme.light
        mainBox.layer.cornerRadius = 15
        mainBox.layer.borderWidth = 1.1
        mainBox.layer.borderColor = DiagnosticCSSTheme.innerBorder.cgColor

        let innerStack = UIStackView()
        innerStack.translatesAutoresizingMaskIntoConstraints = false
        innerStack.axis = .vertical
        innerStack.spacing = 9
        mainBox.addSubview(innerStack)

        statusHeaderLabel.numberOfLines = 0
        statusHeaderLabel.font = UIFont.systemFont(ofSize: 13.5, weight: .bold)
        statusHeaderLabel.textColor = DiagnosticCSSTheme.pureBlack
        innerStack.addArrangedSubview(statusHeaderLabel)

        liveStreamBox.translatesAutoresizingMaskIntoConstraints = false
        liveStreamBox.backgroundColor = DiagnosticCSSTheme.blue.withAlphaComponent(0.08)
        liveStreamBox.layer.cornerRadius = 11
        liveStreamBox.layer.borderWidth = 1.0
        liveStreamBox.layer.borderColor = DiagnosticCSSTheme.blue.withAlphaComponent(0.26).cgColor

        liveSpinner.translatesAutoresizingMaskIntoConstraints = false
        liveSpinner.color = DiagnosticCSSTheme.blue
        liveSpinner.hidesWhenStopped = true

        liveStreamLabel.translatesAutoresizingMaskIntoConstraints = false
        liveStreamLabel.numberOfLines = 0
        liveStreamLabel.font = UIFont.systemFont(ofSize: 12.5, weight: .semibold)
        liveStreamLabel.textColor = DiagnosticCSSTheme.blue

        liveStreamBox.addSubview(liveSpinner)
        liveStreamBox.addSubview(liveStreamLabel)
        innerStack.addArrangedSubview(liveStreamBox)

        serversStack.axis = .vertical
        serversStack.spacing = 9
        serversStack.isHidden = true
        innerStack.addArrangedSubview(serversStack)

        bodyStack.addArrangedSubview(mainBox)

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

        primaryActionBtn.setTitle("Đang dò...", for: .normal)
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

            innerStack.topAnchor.constraint(equalTo: mainBox.topAnchor, constant: 12),
            innerStack.leadingAnchor.constraint(equalTo: mainBox.leadingAnchor, constant: 12),
            innerStack.trailingAnchor.constraint(equalTo: mainBox.trailingAnchor, constant: -12),
            innerStack.bottomAnchor.constraint(equalTo: mainBox.bottomAnchor, constant: -12),

            liveSpinner.leadingAnchor.constraint(equalTo: liveStreamBox.leadingAnchor, constant: 10),
            liveSpinner.centerYAnchor.constraint(equalTo: liveStreamBox.centerYAnchor),
            liveSpinner.widthAnchor.constraint(equalToConstant: 20),
            liveSpinner.heightAnchor.constraint(equalToConstant: 20),

            liveStreamLabel.topAnchor.constraint(equalTo: liveStreamBox.topAnchor, constant: 9),
            liveStreamLabel.leadingAnchor.constraint(equalTo: liveSpinner.trailingAnchor, constant: 8),
            liveStreamLabel.trailingAnchor.constraint(equalTo: liveStreamBox.trailingAnchor, constant: -10),
            liveStreamLabel.bottomAnchor.constraint(equalTo: liveStreamBox.bottomAnchor, constant: -9),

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

    func applyLiveStage(_ stage: AnisetteLiveScanStage)
    {
        guard !didUserPickServer else { return }

        switch stage {
        case .currentServerFailedStartScan(let failedLabel, let failedReason, let totalCandidates):
            let shortName = DiagnosticSerialHelper.conciseServerName(failedLabel)
            self.currentFailedShortName = shortName
            self.currentFailedReason = failedReason

            mainBox.backgroundColor = DiagnosticCSSTheme.light
            mainBox.layer.borderColor = DiagnosticCSSTheme.innerBorder.cgColor
            statusHeaderLabel.textColor = DiagnosticCSSTheme.pureBlack
            statusHeaderLabel.text = "⚠️ Máy chủ \(shortName) đang lỗi (\(failedReason))."

            headerSubLabel.text = "Máy chủ \(shortName) lỗi • Đang dò \(totalCandidates) máy chủ dự phòng..."
            liveStreamBox.isHidden = false
            liveSpinner.startAnimating()
            liveStreamLabel.text = "📡 Bước 1/2: Đang ping đồng thời \(totalCandidates) máy chủ (lọc chết / sai giờ)..."

            primaryActionBtn.setTitle("Đang dò...", for: .normal)
            primaryActionBtn.isEnabled = false
            primaryActionBtn.alpha = 0.62

        case .step1PingProgress(let completed, let total, let passedCount, let skippedCount, let detailLine):
            liveStreamBox.isHidden = false
            liveSpinner.startAnimating()
            liveStreamLabel.text = "📡 Bước 1/2: Ping (\(completed)/\(total)) • Qua vòng 1: \(passedCount) • Bỏ qua: \(skippedCount)\n\(detailLine)"

        case .step2ParallelStart(let passedCount, let skippedCount):
            liveStreamBox.isHidden = false
            liveSpinner.startAnimating()
            headerSubLabel.text = "Bước 2: Đang quét song song \(passedCount) máy chủ sống..."
            liveStreamLabel.text = "⚡ Bước 2/2: Quét song song \(passedCount) máy chủ qua Bước 1 (Đã bỏ qua \(skippedCount) chết/sai giờ)..."

        case .step2ParallelProgress(let completed, let totalPassed, let detailLine, let healthySoFar):
            liveStreamBox.isHidden = false
            liveSpinner.startAnimating()
            liveStreamLabel.text = "⚡ Bước 2/2: Xác thực song song (\(completed)/\(totalPassed)) • Đạt chuẩn: \(healthySoFar.count)\n\(detailLine)"

            rebuildHealthyServerButtons(with: healthySoFar)
            if let best = healthyServersList.first {
                headerSubLabel.text = "Gợi ý tốt nhất: \(best.name) (\(best.pingMs)ms)"
                statusHeaderLabel.text = "⚠️ Máy chủ \(currentFailedShortName) đang lỗi — Đã tìm thấy \(healthyServersList.count) máy chủ tốt:"
                primaryActionBtn.setTitle("Đổi Máy Chủ", for: .normal)
                primaryActionBtn.isEnabled = true
                primaryActionBtn.alpha = 1.0
            }

        case .finished(let summary):
            liveSpinner.stopAnimating()
            liveStreamBox.isHidden = true
            applyFinalSummary(summary)
        }
    }

    private func applyFinalSummary(_ summary: AnisetteScanSummary)
    {
        switch summary {
        case .currentServerHealthy, .currentServerAliveNeedsAppleAuth:
            headerSubLabel.text = "Máy chủ Anisette đang hoạt động ổn định"
            dismiss(animated: true)

        case .currentFailedFoundAlternatives(let failedName, _, let healthyList, let scannedCount):
            let shortName = DiagnosticSerialHelper.conciseServerName(failedName)
            mainBox.backgroundColor = DiagnosticCSSTheme.light
            mainBox.layer.borderColor = DiagnosticCSSTheme.innerBorder.cgColor
            statusHeaderLabel.textColor = DiagnosticCSSTheme.pureBlack
            statusHeaderLabel.text = "Máy chủ \(shortName) đang lỗi . Đã quét \(scannedCount) máy chủ khác - Có \(healthyList.count) máy chủ tốt:"

            rebuildHealthyServerButtons(with: healthyList)
            if let best = healthyServersList.first {
                headerSubLabel.text = "Gợi ý tốt nhất: \(best.name) (\(best.pingMs)ms)"
            } else {
                headerSubLabel.text = "Tìm thấy \(healthyList.count) máy chủ hoạt động ổn định"
            }

            primaryActionBtn.setTitle("Đổi Máy Chủ", for: .normal)
            primaryActionBtn.isEnabled = true
            primaryActionBtn.alpha = 1.0

        case .allServersFailed(let failedName, let totalCount, let lastDetail):
            let shortName = DiagnosticSerialHelper.conciseServerName(failedName)
            headerSubLabel.text = "Cả \(totalCount) máy chủ Anisette đều đang gián đoạn"
            mainBox.backgroundColor = DiagnosticCSSTheme.red.withAlphaComponent(0.08)
            mainBox.layer.borderColor = DiagnosticCSSTheme.red.withAlphaComponent(0.38).cgColor
            statusHeaderLabel.textColor = DiagnosticCSSTheme.red
            statusHeaderLabel.text = "Máy chủ \(shortName) đang lỗi . Đã quét toàn bộ \(totalCount) máy chủ nhưng hiện chưa có máy chủ nào phản hồi tốt.\nChi tiết: \(lastDetail)"
            serversStack.isHidden = true

            primaryActionBtn.setTitle("Khám Toàn Diện", for: .normal)
            primaryActionBtn.isEnabled = true
            primaryActionBtn.alpha = 1.0

        case .offlineNoInternet(let detail):
            headerSubLabel.text = "Thiết bị đang mất kết nối Internet"
            mainBox.backgroundColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.10)
            mainBox.layer.borderColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.42).cgColor
            statusHeaderLabel.textColor = DiagnosticCSSTheme.pureBlack
            statusHeaderLabel.text = "📴 Thiết bị đang mất kết nối mạng hoặc bật Chế độ máy bay (\(detail)) — Không phải lỗi sập máy chủ Anisette!"
            serversStack.isHidden = true

            primaryActionBtn.setTitle("Khám Toàn Diện", for: .normal)
            primaryActionBtn.isEnabled = true
            primaryActionBtn.alpha = 1.0

        case .appleAccountIssue(let srv, let detail):
            let shortName = DiagnosticSerialHelper.conciseServerName(srv)
            headerSubLabel.text = "Máy chủ vẫn hoạt động • Cần kiểm tra Apple ID"
            mainBox.backgroundColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.10)
            mainBox.layer.borderColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.4).cgColor
            statusHeaderLabel.textColor = DiagnosticCSSTheme.pureBlack
            statusHeaderLabel.text = "🔑 Máy chủ \(shortName) vẫn sống, nhưng Tài khoản Apple ID cần đăng nhập lại: \(detail)"
            serversStack.isHidden = true

            primaryActionBtn.setTitle("Khám Toàn Diện", for: .normal)
            primaryActionBtn.isEnabled = true
            primaryActionBtn.alpha = 1.0
        }
    }

    private func rebuildHealthyServerButtons(with list: [VerifiedAnisetteServerInfo])
    {
        let sorted = list.sorted {
            if $0.pingMs != $1.pingMs { return $0.pingMs < $1.pingMs }
            return $0.totalMs < $1.totalMs
        }
        self.healthyServersList = sorted
        self.serverButtons.removeAll()

        serversStack.arrangedSubviews.forEach {
            serversStack.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        guard !sorted.isEmpty else {
            serversStack.isHidden = true
            return
        }

        for (idx, srv) in sorted.enumerated() {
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
            serversStack.addArrangedSubview(btn)
        }
        serversStack.isHidden = false
    }

    private func applyServerSwitchAndDismiss(chosen: VerifiedAnisetteServerInfo, tappedButton: UIButton?)
    {
        didUserPickServer = true
        liveSpinner.stopAnimating()
        liveStreamBox.isHidden = true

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
        onCancelScan()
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
            onCancelScan()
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
    private let quickServersLiveBox = UIView()
    private let quickServersLiveSpinner = UIActivityIndicatorView(style: .medium)
    private let quickServersLiveLabel = UILabel()
    private let quickServersStack = UIStackView()
    private var displayedHealthyServers: [VerifiedAnisetteServerInfo] = []
    private var liveFailedServerShortName: String = ""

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
        configureQuickServersViews()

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

        for (index, spec) in stepSpecs.enumerated()
        {
            let card = makeStepCard(spec: spec)
            stepCards.append(card)
            cardsStack.addArrangedSubview(card.container)

            // Đặt bảng đổi máy chủ ngay dưới Bước 3 để khi máy chủ hiện tại lỗi là hiện liền bên dưới cùng luồng dò
            if index == 2 {
                cardsStack.addArrangedSubview(quickServersWrapper)
            }
        }
        contentStack.addArrangedSubview(cardsStack)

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

    private func configureQuickServersViews()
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

        quickServersLiveBox.translatesAutoresizingMaskIntoConstraints = false
        quickServersLiveBox.backgroundColor = DiagnosticCSSTheme.blue.withAlphaComponent(0.08)
        quickServersLiveBox.layer.cornerRadius = 11
        quickServersLiveBox.layer.borderWidth = 1.0
        quickServersLiveBox.layer.borderColor = DiagnosticCSSTheme.blue.withAlphaComponent(0.26).cgColor
        quickServersLiveBox.isHidden = true

        quickServersLiveSpinner.translatesAutoresizingMaskIntoConstraints = false
        quickServersLiveSpinner.color = DiagnosticCSSTheme.blue
        quickServersLiveSpinner.hidesWhenStopped = true

        quickServersLiveLabel.translatesAutoresizingMaskIntoConstraints = false
        quickServersLiveLabel.numberOfLines = 0
        quickServersLiveLabel.font = UIFont.systemFont(ofSize: 12.5, weight: .semibold)
        quickServersLiveLabel.textColor = DiagnosticCSSTheme.blue

        quickServersLiveBox.addSubview(quickServersLiveSpinner)
        quickServersLiveBox.addSubview(quickServersLiveLabel)

        quickServersStack.translatesAutoresizingMaskIntoConstraints = false
        quickServersStack.axis = .vertical
        quickServersStack.spacing = 9
        quickServersStack.isHidden = true

        let innerVStack = UIStackView(arrangedSubviews: [quickServersSummaryLabel, quickServersLiveBox, quickServersStack])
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
            innerVStack.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -13),

            quickServersLiveSpinner.leadingAnchor.constraint(equalTo: quickServersLiveBox.leadingAnchor, constant: 10),
            quickServersLiveSpinner.centerYAnchor.constraint(equalTo: quickServersLiveBox.centerYAnchor),
            quickServersLiveSpinner.widthAnchor.constraint(equalToConstant: 20),
            quickServersLiveSpinner.heightAnchor.constraint(equalToConstant: 20),

            quickServersLiveLabel.topAnchor.constraint(equalTo: quickServersLiveBox.topAnchor, constant: 9),
            quickServersLiveLabel.leadingAnchor.constraint(equalTo: quickServersLiveSpinner.trailingAnchor, constant: 8),
            quickServersLiveLabel.trailingAnchor.constraint(equalTo: quickServersLiveBox.trailingAnchor, constant: -10),
            quickServersLiveLabel.bottomAnchor.constraint(equalTo: quickServersLiveBox.bottomAnchor, constant: -9)
        ])
    }

    private func handleAnisetteLiveStage(_ stage: AnisetteLiveScanStage)
    {
        switch stage {
        case .currentServerFailedStartScan(let failedLabel, let failedReason, let totalCandidates):
            let shortFailed = DiagnosticSerialHelper.conciseServerName(failedLabel)
            liveFailedServerShortName = shortFailed
            rebuildQuickServerButtons(with: [])

            quickServersSummaryLabel.text = "⚠️ Máy chủ \(shortFailed) đang lỗi (\(failedReason))."
            quickServersLiveBox.isHidden = false
            quickServersLiveSpinner.startAnimating()
            quickServersLiveLabel.text = "📡 Bước 1/2: Đang ping đồng thời \(totalCandidates) máy chủ (lọc chết / sai giờ)..."
            quickServersWrapper.isHidden = false

        case .step1PingProgress(let completed, let total, let passedCount, let skippedCount, let detailLine):
            quickServersLiveBox.isHidden = false
            quickServersLiveSpinner.startAnimating()
            quickServersLiveLabel.text = "📡 Bước 1/2: Ping (\(completed)/\(total)) • Qua vòng 1: \(passedCount) • Bỏ qua: \(skippedCount)\n\(detailLine)"
            quickServersWrapper.isHidden = false

        case .step2ParallelStart(let passedCount, let skippedCount):
            quickServersLiveBox.isHidden = false
            quickServersLiveSpinner.startAnimating()
            quickServersLiveLabel.text = "⚡ Bước 2/2: Quét song song \(passedCount) máy chủ qua Bước 1 (Đã bỏ qua \(skippedCount) chết/sai giờ)..."
            quickServersWrapper.isHidden = false

        case .step2ParallelProgress(let completed, let totalPassed, let detailLine, let healthySoFar):
            quickServersLiveBox.isHidden = false
            quickServersLiveSpinner.startAnimating()
            quickServersLiveLabel.text = "⚡ Bước 2/2: Xác thực song song (\(completed)/\(totalPassed)) • Đạt chuẩn: \(healthySoFar.count)\n\(detailLine)"

            rebuildQuickServerButtons(with: healthySoFar)
            if !healthySoFar.isEmpty {
                quickServersSummaryLabel.text = "⚠️ Máy chủ \(liveFailedServerShortName) đang lỗi — Đã tìm thấy \(healthySoFar.count) máy chủ tốt:"
            }
            quickServersWrapper.isHidden = false

        case .finished(let summary):
            quickServersLiveSpinner.stopAnimating()
            quickServersLiveBox.isHidden = true
            renderQuickServersBox(from: summary)
        }
    }

    private func rebuildQuickServerButtons(with list: [VerifiedAnisetteServerInfo])
    {
        quickServersStack.arrangedSubviews.forEach {
            quickServersStack.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        let sortedServers = list.sorted {
            if $0.pingMs != $1.pingMs { return $0.pingMs < $1.pingMs }
            return $0.totalMs < $1.totalMs
        }
        displayedHealthyServers = sortedServers

        guard !sortedServers.isEmpty else {
            quickServersStack.isHidden = true
            return
        }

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
        quickServersStack.isHidden = false
    }

    private func renderQuickServersBox(from summary: AnisetteScanSummary?)
    {
        quickServersLiveSpinner.stopAnimating()
        quickServersLiveBox.isHidden = true

        guard let summary,
              case .currentFailedFoundAlternatives(let failedLabel, _, let healthyServers, let scannedCount) = summary,
              !healthyServers.isEmpty else {
            rebuildQuickServerButtons(with: [])
            quickServersWrapper.isHidden = true
            return
        }

        rebuildQuickServerButtons(with: healthyServers)
        let shortFailed = DiagnosticSerialHelper.conciseServerName(failedLabel)
        quickServersSummaryLabel.text = "Máy chủ \(shortFailed) đang lỗi . Đã quét \(scannedCount) máy chủ khác - Có \(displayedHealthyServers.count) máy chủ tốt:"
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
        quickServersLiveSpinner.stopAnimating()
        quickServersLiveBox.isHidden = true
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
        container.backgroundColor = DiagnosticCSSTheme.white
        container.layer.cornerRadius = DiagnosticCSSTheme.cornerRadius
        container.layer.borderWidth = 1.1
        container.layer.borderColor = DiagnosticCSSTheme.border.cgColor
        container.layer.shadowColor = DiagnosticCSSTheme.blue.cgColor
        container.layer.shadowOffset = CGSize(width: 0, height: 5)
        container.layer.shadowRadius = 11
        container.layer.shadowOpacity = 0.06

        let badgeBox = UIView()
        badgeBox.translatesAutoresizingMaskIntoConstraints = false
        badgeBox.backgroundColor = spec.accentColor.withAlphaComponent(0.14)
        badgeBox.layer.cornerRadius = 10

        let symbolView = UIImageView()
        symbolView.translatesAutoresizingMaskIntoConstraints = false
        symbolView.contentMode = .scaleAspectFit
        let symCfg = UIImage.SymbolConfiguration(pointSize: 16, weight: .bold)
        symbolView.image = UIImage(systemName: spec.symbol, withConfiguration: symCfg)
        symbolView.tintColor = spec.accentColor
        badgeBox.addSubview(symbolView)

        let spinner = UIActivityIndicatorView(style: .medium)
        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.hidesWhenStopped = true
        spinner.color = spec.accentColor
        badgeBox.addSubview(spinner)

        let titleLabel = UILabel()
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = spec.title
        titleLabel.font = UIFont.systemFont(ofSize: 14.5, weight: .bold)
        titleLabel.textColor = DiagnosticCSSTheme.pureBlack
        titleLabel.numberOfLines = 2

        let pillView = UIView()
        pillView.translatesAutoresizingMaskIntoConstraints = false
        pillView.backgroundColor = DiagnosticCSSTheme.light
        pillView.layer.cornerRadius = 9
        pillView.layer.borderWidth = 1.0
        pillView.layer.borderColor = DiagnosticCSSTheme.innerBorder.cgColor

        let pillLabel = UILabel()
        pillLabel.translatesAutoresizingMaskIntoConstraints = false
        pillLabel.text = "Chờ khám"
        pillLabel.font = UIFont.systemFont(ofSize: 11, weight: .heavy)
        pillLabel.textColor = spec.accentColor
        pillLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        pillLabel.setContentHuggingPriority(.required, for: .horizontal)
        pillView.addSubview(pillLabel)

        let statusBox = UIView()
        statusBox.translatesAutoresizingMaskIntoConstraints = false
        statusBox.backgroundColor = DiagnosticCSSTheme.light
        statusBox.layer.cornerRadius = 11
        statusBox.layer.borderWidth = 1.0
        statusBox.layer.borderColor = DiagnosticCSSTheme.innerBorder.cgColor

        let statusIconView = UIImageView()
        statusIconView.translatesAutoresizingMaskIntoConstraints = false
        statusIconView.contentMode = .scaleAspectFit
        let statusSymCfg = UIImage.SymbolConfiguration(pointSize: 13, weight: .bold)
        statusIconView.image = UIImage(systemName: "clock.fill", withConfiguration: statusSymCfg)
        statusIconView.tintColor = spec.accentColor

        let statusLabel = UILabel()
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        statusLabel.font = UIFont.systemFont(ofSize: 13, weight: .medium)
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
            badgeBox.widthAnchor.constraint(equalToConstant: 36),
            badgeBox.heightAnchor.constraint(equalToConstant: 36),

            symbolView.centerXAnchor.constraint(equalTo: badgeBox.centerXAnchor),
            symbolView.centerYAnchor.constraint(equalTo: badgeBox.centerYAnchor),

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
            statusBox.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -13),

            statusIconView.leadingAnchor.constraint(equalTo: statusBox.leadingAnchor, constant: 10),
            statusIconView.topAnchor.constraint(equalTo: statusBox.topAnchor, constant: 10),
            statusIconView.widthAnchor.constraint(equalToConstant: 16),
            statusIconView.heightAnchor.constraint(equalToConstant: 16),

            statusLabel.leadingAnchor.constraint(equalTo: statusIconView.trailingAnchor, constant: 8),
            statusLabel.trailingAnchor.constraint(equalTo: statusBox.trailingAnchor, constant: -10),
            statusLabel.topAnchor.constraint(equalTo: statusBox.topAnchor, constant: 9),
            statusLabel.bottomAnchor.constraint(equalTo: statusBox.bottomAnchor, constant: -9)
        ])

        return StepCardViews(
            container: container,
            badgeBox: badgeBox,
            symbolImageView: symbolView,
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
            title: "KẾT LUẬN & HƯỚNG DẪN XỬ LÝ TỪ BÁC SĨ",
            icon: "cross.case.fill",
            accentColor: DiagnosticCSSTheme.magenta
        )

        remediationContainer.translatesAutoresizingMaskIntoConstraints = false
        remediationContainer.backgroundColor = DiagnosticCSSTheme.white
        remediationContainer.layer.cornerRadius = DiagnosticCSSTheme.cornerRadius
        remediationContainer.layer.borderWidth = 1.2
        remediationContainer.layer.borderColor = DiagnosticCSSTheme.border.cgColor
        remediationContainer.layer.shadowColor = DiagnosticCSSTheme.blue.cgColor
        remediationContainer.layer.shadowOffset = CGSize(width: 0, height: 5)
        remediationContainer.layer.shadowRadius = 11
        remediationContainer.layer.shadowOpacity = 0.06

        remediationTextLabel.translatesAutoresizingMaskIntoConstraints = false
        remediationTextLabel.font = UIFont.systemFont(ofSize: 13.5, weight: .semibold)
        remediationTextLabel.textColor = DiagnosticCSSTheme.pureBlack
        remediationTextLabel.numberOfLines = 0
        remediationContainer.addSubview(remediationTextLabel)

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

            remediationTextLabel.topAnchor.constraint(equalTo: remediationContainer.topAnchor, constant: 14),
            remediationTextLabel.leadingAnchor.constraint(equalTo: remediationContainer.leadingAnchor, constant: 14),
            remediationTextLabel.trailingAnchor.constraint(equalTo: remediationContainer.trailingAnchor, constant: -14),
            remediationTextLabel.bottomAnchor.constraint(equalTo: remediationContainer.bottomAnchor, constant: -14)
        ])

        contentStack.addArrangedSubview(remediationSectionWrapper)
    }

    // MARK: - Cập nhật trạng thái UI

    private func updateNetworkBadge()
    {
        Task { @MainActor [weak self] in
            guard let self else { return }
            let snap = await DiagnosticConnectivityMonitor.shared.currentSnapshot()
            let isWifi = minimuxer.network.isWifiSatisfied || snap.hasWifi
            let cellularAutoEnabled = UserDefaults.standard.cellularAutoRefreshEnabled

            if isWifi {
                self.networkBadgeLabel.text = "📶 Mạng hiện tại: Wi-Fi • Sẵn sàng kiểm tra trực tiếp"
            } else if snap.hasCellular {
                let modeText = cellularAutoEnabled ? "Đã bật tự động Phím tắt 4G" : "Đang dùng Dữ liệu di động (4G/5G)"
                self.networkBadgeLabel.text = "📡 Mạng hiện tại: 4G/5G • \(modeText)"
            } else {
                self.networkBadgeLabel.text = "📴 Đang ngoại tuyến / Chế độ máy bay (Chưa có Wi-Fi / 4G)"
            }
        }
    }

    private func resetAllStepsToIdle()
    {
        for i in 0..<stepCards.count {
            updateStep(i, state: .idle)
        }
        if stepCards.indices.contains(4) {
            stepCards[4].titleLabel.text = stepSpecs[4].title
        }
        remediationSectionWrapper.isHidden = true
    }

    private func updateStep(_ index: Int, state: DiagnosticCheckState)
    {
        guard index >= 0 && index < stepCards.count else { return }
        let card = stepCards[index]
        let statusSymCfg = UIImage.SymbolConfiguration(pointSize: 13, weight: .bold)

        switch state {
        case .idle:
            card.spinner.stopAnimating()
            card.symbolImageView.isHidden = false
            card.symbolImageView.tintColor = card.accentColor
            card.badgeBox.backgroundColor = card.accentColor.withAlphaComponent(0.14)

            card.pillLabel.text = "Chờ khám"
            card.pillLabel.textColor = card.accentColor
            card.pillView.backgroundColor = DiagnosticCSSTheme.light
            card.pillView.layer.borderColor = DiagnosticCSSTheme.innerBorder.cgColor

            card.statusBox.backgroundColor = DiagnosticCSSTheme.light
            card.statusBox.layer.borderColor = DiagnosticCSSTheme.innerBorder.cgColor
            card.statusIconView.image = UIImage(systemName: "clock.fill", withConfiguration: statusSymCfg)
            card.statusIconView.tintColor = card.accentColor
            card.statusLabel.text = "Nhấn nút 'Khám bệnh' phía trên để kiểm tra."
            card.statusLabel.textColor = DiagnosticCSSTheme.pureBlack.withAlphaComponent(0.75)
            card.container.layer.borderColor = DiagnosticCSSTheme.border.cgColor

        case .running(let message):
            card.symbolImageView.isHidden = true
            card.spinner.startAnimating()
            card.badgeBox.backgroundColor = DiagnosticCSSTheme.blue.withAlphaComponent(0.14)

            card.pillLabel.text = "Đang dò..."
            card.pillLabel.textColor = DiagnosticCSSTheme.blue
            card.pillView.backgroundColor = DiagnosticCSSTheme.blue.withAlphaComponent(0.10)
            card.pillView.layer.borderColor = DiagnosticCSSTheme.blue.withAlphaComponent(0.32).cgColor

            card.statusBox.backgroundColor = DiagnosticCSSTheme.blue.withAlphaComponent(0.06)
            card.statusBox.layer.borderColor = DiagnosticCSSTheme.blue.withAlphaComponent(0.25).cgColor
            card.statusIconView.image = UIImage(systemName: "waveform.path.ecg", withConfiguration: statusSymCfg)
            card.statusIconView.tintColor = DiagnosticCSSTheme.blue
            card.statusLabel.text = message
            card.statusLabel.textColor = DiagnosticCSSTheme.blue
            card.container.layer.borderColor = DiagnosticCSSTheme.blue.withAlphaComponent(0.45).cgColor

        case .success(let message):
            card.spinner.stopAnimating()
            card.symbolImageView.isHidden = false
            card.symbolImageView.tintColor = DiagnosticCSSTheme.green
            card.badgeBox.backgroundColor = DiagnosticCSSTheme.green.withAlphaComponent(0.14)

            card.pillLabel.text = "Tốt"
            card.pillLabel.textColor = DiagnosticCSSTheme.green
            card.pillView.backgroundColor = DiagnosticCSSTheme.green.withAlphaComponent(0.12)
            card.pillView.layer.borderColor = DiagnosticCSSTheme.green.withAlphaComponent(0.35).cgColor

            card.statusBox.backgroundColor = DiagnosticCSSTheme.green.withAlphaComponent(0.07)
            card.statusBox.layer.borderColor = DiagnosticCSSTheme.green.withAlphaComponent(0.28).cgColor
            card.statusIconView.image = UIImage(systemName: "checkmark.circle.fill", withConfiguration: statusSymCfg)
            card.statusIconView.tintColor = DiagnosticCSSTheme.green
            card.statusLabel.text = message
            card.statusLabel.textColor = DiagnosticCSSTheme.pureBlack
            card.container.layer.borderColor = DiagnosticCSSTheme.green.withAlphaComponent(0.38).cgColor

        case .warning(let message):
            card.spinner.stopAnimating()
            card.symbolImageView.isHidden = false
            card.symbolImageView.tintColor = DiagnosticCSSTheme.orange
            card.badgeBox.backgroundColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.15)

            card.pillLabel.text = "Chú ý"
            card.pillLabel.textColor = DiagnosticCSSTheme.orange
            card.pillView.backgroundColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.12)
            card.pillView.layer.borderColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.38).cgColor

            card.statusBox.backgroundColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.08)
            card.statusBox.layer.borderColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.32).cgColor
            card.statusIconView.image = UIImage(systemName: "exclamationmark.triangle.fill", withConfiguration: statusSymCfg)
            card.statusIconView.tintColor = DiagnosticCSSTheme.orange
            card.statusLabel.text = message
            card.statusLabel.textColor = DiagnosticCSSTheme.pureBlack
            card.container.layer.borderColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.45).cgColor

        case .failure(let message):
            card.spinner.stopAnimating()
            card.symbolImageView.isHidden = false
            card.symbolImageView.tintColor = DiagnosticCSSTheme.red
            card.badgeBox.backgroundColor = DiagnosticCSSTheme.red.withAlphaComponent(0.14)

            card.pillLabel.text = "Lỗi"
            card.pillLabel.textColor = DiagnosticCSSTheme.red
            card.pillView.backgroundColor = DiagnosticCSSTheme.red.withAlphaComponent(0.12)
            card.pillView.layer.borderColor = DiagnosticCSSTheme.red.withAlphaComponent(0.38).cgColor

            card.statusBox.backgroundColor = DiagnosticCSSTheme.red.withAlphaComponent(0.07)
            card.statusBox.layer.borderColor = DiagnosticCSSTheme.red.withAlphaComponent(0.32).cgColor
            card.statusIconView.image = UIImage(systemName: "xmark.octagon.fill", withConfiguration: statusSymCfg)
            card.statusIconView.tintColor = DiagnosticCSSTheme.red
            card.statusLabel.text = message
            card.statusLabel.textColor = DiagnosticCSSTheme.red
            card.container.layer.borderColor = DiagnosticCSSTheme.red.withAlphaComponent(0.48).cgColor
        }
    }

    private func showRemediation(_ tips: [String])
    {
        if tips.isEmpty {
            remediationContainer.backgroundColor = DiagnosticCSSTheme.green.withAlphaComponent(0.08)
            remediationContainer.layer.borderColor = DiagnosticCSSTheme.green.withAlphaComponent(0.38).cgColor
            remediationTextLabel.textColor = DiagnosticCSSTheme.pureBlack
            remediationTextLabel.text = "🎉 Tuyệt vời! Toàn bộ 6 hạng mục hệ thống (VPN, Đường truyền ngầm, Máy chủ Anisette, Chứng chỉ gốc, Đồng bộ ứng dụng và Chuẩn gộp ID mở rộng) đều hoạt động hoàn hảo. Bạn có thể yên tâm Cài đặt và Làm mới ứng dụng!"
        } else {
            remediationContainer.backgroundColor = DiagnosticCSSTheme.white
            remediationContainer.layer.borderColor = DiagnosticCSSTheme.magenta.withAlphaComponent(0.42).cgColor
            remediationTextLabel.textColor = DiagnosticCSSTheme.pureBlack

            let numbered = tips.enumerated().map { idx, text in
                "• Cách xử lý \(idx + 1): \(text)"
            }.joined(separator: "\n\n")
            remediationTextLabel.text = numbered
        }
        remediationSectionWrapper.isHidden = false
    }

    // MARK: - Xử lý Nút Bấm Khám Bệnh

    @objc private func handleStartButtonTouchDown()
    {
        UIView.animate(withDuration: 0.12) {
            self.startButton.transform = CGAffineTransform(scaleX: 0.97, y: 0.97)
        }
    }

    @objc private func handleStartButtonTouchUp()
    {
        UIView.animate(withDuration: 0.15) {
            self.startButton.transform = .identity
        }
    }

    @objc private func handleStartButtonTapped()
    {
        UIView.animate(withDuration: 0.15) {
            self.startButton.transform = .identity
        }

        guard !isRunningDiagnostic else { return }

        #if !os(tvOS)
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.impactOccurred()
        #endif

        runInteractiveFullDiagnostic()
    }

    private func runInteractiveFullDiagnostic()
    {
        isRunningDiagnostic = true
        startButton.isEnabled = false
        startButton.alpha = 0.72
        startButton.setTitle("⏳ BÁC SĨ ĐANG KHÁM HỆ THỐNG...", for: .normal)

        quickServersLiveSpinner.stopAnimating()
        quickServersLiveBox.isHidden = true
        rebuildQuickServerButtons(with: [])
        quickServersWrapper.isHidden = true
        remediationSectionWrapper.isHidden = true

        resetAllStepsToIdle()
        updateNetworkBadge()

        let allowCellularToggle = UserDefaults.standard.cellularAutoRefreshEnabled

        Task { @MainActor [weak self] in
            guard let self else { return }

            let report = await SystemDiagnosticEngine.shared.executeDiagnosticFlow(
                allowCellularShortcutToggle: allowCellularToggle,
                scanAlternativeServersOnFailure: true,
                onStepUpdate: { [weak self] stepIndex, stepState in
                    self?.updateStep(stepIndex, state: stepState)
                },
                onStep5CountUpdate: { [weak self] appCount in
                    guard let self, self.stepCards.indices.contains(4) else { return }
                    self.stepCards[4].titleLabel.text = "5. App đang cài (\(appCount) ứng dụng)"
                },
                onAnisetteLiveStage: { [weak self] liveStage in
                    self?.handleAnisetteLiveStage(liveStage)
                }
            )

            SystemDiagnosticEngine.shared.latestReport = report
            if let summary = report.anisetteSummary {
                SystemDiagnosticEngine.shared.latestStartupAnisetteSummary = summary
            }

            self.renderQuickServersBox(from: report.anisetteSummary)
            self.showRemediation(report.remediationTips)
            self.updateNetworkBadge()

            self.isRunningDiagnostic = false
            self.startButton.isEnabled = true
            self.startButton.alpha = 1.0
            self.startButton.setTitle("🔄 KHÁM LẠI TOÀN DIỆN HỆ THỐNG", for: .normal)

            #if !os(tvOS)
            let feedback = UINotificationFeedbackGenerator()
            feedback.notificationOccurred(report.isCompletelyHealthy ? .success : .warning)
            #endif
        }
    }
}
