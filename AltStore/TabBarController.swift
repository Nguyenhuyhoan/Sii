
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

private struct DiagnosticCSSTheme {
    static let white = UIColor.white
    static let pureBlack = UIColor.black
    static let light = UIColor(red: 245/255, green: 248/255, blue: 255/255, alpha: 1.0)
    static let border = UIColor(red: 220/255, green: 226/255, blue: 236/255, alpha: 1.0)
    static let innerBorder = UIColor(red: 222/255, green: 229/255, blue: 240/255, alpha: 1.0)
    static let blue = UIColor(red: 0/255, green: 123/255, blue: 255/255, alpha: 1.0)
    static let purple = UIColor(red: 111/255, green: 66/255, blue: 193/255, alpha: 1.0)
    static let indigo = UIColor(red: 88/255, green: 86/255, blue: 214/255, alpha: 1.0)
    static let teal = UIColor(red: 23/255, green: 162/255, blue: 184/255, alpha: 1.0)
    static let orange = UIColor(red: 253/255, green: 126/255, blue: 20/255, alpha: 1.0)
    static let green = UIColor(red: 40/255, green: 167/255, blue: 69/255, alpha: 1.0)
    static let red = UIColor(red: 220/255, green: 53/255, blue: 69/255, alpha: 1.0)
    static let magenta = UIColor(red: 232/255, green: 30/255, blue: 99/255, alpha: 1.0)

    static let bgGradientStart = UIColor(red: 243/255, green: 224/255, blue: 255/255, alpha: 1.0).cgColor
    static let bgGradientEnd = UIColor(red: 224/255, green: 247/255, blue: 255/255, alpha: 1.0).cgColor

    static let heroStart = UIColor(red: 0/255, green: 123/255, blue: 255/255, alpha: 0.95).cgColor
    static let heroEnd = UIColor(red: 111/255, green: 66/255, blue: 193/255, alpha: 0.92).cgColor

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
}

enum AnisetteScanSummary: Sendable {
    /// Máy chủ hiện tại hoạt động hoàn hảo
    case currentServerHealthy(serverLabel: String, pingMs: Int, totalMs: Int)
    /// Máy chủ hiện tại sống nhưng chưa đăng nhập Apple ID nên chưa test Tầng 2 được
    case currentServerAliveNeedsAppleAuth(serverLabel: String, pingMs: Int)
    /// Máy chủ hiện tại sống, nhưng tài khoản Apple ID bị hết hạn phiên / khóa / kịch trần 10 ID
    case appleAccountIssue(serverLabel: String, errorDetail: String)
    /// Máy chủ hiện tại lỗi -> Đã quét toàn bộ danh sách khác và tìm thấy N máy chủ tốt
    case currentFailedFoundAlternatives(
        failedServerLabel: String,
        failedReason: String,
        healthyServers: [VerifiedAnisetteServerInfo],
        totalScannedOtherCount: Int
    )
    /// Máy chủ hiện tại lỗi -> Đã quét toàn bộ danh sách nhưng TẤT CẢ đều chết hoặc xạo
    case allServersFailed(
        failedServerLabel: String,
        totalScannedCount: Int,
        lastErrorDetail: String
    )
}

struct FullSystemDiagnosticReport: Sendable {
    let timestamp: Date
    let stepStates: [DiagnosticCheckState] // Đúng 6 phần tử tương ứng Bước 1 -> Bước 6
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

        // Kích hoạt Bác Sĩ Khám Ngầm 6 bước + Quét Máy chủ Anisette tự động 1 lần khi mở App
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

    /// Điều hướng thông minh tới màn hình Bác Sĩ Hệ Thống và nạp sẵn kết quả vừa khám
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

        // Dự phòng: Nếu không nằm sẵn trên TabBar thì mở dạng Modal full-screen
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
    var latestReport: FullSystemDiagnosticReport?

    struct InstalledAppCandidate: Sendable {
        let name: String
        let bundleIdentifier: String
        let resignedBundleIdentifier: String
        let teamIdentifier: String?
        let isSideStore: Bool
    }

    private enum SingleServerCheckOutcome: Sendable {
        case healthy(pingMs: Int, totalMs: Int, testedAppName: String)
        case aliveButNoAppleAccount(pingMs: Int)
        case appleAccountError(pingMs: Int, detail: String)
        case deadServer(detail: String)
        case fakeOrRejectedServer(pingMs: Int, detail: String)
    }

    private init() {}

    /// Áp dụng 1 chạm chuyển sang Máy chủ Anisette tốt và đồng bộ toàn hệ thống
    func switchActiveAnisetteServer(to server: VerifiedAnisetteServerInfo)
    {
        let ud = UserDefaults.standard
        ud.useOnDeviceAnisette = false
        ud.textServer = false
        ud.customAnisetteURL = nil
        ud.menuAnisetteURL = server.address
        ud.synchronize()

        SideSign.AnisetteDataManager.shared.clearCache()
        NotificationCenter.default.post(
            name: .anisetteActiveServerDidChange,
            object: nil,
            userInfo: ["address": server.address, "name": server.name]
        )
        debugLog("[AutoDoctor] Switched active Anisette server to: \(server.name) (\(server.address))")
    }

    /// Chạy ngầm tự động khi mở App:
    /// - Nếu cả 6 bước & máy chủ hiện tại đều OK -> Im lặng tuyệt đối.
    /// - Nếu có bất kỳ lỗi/cảnh báo nào hoặc máy chủ hiện tại lỗi -> Tự quét toàn bộ máy chủ khác và hiện Bảng thông báo chi tiết.
    func runBackgroundStartupCheckIfNeeded(on tabBarController: TabBarController)
    {
        Task { @MainActor [weak tabBarController] in
            // Đợi 1.8 giây cho AppBootManager, CoreData, Minimuxer khởi động ổn định
            try? await Task.sleep(nanoseconds: 1_800_000_000)

            guard let tabBarController else { return }

            // Nếu đang hiện Onboarding hoặc hộp thoại chọn Pairing File lúc mới cài thì đợi người dùng thao tác xong
            var waitCycles = 0
            while (tabBarController.presentedViewController != nil || AppBootManager.shared.needsPairingPrompt) && waitCycles < 20 {
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                waitCycles += 1
            }

            guard !self.isRunning else { return }

            debugLog("[AutoDoctor] Starting silent startup 6-step diagnostic & Anisette scan...")
            let report = await self.executeDiagnosticFlow(
                allowCellularShortcutToggle: false, // Không tự ý giật sang app Phím tắt khi đang chạy ngầm lúc mới mở app
                scanAlternativeServersOnFailure: true,
                onStepUpdate: nil,
                onStep5CountUpdate: nil
            )

            self.latestReport = report

            // Nếu hoàn toàn khỏe mạnh cả 6 bước & máy chủ hiện tại OK -> Im lặng!
            if report.isCompletelyHealthy {
                debugLog("[AutoDoctor] All 6 checks & current Anisette server are healthy. Staying silent.")
                return
            }

            debugLog("[AutoDoctor] Issues detected during startup check. Presenting diagnostic popup...")
            self.presentStartupAlertIfAppropriate(report: report, on: tabBarController)
        }
    }

    private func presentStartupAlertIfAppropriate(report: FullSystemDiagnosticReport, on tabBarController: TabBarController)
    {
        guard UIApplication.shared.applicationState == .active else { return }

        let presenter = tabBarController.topMostPresenter()
        // Không đè lên nếu người dùng đã tự mở vào màn hình Bác Sĩ Hệ Thống hoặc đang mở Alert khác
        if presenter is SystemDiagnosticViewController || presenter is SystemDiagnosticStartupPopupViewController || presenter is UIAlertController {
            if let diagVC = presenter as? SystemDiagnosticViewController {
                diagVC.applyExternalReportIfAvailable()
            }
            return
        }
        if let selectedNav = tabBarController.selectedViewController as? UINavigationController,
           let visibleDiag = selectedNav.visibleViewController as? SystemDiagnosticViewController {
            visibleDiag.applyExternalReportIfAvailable()
            return
        }

        let popup = SystemDiagnosticStartupPopupViewController(
            report: report,
            onSelectServer: { [weak self, weak tabBarController] chosenServer in
                guard let self else { return }
                self.switchActiveAnisetteServer(to: chosenServer)
                if let nav = tabBarController?.selectedViewController as? UINavigationController,
                   let diagVC = nav.visibleViewController as? SystemDiagnosticViewController {
                    diagVC.applyExternalReportIfAvailable()
                }
            },
            onOpenFullDoctor: { [weak tabBarController] in
                tabBarController?.navigateToSystemDiagnostic(with: report)
            }
        )
        popup.modalPresentationStyle = .overFullScreen
        popup.modalTransitionStyle = .crossDissolve
        presenter.present(popup, animated: true)
    }

    /// Thực thi trọn vẹn 6 bước kiểm tra (Dùng chung cho cả Chạy ngầm & Bấm nút thủ công)
    func executeDiagnosticFlow(
        allowCellularShortcutToggle: Bool,
        scanAlternativeServersOnFailure: Bool,
        onStepUpdate: ((Int, DiagnosticCheckState) -> Void)?,
        onStep5CountUpdate: ((Int) -> Void)?
    ) async -> FullSystemDiagnosticReport
    {
        isRunning = true
        defer { isRunning = false }

        var states: [DiagnosticCheckState] = Array(repeating: .idle, count: 6)
        var remediationTips: [String] = []
        var step5Count: Int? = nil
        var anisetteSummary: AnisetteScanSummary? = nil
        var didToggleOffCellularInStep2 = false

        func setStep(_ idx: Int, _ st: DiagnosticCheckState) {
            states[idx] = st
            onStepUpdate?(idx, st)
        }

        // ==========================================================
        // BƯỚC 1: KẾT NỐI LOCALDEVVPN
        // ==========================================================
        setStep(0, .running("Đang quét giao diện mạng tun/utun của LocalDevVPN..."))
        if onStepUpdate != nil {
            try? await Task.sleep(nanoseconds: 180_000_000)
        }

        let vpnActive = await checkLocalDevVPNActive()
        let isWifi = minimuxer.network.isWifiSatisfied

        if vpnActive {
            setStep(0, .success(isWifi ? "Đã bật LocalDevVPN (Đang dùng Wi-Fi)" : "Đã bật LocalDevVPN (Đang dùng 4G)"))
        } else {
            setStep(0, .failure("Chưa bật LocalDevVPN (hoặc StosVPN)!"))
            remediationTips.append("Chưa bật LocalDevVPN: Bạn hãy mở ứng dụng LocalDevVPN (hoặc StosVPN) lên và gạt nút Bật kết nối VPN trước khi Làm mới / Cài đặt ứng dụng nhé!")
        }

        // ==========================================================
        // BƯỚC 2: ĐƯỜNG TRUYỀN NGẦM & FILE PAIRING
        // *(Vẫn chạy tiếp các bước 3, 4, 5, 6 kể cả khi VPN chưa bật để khám trọn vẹn 6 bước)*
        // ==========================================================
        setStep(1, .running("Tầng 1: Đang kiểm tra cấu trúc File Pairing..."))
        if onStepUpdate != nil {
            try? await Task.sleep(nanoseconds: 150_000_000)
        }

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
                // Đang dùng 4G lúc mới mở app (chưa tắt 4G nên 127.0.0.1 có thể bị kẹt định tuyến 4G của iOS — đây là hành vi bình thường trên 4G)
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

        // Bật lại 4G trước khi sang Bước 3 (cần Internet để kiểm tra máy chủ Anisette & Apple)
        if didToggleOffCellularInStep2 {
            setStep(2, .running("Đang gọi Phím tắt BẬT LẠI 4G để kiểm tra Máy chủ Anisette..."))
            _ = await CellularRefreshManager.shared.turnOnDataIfNeeded(addOnDelay: 1.5)
            didToggleOffCellularInStep2 = false
            try? await Task.sleep(nanoseconds: 1_500_000_000)
        }

        // ==========================================================
        // BƯỚC 3: MÁY CHỦ ANISETTE (XIN THỬ ID NHƯ LÀM MỚI + TỰ QUÉT TOÀN BỘ NẾU LỖI)
        // ==========================================================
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

        // ==========================================================
        // BƯỚC 4 & 5: CHỨNG CHỈ GỐC & ĐỒNG BỘ CHỨNG CHỈ APP ĐANG CÀI
        // ==========================================================
        setStep(3, .running("Đang kiểm tra Chứng chỉ phát triển và Tài khoản Apple ID..."))
        if onStepUpdate != nil {
            try? await Task.sleep(nanoseconds: 100_000_000)
        }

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

        // ==========================================================
        // BƯỚC 6: CHUẨN GỘP ID MỞ RỘNG (APP EXTENSIONS)
        // ==========================================================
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

    /// Chỉ nhận diện đúng dải IP tunnel của LocalDevVPN / StosVPN (10.7.x.x hoặc IP cấu hình riêng),
    /// tránh nhận nhầm IPv6 `fd00::/8` của AdGuard / 1.1.1.1 WARP.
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
        return await CellularRefreshManager.shared.resetAndPrepareMinimuxer(timeout: 6.5)
        #endif
    }

    // MARK: - Chi tiết Kiểm tra & Quét toàn bộ Máy chủ Anisette (Bước 3)

    private func resolveCurrentAnisetteServer() async -> (name: String, url: URL)?
    {
        let defaults = UserDefaults.standard
        let allItems = await AnisetteServersManager.shared.loadLocalServers()

        if defaults.textServer,
           let custom = defaults.textInputAnisetteURL?.trimmingCharacters(in: .whitespacesAndNewlines),
           !custom.isEmpty,
           let url = URL(string: custom) {
            let name = allItems.first(where: { $0.address == custom })?.name ?? (url.host ?? custom)
            return (name, url)
        }
        if let customURL = defaults.customAnisetteURL?.trimmingCharacters(in: .whitespacesAndNewlines),
           !customURL.isEmpty,
           let url = URL(string: customURL) {
            let name = allItems.first(where: { $0.address == customURL })?.name ?? (url.host ?? customURL)
            return (name, url)
        }

        let activeItems = allItems.filter { !$0.isHidden }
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

    private nonisolated static func probeAnisetteServerReachable(url: URL, timeout: TimeInterval = 5.0) async -> Result<Int, Error>
    {
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = timeout
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData

        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            let statusCode = (response as? HTTPURLResponse)?.statusCode ?? 200
            return .success(statusCode)
        } catch {
            return .failure(error)
        }
    }

    private nonisolated static func isAppleAccountSpecificError(_ error: Error) -> Bool
    {
        let nsErr = error as NSError
        let code = nsErr.code
        let desc = nsErr.localizedDescription.lowercased()

        // Mã lỗi phiên đăng nhập hết hạn / sai mật khẩu / khóa tài khoản / kịch trần 10 App ID / bảo trì Apple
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

    /// Kiểm tra chuyên sâu 1 máy chủ Anisette (Tầng 1: Lấy mã bảo mật -> Tầng 2: Xin thử Profile thật từ Apple)
    private func testSingleAnisetteServer(
        url: URL,
        appleAuthContext: (adsid: String, xcodeToken: String, team: ALTTeam, xcodeVersion: String, candidates: [InstalledAppCandidate])?,
        cachedPortalTarget: (appID: ALTAppID, displayName: String)?,
        updatedPortalTargetOut: inout (appID: ALTAppID, displayName: String)?,
        timeout: TimeInterval = 5.5
    ) async -> SingleServerCheckOutcome
    {
        let overallStart = Date()
        let pingStart = Date()

        // Tầng 1A: Probe kết nối HTTP
        switch await Self.probeAnisetteServerReachable(url: url, timeout: timeout) {
        case .failure(let err):
            return .deadServer(detail: "Không phản hồi (\(Self.conciseErrorText(err)))")
        case .success(let code) where (502...599).contains(code):
            return .deadServer(detail: "Sập cổng máy chủ (HTTP \(code))")
        case .success:
            break
        }

        // Tầng 1B: Rút gói dữ liệu Anisette (X-Apple-I-MD / X-Apple-I-MD-M)
        SideSign.AnisetteDataManager.shared.clearCache()
        let existingBlob = AnisetteConfigManager.shared.anisetteAdiBlob.flatMap { Data(base64Encoded: $0) }
        let identifier = await AnisetteConfigManager.shared.resolveDeviceIdentifier()
        let headers = await AnisetteConfigManager.shared.makeRequestHeaders()

        let anisetteData: ALTAnisetteData
        do {
            let (fetchedData, newAdiBlob) = try await SideSign.AnisetteDataManager.shared.fetchAnisetteDataWithFailover(
                servers: [url],
                startIndex: 0,
                identifier: identifier,
                existingAdiBlob: existingBlob,
                headers: headers,
                onError: { error in
                    if let anisetteError = error as? SideSign.AnisetteError,
                       case .outdatedV1Server = anisetteError {
                        return true // Cho phép V1 đi tiếp sang Tầng 2 để Apple kiểm chứng thật/xạo
                    }
                    return false
                },
                onSuccess: { _ in }
            )
            if let freshBlob = newAdiBlob {
                AnisetteConfigManager.shared.anisetteAdiBlob = freshBlob.base64EncodedString()
            }
            anisetteData = fetchedData
        } catch {
            return .deadServer(detail: "Không cấp được mã bảo mật (\(Self.conciseErrorText(error)))")
        }

        let pingMs = max(1, Int(Date().timeIntervalSince(pingStart) * 1000))

        // Nếu chưa đăng nhập Apple ID thì dừng ở Tầng 1
        guard let auth = appleAuthContext else {
            return .aliveButNoAppleAccount(pingMs: pingMs)
        }

        // Tầng 2: Đem gói Anisette vừa rút được đi xin thử Provisioning Profile thật từ Apple
        let testSession = ALTAppleAPISession(
            dsid: auth.adsid,
            authToken: auth.xcodeToken,
            anisetteData: anisetteData,
            xcodeVersion: auth.xcodeVersion
        )

        do {
            var targetPair = cachedPortalTarget

            if targetPair == nil {
                let portalAppIDs = try await ALTAppleAPI.shared.fetchAppIDs(for: auth.team, session: testSession)
                let teamSuffix = ".\(auth.team.identifier)"
                let previewName = auth.candidates.first?.name ?? "SideStore"

                var matchedAppID: ALTAppID?
                var matchedDisplayName: String = previewName

                for cand in auth.candidates {
                    let resigned = cand.resignedBundleIdentifier
                    let resignedWithTeam = resigned.lowercased().hasSuffix(teamSuffix.lowercased())
                        ? resigned
                        : (resigned.isEmpty ? "" : "\(resigned)\(teamSuffix)")
                    let origWithTeam = "\(cand.bundleIdentifier)\(teamSuffix)"

                    if let found = portalAppIDs.first(where: {
                        (!resigned.isEmpty && $0.bundleIdentifier.caseInsensitiveCompare(resigned) == .orderedSame) ||
                        (!resignedWithTeam.isEmpty && $0.bundleIdentifier.caseInsensitiveCompare(resignedWithTeam) == .orderedSame) ||
                        $0.bundleIdentifier.caseInsensitiveCompare(origWithTeam) == .orderedSame
                    }) {
                        matchedAppID = found
                        matchedDisplayName = cand.name
                        break
                    }
                }

                if matchedAppID == nil, let firstPortalID = portalAppIDs.first {
                    matchedAppID = firstPortalID
                    matchedDisplayName = firstPortalID.name
                }

                if let resolved = matchedAppID {
                    targetPair = (resolved, matchedDisplayName)
                    updatedPortalTargetOut = targetPair
                } else {
                    // Tài khoản chưa có sẵn bất kỳ App ID nào nhưng đã gọi thành công `fetchAppIDs` qua GrandSlam/Developer Portal!
                    // Không tự ý `addAppID` khi quét hàng loạt để tiết kiệm hạn mức 10 ID cho người dùng.
                    let totalMs = max(pingMs, Int(Date().timeIntervalSince(overallStart) * 1000))
                    return .healthy(pingMs: pingMs, totalMs: totalMs, testedAppName: "Cổng Apple Developer")
                }
            }

            guard let (targetAppID, matchedDisplayName) = targetPair else {
                let totalMs = max(pingMs, Int(Date().timeIntervalSince(overallStart) * 1000))
                return .healthy(pingMs: pingMs, totalMs: totalMs, testedAppName: "Apple Developer")
            }

            let profile: ALTProvisioningProfile
            do {
                profile = try await ALTAppleAPI.shared.downloadProvisioningProfile(
                    for: targetAppID,
                    isTeamProfile: true,
                    deviceType: DeveloperPortalProxy.currentDeviceType,
                    team: auth.team,
                    session: testSession
                )
            } catch {
                let nsError = error as NSError
                if nsError.code == 8220 || nsError.localizedDescription.contains("8220") || nsError.localizedDescription.localizedCaseInsensitiveContains("no devices") {
                    UserDefaults.standard.isDeviceRegistered = false
                    _ = try await DeviceRegistrationFlow().registerCurrentDevice(for: auth.team)
                    profile = try await ALTAppleAPI.shared.downloadProvisioningProfile(
                        for: targetAppID,
                        isTeamProfile: true,
                        deviceType: DeveloperPortalProxy.currentDeviceType,
                        team: auth.team,
                        session: testSession
                    )
                } else {
                    throw error
                }
            }

            guard !profile.uuid.uuidString.isEmpty, profile.expirationDate > Date() else {
                return .fakeOrRejectedServer(pingMs: pingMs, detail: "Profile trả về rỗng hoặc hết hạn")
            }

            let totalMs = max(pingMs, Int(Date().timeIntervalSince(overallStart) * 1000))
            return .healthy(pingMs: pingMs, totalMs: totalMs, testedAppName: matchedDisplayName)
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
        // Chuẩn bị ngữ cảnh đăng nhập Apple ID (nếu có) để test Tầng 2 như lúc Refresh
        let xcodeVersion = await AnisetteConfigManager.shared.resolvedXcodeVersion()
        let appleAuthContext: (adsid: String, xcodeToken: String, team: ALTTeam, xcodeVersion: String, candidates: [InstalledAppCandidate])? = await {
            guard let adsid = AuthManager.shared.adsid, !adsid.isEmpty,
                  let xcodeToken = AuthManager.shared.xcodeToken, !xcodeToken.isEmpty,
                  let team = try? await AuthManager.shared.getAuthenticatedTeam() else {
                return nil
            }
            let cands = self.loadInstalledAppCandidates(preferredTeamID: team.identifier)
            return (adsid, xcodeToken, team, xcodeVersion, cands)
        }()

        var sharedPortalTarget: (appID: ALTAppID, displayName: String)? = nil
        let useODA = UserDefaults.standard.useOnDeviceAnisette

        var currentFailedLabel: String = ""
        var currentFailedReason: String = ""
        var currentTestedURLString: String? = nil

        // 1. KIỂM TRA MÁY CHỦ HIỆN TẠI ĐANG CHỌN TRƯỚC
        if useODA {
            let label = "Anisette Nội bộ (On-Device)"
            onProgress("Đang kiểm tra \(label)...")
            let start = Date()
            do {
                let odaData = try await OnDeviceAnisetteManager.shared.fetchAnisetteData()
                let pingMs = max(1, Int(Date().timeIntervalSince(start) * 1000))

                if let auth = appleAuthContext {
                    let session = ALTAppleAPISession(dsid: auth.adsid, authToken: auth.xcodeToken, anisetteData: odaData, xcodeVersion: auth.xcodeVersion)
                    _ = try await ALTAppleAPI.shared.fetchAppIDs(for: auth.team, session: session)
                    let totalMs = max(pingMs, Int(Date().timeIntervalSince(start) * 1000))
                    return (
                        .success("Máy chủ TỐT [\(label)]: Sống khỏe (\(pingMs)ms) & Xác thực Apple thành công (Tổng \(totalMs)ms)."),
                        nil,
                        .currentServerHealthy(serverLabel: label, pingMs: pingMs, totalMs: totalMs)
                    )
                } else {
                    return (
                        .warning("[\(label)] hoạt động (\(pingMs)ms), nhưng chưa đăng nhập Apple ID để kiểm chứng Tầng 2."),
                        "Chưa đăng nhập Apple ID: Hãy đăng nhập tài khoản trong tab Cài đặt -> Tài khoản.",
                        .currentServerAliveNeedsAppleAuth(serverLabel: label, pingMs: pingMs)
                    )
                }
            } catch {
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
        } else if let current = await resolveCurrentAnisetteServer() {
            let hostLabel = "\(current.name) (\(current.url.host ?? current.url.absoluteString))"
            currentTestedURLString = current.url.absoluteString
            onProgress("Đang kiểm tra máy chủ hiện tại [\(current.name)]...")

            let outcome = await testSingleAnisetteServer(
                url: current.url,
                appleAuthContext: appleAuthContext,
                cachedPortalTarget: sharedPortalTarget,
                updatedPortalTargetOut: &sharedPortalTarget
            )

            switch outcome {
            case .healthy(let pingMs, let totalMs, let appName):
                return (
                    .success("Máy chủ TỐT [\(current.name)]: Sống khỏe (\(pingMs)ms) & Đã xin thử thành công ID '\(appName)' từ Apple (Tổng \(totalMs)ms)."),
                    nil,
                    .currentServerHealthy(serverLabel: hostLabel, pingMs: pingMs, totalMs: totalMs)
                )

            case .aliveButNoAppleAccount(let pingMs):
                return (
                    .warning("Máy chủ [\(current.name)] đang sống (\(pingMs)ms), nhưng chưa đăng nhập Apple ID nên chưa thể xin thử ID từ Apple."),
                    "Chưa đăng nhập Apple ID: Hãy đăng nhập tài khoản Apple ID trong tab Cài đặt -> Tài khoản để Bác sĩ kiểm chứng toàn diện nhé!",
                    .currentServerAliveNeedsAppleAuth(serverLabel: hostLabel, pingMs: pingMs)
                )

            case .appleAccountError(_, let detail):
                return (
                    .failure("Máy chủ [\(current.name)] vẫn sống, nhưng Tài khoản Apple ID báo lỗi: \(detail)"),
                    "Lỗi Phiên đăng nhập / Hạn mức Apple ID: Máy chủ Anisette vẫn hoạt động bình thường nhưng Apple từ chối tài khoản (\(detail)). Hãy vào Cài đặt -> Tài khoản đăng nhập lại Apple ID nhé!",
                    .appleAccountIssue(serverLabel: hostLabel, errorDetail: detail)
                )

            case .deadServer(let detail):
                currentFailedLabel = current.name
                currentFailedReason = "Máy chủ chết — \(detail)"

            case .fakeOrRejectedServer(_, let detail):
                currentFailedLabel = current.name
                currentFailedReason = "Máy chủ xạo / Apple từ chối cấp ID — \(detail)"
            }
        } else {
            currentFailedLabel = "Chưa cấu hình"
            currentFailedReason = "Địa chỉ máy chủ Anisette trống hoặc không hợp lệ"
        }

        // 2. NẾU MÁY CHỦ HIỆN TẠI KHÔNG OK -> TỰ ĐỘNG QUÉT TẤT CẢ CÁC MÁY CHỦ KHÁC TRONG DANH SÁCH!
        guard scanAlternativesIfCurrentFails else {
            return (
                .failure("Máy chủ [\(currentFailedLabel)] lỗi: \(currentFailedReason)"),
                "Máy chủ Anisette [\(currentFailedLabel)] đang lỗi: Vui lòng vào Cài đặt -> Máy chủ Anisette đổi sang máy chủ khác.",
                .allServersFailed(failedServerLabel: currentFailedLabel, totalScannedCount: 1, lastErrorDetail: currentFailedReason)
            )
        }

        onProgress("Máy chủ [\(currentFailedLabel)] lỗi! Đang tải & quét toàn bộ các máy chủ Anisette khác...")

        var allServerItems = await AnisetteServersManager.shared.loadLocalServers()
        if allServerItems.isEmpty {
            allServerItems = (try? await AnisetteServersManager.shared.syncWithRemote()) ?? []
        } else {
            // Đồng bộ thêm danh sách mới nếu máy chủ hiện tại gặp sự cố (có giới hạn tần suất 15 phút sẵn trong Manager)
            await AnisetteServersManager.shared.syncOnFailureIfNeeded()
            allServerItems = await AnisetteServersManager.shared.loadLocalServers()
        }

        // Lọc các máy chủ ứng viên khác với máy chủ vừa lỗi
        var candidateItems = allServerItems.filter { !$0.isHidden && $0.address != currentTestedURLString }
        if candidateItems.isEmpty {
            let fallbackAddr = AppConstants.Anisette.Servers.defaultServerURL
            if fallbackAddr != currentTestedURLString {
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

        // Bước 2A: Lọc nhanh song song (Parallel HTTP Reachability Probe) trên tất cả máy chủ khác để loại ngay các máy chủ chết cứng (chỉ mất ~2-4s cho cả chục server)
        onProgress("Đang ping nhanh \(candidateItems.count) máy chủ dự phòng để lọc máy chủ sống...")
        let reachableItems: [AnisetteServerItem] = await withTaskGroup(of: AnisetteServerItem?.self) { group in
            for item in candidateItems {
                group.addTask {
                    guard let url = URL(string: item.address.trimmingCharacters(in: .whitespacesAndNewlines)) else { return nil }
                    switch await Self.probeAnisetteServerReachable(url: url, timeout: 4.0) {
                    case .success(let code) where !(502...599).contains(code):
                        return item
                    default:
                        return nil
                    }
                }
            }
            var alive: [AnisetteServerItem] = []
            for await res in group {
                if let valid = res { alive.append(valid) }
            }
            return alive
        }

        // Giữ nguyên thứ tự ưu tiên như người dùng sắp xếp
        let orderedReachable = candidateItems.filter { cand in reachableItems.contains(where: { $0.address == cand.address }) }

        var verifiedHealthyServers: [VerifiedAnisetteServerInfo] = []
        var lastAltErrorDetail: String = currentFailedReason

        // Bước 2B: Kiểm chứng từng máy chủ sống với Apple Developer Portal (Tầng 1B + Tầng 2)
        for (idx, item) in orderedReachable.enumerated() {
            guard let url = URL(string: item.address.trimmingCharacters(in: .whitespacesAndNewlines)) else { continue }
            onProgress("Đang kiểm chứng thực tế máy chủ (\(idx + 1)/\(orderedReachable.count)): \(item.name)...")

            let outcome = await testSingleAnisetteServer(
                url: url,
                appleAuthContext: appleAuthContext,
                cachedPortalTarget: sharedPortalTarget,
                updatedPortalTargetOut: &sharedPortalTarget,
                timeout: 5.0
            )

            switch outcome {
            case .healthy(let pingMs, let totalMs, let testedAppName):
                verifiedHealthyServers.append(
                    VerifiedAnisetteServerInfo(
                        name: item.name,
                        address: item.address,
                        pingMs: pingMs,
                        totalMs: totalMs,
                        testedAppName: testedAppName
                    )
                )
            case .aliveButNoAppleAccount(let pingMs):
                verifiedHealthyServers.append(
                    VerifiedAnisetteServerInfo(
                        name: item.name,
                        address: item.address,
                        pingMs: pingMs,
                        totalMs: pingMs,
                        testedAppName: "Đã phản hồi mã bảo mật"
                    )
                )
            case .appleAccountError(_, let detail):
                return (
                    .failure("Máy chủ [\(item.name)] sống nhưng Tài khoản Apple ID gặp lỗi: \(detail)"),
                    "Tài khoản Apple ID cần đăng nhập lại: Vui lòng vào Cài đặt -> Tài khoản đăng nhập lại Apple ID (\(detail)).",
                    .appleAccountIssue(serverLabel: item.name, errorDetail: detail)
                )
            case .deadServer(let detail), .fakeOrRejectedServer(_, let detail):
                lastAltErrorDetail = detail
            }
        }

        // Sắp xếp máy chủ tốt theo tổng thời gian phản hồi nhanh nhất lên đầu
        verifiedHealthyServers.sort { $0.totalMs < $1.totalMs }

        let totalOtherCount = candidateItems.count
        if !verifiedHealthyServers.isEmpty {
            let namesList = verifiedHealthyServers.map { "\($0.name) (\($0.pingMs)ms)" }.joined(separator: ", ")
            return (
                .failure("Máy chủ hiện tại [\(currentFailedLabel)] LỖI! Đã dò \(totalOtherCount) máy chủ khác -> Tìm thấy \(verifiedHealthyServers.count) máy chủ TỐT: [\(namesList)]."),
                "Đổi Máy chủ Anisette: Máy chủ đang chọn [\(currentFailedLabel)] bị lỗi (\(currentFailedReason)). Bác sĩ đã quét toàn bộ danh sách và tìm thấy \(verifiedHealthyServers.count) máy chủ hoạt động tốt: [\(namesList)]. Hãy đổi sang một trong các máy chủ này nhé!",
                .currentFailedFoundAlternatives(
                    failedServerLabel: currentFailedLabel,
                    failedReason: currentFailedReason,
                    healthyServers: verifiedHealthyServers,
                    totalScannedOtherCount: totalOtherCount
                )
            )
        } else {
            let totalScannedAll = totalOtherCount + 1
            return (
                .failure("CẢ \(totalScannedAll) MÁY CHỦ ANISETTE ĐỀU LỖI (Chết hoặc Xạo)! Không có máy chủ nào xin được ID từ Apple."),
                "Tất cả \(totalScannedAll) máy chủ Anisette hiện tại đều không hoạt động (\(lastAltErrorDetail)): Bạn hãy kiểm tra lại kết nối mạng Internet (tắt chặn quảng cáo/DNS nếu có), bật chế độ Anisette Nội bộ (On-Device) trong Cài đặt, hoặc thử lại sau ít phút khi máy chủ phục hồi!",
                .allServersFailed(
                    failedServerLabel: currentFailedLabel,
                    totalScannedCount: totalScannedAll,
                    lastErrorDetail: lastAltErrorDetail
                )
            )
        }
    }

    // MARK: - Bước 4, 5, 6 (Chạy an toàn, không nghẽn luồng giao diện)

    private nonisolated static func normalizeSerial(_ raw: String?) -> String
    {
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
        let normalizedRoot = Self.normalizeSerial(activeRootSerial)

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
                    if let matched = profileCerts.first(where: { Self.normalizeSerial($0.serialNumber) == normalizedRoot }) {
                        resolvedSerial = matched.serialNumber
                    } else {
                        resolvedSerial = profileCerts.first?.serialNumber
                    }
                }

                let normalizedAppSerial = Self.normalizeSerial(resolvedSerial)
                var isMatchedWithRoot = false

                if !normalizedAppSerial.isEmpty && !normalizedRoot.isEmpty {
                    if normalizedAppSerial == normalizedRoot {
                        isMatchedWithRoot = true
                    } else if let profileCerts = resignedProfile?.certificates,
                              profileCerts.contains(where: { Self.normalizeSerial($0.serialNumber) == normalizedRoot }) {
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

// MARK: - BẢNG THÔNG BÁO BÁC SĨ TỰ ĐỘNG KHI MỞ APP (POPUP DIALOG)

@MainActor
private final class SystemDiagnosticStartupPopupViewController: UIViewController
{
    private let report: FullSystemDiagnosticReport
    private let onSelectServer: (VerifiedAnisetteServerInfo) -> Void
    private let onOpenFullDoctor: () -> Void

    private let dimView = UIView()
    private let cardView = UIView()
    private let headerGradientLayer = CAGradientLayer()
    private var serverButtons: [UIButton] = []
    private var healthyServersList: [VerifiedAnisetteServerInfo] = []

    private let stepTitles = [
        "1. Kết nối LocalDevVPN",
        "2. Đường truyền ngầm & Pairing",
        "3. Máy chủ Anisette",
        "4. Chứng chỉ gốc (Certificate)",
        "5. Đồng bộ Chứng chỉ App",
        "6. Chuẩn Gộp ID Mở rộng"
    ]

    init(
        report: FullSystemDiagnosticReport,
        onSelectServer: @escaping (VerifiedAnisetteServerInfo) -> Void,
        onOpenFullDoctor: @escaping () -> Void
    ) {
        self.report = report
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

    override func viewDidLayoutSubviews()
    {
        super.viewDidLayoutSubviews()
        if let headerBox = cardView.viewWithTag(901) {
            headerGradientLayer.frame = headerBox.bounds
        }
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
        cardView.layer.borderColor = UIColor.white.withAlphaComponent(0.8).cgColor
        view.addSubview(cardView)

        // Header Banner
        let headerBox = UIView()
        headerBox.tag = 901
        headerBox.translatesAutoresizingMaskIntoConstraints = false
        headerGradientLayer.colors = [DiagnosticCSSTheme.heroStart, DiagnosticCSSTheme.heroEnd]
        headerGradientLayer.startPoint = CGPoint(x: 0, y: 0)
        headerGradientLayer.endPoint = CGPoint(x: 1, y: 1)
        headerBox.layer.insertSublayer(headerGradientLayer, at: 0)

        let headerTitle = UILabel()
        headerTitle.translatesAutoresizingMaskIntoConstraints = false
        headerTitle.text = "🩺 Bác Sĩ Hệ Thống Tự Động"
        headerTitle.font = UIFont.systemFont(ofSize: 18, weight: .heavy)
        headerTitle.textColor = .white
        headerTitle.textAlignment = .center

        let headerSub = UILabel()
        headerSub.translatesAutoresizingMaskIntoConstraints = false
        headerSub.text = makeHeadlineSummaryText()
        headerSub.font = UIFont.systemFont(ofSize: 12.5, weight: .semibold)
        headerSub.textColor = UIColor.white.withAlphaComponent(0.95)
        headerSub.textAlignment = .center
        headerSub.numberOfLines = 2

        headerBox.addSubview(headerTitle)
        headerBox.addSubview(headerSub)
        cardView.addSubview(headerBox)

        // Nội dung cuộn ở giữa
        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.showsVerticalScrollIndicator = true
        cardView.addSubview(scroll)

        let bodyStack = UIStackView()
        bodyStack.translatesAutoresizingMaskIntoConstraints = false
        bodyStack.axis = .vertical
        bodyStack.spacing = 10
        scroll.addSubview(bodyStack)

        // Khối nổi bật cho Kết quả Dò Máy Chủ Anisette (nếu máy chủ lỗi)
        if let anisetteCard = makeAnisetteScanHighlightView() {
            bodyStack.addArrangedSubview(anisetteCard)
        }

        // Bảng tóm tắt 6 bước kiểm tra
        let stepsBox = UIView()
        stepsBox.translatesAutoresizingMaskIntoConstraints = false
        stepsBox.backgroundColor = DiagnosticCSSTheme.light
        stepsBox.layer.cornerRadius = 14
        stepsBox.layer.borderWidth = 1.0
        stepsBox.layer.borderColor = DiagnosticCSSTheme.innerBorder.cgColor

        let stepsStack = UIStackView()
        stepsStack.translatesAutoresizingMaskIntoConstraints = false
        stepsStack.axis = .vertical
        stepsStack.spacing = 8
        stepsBox.addSubview(stepsStack)

        for i in 0..<min(stepTitles.count, report.stepStates.count) {
            let row = makeCompactStepRow(title: stepTitles[i], state: report.stepStates[i])
            stepsStack.addArrangedSubview(row)
        }

        NSLayoutConstraint.activate([
            stepsStack.topAnchor.constraint(equalTo: stepsBox.topAnchor, constant: 11),
            stepsStack.leadingAnchor.constraint(equalTo: stepsBox.leadingAnchor, constant: 11),
            stepsStack.trailingAnchor.constraint(equalTo: stepsBox.trailingAnchor, constant: -11),
            stepsStack.bottomAnchor.constraint(equalTo: stepsBox.bottomAnchor, constant: -11)
        ])
        bodyStack.addArrangedSubview(stepsBox)

        // Thanh nút bấm dưới đáy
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

        let openDoctorBtn = UIButton(type: .system)
        openDoctorBtn.setTitle("Xem chi tiết Bác Sĩ", for: .normal)
        openDoctorBtn.titleLabel?.font = UIFont.systemFont(ofSize: 14.5, weight: .heavy)
        openDoctorBtn.setTitleColor(.white, for: .normal)
        openDoctorBtn.backgroundColor = DiagnosticCSSTheme.blue
        openDoctorBtn.layer.cornerRadius = 12
        openDoctorBtn.heightAnchor.constraint(equalToConstant: 44).isActive = true
        openDoctorBtn.addTarget(self, action: #selector(handleOpenDoctorTapped), for: .touchUpInside)

        footerStack.addArrangedSubview(closeBtn)
        footerStack.addArrangedSubview(openDoctorBtn)
        cardView.addSubview(footerStack)

        NSLayoutConstraint.activate([
            dimView.topAnchor.constraint(equalTo: view.topAnchor),
            dimView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            dimView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            dimView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            cardView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            cardView.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            cardView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            cardView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            cardView.heightAnchor.constraint(lessThanOrEqualTo: view.safeAreaLayoutGuide.heightAnchor, multiplier: 0.84),

            headerBox.topAnchor.constraint(equalTo: cardView.topAnchor),
            headerBox.leadingAnchor.constraint(equalTo: cardView.leadingAnchor),
            headerBox.trailingAnchor.constraint(equalTo: cardView.trailingAnchor),

            headerTitle.topAnchor.constraint(equalTo: headerBox.topAnchor, constant: 15),
            headerTitle.leadingAnchor.constraint(equalTo: headerBox.leadingAnchor, constant: 14),
            headerTitle.trailingAnchor.constraint(equalTo: headerBox.trailingAnchor, constant: -14),

            headerSub.topAnchor.constraint(equalTo: headerTitle.bottomAnchor, constant: 4),
            headerSub.leadingAnchor.constraint(equalTo: headerBox.leadingAnchor, constant: 14),
            headerSub.trailingAnchor.constraint(equalTo: headerBox.trailingAnchor, constant: -14),
            headerSub.bottomAnchor.constraint(equalTo: headerBox.bottomAnchor, constant: -13),

            scroll.topAnchor.constraint(equalTo: headerBox.bottomAnchor, constant: 12),
            scroll.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 14),
            scroll.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -14),
            scroll.bottomAnchor.constraint(equalTo: footerStack.topAnchor, constant: -12),

            bodyStack.topAnchor.constraint(equalTo: scroll.topAnchor),
            bodyStack.leadingAnchor.constraint(equalTo: scroll.leadingAnchor),
            bodyStack.trailingAnchor.constraint(equalTo: scroll.trailingAnchor),
            bodyStack.bottomAnchor.constraint(equalTo: scroll.bottomAnchor),
            bodyStack.widthAnchor.constraint(equalTo: scroll.widthAnchor),
            scroll.heightAnchor.constraint(equalTo: bodyStack.heightAnchor).withPriority(.defaultLow),

            footerStack.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 14),
            footerStack.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -14),
            footerStack.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -14)
        ])

        cardView.transform = CGAffineTransform(scaleX: 0.92, y: 0.92)
        cardView.alpha = 0
        UIView.animate(withDuration: 0.28, delay: 0, usingSpringWithDamping: 0.82, initialSpringVelocity: 0.5, options: .curveEaseOut) {
            self.cardView.transform = .identity
            self.cardView.alpha = 1
        }
    }

    private func makeHeadlineSummaryText() -> String
    {
        let issueCount = report.stepStates.filter { !$0.isHealthy }.count
        if let summary = report.anisetteSummary {
            switch summary {
            case .currentFailedFoundAlternatives(_, _, let healthy, _):
                return "Phát hiện máy chủ hiện tại lỗi • Tìm thấy \(healthy.count) máy chủ Anisette TỐT!"
            case .allServersFailed(_, let total, _):
                return "Cảnh báo: Cả \(total) máy chủ Anisette đều đang lỗi / không thể cấp ID!"
            default:
                break
            }
        }
        return "Phát hiện \(issueCount)/6 hạng mục hệ thống cần bạn lưu ý"
    }

    private func makeAnisetteScanHighlightView() -> UIView?
    {
        guard let summary = report.anisetteSummary else { return nil }

        switch summary
        {
        case .currentServerHealthy:
            return nil

        case .currentFailedFoundAlternatives(let failedName, let reason, let healthyList, let scannedCount):
            self.healthyServersList = healthyList

            let box = UIView()
            box.translatesAutoresizingMaskIntoConstraints = false
            box.backgroundColor = DiagnosticCSSTheme.green.withAlphaComponent(0.08)
            box.layer.cornerRadius = 14
            box.layer.borderWidth = 1.2
            box.layer.borderColor = DiagnosticCSSTheme.green.withAlphaComponent(0.42).cgColor

            let vStack = UIStackView()
            vStack.translatesAutoresizingMaskIntoConstraints = false
            vStack.axis = .vertical
            vStack.spacing = 8
            box.addSubview(vStack)

            let titleLbl = UILabel()
            titleLbl.numberOfLines = 0
            titleLbl.font = UIFont.systemFont(ofSize: 13, weight: .bold)
            titleLbl.textColor = DiagnosticCSSTheme.pureBlack
            titleLbl.text = "📡 Máy chủ [\(failedName)] đang lỗi (\(reason)).\n✅ Đã quét \(scannedCount) máy chủ khác — Có \(healthyList.count) máy chủ TỐT (Chạm để đổi ngay):"
            vStack.addArrangedSubview(titleLbl)

            for (idx, srv) in healthyList.enumerated() {
                let btn = UIButton(type: .system)
                btn.tag = idx
                btn.contentHorizontalAlignment = .left
                btn.titleLabel?.numberOfLines = 2
                btn.titleLabel?.font = UIFont.systemFont(ofSize: 12.5, weight: .bold)
                let fastTag = (idx == 0) ? " ⭐️ Nhanh nhất" : ""
                btn.setTitle("  ⚡ Dùng: \(srv.name) • \(srv.pingMs)ms\(fastTag)\n      \(srv.address)", for: .normal)
                btn.setTitleColor(.white, for: .normal)
                btn.backgroundColor = (idx == 0) ? DiagnosticCSSTheme.green : DiagnosticCSSTheme.teal
                btn.layer.cornerRadius = 10
                btn.contentEdgeInsets = UIEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)
                btn.addTarget(self, action: #selector(handleQuickSwitchServer(_:)), for: .touchUpInside)
                serverButtons.append(btn)
                vStack.addArrangedSubview(btn)
            }

            NSLayoutConstraint.activate([
                vStack.topAnchor.constraint(equalTo: box.topAnchor, constant: 11),
                vStack.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 11),
                vStack.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -11),
                vStack.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -11)
            ])
            return box

        case .allServersFailed(let failedName, let totalCount, let lastDetail):
            let box = UIView()
            box.translatesAutoresizingMaskIntoConstraints = false
            box.backgroundColor = DiagnosticCSSTheme.red.withAlphaComponent(0.09)
            box.layer.cornerRadius = 14
            box.layer.borderWidth = 1.2
            box.layer.borderColor = DiagnosticCSSTheme.red.withAlphaComponent(0.42).cgColor

            let lbl = UILabel()
            lbl.translatesAutoresizingMaskIntoConstraints = false
            lbl.numberOfLines = 0
            lbl.font = UIFont.systemFont(ofSize: 13, weight: .bold)
            lbl.textColor = DiagnosticCSSTheme.red
            lbl.text = "🚨 Đã dò toàn bộ \(totalCount) máy chủ Anisette (kể cả [\(failedName)]) nhưng TẤT CẢ đều đang lỗi hoặc bị Apple từ chối!\nChi tiết: \(lastDetail)"
            box.addSubview(lbl)

            NSLayoutConstraint.activate([
                lbl.topAnchor.constraint(equalTo: box.topAnchor, constant: 11),
                lbl.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 11),
                lbl.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -11),
                lbl.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -11)
            ])
            return box

        case .appleAccountIssue(let srv, let detail):
            let box = UIView()
            box.translatesAutoresizingMaskIntoConstraints = false
            box.backgroundColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.10)
            box.layer.cornerRadius = 14
            box.layer.borderWidth = 1.1
            box.layer.borderColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.4).cgColor

            let lbl = UILabel()
            lbl.translatesAutoresizingMaskIntoConstraints = false
            lbl.numberOfLines = 0
            lbl.font = UIFont.systemFont(ofSize: 12.5, weight: .bold)
            lbl.textColor = DiagnosticCSSTheme.pureBlack
            lbl.text = "🔑 Máy chủ [\(srv)] vẫn sống, nhưng Tài khoản Apple ID cần kiểm tra: \(detail)"
            box.addSubview(lbl)

            NSLayoutConstraint.activate([
                lbl.topAnchor.constraint(equalTo: box.topAnchor, constant: 10),
                lbl.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 11),
                lbl.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -11),
                lbl.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -10)
            ])
            return box

        case .currentServerAliveNeedsAppleAuth:
            return nil
        }
    }

    private func makeCompactStepRow(title: String, state: DiagnosticCheckState) -> UIView
    {
        let wrapper = UIView()
        wrapper.translatesAutoresizingMaskIntoConstraints = false

        let iconView = UIImageView()
        iconView.translatesAutoresizingMaskIntoConstraints = false
        let cfg = UIImage.SymbolConfiguration(pointSize: 14, weight: .bold)

        let color: UIColor
        let symbol: String
        switch state {
        case .success:
            symbol = "checkmark.circle.fill"
            color = DiagnosticCSSTheme.green
        case .warning:
            symbol = "exclamationmark.triangle.fill"
            color = DiagnosticCSSTheme.orange
        case .failure:
            symbol = "xmark.octagon.fill"
            color = DiagnosticCSSTheme.red
        case .running, .idle:
            symbol = "clock.fill"
            color = DiagnosticCSSTheme.blue
        }

        iconView.image = UIImage(systemName: symbol, withConfiguration: cfg)
        iconView.tintColor = color

        let textLbl = UILabel()
        textLbl.translatesAutoresizingMaskIntoConstraints = false
        textLbl.numberOfLines = 0

        let attr = NSMutableAttributedString(
            string: "\(title): ",
            attributes: [
                .font: UIFont.systemFont(ofSize: 12.5, weight: .bold),
                .foregroundColor: DiagnosticCSSTheme.pureBlack
            ]
        )
        attr.append(NSAttributedString(
            string: state.messageText,
            attributes: [
                .font: UIFont.systemFont(ofSize: 12, weight: .medium),
                .foregroundColor: state.isHealthy ? UIColor.darkGray : color
            ]
        ))
        textLbl.attributedText = attr

        wrapper.addSubview(iconView)
        wrapper.addSubview(textLbl)

        NSLayoutConstraint.activate([
            iconView.leadingAnchor.constraint(equalTo: wrapper.leadingAnchor),
            iconView.topAnchor.constraint(equalTo: wrapper.topAnchor, constant: 2),
            iconView.widthAnchor.constraint(equalToConstant: 17),
            iconView.heightAnchor.constraint(equalToConstant: 17),

            textLbl.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 7),
            textLbl.trailingAnchor.constraint(equalTo: wrapper.trailingAnchor),
            textLbl.topAnchor.constraint(equalTo: wrapper.topAnchor),
            textLbl.bottomAnchor.constraint(equalTo: wrapper.bottomAnchor)
        ])
        return wrapper
    }

    @objc private func handleQuickSwitchServer(_ sender: UIButton)
    {
        let idx = sender.tag
        guard idx >= 0 && idx < healthyServersList.count else { return }
        let chosen = healthyServersList[idx]
        onSelectServer(chosen)

        sender.setTitle("  ✅ ĐÃ CHUYỂN SANG: \(chosen.name) (\(chosen.pingMs)ms)", for: .normal)
        sender.backgroundColor = DiagnosticCSSTheme.blue
        for btn in serverButtons where btn !== sender {
            btn.alpha = 0.5
        }

        // Nếu 5 bước còn lại đều đã xanh, tự đóng thông báo nhẹ nhàng sau 0.75s
        let otherStepsHealthy = report.stepStates.enumerated().allSatisfy { index, st in
            index == 2 || st.isHealthy
        }
        if otherStepsHealthy {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.75) { [weak self] in
                self?.dismiss(animated: true)
            }
        }
    }

    @objc private func handleDismissTapped()
    {
        self.dismiss(animated: true)
    }

    @objc private func handleOpenDoctorTapped()
    {
        let action = self.onOpenFullDoctor
        self.dismiss(animated: true) {
            action()
        }
    }
}

private extension NSLayoutConstraint {
    func withPriority(_ priority: UILayoutPriority) -> NSLayoutConstraint {
        self.priority = priority
        return self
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

    private let heroCard = UIView()
    private let heroGradientLayer = CAGradientLayer()
    private let closeButton = UIButton(type: .system)
    private let networkPillView = UIView()
    private let networkBadgeLabel = UILabel()

    private let startButton = UIButton(type: .system)
    private let startButtonGradientLayer = CAGradientLayer()

    private var stepCards: [StepCardViews] = []

    // Khu vực nút bấm chọn nhanh máy chủ Anisette tốt ngay trong màn Bác Sĩ
    private let quickServersWrapper = UIView()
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
        heroGradientLayer.frame = heroCard.bounds
        startButtonGradientLayer.frame = startButton.bounds
    }

    /// Đổ kết quả đã khám ngầm lúc mở App lên giao diện (nếu có) để người dùng thấy ngay không cần chờ
    func applyExternalReportIfAvailable()
    {
        guard !isRunningDiagnostic,
              !stepCards.isEmpty,
              let report = SystemDiagnosticEngine.shared.latestReport else { return }

        for i in 0..<min(stepCards.count, report.stepStates.count) {
            updateStep(i, state: report.stepStates[i])
        }
        if let count = report.step5InstalledAppCount {
            stepCards[4].titleLabel.text = "5. App đang cài (\(count) ứng dụng)"
        }
        renderQuickServersBox(from: report.anisetteSummary)
        showRemediation(report.remediationTips)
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
        heroCard.layer.shadowColor = DiagnosticCSSTheme.blue.cgColor
        heroCard.layer.shadowOffset = CGSize(width: 0, height: 7)
        heroCard.layer.shadowRadius = 16
        heroCard.layer.shadowOpacity = 0.28

        heroGradientLayer.colors = [DiagnosticCSSTheme.heroStart, DiagnosticCSSTheme.heroEnd]
        heroGradientLayer.startPoint = CGPoint(x: 0, y: 0)
        heroGradientLayer.endPoint = CGPoint(x: 1, y: 1)
        heroGradientLayer.cornerRadius = DiagnosticCSSTheme.cornerRadius
        heroGradientLayer.borderWidth = 1.2
        heroGradientLayer.borderColor = UIColor.white.withAlphaComponent(0.32).cgColor
        heroCard.layer.insertSublayer(heroGradientLayer, at: 0)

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
        subLabel.text = "✨ Tự động khám ngầm khi mở App • Dò toàn bộ Máy chủ Anisette, VPN, Pairing, Chứng chỉ & Chuẩn ID"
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
        startButton.setTitle("  🩺 NHẤP VÀO ĐÂY ĐỂ KHÁM BỆNH TOÀN DIỆN  ", for: .normal)
        startButton.titleLabel?.font = UIFont.systemFont(ofSize: 15.5, weight: .heavy)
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
            accentColor: DiagnosticCSSTheme.green
        )

        let container = UIView()
        container.translatesAutoresizingMaskIntoConstraints = false
        container.backgroundColor = DiagnosticCSSTheme.white
        container.layer.cornerRadius = DiagnosticCSSTheme.cornerRadius
        container.layer.borderWidth = 1.2
        container.layer.borderColor = DiagnosticCSSTheme.green.withAlphaComponent(0.45).cgColor

        quickServersStack.translatesAutoresizingMaskIntoConstraints = false
        quickServersStack.axis = .vertical
        quickServersStack.spacing = 8
        container.addSubview(quickServersStack)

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

            quickServersStack.topAnchor.constraint(equalTo: container.topAnchor, constant: 12),
            quickServersStack.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 12),
            quickServersStack.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -12),
            quickServersStack.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -12)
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
              case .currentFailedFoundAlternatives(_, _, let healthyServers, _) = summary,
              !healthyServers.isEmpty else {
            quickServersWrapper.isHidden = true
            return
        }

        displayedHealthyServers = healthyServers
        for (idx, srv) in healthyServers.enumerated() {
            let btn = UIButton(type: .system)
            btn.tag = idx
            btn.contentHorizontalAlignment = .left
            btn.titleLabel?.numberOfLines = 2
            btn.titleLabel?.font = UIFont.systemFont(ofSize: 13, weight: .bold)
            let bestBadge = (idx == 0) ? " ⭐️ Khuyên dùng" : ""
            btn.setTitle("  ⚡ Chuyển sang: \(srv.name) • \(srv.pingMs)ms\(bestBadge)\n      \(srv.address)", for: .normal)
            btn.setTitleColor(.white, for: .normal)
            btn.backgroundColor = (idx == 0) ? DiagnosticCSSTheme.green : DiagnosticCSSTheme.teal
            btn.layer.cornerRadius = 11
            btn.contentEdgeInsets = UIEdgeInsets(top: 10, left: 10, bottom: 10, right: 10)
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

        SystemDiagnosticEngine.shared.switchActiveAnisetteServer(to: chosen)
        updateStep(2, state: .success("Đã chuyển sang máy chủ TỐT [\(chosen.name)] (\(chosen.pingMs)ms • Đã xin thử thành công ID '\(chosen.testedAppName)')."))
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
        guard !isRunningDiagnostic && !SystemDiagnosticEngine.shared.isRunning else { return }
        isRunningDiagnostic = true
        startButton.isEnabled = false
        startButton.alpha = 0.75
        startButton.setTitle("  ⏳ BÁC SĨ ĐANG KHÁM & DÒ MÁY CHỦ...  ", for: .normal)

        resetAllStepsToIdle()
        updateNetworkBadge()

        Task { @MainActor in
            let report = await SystemDiagnosticEngine.shared.executeDiagnosticFlow(
                allowCellularShortcutToggle: true, // Bấm thủ công thì cho phép gọi Phím tắt tắt/bật 4G để test sâu 127.0.0.1
                scanAlternativeServersOnFailure: true,
                onStepUpdate: { [weak self] stepIdx, state in
                    self?.updateStep(stepIdx, state: state)
                },
                onStep5CountUpdate: { [weak self] appCount in
                    self?.stepCards[4].titleLabel.text = "5. App đang cài (\(appCount) ứng dụng)"
                }
            )

            SystemDiagnosticEngine.shared.latestReport = report
            self.renderQuickServersBox(from: report.anisetteSummary)
            self.showRemediation(report.remediationTips)

            self.isRunningDiagnostic = false
            self.startButton.isEnabled = true
            self.startButton.alpha = 1.0
            self.startButton.setTitle("  🩺 NHẤP VÀO ĐÂY ĐỂ KHÁM BỆNH TOÀN DIỆN  ", for: .normal)
            self.updateNetworkBadge()
        }
    }
}

BƯỚC 2 (Tùy chọn nhưng rất nên thêm — Chỉ 6 dòng): Đồng bộ tức thì dấu tích xanh trong AnisetteServerList.swift

Khi người dùng đang mở màn hình AnisetteServersView trong Cài đặt mà đổi máy chủ từ thông báo của Bác Sĩ, thêm .onReceive nhỏ này vào cuối AnisetteServersView trong file AltStore/Settings/AnisetteServerList.swift (ngay bên dưới .task { ... } ở cuối file):

        .task {
            let active = selected ?? UserDefaults.standard.menuAnisetteURL
            if !active.isEmpty {
                selectedServerURL = active
            }
            await viewModel.fetchServers()
        }
        .onReceive(NotificationCenter.default.publisher(for: .anisetteActiveServerDidChange)) { notification in
            if let newAddr = notification.userInfo?["address"] as? String {
                selectedServerURL = newAddr
            }
        }

//  AltStore/TabBarController.swift
//  TabBarController.swift
//  AltStore
//

@preconcurrency import UIKit
import CoreData
import Darwin
import Minimuxer
import SideSign

private struct DiagnosticCSSTheme {
    static let white = UIColor.white
    static let pureBlack = UIColor.black
    static let light = UIColor(red: 245/255, green: 248/255, blue: 255/255, alpha: 1.0)
    static let border = UIColor(red: 220/255, green: 226/255, blue: 236/255, alpha: 1.0)
    static let innerBorder = UIColor(red: 222/255, green: 229/255, blue: 240/255, alpha: 1.0)
    static let blue = UIColor(red: 0/255, green: 123/255, blue: 255/255, alpha: 1.0)
    static let purple = UIColor(red: 111/255, green: 66/255, blue: 193/255, alpha: 1.0)
    static let indigo = UIColor(red: 88/255, green: 86/255, blue: 214/255, alpha: 1.0)
    static let teal = UIColor(red: 23/255, green: 162/255, blue: 184/255, alpha: 1.0)
    static let orange = UIColor(red: 253/255, green: 126/255, blue: 20/255, alpha: 1.0)
    static let green = UIColor(red: 40/255, green: 167/255, blue: 69/255, alpha: 1.0)
    static let red = UIColor(red: 220/255, green: 53/255, blue: 69/255, alpha: 1.0)
    static let magenta = UIColor(red: 232/255, green: 30/255, blue: 99/255, alpha: 1.0)

    static let bgGradientStart = UIColor(red: 243/255, green: 224/255, blue: 255/255, alpha: 1.0).cgColor
    static let bgGradientEnd = UIColor(red: 224/255, green: 247/255, blue: 255/255, alpha: 1.0).cgColor

    static let heroStart = UIColor(red: 0/255, green: 123/255, blue: 255/255, alpha: 0.95).cgColor
    static let heroEnd = UIColor(red: 111/255, green: 66/255, blue: 193/255, alpha: 0.92).cgColor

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

extension TabBarController
{
    private enum Tab: Int, CaseIterable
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

    private var sourcesViewController: SourcesViewController!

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

        if let sourcesNav = self.viewControllers?[Tab.sources.rawValue] as? UINavigationController
        {
            self.sourcesViewController = sourcesNav.viewControllers.first as? SourcesViewController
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

        let normalConfig = UIImage.SymbolConfiguration(pointSize: 18, weight: .medium)
        let selectedConfig = UIImage.SymbolConfiguration(pointSize: 18, weight: .bold)

        for tab in Tab.allCases
        {
            guard tab.rawValue < viewControllers.count else { continue }
            let vc = viewControllers[tab.rawValue]

            let title = tab.vietnameseTitle
            let normalImage = UIImage(systemName: tab.normalSymbolName, withConfiguration: normalConfig)
            let selectedImage = UIImage(systemName: tab.selectedSymbolName, withConfiguration: selectedConfig)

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

            vc.tabBarItem.title = title
            vc.tabBarItem.image = normalImage
            vc.tabBarItem.selectedImage = selectedImage
        }
    }

    func tabBarController(_ tabBarController: UITabBarController, didSelect viewController: UIViewController)
    {
        self.applyVietnameseTabBarItems()

        DispatchQueue.main.async { [weak self] in
            self?.applyVietnameseTabBarItems()
        }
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

        if let notification = (sender as? Notification), let sourceURL = notification.userInfo?[AppDelegate.addSourceDeepLinkURLKey] as? URL
        {
            self.sourcesViewController?.deepLinkSourceURL = sourceURL
        }

        self.selectedIndex = Tab.sources.rawValue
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


@MainActor
final class SystemDiagnosticViewController: UIViewController
{
    private enum CheckState
    {
        case idle
        case running(String)
        case success(String)
        case warning(String)
        case failure(String)
    }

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

    private struct InstalledAppCandidate
    {
        let name: String
        let bundleIdentifier: String
        let resignedBundleIdentifier: String
        let teamIdentifier: String?
        let isSideStore: Bool
    }

    private let backgroundView = DiagnosticGradientBackgroundView(frame: .zero)
    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()

    private let heroCard = UIView()
    private let heroGradientLayer = CAGradientLayer()
    private let closeButton = UIButton(type: .system)
    private let networkPillView = UIView()
    private let networkBadgeLabel = UILabel()

    private let startButton = UIButton(type: .system)
    private let startButtonGradientLayer = CAGradientLayer()

    private var stepCards: [StepCardViews] = []

    private let remediationSectionWrapper = UIView()
    private let remediationContainer = UIView()
    private let remediationTextLabel = UILabel()

    private var isRunningDiagnostic = false

    private let stepSpecs: [StepSpec] = [
        StepSpec(title: "1. Kết nối LocalDevVPN", symbol: "network.badge.shield.half.filled", accentColor: DiagnosticCSSTheme.blue),
        StepSpec(title: "2. Đường truyền ngầm & File Pairing", symbol: "cable.connector.horizontal", accentColor: DiagnosticCSSTheme.purple),
        StepSpec(title: "3. Máy chủ Anisette (Xin thử ID như Làm mới)", symbol: "server.rack", accentColor: DiagnosticCSSTheme.teal),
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
        self.navigationController?.setNavigationBarHidden(true, animated: false)

        setupUI()
        resetAllStepsToIdle()

        (self.tabBarController as? TabBarController)?.applyVietnameseTabBarItems()
    }

    override func viewWillAppear(_ animated: Bool)
    {
        super.viewWillAppear(animated)
        self.navigationController?.setNavigationBarHidden(true, animated: animated)
        updateCloseButtonVisibility()
        updateNetworkBadge()
        (self.tabBarController as? TabBarController)?.applyVietnameseTabBarItems()
    }

    override func viewDidLayoutSubviews()
    {
        super.viewDidLayoutSubviews()
        heroGradientLayer.frame = heroCard.bounds
        startButtonGradientLayer.frame = startButton.bounds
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

        setupRemediationSection()
    }

    private func setupHeroBanner()
    {
        heroCard.translatesAutoresizingMaskIntoConstraints = false
        heroCard.layer.cornerRadius = DiagnosticCSSTheme.cornerRadius
        heroCard.layer.masksToBounds = false
        heroCard.layer.shadowColor = DiagnosticCSSTheme.blue.cgColor
        heroCard.layer.shadowOffset = CGSize(width: 0, height: 7)
        heroCard.layer.shadowRadius = 16
        heroCard.layer.shadowOpacity = 0.28

        heroGradientLayer.colors = [DiagnosticCSSTheme.heroStart, DiagnosticCSSTheme.heroEnd]
        heroGradientLayer.startPoint = CGPoint(x: 0, y: 0)
        heroGradientLayer.endPoint = CGPoint(x: 1, y: 1)
        heroGradientLayer.cornerRadius = DiagnosticCSSTheme.cornerRadius
        heroGradientLayer.borderWidth = 1.2
        heroGradientLayer.borderColor = UIColor.white.withAlphaComponent(0.32).cgColor
        heroCard.layer.insertSublayer(heroGradientLayer, at: 0)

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
        subLabel.text = "✨ Khám bệnh toàn diện VPN, đường truyền 127.0.0.1, File Pairing, Anisette, Chứng chỉ & Chuẩn ID"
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

        heroCard.alpha = 0
        heroCard.transform = CGAffineTransform(translationX: 0, y: -10)
        UIView.animate(withDuration: 0.5, delay: 0.05, usingSpringWithDamping: 0.85, initialSpringVelocity: 0.5, options: .curveEaseOut) {
            self.heroCard.alpha = 1
            self.heroCard.transform = .identity
        }

        contentStack.addArrangedSubview(heroCard)
    }

    private func setupStartActionCard()
    {
        startButton.translatesAutoresizingMaskIntoConstraints = false
        startButton.setTitle("  🩺 NHẤP VÀO ĐÂY ĐỂ KHÁM BỆNH  ", for: .normal)
        startButton.titleLabel?.font = UIFont.systemFont(ofSize: 16, weight: .heavy)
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
            networkBadgeLabel.text = nil
            networkPillView.isHidden = true
        }
    }

    private func cleanStatusMessage(_ raw: String) -> String
    {
        return raw
            .replacingOccurrences(of: "✅ ", with: "")
            .replacingOccurrences(of: "❌ ", with: "")
            .replacingOccurrences(of: "⚠️ ", with: "")
    }

    private func updateStep(_ index: Int, state: CheckState)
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
            card.statusLabel.text = cleanStatusMessage(msg)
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
            card.statusLabel.text = cleanStatusMessage(msg)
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
            card.statusLabel.text = cleanStatusMessage(msg)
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
            card.statusLabel.text = cleanStatusMessage(msg)
            card.statusLabel.textColor = DiagnosticCSSTheme.pureBlack
        }
    }

    private func resetAllStepsToIdle()
    {
        for i in 0..<stepCards.count
        {
            stepCards[i].titleLabel.text = stepSpecs[i].title
            updateStep(i, state: .idle)
        }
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
        guard !isRunningDiagnostic else { return }
        isRunningDiagnostic = true
        startButton.isEnabled = false
        startButton.alpha = 0.75
        startButton.setTitle("  ⏳ BÁC SĨ ĐANG KHÁM HỆ THỐNG...  ", for: .normal)

        resetAllStepsToIdle()
        updateNetworkBadge()

        Task { @MainActor in
            await runFullDiagnosticFlow()
            self.isRunningDiagnostic = false
            self.startButton.isEnabled = true
            self.startButton.alpha = 1.0
            self.startButton.setTitle("  🩺 NHẤP VÀO ĐÂY ĐỂ KHÁM BỆNH  ", for: .normal)
            self.updateNetworkBadge()
        }
    }


    private func runFullDiagnosticFlow() async
    {
        var remediationTips: [String] = []
        var didToggleOffCellularInStep2 = false

        defer {
            if didToggleOffCellularInStep2 {
                Task {
                    _ = await CellularRefreshManager.shared.turnOnDataIfNeeded()
                }
            }
        }

        updateStep(0, state: .running("Đang quét giao diện mạng tun/utun của LocalDevVPN..."))
        try? await Task.sleep(nanoseconds: 250_000_000)

        let vpnActive = await checkLocalDevVPNActive()
        guard vpnActive else {
            updateStep(0, state: .failure("❌ Chưa bật LocalDevVPN! Đã dừng kiểm tra."))
            remediationTips.append("Chưa bật LocalDevVPN: Bạn hãy mở ứng dụng LocalDevVPN (hoặc StosVPN) lên và gạt nút Bật kết nối VPN, sau đó quay lại đây bấm Khám bệnh lại nhé!")
            showRemediation(remediationTips)
            return
        }

        let isWifi = minimuxer.network.isWifiSatisfied
        updateStep(0, state: .success(isWifi ? "✅ Đã bật LocalDevVPN (Đang dùng Wi-Fi)" : "✅ Đã bật LocalDevVPN (Đang dùng 4G)"))

        updateStep(1, state: .running("Tầng 1: Đang kiểm tra cấu trúc File Pairing..."))
        try? await Task.sleep(nanoseconds: 200_000_000)

        guard let pairingString = PairingFileManager.shared.fetchPairingFile(),
              let pairingData = pairingString.data(using: .utf8),
              let plist = try? PropertyListSerialization.propertyList(from: pairingData, options: [], format: nil) as? [String: Any],
              !plist.isEmpty else
        {
            updateStep(1, state: .failure("❌ Thiếu File Pairing hoặc cấu trúc file bị hỏng (Cần cắm máy tính tạo lại)!"))
            remediationTips.append("Thiếu File Pairing: Hãy cắm iPhone/iPad vào máy tính, dùng idevicepair (hoặc jitterbugpair) để tạo lại file ghép nối rồi nạp lại vào ứng dụng.")
            showRemediation(remediationTips)
            return
        }

        if !minimuxer.network.isWifiSatisfied
        {
            updateStep(1, state: .running("Không có Wi-Fi: Đang gọi Phím tắt TẮT 4G để kiểm tra đường truyền 127.0.0.1..."))
            didToggleOffCellularInStep2 = await CellularRefreshManager.shared.turnOffDataIfNeeded()
        }

        updateStep(1, state: .running("Tầng 2: Đang ping đường truyền ngầm lockdownd (Minimuxer)..."))

        let lockdownOK = await testMinimuxerLiveLockdownConnection()
        if lockdownOK
        {
            updateStep(1, state: .success("✅ Ghép nối & Đường truyền ngầm: Hoạt động hoàn hảo!"))
        }
        else
        {
            let errMsg = "❌ Lỗi File Pairing hoặc Thiết bị đã ghép nối trên iPhone có vấn đề hoặc Kẹt đường truyền ngầm của iOS!"
            updateStep(1, state: .failure(errMsg))
            remediationTips.append("Kẹt đường truyền ngầm / Lỗi ghép nối: Hãy Khởi động lại (Restart) iPhone/iPad rồi thử lại. Nếu vẫn báo lỗi này, hãy cắm máy tính để thiết lập lại Thiết bị đã ghép nối (Trust) và tạo lại Pairing File mới!")
        }

        if didToggleOffCellularInStep2
        {
            updateStep(2, state: .running("Đang gọi Phím tắt BẬT LẠI 4G để kiểm tra Máy chủ Anisette..."))
            _ = await CellularRefreshManager.shared.turnOnDataIfNeeded(addOnDelay: 1.5)
            didToggleOffCellularInStep2 = false
            try? await Task.sleep(nanoseconds: 1_500_000_000)
        }

        let anisetteOutcome = await verifyAnisetteServerLikeRefresh()
        updateStep(2, state: anisetteOutcome.state)
        if let tip = anisetteOutcome.remediationTip {
            remediationTips.append(tip)
        }

        updateStep(3, state: .running("Đang kiểm tra Chứng chỉ phát triển và Tài khoản Apple ID..."))
        try? await Task.sleep(nanoseconds: 150_000_000)

        let certCheck = checkActiveRootCertificate()
        if let rootSerial = certCheck.serialNumber
        {
            updateStep(3, state: .success(certCheck.message))

            updateStep(4, state: .running("Đang quét và đối chiếu chứng chỉ của toàn bộ ứng dụng đã cài..."))
            try? await Task.sleep(nanoseconds: 150_000_000)

            let appSync = checkInstalledAppsCertificateSync(activeRootSerial: rootSerial)
            stepCards[4].titleLabel.text = "5. App đang cài (\(appSync.totalCount) ứng dụng)"

            if appSync.mismatchedAppNames.isEmpty
            {
                updateStep(4, state: .success("✅ Đồng bộ ứng dụng: Tất cả \(appSync.totalCount) app đều dùng đúng chứng chỉ hiện tại."))
            }
            else
            {
                let listText = appSync.mismatchedAppNames.joined(separator: ", ")
                updateStep(4, state: .warning("⚠️ Phát hiện lệch chứng chỉ ở ứng dụng: [\(listText)]"))
                remediationTips.append("Ứng dụng [\(listText)] đang dùng chứng chỉ cũ (khác với chứng chỉ gốc hiện tại): Bạn hãy quay lại màn hình Ứng dụng, nhấn giữ lâu vào ứng dụng [\(listText)] và chọn Ký lại / Làm mới để nạp lại chứng chỉ mới nhé!")
            }
        }
        else
        {
            updateStep(3, state: .failure(certCheck.message))
            remediationTips.append("Lỗi Chứng chỉ gốc: Chưa có chứng chỉ hợp lệ hoặc bạn chưa đăng nhập Apple ID. Hãy vào tab Cài đặt -> Tài khoản để đăng nhập lại và làm mới ứng dụng.")
            updateStep(4, state: .warning("⚠️ Không thể đối chiếu do chưa có Chứng chỉ gốc ở Bước 4."))
        }

        updateStep(5, state: .running("Đang kiểm tra cấu trúc ID và Phần mở rộng (App Extensions) của các ứng dụng..."))
        try? await Task.sleep(nanoseconds: 150_000_000)

        let idProfileCheck = checkInstalledAppsMainProfileStandard()
        if idProfileCheck.legacyMultiIDAppNames.isEmpty
        {
            if idProfileCheck.checkedCount == 0 {
                updateStep(5, state: .success("✅ Hệ thống đang dùng chuẩn gộp 1 ID chính mới nhất (Tối ưu làm mới & Tiết kiệm App ID)."))
            } else {
                updateStep(5, state: .success("✅ Chuẩn ID mới: Tất cả ứng dụng đều dùng 1 ID chính duy nhất (Giữ mở rộng ăn theo, làm mới siêu ổn định)."))
            }
        }
        else
        {
            let legacyListText = idProfileCheck.legacyMultiIDAppNames.joined(separator: ", ")
            updateStep(5, state: .warning("⚠️ Phát hiện ứng dụng cài theo cấu trúc tách nhiều ID cũ: [\(legacyListText)]"))
            remediationTips.append("Chuẩn hóa cấu trúc ID cho ứng dụng [\(legacyListText)]: Các ứng dụng này có chứa phần mở rộng nhưng được cài từ bản cũ (đăng ký tách nhiều ID riêng), dễ gây lỗi hoặc kẹt hạn mức 10 ID khi Làm mới trên phiên bản mới. Bạn hãy quay lại màn hình Ứng dụng, nhấn giữ lâu vào ứng dụng [\(legacyListText)] và chọn Ký lại (hoặc tải file .ipa cài đè lên) để chuyển sang chuẩn 1 ID chính mới nhất mà không mất dữ liệu nhé!")
        }

        showRemediation(remediationTips)
    }


    private func checkLocalDevVPNActive() async -> Bool
    {
        #if targetEnvironment(simulator)
        return true
        #else
        if let tunnelIp = ConnectionConfig.shared.tunnelIfaceIp,
           !tunnelIp.isEmpty && tunnelIp != "0.0.0.0" {
            if Self.hasActiveLocalDevVPNUtunInterface() {
                return true
            }
        }
        if Self.hasActiveLocalDevVPNUtunInterface() {
            return true
        }
        let readyResult = await minimuxer.core.isReady(withNetworkCheck: true)
        if case .success(true) = readyResult {
            return true
        }
        if case .failure(let err) = readyResult {
            if case .noVPN = err { return false }
            if case .invalidVPN = err { return false }
        }
        return false
        #endif
    }

    private nonisolated static func hasActiveLocalDevVPNUtunInterface() -> Bool
    {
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
                    }
                    else if family == AF_INET6
                    {
                        let sin6 = addr.withMemoryRebound(to: sockaddr_in6.self, capacity: 1) { $0.pointee }
                        let bytes = withUnsafeBytes(of: sin6.sin6_addr) { Array($0) }
                        if bytes.count >= 2 && (bytes[0] == 0xfd || bytes[0] == 0xfc) {
                            return true
                        }
                    }
                }
            }
            ptr = current.pointee.ifa_next
        }
        return false
    }

    private func testMinimuxerLiveLockdownConnection() async -> Bool
    {
        #if targetEnvironment(simulator)
        return true
        #else
        await minimuxer.network.refreshEndpoint()
        if let udid = try? await fetchUDID(forceLive: true), !udid.isEmpty {
            return true
        }
        return await CellularRefreshManager.shared.resetAndPrepareMinimuxer(timeout: 6.5)
        #endif
    }

    // MARK: - Bước 3: Kiểm tra Máy chủ Anisette giống hệt luồng Làm mới (Refresh)

    private func resolveCurrentAnisetteServerURL() async -> URL?
    {
        let defaults = UserDefaults.standard
        if defaults.textServer,
           let custom = defaults.textInputAnisetteURL?.trimmingCharacters(in: .whitespacesAndNewlines),
           !custom.isEmpty,
           let url = URL(string: custom) {
            return url
        }
        if let customURL = defaults.customAnisetteURL?.trimmingCharacters(in: .whitespacesAndNewlines),
           !customURL.isEmpty,
           let url = URL(string: customURL) {
            return url
        }

        let activeList = await AnisetteServersManager.shared.getActiveServerURLs()
        let activeURLs = activeList.compactMap { URL(string: $0.trimmingCharacters(in: .whitespacesAndNewlines)) }
        let menuURL = defaults.menuAnisetteURL.trimmingCharacters(in: .whitespacesAndNewlines)

        if !menuURL.isEmpty {
            if let matched = activeURLs.first(where: { $0.absoluteString == menuURL }) {
                return matched
            }
            if let direct = URL(string: menuURL) {
                return direct
            }
        }
        if let firstActive = activeURLs.first {
            return firstActive
        }
        return URL(string: AppConstants.Anisette.Servers.defaultServerURL)
    }

    private nonisolated static func probeAnisetteServerReachable(url: URL, timeout: TimeInterval = 6.0) async -> Result<Int, Error>
    {
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = timeout
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData

        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            let statusCode = (response as? HTTPURLResponse)?.statusCode ?? 200
            return .success(statusCode)
        } catch {
            return .failure(error)
        }
    }

    private static func conciseErrorText(_ error: Error) -> String
    {
        let nsErr = error as NSError
        let desc = nsErr.localizedDescription.trimmingCharacters(in: .whitespacesAndNewlines)
        if desc.isEmpty {
            return "Mã lỗi \(nsErr.code)"
        }
        return desc.count > 110 ? "\(desc.prefix(110))..." : desc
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

        // Ưu tiên App cùng Team hiện tại & có sẵn resignedBundleIdentifier để trùng khớp ngay trên Apple Portal
        list.sort { lhs, rhs in
            let lhsSameTeam = (lhs.teamIdentifier == preferredTeamID)
            let rhsSameTeam = (rhs.teamIdentifier == preferredTeamID)
            if lhsSameTeam != rhsSameTeam { return lhsSameTeam }
            if lhs.isSideStore != rhs.isSideStore { return !lhs.isSideStore }
            return lhs.name < rhs.name
        }
        return list
    }

    private func verifyAnisetteServerLikeRefresh() async -> (state: CheckState, remediationTip: String?)
    {
        let overallStart = Date()
        let useODA = UserDefaults.standard.useOnDeviceAnisette
        let sourceLabel: String
        let anisetteData: ALTAnisetteData
        let pingMs: Int

        // ==========================================================
        // TẦNG 1: KIỂM TRA MÁY CHỦ SỐNG HAY CHẾT (CHẾT LÀ KHỎI DÒ TIẾP)
        // ==========================================================
        if useODA
        {
            sourceLabel = "Anisette Nội bộ (On-Device)"
            updateStep(2, state: .running("Tầng 1: Đang lấy mã bảo mật từ Anisette Nội bộ (On-Device)..."))
            let pingStart = Date()
            do {
                anisetteData = try await OnDeviceAnisetteManager.shared.fetchAnisetteData()
                pingMs = Int(Date().timeIntervalSince(pingStart) * 1000)
            } catch {
                let errInfo = Self.conciseErrorText(error)
                return (
                    .failure("❌ Anisette Nội bộ (On-Device) ĐANG LỖI (\(errInfo)) — Khỏi dò tiếp!"),
                    "Lỗi Anisette Nội bộ (On-Device): Không thể khởi tạo mã bảo mật nội bộ. Bạn hãy vào Cài đặt -> Máy chủ Anisette tắt chế độ Nội bộ và chọn một máy chủ Anisette từ danh sách nhé!"
                )
            }
        }
        else
        {
            guard let targetURL = await resolveCurrentAnisetteServerURL() else {
                return (
                    .failure("❌ Chưa cấu hình địa chỉ Máy chủ Anisette hợp lệ — Khỏi dò tiếp!"),
                    "Địa chỉ Máy chủ Anisette trống hoặc sai định dạng: Vui lòng vào Cài đặt -> Máy chủ Anisette để chọn lại máy chủ."
                )
            }

            let hostName = targetURL.host ?? targetURL.absoluteString
            sourceLabel = hostName
            updateStep(2, state: .running("Tầng 1: Đang kiểm tra máy chủ [\(hostName)] sống hay chết..."))

            let pingStart = Date()
            let probeResult = await Self.probeAnisetteServerReachable(url: targetURL, timeout: 6.0)
            switch probeResult
            {
            case .failure:
                return (
                    .failure("❌ Máy chủ CHẾT [\(hostName)]: Không phản hồi hoặc đứt kết nối. Khỏi dò tiếp — vui lòng đổi máy chủ khác!"),
                    "Máy chủ Anisette [\(hostName)] đã chết: Không thể kết nối tới máy chủ này. Bạn hãy vào Cài đặt -> Máy chủ Anisette để đổi sang máy chủ khác nhé!"
                )
            case .success(let httpCode) where (502...599).contains(httpCode):
                return (
                    .failure("❌ Máy chủ CHẾT [\(hostName)]: Lỗi sập cổng máy chủ (HTTP \(httpCode)). Khỏi dò tiếp — vui lòng đổi máy chủ khác!"),
                    "Máy chủ Anisette [\(hostName)] đang sập (HTTP \(httpCode)): Bạn hãy vào Cài đặt -> Máy chủ Anisette để đổi sang máy chủ khác nhé!"
                )
            case .success:
                break
            }

            updateStep(2, state: .running("Tầng 1: Máy chủ [\(hostName)] có phản hồi • Đang rút gói mã bảo mật Anisette..."))

            // Xóa cache để bắt buộc lấy trực tiếp từ đúng 1 máy chủ đang chọn (không cho xoay vòng sang máy chủ khác)
            SideSign.AnisetteDataManager.shared.clearCache()
            let existingBlob = AnisetteConfigManager.shared.anisetteAdiBlob.flatMap { Data(base64Encoded: $0) }
            let identifier = await AnisetteConfigManager.shared.resolveDeviceIdentifier()
            let headers = await AnisetteConfigManager.shared.makeRequestHeaders()

            do {
                let (fetchedData, newAdiBlob) = try await SideSign.AnisetteDataManager.shared.fetchAnisetteDataWithFailover(
                    servers: [targetURL],
                    startIndex: 0,
                    identifier: identifier,
                    existingAdiBlob: existingBlob,
                    headers: headers,
                    onError: { error in
                        if let anisetteError = error as? SideSign.AnisetteError,
                           case .outdatedV1Server = anisetteError {
                            // Cho phép máy chủ V1 đi tiếp sang Tầng 2 để Apple phán quyết thật hay xạo
                            return true
                        }
                        return false
                    },
                    onSuccess: { _ in }
                )
                if let freshBlob = newAdiBlob {
                    AnisetteConfigManager.shared.anisetteAdiBlob = freshBlob.base64EncodedString()
                }
                anisetteData = fetchedData
                pingMs = Int(Date().timeIntervalSince(pingStart) * 1000)
            } catch {
                let errInfo = Self.conciseErrorText(error)
                return (
                    .failure("❌ Máy chủ CHẾT / HỎNG DỮ LIỆU [\(hostName)]: Không cấp được mã bảo mật (\(errInfo)). Khỏi dò tiếp!"),
                    "Máy chủ Anisette [\(hostName)] lỗi dữ liệu: Không trả về đủ mã X-Apple-I-MD hợp lệ. Bạn hãy vào Cài đặt -> Máy chủ Anisette đổi sang máy chủ khác!"
                )
            }
        }

        // ==========================================================
        // TẦNG 2: MÁY CHỦ SỐNG -> LẤY 1 ID ĐANG CÀI XIN THỬ TỪ APPLE NHƯ REFRESH
        // ==========================================================
        guard let adsid = AuthManager.shared.adsid, !adsid.isEmpty,
              let xcodeToken = AuthManager.shared.xcodeToken, !xcodeToken.isEmpty,
              let team = try? await AuthManager.shared.getAuthenticatedTeam() else
        {
            return (
                .warning("⚠️ Máy chủ [\(sourceLabel)] đang sống (\(pingMs)ms), nhưng chưa đăng nhập Apple ID nên chưa thể xin thử ID từ Apple để phân biệt máy chủ thật/xạo."),
                "Chưa đăng nhập Apple ID: Hãy đăng nhập tài khoản Apple ID trong tab Cài đặt -> Tài khoản, sau đó quay lại bấm Khám bệnh để Bác sĩ xin thử ID như lúc Làm mới nhé!"
            )
        }

        let candidates = loadInstalledAppCandidates(preferredTeamID: team.identifier)
        let previewName = candidates.first?.name ?? "SideStore"

        updateStep(2, state: .running("Tầng 2: Máy chủ [\(sourceLabel)] sống (\(pingMs)ms) • Đang lấy ID '\(previewName)' xin thử trên Apple như lúc Làm mới..."))

        let xcodeVersion = await AnisetteConfigManager.shared.resolvedXcodeVersion()
        let testSession = ALTAppleAPISession(
            dsid: adsid,
            authToken: xcodeToken,
            anisetteData: anisetteData,
            xcodeVersion: xcodeVersion
        )

        do
        {
            let portalAppIDs = try await ALTAppleAPI.shared.fetchAppIDs(for: team, session: testSession)
            let teamSuffix = ".\(team.identifier)"

            var matchedAppID: ALTAppID?
            var matchedDisplayName: String = previewName

            for cand in candidates
            {
                let resigned = cand.resignedBundleIdentifier
                let resignedWithTeam = resigned.lowercased().hasSuffix(teamSuffix.lowercased())
                    ? resigned
                    : (resigned.isEmpty ? "" : "\(resigned)\(teamSuffix)")
                let origWithTeam = "\(cand.bundleIdentifier)\(teamSuffix)"

                if let found = portalAppIDs.first(where: {
                    (!resigned.isEmpty && $0.bundleIdentifier.caseInsensitiveCompare(resigned) == .orderedSame) ||
                    (!resignedWithTeam.isEmpty && $0.bundleIdentifier.caseInsensitiveCompare(resignedWithTeam) == .orderedSame) ||
                    $0.bundleIdentifier.caseInsensitiveCompare(origWithTeam) == .orderedSame
                }) {
                    matchedAppID = found
                    matchedDisplayName = cand.name
                    break
                }
            }

            // Nếu chưa khớp theo tên gói cục bộ nhưng trên tài khoản đã có sẵn ID thì mượn luôn ID đầu tiên để xin thử Profile (không tốn thêm lượt đăng ký ID)
            if matchedAppID == nil, let firstPortalID = portalAppIDs.first {
                matchedAppID = firstPortalID
                matchedDisplayName = firstPortalID.name
            }

            // Trường hợp tài khoản mới tinh chưa có bất kỳ App ID nào trên cổng Apple -> đăng ký ID của app đang cài đầu tiên giống Refresh
            if matchedAppID == nil, let firstCand = candidates.first {
                let baseID = firstCand.resignedBundleIdentifier.isEmpty ? firstCand.bundleIdentifier : firstCand.resignedBundleIdentifier
                let targetBundleID = baseID.lowercased().hasSuffix(teamSuffix.lowercased()) ? baseID : "\(baseID)\(teamSuffix)"
                let cleanAsciiName = firstCand.name.applyingTransform(.toLatin, reverse: false)?
                    .components(separatedBy: CharacterSet.alphanumerics.inverted)
                    .filter { !$0.isEmpty }
                    .joined(separator: " ") ?? "SideStore App"
                let safeName = cleanAsciiName.isEmpty ? "SideStore App" : String(cleanAsciiName.prefix(45))

                matchedAppID = try await ALTAppleAPI.shared.addAppID(
                    withName: safeName,
                    bundleIdentifier: targetBundleID,
                    team: team,
                    session: testSession
                )
                matchedDisplayName = firstCand.name
            }

            guard let targetAppID = matchedAppID else {
                return (
                    .warning("⚠️ Máy chủ [\(sourceLabel)] kết nối được Apple (\(pingMs)ms), nhưng chưa có ứng dụng nào trong máy để xin thử Profile."),
                    nil
                )
            }

            updateStep(2, state: .running("Tầng 2: Đang xin cấp thử Profile của '\(matchedDisplayName)' (\(targetAppID.bundleIdentifier)) từ Apple..."))

            let profile: ALTProvisioningProfile
            do {
                profile = try await ALTAppleAPI.shared.downloadProvisioningProfile(
                    for: targetAppID,
                    isTeamProfile: true,
                    deviceType: DeveloperPortalProxy.currentDeviceType,
                    team: team,
                    session: testSession
                )
            } catch {
                let nsError = error as NSError
                if nsError.code == 8220 || nsError.localizedDescription.contains("8220") || nsError.localizedDescription.localizedCaseInsensitiveContains("no devices") {
                    UserDefaults.standard.isDeviceRegistered = false
                    _ = try await DeviceRegistrationFlow().registerCurrentDevice(for: team)
                    profile = try await ALTAppleAPI.shared.downloadProvisioningProfile(
                        for: targetAppID,
                        isTeamProfile: true,
                        deviceType: DeveloperPortalProxy.currentDeviceType,
                        team: team,
                        session: testSession
                    )
                } else {
                    throw error
                }
            }

            guard !profile.uuid.uuidString.isEmpty, profile.expirationDate > Date() else {
                return (
                    .failure("❌ Máy chủ XẠO [\(sourceLabel)]: Xin thử ID '\(matchedDisplayName)' nhưng Profile trả về rỗng hoặc hết hạn! Hãy đổi máy chủ khác."),
                    "Phát hiện Máy chủ Anisette XẠO [\(sourceLabel)]: Vui lòng vào Cài đặt -> Máy chủ Anisette đổi sang máy chủ khác!"
                )
            }

            let totalMs = Int(Date().timeIntervalSince(overallStart) * 1000)
            return (
                .success("✅ Máy chủ TỐT [\(sourceLabel)]: Sống khỏe (\(pingMs)ms) & Đã xin thử thành công ID '\(matchedDisplayName)' từ Apple giống hệt Làm mới (Tổng \(totalMs)ms)."),
                nil
            )
        }
        catch
        {
            let errInfo = Self.conciseErrorText(error)
            return (
                .failure("❌ Máy chủ XẠO [\(sourceLabel)]: Máy chủ báo sống (\(pingMs)ms) nhưng xin thử ID '\(previewName)' từ Apple thất bại (\(errInfo)). Không thể dùng để Làm mới!"),
                "Phát hiện Máy chủ Anisette XẠO [\(sourceLabel)]: Máy chủ vẫn mở nhưng khi xin cấp thử ID '\(previewName)' trên Apple như lúc Làm mới thì bị từ chối (\(errInfo)). Bạn hãy vào Cài đặt -> Máy chủ Anisette để đổi sang máy chủ khác ngay nhé! (Nếu đổi 2–3 máy chủ vẫn báo lỗi phiên đăng nhập thì hãy đăng nhập lại Apple ID trong Cài đặt)."
            )
        }
    }

    private static func normalizeSerial(_ raw: String?) -> String
    {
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
            return (nil, "❌ Chứng chỉ lỗi hoặc chưa đăng nhập tài khoản Apple ID!")
        }

        let shortSerial = serial.count > 10 ? "\(serial.prefix(10))..." : serial
        let accountNote = hasActiveAccount ? "Đã đăng nhập Apple ID" : "Chứng chỉ lưu sẵn"
        return (serial, "✅ Hợp lệ (\(accountNote) • Serial: \(shortSerial))")
    }

    private func checkInstalledAppsCertificateSync(activeRootSerial: String) -> (totalCount: Int, mismatchedAppNames: [String])
    {
        let context = DatabaseManager.shared.viewContext
        var total = 0
        var mismatched: [String] = []

        let normalizedRoot = Self.normalizeSerial(activeRootSerial)
        let activeTeamID: String? = {
            var teamID: String?
            context.performAndWait {
                teamID = DatabaseManager.shared.activeTeam(in: context)?.identifier
            }
            return teamID
        }()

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
                    if let matched = profileCerts.first(where: { Self.normalizeSerial($0.serialNumber) == normalizedRoot }) {
                        resolvedSerial = matched.serialNumber
                    } else {
                        resolvedSerial = profileCerts.first?.serialNumber
                    }
                }

                let normalizedAppSerial = Self.normalizeSerial(resolvedSerial)
                var isMatchedWithRoot = false

                if !normalizedAppSerial.isEmpty && !normalizedRoot.isEmpty {
                    if normalizedAppSerial == normalizedRoot {
                        isMatchedWithRoot = true
                    } else if let profileCerts = resignedProfile?.certificates,
                              profileCerts.contains(where: { Self.normalizeSerial($0.serialNumber) == normalizedRoot }) {
                        resolvedSerial = activeRootSerial
                        isMatchedWithRoot = true
                    }
                } else {
                    let effectiveExpiration = resignedProfile?.expirationDate ?? app.expirationDate
                    let sameTeam = (activeTeamID == nil) || (app.team?.identifier == activeTeamID) || (resignedProfile?.teamIdentifier == activeTeamID)
                    if effectiveExpiration > Date() && (app.useMainProfile || sameTeam) {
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
                    if app.certificateStatus != .valid(isCrossSigned: false) {
                        app.certificateStatus = .valid(isCrossSigned: false)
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

    private func checkInstalledAppsMainProfileStandard() -> (checkedCount: Int, legacyMultiIDAppNames: [String])
    {
        let context = DatabaseManager.shared.viewContext
        var checkedCount = 0
        var legacyApps: [String] = []

        if UserDefaults.standard.customizeAppExtensions == .keepAll {
            UserDefaults.standard.customizeAppExtensions = .useMainProfile
        }

        context.performAndWait {
            let allApps = InstalledApp.all(in: context)
            var didSyncSafeApps = false

            for app in allApps
            {
                if app.bundleIdentifier == StoreApp.altstoreAppID || app.bundleIdentifier.isAltStoreAppID
                {
                    continue
                }

                checkedCount += 1

                let hasExtensionsInBundle: Bool = {
                    if let cachedBundle = ALTApplication(fileURL: app.fileURL) {
                        if cachedBundle.isAltStoreApp {
                            return false
                        }
                        return !cachedBundle.appExtensions.isEmpty
                    }
                    let plugInsURL = app.fileURL.appendingPathComponent("PlugIns")
                    if let items = try? FileManager.default.contentsOfDirectory(at: plugInsURL, includingPropertiesForKeys: nil) {
                        return items.contains { $0.pathExtension.lowercased() == "appex" }
                    }
                    return false
                }()

                if !hasExtensionsInBundle {
                    if !app.useMainProfile {
                        app.useMainProfile = true
                        didSyncSafeApps = true
                    }
                } else {
                    if !app.useMainProfile {
                        legacyApps.append(app.name)
                    }
                }
            }

            if didSyncSafeApps && context.hasChanges {
                try? context.save()
            }
        }

        legacyApps.sort()
        return (checkedCount, legacyApps)
    }
}
