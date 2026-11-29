
//
//  MyAppsViewController.swift
//  AltStore
//
//  Created by Riley Testut on 7/16/19.
//  Copyright © 2019 Riley Testut. All rights reserved.
//

@preconcurrency import UIKit
@preconcurrency import Intents
import SideSign
import SwiftUI
import MobileCoreServices
import Combine
import CoreData
import UniformTypeIdentifiers
import SemanticVersion

import Nuke

private let maximumCollapsedUpdatesCount = 2

// MARK: - 🌍 HỆ THỐNG ĐA NGÔN NGỮ (VI / EN / ZH) ĐỒNG BỘ 2 CHIỀU VỚI TAB CÀI ĐẶT
private enum MyAppsLang: String, CaseIterable {
    case vi = "vi"
    case en = "en"
    case zh = "zh"
    
    static let storageKey = "SideStore.AppLanguage"
    static let fallbackKeys = ["SideStore.AppLanguage", "AppLanguage", "SelectedLanguage", "SideStore.Language"]
    static let didChangeNotification = Notification.Name("SideStoreLanguageDidChangeNotification")
    static let settingsChangedNotification = Notification.Name("AppLanguageDidChangeNotification")
    
    static var current: MyAppsLang {
        get {
            for key in fallbackKeys {
                if let saved = UserDefaults.standard.string(forKey: key)?.lowercased() {
                    if saved.hasPrefix("vi") { return .vi }
                    if saved.hasPrefix("en") { return .en }
                    if saved.hasPrefix("zh") { return .zh }
                }
            }
            let preferred = Locale.preferredLanguages.first?.lowercased() ?? "vi"
            if preferred.hasPrefix("zh") { return .zh }
            if preferred.hasPrefix("en") { return .en }
            return .vi
        }
        set {
            let oldLang = current
            for key in fallbackKeys {
                UserDefaults.standard.set(newValue.rawValue, forKey: key)
            }
            UserDefaults.standard.synchronize()
            guard oldLang != newValue else { return }
            NotificationCenter.default.post(name: didChangeNotification, object: newValue.rawValue)
            NotificationCenter.default.post(name: settingsChangedNotification, object: newValue.rawValue)
        }
    }
    
    var flagTitle: String {
        switch self {
        case .vi: return "🇻🇳 VI"
        case .en: return "🇺🇸 EN"
        case .zh: return "🇨🇳 ZH"
        }
    }
    
    var displayName: String {
        switch self {
        case .vi: return "🇻🇳 Tiếng Việt (Vietnamese)"
        case .en: return "🇺🇸 English (Tiếng Anh)"
        case .zh: return "🇨🇳 中文简体 (Tiếng Trung)"
        }
    }
    
    @inline(__always)
    static func tr(_ vi: String, _ en: String, _ zh: String) -> String {
        switch current {
        case .vi: return vi
        case .en: return en
        case .zh: return zh
        }
    }
}

// MARK: - 🎨 BỘ GIAO DIỆN CHUẨN CSS THEME (ĐỒNG BỘ VỚI TAB CÀI ĐẶT & CỐ ĐỊNH NỀN SÁNG)
private struct CSSTheme {
    static let white = UIColor.white
    static let light = UIColor(red: 248/255, green: 249/255, blue: 250/255, alpha: 1.0) // #f8f9fa
    static let border = UIColor(red: 230/255, green: 235/255, blue: 242/255, alpha: 1.0) // #e6ebf2
    static let blue = UIColor(red: 0/255, green: 123/255, blue: 255/255, alpha: 1.0) // #007bff
    static let pillBg = UIColor(red: 238/255, green: 245/255, blue: 255/255, alpha: 1.0) // #eef5ff
    static let pillBorder = UIColor(red: 0/255, green: 123/255, blue: 255/255, alpha: 0.22)
    static let purple = UIColor(red: 111/255, green: 66/255, blue: 193/255, alpha: 1.0) // #6f42c1
    static let purplePillBg = UIColor(red: 244/255, green: 238/255, blue: 255/255, alpha: 1.0)
    static let purplePillBorder = UIColor(red: 111/255, green: 66/255, blue: 193/255, alpha: 0.28)
    static let green = UIColor(red: 40/255, green: 167/255, blue: 69/255, alpha: 1.0) // #28a745
    static let red = UIColor(red: 220/255, green: 53/255, blue: 69/255, alpha: 1.0) // #dc3545
    static let redBg = UIColor(red: 255/255, green: 240/255, blue: 242/255, alpha: 1.0)
    static let magenta = UIColor(red: 255/255, green: 0/255, blue: 255/255, alpha: 1.0) // #ff00ff
    static let textPrimary = UIColor(red: 24/255, green: 28/255, blue: 36/255, alpha: 1.0) // #181c24
    static let textSecondary = UIColor(red: 92/255, green: 102/255, blue: 117/255, alpha: 1.0) // #5c6675
    
    // Gradient Background (#f3e0ff -> #e0f7ff)
    static let bgGradientStart = UIColor(red: 243/255, green: 224/255, blue: 255/255, alpha: 1.0).cgColor
    static let bgGradientEnd = UIColor(red: 224/255, green: 247/255, blue: 255/255, alpha: 1.0).cgColor
    
    // Hero Gradient (rgba(0,123,255,.92) -> rgba(111,66,193,.88))
    static let heroStart = UIColor(red: 0/255, green: 123/255, blue: 255/255, alpha: 0.92).cgColor
    static let heroEnd = UIColor(red: 111/255, green: 66/255, blue: 193/255, alpha: 0.88).cgColor
    
    static let cornerRadius: CGFloat = 16.0
}

// MARK: - 🌈 LỚP NỀN GRADIENT CỐ ĐỊNH (KHÔNG BỊ TRẮNG HOẶC ĐEN KHI CUỘN)
private final class MyAppsGradientBackgroundView: UIView {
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
        self.overrideUserInterfaceStyle = .light
        guard let gradientLayer = self.layer as? CAGradientLayer else { return }
        gradientLayer.colors = [CSSTheme.bgGradientStart, CSSTheme.bgGradientEnd]
        gradientLayer.startPoint = CGPoint(x: 0.0, y: 0.0)
        gradientLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
    }
}

extension MyAppsViewController
{
    private enum Section: Int, CaseIterable
    {
        case noUpdates
        case updates
        case activeApps
        case inactiveApps
    }
    
    // Đóng gói hàm dịch L bên trong scope của MyAppsViewController để tránh lỗi "invalid redeclaration of 'L'" khi build IPA
    @inline(__always)
    fileprivate func L(_ vi: String, _ en: String, _ zh: String) -> String {
        return MyAppsLang.tr(vi, en, zh)
    }
    
    @inline(__always)
    fileprivate static func L(_ vi: String, _ en: String, _ zh: String) -> String {
        return MyAppsLang.tr(vi, en, zh)
    }
}

// @livecontainer
@objc(MyAppsViewController)
class MyAppsViewController: UICollectionViewController
{
    private let coordinator = NSFileCoordinator()
    private let operationQueue = OperationQueue()
    
    private lazy var dataSource = self.makeDataSource()
    private lazy var noUpdatesDataSource = self.makeNoUpdatesDataSource()
    private lazy var updatesDataSource = self.makeUpdatesDataSource()
    private lazy var activeAppsDataSource = self.makeActiveAppsDataSource()
    private lazy var inactiveAppsDataSource = self.makeInactiveAppsDataSource()
    private lazy var unsupportedUpdates = Set<StoreApp>()
    
    private var prototypeUpdateCell: UpdateCollectionViewCell!
    private var sideloadingProgressView: UIProgressView!
    
    // State
    private var isUpdateSectionCollapsed = true
    private var expandedAppUpdates = Set<String>()
    private var isRefreshingAllApps = false
    private var refreshGroup: RefreshGroup?
    private var sideloadingProgress: Progress?
    private var dropDestinationIndexPath: IndexPath?
    private var isCheckingForUpdates = false
    private var didChangeActiveApps = false
    private var previousInactiveAppsCount = 0
    private var statusDotView: UIView?
    
    // Thành phần giao diện CSS Hero Banner & Nút điều hướng nổi
    private var heroContainerView: UIView?
    private var heroCardView: UIView?
    private var heroGradientLayer: CAGradientLayer?
    private var heroTitleLabel: UILabel?
    private var heroSubLabel: UILabel?
    private var heroSideloadButton: UIButton?
    private var heroSideloadSpinner: UIActivityIndicatorView?
    private var heroLanguageButton: UIButton?
    private var heroLiveContainerButton: UIButton?
    private var heroDoctorButton: UIButton?
    private var floatingBackButton: UIButton?
    private let heroTopSpace: CGFloat = 136.0
    
    // Theo dõi ngôn ngữ hiện tại để tự động cập nhật khi đổi từ Tab Cài đặt
    private var lastAppliedLanguage: MyAppsLang = MyAppsLang.current
    
    private var _imagePickerInstalledApp: InstalledApp?
    private var _viewDidAppear = false
    private var pendingImportURL: URL?
    
    private var minimuxerStatusCheckTask: Task<Void, Never>?
    
    // Cache & Cooldown đồng bộ máy chủ Apple (Giới hạn 15 phút)
    private var cachedUpdateSizes = [String: CGSize]()
    private var lastAppIDsFetchDate: Date?
    private var isFetchingAppIDs = false
    private let appIDsFetchCooldown: TimeInterval = 15 * 60 // 15 phút (900 giây)
    
    private var activeTeam: ALTTeam?
    
    // Truy xuất Team hiện tại từ CoreData (dùng làm fallback ngay lập tức khi activeTeam đang tải bất đồng bộ)
    private func resolveCurrentManagedTeam() -> Team?
    {
        let context = DatabaseManager.shared.viewContext
        if let activeTeam = self.activeTeam
        {
            if let team = Team.first(satisfying: NSPredicate(format: "%K == %@", #keyPath(Team.identifier), activeTeam.identifier), in: context)
            {
                return team
            }
        }
        return DatabaseManager.shared.activeTeam(in: context)
    }
    
    #if !os(tvOS)
    override var preferredStatusBarStyle: UIStatusBarStyle {
        return .darkContent
    }
    #endif
    
    required init?(coder aDecoder: NSCoder)
    {
        super.init(coder: aDecoder)
        
        NotificationCenter.default.addObserver(self, selector: #selector(MyAppsViewController.didFetchSource(_:)), name: AppManager.didFetchSourceNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(MyAppsViewController.importApp(_:)), name: AppDelegate.importAppDeepLinkNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(MyAppsViewController.appIDsViewControllerDidDismiss(_:)), name: AppIDsViewController.didDismissNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(MyAppsViewController.handleLanguageChangedNotification(_:)), name: MyAppsLang.didChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(MyAppsViewController.handleLanguageChangedNotification(_:)), name: MyAppsLang.settingsChangedNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(MyAppsViewController.handleUserDefaultsChanged(_:)), name: UserDefaults.didChangeNotification, object: nil)
    }
    
    deinit {
        minimuxerStatusCheckTask?.cancel()
        minimuxerStatusCheckTask = nil
        NotificationCenter.default.removeObserver(self)
    }
    
    override func viewDidLoad()
    {
        super.viewDidLoad()
        
        // Khởi tạo sẵn mảng leftBarButtonItems để hook của SideStoreHooks.m (LiveContainer) không bao giờ gặp nil khi chèn nút escape
        if self.navigationItem.leftBarButtonItems == nil {
            self.navigationItem.leftBarButtonItems = []
        }
        
        // Cố định toàn bộ màn hình ở giao diện Sáng (Light Mode) để không bao giờ bị chuyển sang nền đen
        self.overrideUserInterfaceStyle = .light
        self.view.overrideUserInterfaceStyle = .light
        self.collectionView.overrideUserInterfaceStyle = .light
        
        // Ẩn hoàn toàn thanh điều hướng trắng ở trên cùng để đồng bộ với Tab Cài đặt
        self.title = nil
        self.navigationItem.title = nil
        self.navigationController?.delegate = self
        self.navigationController?.setNavigationBarHidden(true, animated: false)
        #if !os(tvOS)
        self.navigationItem.largeTitleDisplayMode = .never
        self.navigationController?.interactivePopGestureRecognizer?.delegate = self
        self.navigationController?.interactivePopGestureRecognizer?.isEnabled = true
        #endif
        
        // Cho phép can thiệp các callback từ FetchedResultsController.
        self.updatesDataSource.fetchedResultsController.delegate = self
        self.activeAppsDataSource.fetchedResultsController.delegate = self
        self.inactiveAppsDataSource.fetchedResultsController.delegate = self
        
        self.collectionView.dataSource = self.dataSource
        self.collectionView.prefetchDataSource = self.dataSource
        self.dataSource.contentView = self.collectionView
        #if !os(tvOS)
        self.collectionView.dragDelegate = self
        self.collectionView.dropDelegate = self
        self.collectionView.dragInteractionEnabled = false
        #endif
                
        self.prototypeUpdateCell = UpdateCollectionViewCell.instantiate(with: UpdateCollectionViewCell.nib)
        self.prototypeUpdateCell.contentView.translatesAutoresizingMaskIntoConstraints = false
        self.prototypeUpdateCell.overrideUserInterfaceStyle = .light
        
        self.collectionView.register(UpdateCollectionViewCell.nib, forCellWithReuseIdentifier: "UpdateCell")
        self.collectionView.register(UpdatesCollectionHeaderView.self, forSupplementaryViewOfKind: UICollectionView.elementKindSectionHeader, withReuseIdentifier: "UpdatesHeader")
        self.collectionView.register(InstalledAppsCollectionHeaderView.self, forSupplementaryViewOfKind: UICollectionView.elementKindSectionHeader, withReuseIdentifier: "ActiveAppsHeader")
        self.collectionView.register(InstalledAppsCollectionHeaderView.self, forSupplementaryViewOfKind: UICollectionView.elementKindSectionHeader, withReuseIdentifier: "InactiveAppsHeader")
        
        #if !os(tvOS)
        let refreshControl = UIRefreshControl()
        refreshControl.tintColor = CSSTheme.blue
        refreshControl.addTarget(self, action: #selector(MyAppsViewController.checkForUpdates(_:)), for: .primaryActionTriggered)
        self.collectionView.refreshControl = refreshControl
        #endif
        
        #if !os(tvOS)
        self.sideloadingProgressView = UIProgressView(progressViewStyle: .bar)
        #else
        self.sideloadingProgressView = UIProgressView(progressViewStyle: .default)
        #endif
        self.sideloadingProgressView.translatesAutoresizingMaskIntoConstraints = false
        self.sideloadingProgressView.progressTintColor = CSSTheme.green
        self.sideloadingProgressView.trackTintColor = UIColor.white.withAlphaComponent(0.25)
        self.sideloadingProgressView.progress = 0
        self.sideloadingProgressView.isHidden = true
        
        // ✨ KÍCH HOẠT GIAO DIỆN WEB CSS & ĐA NGÔN NGỮ (VI / EN / ZH) ✨
        self.applySmartWebCSSTheme()
        
        #if !os(tvOS)
        self.registerForPreviewing(with: self, sourceView: self.collectionView)
        #endif
        
        NotificationCenter.default.addObserver(self, selector: #selector(MyAppsViewController.didChangeAppIcon(_:)), name: UIApplication.didChangeAppIconNotification, object: nil)
        
        Task { @MainActor [weak self] in
            guard let self = self else { return }
            let team = try? await AuthManager.shared.getAuthenticatedTeam()
            if self.activeTeam != team
            {
                self.activeTeam = team
                self.collectionView.collectionViewLayout.invalidateLayout()
                self.collectionView.reloadData()
            }
        }
    }
    
    override func viewWillAppear(_ animated: Bool)
    {
        super.viewWillAppear(animated)
        self.navigationController?.setNavigationBarHidden(true, animated: animated)
        
        // Kiểm tra và đồng bộ lại ngôn ngữ ngay lập tức nếu người dùng vừa đổi ở Tab Cài đặt
        if self.lastAppliedLanguage != MyAppsLang.current {
            self.refreshLocalizedUI()
        } else {
            self.localizeAllTabBarItems()
            self.updateHeroLocalizedTexts()
        }
        
        // Chỉ bật luồng lắng nghe chấm trạng thái khi mở tab Ứng dụng
        self.startMinimuxerStatusMonitoring()
    }
    
    override func viewIsAppearing(_ animated: Bool)
    {
        super.viewIsAppearing(animated)
        
        self.navigationController?.setNavigationBarHidden(true, animated: false)
        
        // Chỉ kiểm tra lại Team nếu chưa có hoặc đã qua thời gian cooldown 15 phút
        let shouldVerifyTeam: Bool = {
            guard self.activeTeam != nil else { return true }
            guard let lastFetch = self.lastAppIDsFetchDate else { return true }
            return Date().timeIntervalSince(lastFetch) >= self.appIDsFetchCooldown
        }()
        
        if shouldVerifyTeam
        {
            Task { @MainActor [weak self] in
                guard let self = self else { return }
                let team = try? await AuthManager.shared.getAuthenticatedTeam()
                if self.activeTeam != team
                {
                    self.activeTeam = team
                    self.collectionView.collectionViewLayout.invalidateLayout()
                    self.collectionView.reloadData()
                }
            }
        }
        
        self.collectionView.collectionViewLayout.invalidateLayout()
        self.collectionView.reloadData()
        
        self.update()
        
        // Đồng bộ danh sách App ID với máy chủ Apple (tự động giới hạn 15 phút/lần khi chuyển tab)
        self.fetchAppIDs(force: false)
        
        self.previousInactiveAppsCount = self.inactiveAppsDataSource.itemCount
    }
    
    override func viewDidLayoutSubviews()
    {
        super.viewDidLayoutSubviews()
        if let heroContainer = self.heroContainerView {
            heroContainer.frame = CGRect(x: 0, y: -self.heroTopSpace, width: self.collectionView.bounds.width, height: self.heroTopSpace)
        }
        if let heroCard = self.heroCardView {
            self.heroGradientLayer?.frame = heroCard.bounds
        }
    }
    
    override func viewDidAppear(_ animated: Bool)
    {
        super.viewDidAppear(animated)
        
        _viewDidAppear = true

        if let pendingURL = self.pendingImportURL {
            self.pendingImportURL = nil
            self.presentImportDialog(for: pendingURL)
        }
    }
    
    override func viewWillDisappear(_ animated: Bool)
    {
        super.viewWillDisappear(animated)
        
        // Hủy ngay luồng kiểm tra chấm trạng thái khi rời khỏi tab Ứng dụng để tránh chạy ngầm vô tận
        self.stopMinimuxerStatusMonitoring()
    }
    
    private func startMinimuxerStatusMonitoring()
    {
        guard minimuxerStatusCheckTask == nil else { return }
        
        minimuxerStatusCheckTask = Task { [weak self] in
            let status = await isMinimuxerReady()
            guard !Task.isCancelled else { return }
            self?.updateStatusDot(isReady: status.isSuccess)
            
            // Lắng nghe trạng thái minimuxer theo thời gian thực khi đang ở tab Ứng dụng
            for await result in minimuxerStatusPublisher.values {
                guard !Task.isCancelled, let self = self else { break }
                self.updateStatusDot(isReady: result.isSuccess)
            }
        }
    }
    
    private func stopMinimuxerStatusMonitoring()
    {
        minimuxerStatusCheckTask?.cancel()
        minimuxerStatusCheckTask = nil
    }
    
    private func updateStatusDot(isReady: Bool)
    {
        DispatchQueue.main.async { [weak self] in
            guard let self = self, let dot = self.statusDotView else { return }
            
            let targetColor: UIColor = isReady ? CSSTheme.green : CSSTheme.magenta
            
            if dot.alpha == 0.0 {
                dot.backgroundColor = targetColor
                UIView.animate(withDuration: 0.35, delay: 0.1, usingSpringWithDamping: 0.6, initialSpringVelocity: 0.8, options: [], animations: {
                    dot.transform = .identity
                    dot.alpha = 1.0
                }, completion: nil)
            } else if dot.backgroundColor != targetColor {
                UIView.animate(withDuration: 0.25, delay: 0.0, options: [.beginFromCurrentState, .curveEaseInOut]) {
                    dot.backgroundColor = targetColor
                    dot.transform = CGAffineTransform(scaleX: 1.3, y: 1.3)
                } completion: { _ in
                    UIView.animate(withDuration: 0.15, delay: 0.0, options: .curveEaseInOut) {
                        dot.transform = .identity
                    }
                }
            }
        }
    }
    
    override func prepare(for segue: UIStoryboardSegue, sender: Any?)
    {
        let controller = segue.destination
        controller.title = nil
        controller.navigationItem.title = nil
        #if !os(tvOS)
        controller.navigationItem.largeTitleDisplayMode = .never
        #endif
        
        guard let identifier = segue.identifier else { return }
        
        switch identifier
        {
        case "showApp", "showUpdate":
            guard let cell = sender as? UICollectionViewCell, let indexPath = self.collectionView.indexPath(for: cell) else { return }
            
            let installedApp = self.dataSource.item(at: indexPath)
            
            let appViewController = segue.destination as! AppViewController
            appViewController.app = installedApp.storeApp
            
        case "showAppIDs":
            let navigationController = segue.destination as? UINavigationController
            let appIDsViewController = navigationController?.viewControllers.first as? AppIDsViewController
            appIDsViewController?.activeTeam = self.activeTeam ?? self.resolveCurrentManagedTeam()?.altTeam
            
        default: break
        }
    }
    
    override func shouldPerformSegue(withIdentifier identifier: String, sender: Any?) -> Bool
    {
        guard identifier == "showApp" else { return true }
        
        guard let cell = sender as? UICollectionViewCell, let indexPath = self.collectionView.indexPath(for: cell) else { return true }
        
        let installedApp = self.dataSource.item(at: indexPath)
        return !installedApp.isSideloaded
    }
    
    @IBAction func unwindToMyAppsViewController(_ segue: UIStoryboardSegue)
    {
    }
}

// MARK: - 🧭 QUẢN LÝ ẨN THANH ĐIỀU HƯỚNG & NÚT QUAY LẠI NHỎ CỐ ĐỊNH Ở MỤC CON
extension MyAppsViewController: UINavigationControllerDelegate, UIGestureRecognizerDelegate {
    func navigationController(_ navigationController: UINavigationController, willShow viewController: UIViewController, animated: Bool) {
        navigationController.setNavigationBarHidden(true, animated: false)
        viewController.title = nil
        viewController.navigationItem.title = nil
        #if !os(tvOS)
        viewController.navigationItem.largeTitleDisplayMode = .never
        #endif
        
        let isRoot = (viewController === navigationController.viewControllers.first)
        // Nếu là màn hình Bác Sĩ Hệ Thống (đã có nút ✕ trên Hero Card riêng) thì không cần đè nút < lên góc trái Hero Card
        let isDiagnosticScreen = (viewController is SystemDiagnosticViewController)
        updateFloatingBackButton(in: navigationController, show: !isRoot && !isDiagnosticScreen)
    }
    
    private func updateFloatingBackButton(in nav: UINavigationController, show: Bool) {
        if self.floatingBackButton == nil {
            let btn = UIButton(type: .system)
            btn.translatesAutoresizingMaskIntoConstraints = false
            
            let config = UIImage.SymbolConfiguration(pointSize: 15, weight: .bold)
            btn.setImage(UIImage(systemName: "chevron.left", withConfiguration: config), for: .normal)
            btn.tintColor = CSSTheme.blue
            btn.backgroundColor = CSSTheme.white.withAlphaComponent(0.92)
            
            btn.layer.cornerRadius = 17
            btn.layer.borderWidth = 1.0
            btn.layer.borderColor = CSSTheme.border.cgColor
            btn.layer.shadowColor = UIColor.black.cgColor
            btn.layer.shadowOffset = CGSize(width: 0, height: 2)
            btn.layer.shadowRadius = 6
            btn.layer.shadowOpacity = 0.15
            
            btn.addTarget(self, action: #selector(handleFloatingBackTap), for: .touchUpInside)
            nav.view.addSubview(btn)
            
            NSLayoutConstraint.activate([
                btn.leadingAnchor.constraint(equalTo: nav.view.safeAreaLayoutGuide.leadingAnchor, constant: 16),
                btn.topAnchor.constraint(equalTo: nav.view.safeAreaLayoutGuide.topAnchor, constant: 6),
                btn.widthAnchor.constraint(equalToConstant: 34),
                btn.heightAnchor.constraint(equalToConstant: 34)
            ])
            
            self.floatingBackButton = btn
        }
        
        guard let btn = self.floatingBackButton else { return }
        nav.view.bringSubviewToFront(btn)
        
        UIView.animate(withDuration: 0.2) {
            btn.alpha = show ? 1.0 : 0.0
            btn.isHidden = !show
        }
    }
    
    @objc private func handleFloatingBackTap() {
        self.navigationController?.popViewController(animated: true)
    }
    
    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        #if !os(tvOS)
        if gestureRecognizer === self.navigationController?.interactivePopGestureRecognizer {
            return (self.navigationController?.viewControllers.count ?? 0) > 1
        }
        #endif
        return true
    }
}

// MARK: - ✨ HỆ THỐNG RENDER CSS THÔNG MINH & ĐA NGÔN NGỮ TOÀN DIỆN (ĐỒNG BỘ VỚI TAB CÀI ĐẶT)
private extension MyAppsViewController {
    
    func applySmartWebCSSTheme() {
        // 1. Nền Gradient cố định toàn màn hình
        let bgView = MyAppsGradientBackgroundView(frame: UIScreen.main.bounds)
        bgView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        self.collectionView.backgroundView = bgView
        self.collectionView.backgroundColor = .clear
        
        // 2. Dành không gian phía trên cho khối .hero Banner và dưới đáy cho TabBar
        self.collectionView.contentInset.top = self.heroTopSpace
        self.collectionView.contentInset.bottom = 40
        
        // 3. Khởi tạo khối .hero Banner kèm App Icon, nút "+ IPA", nút Ngôn ngữ, nút LiveContainer & nút Bác Sĩ Hệ Thống
        setupCSSHeroBanner()
        
        // 4. Đồng bộ màu Badge & ngôn ngữ trên toàn bộ TabBar
        #if !os(tvOS)
        if let tabAppearance = self.tabBarController?.tabBar.standardAppearance {
            tabAppearance.stackedLayoutAppearance.normal.badgeBackgroundColor = CSSTheme.blue
            self.navigationController?.tabBarItem.scrollEdgeAppearance = tabAppearance
        }
        #endif
        self.localizeAllTabBarItems()
    }
    
    func localizeAllTabBarItems() {
        self.navigationController?.tabBarItem.title = L("Ứng dụng", "My Apps", "我的应用")
        guard let items = self.tabBarController?.tabBar.items else { return }
        let titles: [String] = [
            L("Bảng tin", "News", "资讯"),
            L("Nguồn", "Sources", "软件源"),
            L("Ứng dụng", "My Apps", "我的应用"),
            L("Tìm kiếm", "Browse", "浏览"),
            L("Cài đặt", "Settings", "设置")
        ]
        for (idx, item) in items.enumerated() where idx < titles.count {
            item.title = titles[idx]
        }
    }
    
    func updateHeroLocalizedTexts() {
        self.heroTitleLabel?.text = L("Ứng dụng của tôi", "My Apps", "我的应用")
        self.heroSubLabel?.text = L(
            "Quản lý, cài đặt tệp .ipa & gia hạn ứng dụng dễ dàng",
            "Manage, sideload .ipa files & refresh apps effortlessly",
            "轻松管理、安装 .ipa 文件并续期应用"
        )
        self.heroDoctorButton?.setTitle(
            L(
                "  Bác Sĩ Hệ Thống • Khám lỗi VPN, Pairing & Chứng chỉ  ",
                "  System Doctor • Check VPN, Pairing & Certificates  ",
                "  系统医生 • 诊断 VPN、配对文件与证书状态  "
            ),
            for: .normal
        )
        self.heroLanguageButton?.setTitle(MyAppsLang.current.flagTitle, for: .normal)
        self.heroLiveContainerButton?.accessibilityLabel = L("Chuyển qua LiveContainer", "Switch to LiveContainer", "切换到 LiveContainer")
    }
    
    func refreshLocalizedUI() {
        self.lastAppliedLanguage = MyAppsLang.current
        self.cachedUpdateSizes.removeAll()
        self.localizeAllTabBarItems()
        self.updateHeroLocalizedTexts()
        
        guard self.isViewLoaded else { return }
        self.collectionView.collectionViewLayout.invalidateLayout()
        self.collectionView.reloadData()
    }
    
    @objc func handleLanguageChangedNotification(_ notification: Notification) {
        DispatchQueue.main.async { [weak self] in
            self?.refreshLocalizedUI()
        }
    }
    
    @objc func handleUserDefaultsChanged(_ notification: Notification) {
        let currentLang = MyAppsLang.current
        if self.lastAppliedLanguage != currentLang {
            DispatchQueue.main.async { [weak self] in
                guard let self = self, self.lastAppliedLanguage != MyAppsLang.current else { return }
                self.refreshLocalizedUI()
            }
        }
    }
    
    @objc func handleLanguageButtonTap(_ sender: UIButton) {
        animateButtonBounce(sender)
        let alert = UIAlertController(
            title: L("🌐 Chọn ngôn ngữ / Language / 语言", "🌐 Select Language / Chọn ngôn ngữ / 语言", "🌐 选择语言 / Select Language / Chọn ngôn ngữ"),
            message: L("Ngôn ngữ sẽ được áp dụng đồng bộ trên toàn bộ ứng dụng.", "Language will be synchronized across the entire app.", "语言设置将同步应用到整个软件。"),
            preferredStyle: .actionSheet
        )
        
        for lang in MyAppsLang.allCases {
            let isCurrent = (lang == MyAppsLang.current)
            let title = isCurrent ? "✓ \(lang.displayName)" : lang.displayName
            let action = UIAlertAction(title: title, style: .default) { [weak self] _ in
                MyAppsLang.current = lang
                self?.refreshLocalizedUI()
            }
            alert.addAction(action)
        }
        
        alert.addAction(UIAlertAction(title: L("Đóng", "Cancel", "取消"), style: .cancel, handler: nil))
        
        if let popover = alert.popoverPresentationController {
            popover.sourceView = sender
            popover.sourceRect = sender.bounds
        }
        
        self.present(alert, animated: true)
    }
    
    func setupCSSHeroBanner() {
        let headerContainer = UIView(frame: CGRect(x: 0, y: -self.heroTopSpace, width: self.collectionView.bounds.width, height: self.heroTopSpace))
        headerContainer.backgroundColor = .clear
        headerContainer.autoresizingMask = [.flexibleWidth]
        headerContainer.overrideUserInterfaceStyle = .light
        self.heroContainerView = headerContainer
        
        let heroCard = UIView()
        heroCard.translatesAutoresizingMaskIntoConstraints = false
        heroCard.layer.cornerRadius = CSSTheme.cornerRadius
        heroCard.layer.masksToBounds = false
        heroCard.layer.shadowColor = CSSTheme.blue.cgColor
        heroCard.layer.shadowOffset = CGSize(width: 0, height: 6)
        heroCard.layer.shadowRadius = 16
        heroCard.layer.shadowOpacity = 0.25
        self.heroCardView = heroCard
        
        let gradient = CAGradientLayer()
        gradient.colors = [CSSTheme.heroStart, CSSTheme.heroEnd]
        gradient.startPoint = CGPoint(x: 0, y: 0)
        gradient.endPoint = CGPoint(x: 1, y: 1)
        gradient.cornerRadius = CSSTheme.cornerRadius
        gradient.borderWidth = 1.1
        gradient.borderColor = UIColor.white.withAlphaComponent(0.32).cgColor
        heroCard.layer.insertSublayer(gradient, at: 0)
        self.heroGradientLayer = gradient
        
        // Biểu tượng App Icon + Tiêu đề chính + Chấm trạng thái Minimuxer (Đồng bộ với SettingsViewController)
        let titleStack = UIStackView()
        titleStack.translatesAutoresizingMaskIntoConstraints = false
        titleStack.axis = .horizontal
        titleStack.alignment = .center
        titleStack.spacing = 6
        
        let appIconView = UIImageView(image: UIImage(named: "AppIcon60x60") ?? UIImage(systemName: "square.stack.3d.up.fill"))
        appIconView.tintColor = CSSTheme.white
        appIconView.contentMode = .scaleAspectFill
        appIconView.layer.cornerRadius = 7
        appIconView.layer.masksToBounds = true
        appIconView.layer.borderWidth = 1.0
        appIconView.layer.borderColor = UIColor.white.withAlphaComponent(0.6).cgColor
        appIconView.translatesAutoresizingMaskIntoConstraints = false
        
        let titleLabel = UILabel()
        titleLabel.font = UIFont.systemFont(ofSize: 18.5, weight: .heavy)
        titleLabel.textColor = CSSTheme.white
        titleLabel.adjustsFontSizeToFitWidth = true
        titleLabel.minimumScaleFactor = 0.7
        titleLabel.layer.shadowColor = UIColor.black.cgColor
        titleLabel.layer.shadowOffset = CGSize(width: 1, height: 2)
        titleLabel.layer.shadowRadius = 4
        titleLabel.layer.shadowOpacity = 0.35
        self.heroTitleLabel = titleLabel
        
        let dot = UIView()
        dot.translatesAutoresizingMaskIntoConstraints = false
        dot.layer.cornerRadius = 4.5
        dot.backgroundColor = CSSTheme.green
        dot.layer.borderWidth = 1.5
        dot.layer.borderColor = CSSTheme.white.cgColor
        dot.transform = CGAffineTransform(scaleX: 0.01, y: 0.01)
        dot.alpha = 0.0
        self.statusDotView = dot
        
        NSLayoutConstraint.activate([
            appIconView.widthAnchor.constraint(equalToConstant: 23),
            appIconView.heightAnchor.constraint(equalToConstant: 23),
            dot.widthAnchor.constraint(equalToConstant: 9),
            dot.heightAnchor.constraint(equalToConstant: 9)
        ])
        
        titleStack.addArrangedSubview(appIconView)
        titleStack.addArrangedSubview(titleLabel)
        titleStack.addArrangedSubview(dot)
        
        // Phụ đề hướng dẫn
        let subLabel = UILabel()
        subLabel.translatesAutoresizingMaskIntoConstraints = false
        subLabel.font = UIFont.systemFont(ofSize: 12.2, weight: .medium)
        subLabel.textColor = CSSTheme.white.withAlphaComponent(0.95)
        subLabel.textAlignment = .center
        subLabel.numberOfLines = 1
        subLabel.adjustsFontSizeToFitWidth = true
        self.heroSubLabel = subLabel
        
        // Nút "+ IPA" bên trái Hero Card
        let addBtn = UIButton(type: .system)
        addBtn.translatesAutoresizingMaskIntoConstraints = false
        let plusConfig = UIImage.SymbolConfiguration(pointSize: 11.5, weight: .bold)
        addBtn.setImage(UIImage(systemName: "plus.circle.fill", withConfiguration: plusConfig), for: .normal)
        addBtn.setTitle(" IPA", for: .normal)
        addBtn.titleLabel?.font = UIFont.systemFont(ofSize: 11.5, weight: .bold)
        addBtn.tintColor = CSSTheme.blue
        addBtn.setTitleColor(CSSTheme.blue, for: .normal)
        addBtn.backgroundColor = CSSTheme.white
        addBtn.layer.cornerRadius = 14
        addBtn.contentEdgeInsets = UIEdgeInsets(top: 5, left: 9, bottom: 5, right: 10)
        addBtn.layer.shadowColor = UIColor.black.cgColor
        addBtn.layer.shadowOffset = CGSize(width: 0, height: 2)
        addBtn.layer.shadowRadius = 4
        addBtn.layer.shadowOpacity = 0.18
        addBtn.addTarget(self, action: #selector(handleHeroSideloadButtonTap(_:)), for: .touchUpInside)
        self.heroSideloadButton = addBtn
        
        let spinner = UIActivityIndicatorView(style: .medium)
        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.color = CSSTheme.blue
        spinner.hidesWhenStopped = true
        addBtn.addSubview(spinner)
        self.heroSideloadSpinner = spinner
        
        // Nút chuyển nhanh 3 Ngôn ngữ (VI / EN / ZH) đồng bộ với Tab Cài đặt
        let langBtn = UIButton(type: .system)
        langBtn.translatesAutoresizingMaskIntoConstraints = false
        langBtn.setTitle(MyAppsLang.current.flagTitle, for: .normal)
        langBtn.setTitleColor(CSSTheme.white, for: .normal)
        langBtn.titleLabel?.font = UIFont.systemFont(ofSize: 11.0, weight: .bold)
        langBtn.backgroundColor = UIColor.white.withAlphaComponent(0.22)
        langBtn.layer.cornerRadius = 14
        langBtn.layer.borderWidth = 1.0
        langBtn.layer.borderColor = UIColor.white.withAlphaComponent(0.55).cgColor
        langBtn.contentEdgeInsets = UIEdgeInsets(top: 4, left: 7, bottom: 4, right: 7)
        langBtn.addTarget(self, action: #selector(handleLanguageButtonTap(_:)), for: .touchUpInside)
        self.heroLanguageButton = langBtn
        
        // Nút Icon LiveContainer nằm gọn ở góc phải Hero Card
        let lcBtn = UIButton(type: .system)
        lcBtn.translatesAutoresizingMaskIntoConstraints = false
        let lcIconConfig = UIImage.SymbolConfiguration(pointSize: 13, weight: .bold)
        let lcIcon = UIImage(systemName: "escape", withConfiguration: lcIconConfig)
            ?? UIImage(systemName: "arrow.up.forward.app.fill", withConfiguration: lcIconConfig)
        lcBtn.setImage(lcIcon, for: .normal)
        lcBtn.setTitle(nil, for: .normal)
        lcBtn.tintColor = CSSTheme.white
        lcBtn.backgroundColor = CSSTheme.white.withAlphaComponent(0.24)
        lcBtn.layer.cornerRadius = 14
        lcBtn.layer.borderWidth = 1.0
        lcBtn.layer.borderColor = UIColor.white.withAlphaComponent(0.55).cgColor
        lcBtn.layer.shadowColor = UIColor.black.cgColor
        lcBtn.layer.shadowOffset = CGSize(width: 0, height: 2)
        lcBtn.layer.shadowRadius = 4
        lcBtn.layer.shadowOpacity = 0.12
        lcBtn.addTarget(self, action: #selector(handleHeroLiveContainerTap(_:)), for: .touchUpInside)
        self.heroLiveContainerButton = lcBtn
        
        // 🩺 Nút Pill "Bác Sĩ Hệ Thống" cân đối ngay dưới phụ đề trong Hero Card
        let doctorBtn = UIButton(type: .system)
        doctorBtn.translatesAutoresizingMaskIntoConstraints = false
        let docIconCfg = UIImage.SymbolConfiguration(pointSize: 12, weight: .bold)
        doctorBtn.setImage(UIImage(systemName: "stethoscope", withConfiguration: docIconCfg), for: .normal)
        doctorBtn.titleLabel?.font = UIFont.systemFont(ofSize: 11.5, weight: .bold)
        doctorBtn.titleLabel?.adjustsFontSizeToFitWidth = true
        doctorBtn.titleLabel?.minimumScaleFactor = 0.8
        doctorBtn.tintColor = CSSTheme.white
        doctorBtn.setTitleColor(CSSTheme.white, for: .normal)
        doctorBtn.backgroundColor = CSSTheme.white.withAlphaComponent(0.20)
        doctorBtn.layer.cornerRadius = 13.5
        doctorBtn.layer.borderWidth = 1.0
        doctorBtn.layer.borderColor = UIColor.white.withAlphaComponent(0.48).cgColor
        doctorBtn.contentEdgeInsets = UIEdgeInsets(top: 5, left: 10, bottom: 5, right: 10)
        doctorBtn.addTarget(self, action: #selector(openSystemDiagnostic(_:)), for: .touchUpInside)
        self.heroDoctorButton = doctorBtn
        
        // Gắn thanh tiến trình cài đặt vào cạnh dưới Hero Card
        self.sideloadingProgressView.layer.cornerRadius = 2
        self.sideloadingProgressView.clipsToBounds = true
        
        heroCard.addSubview(titleStack)
        heroCard.addSubview(subLabel)
        heroCard.addSubview(addBtn)
        heroCard.addSubview(langBtn)
        heroCard.addSubview(lcBtn)
        heroCard.addSubview(doctorBtn)
        heroCard.addSubview(self.sideloadingProgressView)
        headerContainer.addSubview(heroCard)
        self.collectionView.addSubview(headerContainer)
        
        // Cập nhật nội dung ngôn ngữ ban đầu
        self.updateHeroLocalizedTexts()
        
        NSLayoutConstraint.activate([
            heroCard.leadingAnchor.constraint(equalTo: headerContainer.leadingAnchor, constant: 16),
            heroCard.trailingAnchor.constraint(equalTo: headerContainer.trailingAnchor, constant: -16),
            heroCard.topAnchor.constraint(equalTo: headerContainer.topAnchor, constant: 4),
            heroCard.bottomAnchor.constraint(equalTo: headerContainer.bottomAnchor, constant: -6),
            
            addBtn.leadingAnchor.constraint(equalTo: heroCard.leadingAnchor, constant: 10),
            addBtn.topAnchor.constraint(equalTo: heroCard.topAnchor, constant: 11),
            addBtn.heightAnchor.constraint(equalToConstant: 28),
            
            spinner.centerXAnchor.constraint(equalTo: addBtn.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: addBtn.centerYAnchor),
            
            lcBtn.trailingAnchor.constraint(equalTo: heroCard.trailingAnchor, constant: -10),
            lcBtn.centerYAnchor.constraint(equalTo: addBtn.centerYAnchor),
            lcBtn.widthAnchor.constraint(equalToConstant: 30),
            lcBtn.heightAnchor.constraint(equalToConstant: 28),
            
            langBtn.trailingAnchor.constraint(equalTo: lcBtn.leadingAnchor, constant: -6),
            langBtn.centerYAnchor.constraint(equalTo: addBtn.centerYAnchor),
            langBtn.heightAnchor.constraint(equalToConstant: 28),
            
            titleStack.centerXAnchor.constraint(equalTo: heroCard.centerXAnchor),
            titleStack.centerYAnchor.constraint(equalTo: addBtn.centerYAnchor),
            titleStack.leadingAnchor.constraint(greaterThanOrEqualTo: addBtn.trailingAnchor, constant: 6),
            titleStack.trailingAnchor.constraint(lessThanOrEqualTo: langBtn.leadingAnchor, constant: -6),
            
            subLabel.topAnchor.constraint(equalTo: addBtn.bottomAnchor, constant: 8),
            subLabel.leadingAnchor.constraint(equalTo: heroCard.leadingAnchor, constant: 12),
            subLabel.trailingAnchor.constraint(equalTo: heroCard.trailingAnchor, constant: -12),
            
            doctorBtn.topAnchor.constraint(equalTo: subLabel.bottomAnchor, constant: 8),
            doctorBtn.centerXAnchor.constraint(equalTo: heroCard.centerXAnchor),
            doctorBtn.leadingAnchor.constraint(greaterThanOrEqualTo: heroCard.leadingAnchor, constant: 12),
            doctorBtn.trailingAnchor.constraint(lessThanOrEqualTo: heroCard.trailingAnchor, constant: -12),
            doctorBtn.heightAnchor.constraint(equalToConstant: 27),
            
            self.sideloadingProgressView.leadingAnchor.constraint(equalTo: heroCard.leadingAnchor, constant: 12),
            self.sideloadingProgressView.trailingAnchor.constraint(equalTo: heroCard.trailingAnchor, constant: -12),
            self.sideloadingProgressView.bottomAnchor.constraint(equalTo: heroCard.bottomAnchor, constant: -3),
            self.sideloadingProgressView.heightAnchor.constraint(equalToConstant: 3)
        ])
        
        heroCard.alpha = 0
        heroCard.transform = CGAffineTransform(translationX: 0, y: -10)
        UIView.animate(withDuration: 0.5, delay: 0.05, usingSpringWithDamping: 0.85, initialSpringVelocity: 0.5, options: .curveEaseOut) {
            heroCard.alpha = 1
            heroCard.transform = .identity
        }
    }
    
    func setSideloadingActivity(_ isIndicating: Bool) {
        self.navigationItem.leftBarButtonItem?.isIndicatingActivity = isIndicating
        guard let btn = self.heroSideloadButton, let spinner = self.heroSideloadSpinner else { return }
        if isIndicating {
            btn.setTitle("         ", for: .normal)
            btn.setImage(nil, for: .normal)
            spinner.startAnimating()
            btn.isUserInteractionEnabled = false
        } else {
            spinner.stopAnimating()
            let plusConfig = UIImage.SymbolConfiguration(pointSize: 11.5, weight: .bold)
            btn.setImage(UIImage(systemName: "plus.circle.fill", withConfiguration: plusConfig), for: .normal)
            btn.setTitle(" IPA", for: .normal)
            btn.isUserInteractionEnabled = true
        }
    }
    
    @objc func handleHeroSideloadButtonTap(_ sender: UIButton) {
        animateButtonBounce(sender)
        let barButton = self.navigationItem.leftBarButtonItem ?? UIBarButtonItem()
        self.sideloadApp(barButton)
    }
    
    @objc func openSystemDiagnostic(_ sender: UIButton) {
        animateButtonBounce(sender)
        let diagnosticVC = SystemDiagnosticViewController()
        if let nav = self.navigationController {
            nav.pushViewController(diagnosticVC, animated: true)
        } else {
            let nav = UINavigationController(rootViewController: diagnosticVC)
            nav.modalPresentationStyle = .pageSheet
            self.present(nav, animated: true)
        }
    }
    
    // Kích hoạt chuyển sang LiveContainer tương thích 100% với SideStoreHooks.m mà không gây lỗi khi build IPA độc lập
    @objc func handleHeroLiveContainerTap(_ sender: UIButton) {
        animateButtonBounce(sender)
        
        // Ưu tiên 1: Gọi trực tiếp selector `escapeButtonTapped:` được SideStoreHooks.m gắn vào MyAppsViewController lúc runtime
        let escapeSelector = NSSelectorFromString("escapeButtonTapped:")
        if self.responds(to: escapeSelector) {
            _ = self.perform(escapeSelector, with: sender)
            return
        }
        
        // Ưu tiên 2: Nếu button escape đã được SideStoreHooks.m thêm vào navigationItem.leftBarButtonItems, kích hoạt action của nó
        if let leftItems = self.navigationItem.leftBarButtonItems {
            for item in leftItems where item.action == escapeSelector {
                if let target = item.target as? NSObject, target.responds(to: escapeSelector) {
                    _ = target.perform(escapeSelector, with: item)
                    return
                }
            }
        }
        
        // Ưu tiên 3: Gọi trực tiếp `[LCSharedUtils launchToGuestAppWithClassicMode:0]` thông qua Objective-C Runtime
        if let lcSharedUtilsClass = NSClassFromString("LCSharedUtils") as? NSObject.Type {
            let launchSelector = NSSelectorFromString("launchToGuestAppWithClassicMode:")
            if lcSharedUtilsClass.responds(to: launchSelector) {
                typealias LaunchFunc = @convention(c) (AnyClass, Selector, Int) -> Void
                let imp = lcSharedUtilsClass.method(for: launchSelector)
                let launch = unsafeBitCast(imp, to: LaunchFunc.self)
                launch(lcSharedUtilsClass, launchSelector, 0)
                return
            }
        }
        
        // Ưu tiên 4 (Fallback khi cài SideStore rời): Mở ứng dụng LiveContainer qua URL Scheme
        if let lcURL = URL(string: "livecontainer://") {
            UIApplication.shared.open(lcURL, options: [:]) { [weak self] success in
                if !success, let self = self {
                    ToastView(
                        text: self.L("Không tìm thấy LiveContainer", "LiveContainer Not Found", "未找到 LiveContainer"),
                        detailText: self.L("Bản cài đặt này chưa được gộp hoặc chưa cài đặt LiveContainer.", "This build is not merged with LiveContainer or LiveContainer is not installed.", "当前安装包未集成或未安装 LiveContainer。")
                    ).show(in: self)
                }
            }
        }
    }
    
    func animateButtonBounce(_ sender: UIView) {
        UIView.animate(withDuration: 0.12, animations: {
            sender.transform = CGAffineTransform(scaleX: 0.92, y: 0.92)
        }) { _ in
            UIView.animate(withDuration: 0.3, delay: 0, usingSpringWithDamping: 0.5, initialSpringVelocity: 0.5, options: .curveEaseOut) {
                sender.transform = .identity
            }
        }
    }
    
    // Dịch tự động các chuỗi thời gian hết hạn của nút ứng dụng sang 3 ngôn ngữ (VI / EN / ZH)
    func translateDynamicAppText(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return text }
        
        let staticMap: [String: (vi: String, en: String, zh: String)] = [
            "Expires in": ("Hết hạn sau", "Expires in", "剩余时间"),
            "Hết hạn sau": ("Hết hạn sau", "Expires in", "剩余时间"),
            "剩余时间": ("Hết hạn sau", "Expires in", "剩余时间"),
            
            "Expired": ("Đã hết hạn", "Expired", "已过期"),
            "Đã hết hạn": ("Đã hết hạn", "Expired", "已过期"),
            "已过期": ("Đã hết hạn", "Expired", "已过期"),
            
            "EXPIRED": ("ĐÃ HẾT HẠN", "EXPIRED", "已过期"),
            "ĐÃ HẾT HẠN": ("ĐÃ HẾT HẠN", "EXPIRED", "已过期"),
            
            "Revoked": ("Đã thu hồi", "Revoked", "已撤销"),
            "Đã thu hồi": ("Đã thu hồi", "Revoked", "已撤销"),
            "已撤销": ("Đã thu hồi", "Revoked", "已撤销"),
            
            "REVOKED": ("ĐÃ THU HỒI", "REVOKED", "已撤销"),
            "ĐÃ THU HỒI": ("ĐÃ THU HỒI", "REVOKED", "已撤销"),
            
            "ACTIVATE": ("KÍCH HOẠT", "ACTIVATE", "激活"),
            "KÍCH HOẠT": ("KÍCH HOẠT", "ACTIVATE", "激活"),
            "激活": ("KÍCH HOẠT", "ACTIVATE", "激活"),
            
            "Activate": ("Kích hoạt", "Activate", "激活"),
            "Kích hoạt": ("Kích hoạt", "Activate", "激活"),
            
            "UPDATE": ("CẬP NHẬT", "UPDATE", "更新"),
            "CẬP NHẬT": ("CẬP NHẬT", "UPDATE", "更新"),
            "更新": ("CẬP NHẬT", "UPDATE", "更新"),
            
            "Update": ("Cập nhật", "Update", "更新"),
            "Cập nhật": ("Cập nhật", "Update", "更新"),
            
            "OPEN": ("MỞ", "OPEN", "打开"),
            "MỞ": ("MỞ", "OPEN", "打开"),
            "打开": ("MỞ", "OPEN", "打开"),
            
            "Open": ("Mở", "Open", "打开"),
            "Mở": ("Mở", "Open", "打开"),
            
            "MORE": ("THÊM", "MORE", "更多"),
            "THÊM": ("THÊM", "MORE", "更多"),
            "更多": ("THÊM", "MORE", "更多"),
            
            "More": ("Xem thêm", "More", "展开"),
            "Xem thêm": ("Xem thêm", "More", "展开"),
            "展开": ("Xem thêm", "More", "展开"),
            
            "LESS": ("THU GỌN", "LESS", "收起"),
            "THU GỌN": ("THU GỌN", "LESS", "收起"),
            "收起": ("THU GỌN", "LESS", "收起"),
            
            "Less": ("Thu gọn", "Less", "收起"),
            "Thu gọn": ("Thu gọn", "Less", "收起"),
            
            "View App IDs": ("Xem danh sách App ID", "View App IDs", "查看 App ID 列表"),
            "Xem danh sách App ID": ("Xem danh sách App ID", "View App IDs", "查看 App ID 列表"),
            "查看 App ID 列表": ("Xem danh sách App ID", "View App IDs", "查看 App ID 列表")
        ]
        
        if let mapped = staticMap[trimmed] {
            return L(mapped.vi, mapped.en, mapped.zh)
        }
        
        var result = trimmed
        switch MyAppsLang.current {
        case .vi:
            result = result.replacingOccurrences(of: "DAYS", with: "NGÀY")
            result = result.replacingOccurrences(of: "DAY", with: "NGÀY")
            result = result.replacingOccurrences(of: "days", with: "ngày")
            result = result.replacingOccurrences(of: "day", with: "ngày")
            result = result.replacingOccurrences(of: "HRS", with: "GIỜ")
            result = result.replacingOccurrences(of: "HR", with: "GIỜ")
            result = result.replacingOccurrences(of: "hours", with: "giờ")
            result = result.replacingOccurrences(of: "hour", with: "giờ")
            result = result.replacingOccurrences(of: "MINS", with: "PHÚT")
            result = result.replacingOccurrences(of: "MIN", with: "PHÚT")
            result = result.replacingOccurrences(of: "minutes", with: "phút")
            result = result.replacingOccurrences(of: "minute", with: "phút")
            result = result.replacingOccurrences(of: "天", with: "NGÀY")
            result = result.replacingOccurrences(of: "小时", with: "GIỜ")
            result = result.replacingOccurrences(of: "分钟", with: "PHÚT")
        case .en:
            result = result.replacingOccurrences(of: "NGÀY", with: "DAYS")
            result = result.replacingOccurrences(of: "ngày", with: "days")
            result = result.replacingOccurrences(of: "GIỜ", with: "HRS")
            result = result.replacingOccurrences(of: "giờ", with: "hours")
            result = result.replacingOccurrences(of: "PHÚT", with: "MINS")
            result = result.replacingOccurrences(of: "phút", with: "minutes")
            result = result.replacingOccurrences(of: "天", with: "DAYS")
            result = result.replacingOccurrences(of: "小时", with: "HRS")
            result = result.replacingOccurrences(of: "分钟", with: "MINS")
        case .zh:
            result = result.replacingOccurrences(of: "DAYS", with: "天")
            result = result.replacingOccurrences(of: "DAY", with: "天")
            result = result.replacingOccurrences(of: "days", with: "天")
            result = result.replacingOccurrences(of: "day", with: "天")
            result = result.replacingOccurrences(of: "NGÀY", with: "天")
            result = result.replacingOccurrences(of: "ngày", with: "天")
            result = result.replacingOccurrences(of: "HRS", with: "小时")
            result = result.replacingOccurrences(of: "HR", with: "小时")
            result = result.replacingOccurrences(of: "hours", with: "小时")
            result = result.replacingOccurrences(of: "hour", with: "小时")
            result = result.replacingOccurrences(of: "GIỜ", with: "小时")
            result = result.replacingOccurrences(of: "giờ", with: "小时")
            result = result.replacingOccurrences(of: "MINS", with: "分钟")
            result = result.replacingOccurrences(of: "MIN", with: "分钟")
            result = result.replacingOccurrences(of: "minutes", with: "分钟")
            result = result.replacingOccurrences(of: "minute", with: "分钟")
            result = result.replacingOccurrences(of: "PHÚT", with: "分钟")
            result = result.replacingOccurrences(of: "phút", with: "分钟")
        }
        return result
    }
    
    // Cố định nút chứa số ngày (PillButton) luôn có nền xanh (hoặc đỏ khi hết hạn) và chữ luôn màu trắng
    func stylePillButton(_ pillButton: PillButton) {
        pillButton.overrideUserInterfaceStyle = .light
        
        let titleText = (pillButton.title(for: .normal) ?? "").uppercased()
        let isWarning = titleText.contains("HẾT HẠN")
            || titleText.contains("THU HỒI")
            || titleText.contains("EXPIRED")
            || titleText.contains("REVOKED")
            || titleText.contains("过期")
            || titleText.contains("撤销")
        let bgColor = isWarning ? CSSTheme.red : CSSTheme.blue
        
        pillButton.backgroundColor = bgColor
        pillButton.tintColor = bgColor
        pillButton.layer.backgroundColor = bgColor.cgColor
        pillButton.layer.borderWidth = 0.0
        
        pillButton.setTitleColor(CSSTheme.white, for: .normal)
        pillButton.setTitleColor(CSSTheme.white.withAlphaComponent(0.85), for: .highlighted)
        pillButton.setTitleColor(CSSTheme.white, for: .selected)
        pillButton.setTitleColor(CSSTheme.white.withAlphaComponent(0.75), for: .disabled)
        
        pillButton.titleLabel?.textColor = CSSTheme.white
        pillButton.titleLabel?.font = UIFont.systemFont(ofSize: 13, weight: .bold)
        pillButton.activityIndicatorView.color = CSSTheme.white
        
        for subview in pillButton.subviews {
            if let label = subview as? UILabel {
                label.textColor = CSSTheme.white
            }
        }
    }
    
    // ✨ TRÍCH XUẤT BUNDLE ID THỰC TẾ SAU KHI SIDESTORE ĐÃ KÝ CHỨNG CHỈ & ĐÃ LOẠI BỎ HẬU TỐ TEAM ID CỦA APPLE ✨
    func cleanSignedBundleID(from rawSignedBundleID: String) -> String {
        let trimmed = rawSignedBundleID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return trimmed }
        
        // 1. Ưu tiên kiểm tra và gỡ bỏ chính xác hậu tố Team ID đang đăng nhập (nếu có)
        let currentTeamID = self.activeTeam?.identifier ?? self.resolveCurrentManagedTeam()?.identifier
        if let teamID = currentTeamID, !teamID.isEmpty {
            let suffix = "." + teamID
            if trimmed.lowercased().hasSuffix(suffix.lowercased()) {
                return String(trimmed.dropLast(suffix.count))
            }
        }
        
        // 2. Kiểm tra tất cả các Team đã lưu trong CoreData để loại bỏ hậu tố kể cả khi app được ký bởi tài khoản khác trước đó
        let allTeams = Team.all(in: DatabaseManager.shared.viewContext)
        for team in allTeams {
            let suffix = "." + team.identifier
            if !team.identifier.isEmpty && trimmed.lowercased().hasSuffix(suffix.lowercased()) {
                return String(trimmed.dropLast(suffix.count))
            }
        }
        
        // 3. Fallback thông minh: Nếu thành phần cuối cùng sau dấu chấm là mã Apple Team ID chuẩn (đúng 10 ký tự chữ IN HOA + số, ví dụ .ABC1234567)
        let parts = trimmed.components(separatedBy: ".")
        if parts.count > 2, let lastComponent = parts.last, lastComponent.count == 10 {
            let upperAlphanumeric = CharacterSet.uppercaseLetters.union(.decimalDigits)
            let isUpperAlphanumeric = lastComponent.unicodeScalars.allSatisfy { upperAlphanumeric.contains($0) }
            let hasDigit = lastComponent.unicodeScalars.contains { CharacterSet.decimalDigits.contains($0) }
            if isUpperAlphanumeric && hasDigit {
                return parts.dropLast().joined(separator: ".")
            }
        }
        
        return trimmed
    }
    
    func cleanSignedBundleID(for installedApp: InstalledApp) -> String {
        let signedID = installedApp.resignedBundleIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
        if !signedID.isEmpty {
            return cleanSignedBundleID(from: signedID)
        }
        return cleanSignedBundleID(from: installedApp.bundleIdentifier)
    }
    
    // ✨ HIỂN THỊ BUNDLE ID ĐÃ KÝ (ĐÃ BỎ HẬU TỐ TEAM ID) NGAY DƯỚI TÊN ỨNG DỤNG ĐÃ CÀI (ĐẸP, GỌN & ĐỒNG BỘ CSS THEME) ✨
    func applyAppSubtitleWithBundleID(on banner: AppBannerView, bundleID: String, primarySubtitle: String? = nil) {
        let displayBundleID = cleanSignedBundleID(from: bundleID)
        guard !displayBundleID.isEmpty else { return }
        
        let rawFirstLine: String
        if let primarySubtitle = primarySubtitle {
            rawFirstLine = primarySubtitle.trimmingCharacters(in: .whitespacesAndNewlines)
        } else {
            let existing = (banner.subtitleLabel.text ?? "")
                .components(separatedBy: .newlines)
                .first?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            rawFirstLine = existing
        }
        
        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.lineSpacing = 1.5
        paragraphStyle.lineBreakMode = .byTruncatingMiddle
        
        let attributed = NSMutableAttributedString()
        
        // Nếu dòng 1 (Nhà phát triển / Phiên bản) khác với Bundle ID thì giữ ở dòng trên, dòng dưới là Bundle ID thực tế đã loại bỏ hậu tố Team ID
        if !rawFirstLine.isEmpty && rawFirstLine.caseInsensitiveCompare(displayBundleID) != .orderedSame {
            attributed.append(NSAttributedString(string: rawFirstLine, attributes: [
                .font: UIFont.systemFont(ofSize: 12.0, weight: .medium),
                .foregroundColor: CSSTheme.textSecondary,
                .paragraphStyle: paragraphStyle
            ]))
            attributed.append(NSAttributedString(string: "\n", attributes: [
                .font: UIFont.systemFont(ofSize: 10.0)
            ]))
        }
        
        // Dòng Bundle ID sử dụng font Monospaced sắc nét, màu xanh dương hiện đại đồng bộ với SettingsViewController
        let bundleFont: UIFont
        if #available(iOS 13.0, *) {
            bundleFont = UIFont.monospacedSystemFont(ofSize: 11.0, weight: .semibold)
        } else {
            bundleFont = UIFont.systemFont(ofSize: 11.0, weight: .semibold)
        }
        
        attributed.append(NSAttributedString(string: displayBundleID, attributes: [
            .font: bundleFont,
            .foregroundColor: CSSTheme.blue.withAlphaComponent(0.88),
            .paragraphStyle: paragraphStyle
        ]))
        
        banner.subtitleLabel.numberOfLines = 2
        banner.subtitleLabel.adjustsFontSizeToFitWidth = true
        banner.subtitleLabel.minimumScaleFactor = 0.78
        banner.subtitleLabel.lineBreakMode = .byTruncatingMiddle
        banner.subtitleLabel.attributedText = attributed
    }
    
    // Triệt tiêu hoàn toàn mọi lớp nền tối/blur của hệ thống hoặc của AppBannerView và cố định nền sáng trắng
    func applyWhiteCardAndBlackText(in rootView: UIView, preservingSubtitleLabel: UILabel? = nil) {
        rootView.overrideUserInterfaceStyle = .light
        for subview in rootView.subviews {
            subview.overrideUserInterfaceStyle = .light
            
            // Vô hiệu hóa triệt để UIVisualEffectView (nguyên nhân chính gây ra nền đen khi load icon tối màu hoặc Dark Mode)
            if let effectView = subview as? UIVisualEffectView {
                effectView.effect = nil
                effectView.backgroundColor = .clear
                effectView.contentView.backgroundColor = .clear
                effectView.isHidden = true
                effectView.alpha = 0
                continue
            }
            
            // Nếu là PillButton (khung chứa số ngày / Cập nhật / Kích hoạt): Cố định nền xanh chữ trắng và KHÔNG đệ quy vào bên trong nút
            if let pillButton = subview as? PillButton {
                stylePillButton(pillButton)
                continue
            }
            
            // Nếu là UIButton thông thường (ví dụ nút "Xem thêm / Thu gọn")
            if let button = subview as? UIButton {
                button.tintColor = CSSTheme.blue
                button.setTitleColor(CSSTheme.blue, for: .normal)
                button.setTitleColor(CSSTheme.blue.withAlphaComponent(0.7), for: .highlighted)
                button.setTitleColor(CSSTheme.blue, for: .selected)
                button.titleLabel?.textColor = CSSTheme.blue
                button.titleLabel?.font = UIFont.systemFont(ofSize: 13, weight: .bold)
                continue
            }
            
            // Nếu có view nền phụ bên dưới (không phải nút hay ảnh), ép về trong suốt để lộ nền trắng cố định của thẻ
            if !(subview is UIControl) && !(subview is UIImageView) && !(subview is UILabel) && !(subview is UITextView) && !(subview is UIStackView) {
                if subview.backgroundColor != nil && subview.backgroundColor != .clear && subview.backgroundColor != CSSTheme.white {
                    subview.backgroundColor = .clear
                }
            }
            
            if let label = subview as? UILabel {
                if label !== preservingSubtitleLabel {
                    label.textColor = CSSTheme.textPrimary
                }
            } else if let textView = subview as? UITextView {
                textView.textColor = CSSTheme.textSecondary
                textView.backgroundColor = .clear
            }
            
            applyWhiteCardAndBlackText(in: subview, preservingSubtitleLabel: preservingSubtitleLabel)
        }
    }
    
    // Làm đẹp từng thẻ Ứng dụng: Cố định nền trắng sáng gốc, bo góc mượt, bóng đổ xanh dịu và hiển thị Bundle ID thực tế (đã loại bỏ Team ID) dưới tên App
    func styleAppCardCell(_ cell: UICollectionViewCell) {
        cell.overrideUserInterfaceStyle = .light
        cell.contentView.overrideUserInterfaceStyle = .light
        cell.backgroundColor = .clear
        cell.contentView.backgroundColor = .clear
        cell.backgroundView = nil
        cell.selectedBackgroundView = nil
        
        // Đổ bóng xanh dịu hiện đại đồng bộ với SettingsViewController
        cell.layer.masksToBounds = false
        cell.layer.shadowColor = CSSTheme.blue.cgColor
        cell.layer.shadowOffset = CGSize(width: 0, height: 5)
        cell.layer.shadowRadius = 12
        cell.layer.shadowOpacity = 0.08
        
        if let appCell = cell as? InstalledAppCollectionViewCell {
            let banner = appCell.bannerView!
            banner.overrideUserInterfaceStyle = .light
            banner.backgroundColor = CSSTheme.white
            banner.tintColor = CSSTheme.blue
            banner.layer.cornerRadius = CSSTheme.cornerRadius
            banner.layer.cornerCurve = .continuous
            banner.layer.masksToBounds = true
            banner.layer.borderWidth = 1.0
            banner.layer.borderColor = CSSTheme.border.cgColor
            
            if let btnTitle = banner.button.title(for: .normal) {
                banner.button.setTitle(translateDynamicAppText(btnTitle), for: .normal)
            }
            
            // Đệ quy dọn sạch mọi lớp nền đen/blur và chuẩn hóa nút bấm (giữ nguyên attributedText của subtitleLabel)
            applyWhiteCardAndBlackText(in: banner, preservingSubtitleLabel: banner.subtitleLabel)
            stylePillButton(banner.button)
            
            // Tinh chỉnh phân cấp Typography & Icon sau khi dọn nền
            banner.titleLabel.textColor = CSSTheme.textPrimary
            banner.titleLabel.font = UIFont.systemFont(ofSize: 15.5, weight: .bold)
            banner.buttonLabel.textColor = CSSTheme.textSecondary
            banner.buttonLabel.font = UIFont.systemFont(ofSize: 10.5, weight: .semibold)
            banner.buttonLabel.text = L("Hết hạn sau", "Expires in", "剩余时间")
            
            // Hiển thị Bundle ID thực tế đã ký (đã loại bỏ hậu tố Team ID) ngay dưới tên App đã cài
            if let bundleID = appCell.bundleIdentifier, !bundleID.isEmpty {
                applyAppSubtitleWithBundleID(on: banner, bundleID: bundleID)
            } else {
                banner.subtitleLabel.textColor = CSSTheme.textSecondary
                banner.subtitleLabel.font = UIFont.systemFont(ofSize: 12.5, weight: .medium)
            }
            
            banner.iconImageView.backgroundColor = CSSTheme.light
            banner.iconImageView.layer.cornerRadius = 13.5
            banner.iconImageView.layer.cornerCurve = .continuous
            banner.iconImageView.layer.masksToBounds = true
            banner.iconImageView.layer.borderWidth = 0.8
            banner.iconImageView.layer.borderColor = CSSTheme.border.cgColor
            
        } else if let updateCell = cell as? UpdateCollectionViewCell {
            updateCell.contentView.backgroundColor = CSSTheme.white
            updateCell.contentView.layer.cornerRadius = CSSTheme.cornerRadius
            updateCell.contentView.layer.cornerCurve = .continuous
            updateCell.contentView.layer.masksToBounds = true
            updateCell.contentView.layer.borderWidth = 1.0
            updateCell.contentView.layer.borderColor = CSSTheme.border.cgColor
            
            let banner = updateCell.bannerView!
            banner.overrideUserInterfaceStyle = .light
            banner.backgroundColor = CSSTheme.white
            banner.tintColor = CSSTheme.blue
            banner.layer.cornerRadius = CSSTheme.cornerRadius
            banner.layer.cornerCurve = .continuous
            banner.layer.masksToBounds = true
            banner.layer.borderWidth = 0.0
            
            if let btnTitle = banner.button.title(for: .normal) {
                banner.button.setTitle(translateDynamicAppText(btnTitle), for: .normal)
            }
            if let toggleTitle = updateCell.versionDescriptionTextView.toggleButton.title(for: .normal) {
                updateCell.versionDescriptionTextView.toggleButton.setTitle(translateDynamicAppText(toggleTitle), for: .normal)
            }
            
            applyWhiteCardAndBlackText(in: updateCell.contentView, preservingSubtitleLabel: banner.subtitleLabel)
            stylePillButton(banner.button)
            
            banner.titleLabel.textColor = CSSTheme.textPrimary
            banner.titleLabel.font = UIFont.systemFont(ofSize: 15.5, weight: .bold)
            
            // Hiển thị Phiên bản cập nhật + Bundle ID thực tế đã ký (đã loại bỏ hậu tố Team ID) ngay dưới tên App
            if let bundleID = updateCell.bundleIdentifier, !bundleID.isEmpty {
                applyAppSubtitleWithBundleID(on: banner, bundleID: bundleID)
            } else {
                banner.subtitleLabel.textColor = CSSTheme.textSecondary
                banner.subtitleLabel.font = UIFont.systemFont(ofSize: 12.5, weight: .medium)
            }
            
            banner.iconImageView.backgroundColor = CSSTheme.light
            banner.iconImageView.layer.cornerRadius = 13.5
            banner.iconImageView.layer.cornerCurve = .continuous
            banner.iconImageView.layer.masksToBounds = true
            banner.iconImageView.layer.borderWidth = 0.8
            banner.iconImageView.layer.borderColor = CSSTheme.border.cgColor
            
            // Duyệt an toàn qua subviews của CollapsingTextView để đổi màu UITextView mà không đụng phải hàm delegate textView(...)
            for subview in updateCell.versionDescriptionTextView.subviews {
                if let innerTextView = subview as? UITextView {
                    innerTextView.textColor = CSSTheme.textSecondary
                    innerTextView.backgroundColor = .clear
                }
            }
            updateCell.versionDescriptionTextView.toggleButton.setTitleColor(CSSTheme.blue, for: .normal)
        }
    }
    
    // Gắn thanh gạch chân màu xanh (.features h2::after) dưới tiêu đề các mục giống hệt Tab Cài đặt
    func styleSectionHeader(_ headerView: InstalledAppsCollectionHeaderView, showDoctorShortcut: Bool = false) {
        headerView.overrideUserInterfaceStyle = .light
        headerView.textLabel.textColor = CSSTheme.blue
        headerView.textLabel.font = UIFont.systemFont(ofSize: 16, weight: .heavy)
        
        let underlineTag = 9991
        headerView.viewWithTag(underlineTag)?.removeFromSuperview()
        
        let underline = UIView()
        underline.tag = underlineTag
        underline.backgroundColor = CSSTheme.blue
        underline.layer.cornerRadius = 1.5
        underline.translatesAutoresizingMaskIntoConstraints = false
        headerView.addSubview(underline)
        
        NSLayoutConstraint.activate([
            underline.leadingAnchor.constraint(equalTo: headerView.textLabel.leadingAnchor),
            underline.topAnchor.constraint(equalTo: headerView.textLabel.bottomAnchor, constant: 2),
            underline.widthAnchor.constraint(equalToConstant: 38),
            underline.heightAnchor.constraint(equalToConstant: 3)
        ])
        
        let doctorHeaderTag = 9995
        headerView.viewWithTag(doctorHeaderTag)?.removeFromSuperview()
        
        if showDoctorShortcut {
            let docBtn = UIButton(type: .system)
            docBtn.tag = doctorHeaderTag
            docBtn.translatesAutoresizingMaskIntoConstraints = false
            docBtn.setTitle(L("  🩺 Bác Sĩ  ", "  🩺 Doctor  ", "  🩺 诊断  "), for: .normal)
            docBtn.setTitleColor(CSSTheme.purple, for: .normal)
            docBtn.titleLabel?.font = UIFont.systemFont(ofSize: 12.0, weight: .bold)
            docBtn.backgroundColor = CSSTheme.purplePillBg
            docBtn.layer.cornerRadius = 12
            docBtn.layer.borderWidth = 1.0
            docBtn.layer.borderColor = CSSTheme.purplePillBorder.cgColor
            docBtn.addTarget(self, action: #selector(openSystemDiagnostic(_:)), for: .touchUpInside)
            headerView.addSubview(docBtn)
            
            NSLayoutConstraint.activate([
                docBtn.trailingAnchor.constraint(equalTo: headerView.button.leadingAnchor, constant: -6),
                docBtn.centerYAnchor.constraint(equalTo: headerView.button.centerYAnchor),
                docBtn.heightAnchor.constraint(equalTo: headerView.button.heightAnchor),
                docBtn.leadingAnchor.constraint(greaterThanOrEqualTo: headerView.textLabel.trailingAnchor, constant: 8)
            ])
        }
    }
    
    // ✨ ĐA NGÔN NGỮ NÚT "View App IDs" & LÀM KHUNG CHỨA NHỎ GỌN HƠN ✨
    func styleCompactAppIDsFooter(_ footerView: InstalledAppsCollectionFooterView) {
        footerView.overrideUserInterfaceStyle = .light
        footerView.isHidden = false
        footerView.textLabel.textColor = CSSTheme.textSecondary
        footerView.textLabel.font = UIFont.systemFont(ofSize: 12.0, weight: .semibold)
        
        guard let btn = footerView.button else { return }
        btn.overrideUserInterfaceStyle = .light
        btn.isHidden = false
        btn.tintColor = CSSTheme.blue
        
        let localizedTitle = L("Xem danh sách App ID", "View App IDs", "查看 App ID 列表")
        if #available(iOS 15.0, *), var config = btn.configuration {
            var attrTitle = AttributedString(localizedTitle)
            attrTitle.font = UIFont.systemFont(ofSize: 11.5, weight: .bold)
            attrTitle.foregroundColor = CSSTheme.blue
            config.attributedTitle = attrTitle
            config.contentInsets = NSDirectionalEdgeInsets(top: 4, leading: 12, bottom: 4, trailing: 12)
            config.background.backgroundColor = CSSTheme.white.withAlphaComponent(0.9)
            config.background.strokeColor = CSSTheme.pillBorder
            config.background.strokeWidth = 1.0
            config.background.cornerRadius = 13
            btn.configuration = config
        } else {
            btn.setTitle(localizedTitle, for: .normal)
            btn.setTitleColor(CSSTheme.blue, for: .normal)
            btn.titleLabel?.font = UIFont.systemFont(ofSize: 11.5, weight: .bold)
            btn.contentEdgeInsets = UIEdgeInsets(top: 4, left: 12, bottom: 4, right: 12)
            btn.backgroundColor = CSSTheme.white.withAlphaComponent(0.9)
            btn.layer.cornerRadius = 13
            btn.layer.borderWidth = 1.0
            btn.layer.borderColor = CSSTheme.pillBorder.cgColor
        }
        
        // Khoá kích thước khung nút nhỏ gọn (cao 26pt, tự co giãn vừa khít chữ thay vì trải rộng cả chiều ngang)
        let compactTag = 9992
        if btn.viewWithTag(compactTag) == nil {
            let marker = UIView(frame: .zero)
            marker.tag = compactTag
            marker.isHidden = true
            btn.addSubview(marker)
            
            // Hạ độ ưu tiên các constraint chiều ngang/dọc cũ từ Storyboard (nếu có) để khung nút thu gọn vừa vặn
            for constraint in footerView.constraints {
                if (constraint.firstItem as? UIView) === btn || (constraint.secondItem as? UIView) === btn {
                    if constraint.firstAttribute == .leading || constraint.firstAttribute == .trailing || constraint.firstAttribute == .width {
                        constraint.priority = UILayoutPriority(250)
                    }
                }
            }
            for constraint in btn.constraints where constraint.firstAttribute == .height || constraint.firstAttribute == .width {
                constraint.priority = UILayoutPriority(250)
            }
            
            btn.translatesAutoresizingMaskIntoConstraints = false
            let centerX = btn.centerXAnchor.constraint(equalTo: footerView.centerXAnchor)
            centerX.priority = .required
            let heightConstraint = btn.heightAnchor.constraint(equalToConstant: 26)
            heightConstraint.priority = .required
            NSLayoutConstraint.activate([centerX, heightConstraint])
        }
    }
}

private extension MyAppsViewController
{
    func makeDataSource() -> CompositeCollectionViewPrefetchingDataSource<InstalledApp, UIImage>
    {
        let dataSource = CompositeCollectionViewPrefetchingDataSource<InstalledApp, UIImage>(dataSources: [self.noUpdatesDataSource, self.updatesDataSource, self.activeAppsDataSource, self.inactiveAppsDataSource])
        dataSource.proxy = self
        return dataSource
    }
    
    // Đã xóa bỏ hoàn toàn khung "Mọi ứng dụng đều đã được cập nhật mới nhất"
    func makeNoUpdatesDataSource() -> DynamicCollectionViewDataSource<InstalledApp>
    {
        let dynamicDataSource = DynamicCollectionViewDataSource<InstalledApp>()
        dynamicDataSource.numberOfSectionsHandler = { 1 }
        dynamicDataSource.numberOfItemsHandler = { _ in 0 }
        dynamicDataSource.cellIdentifierHandler = { _ in "NoUpdatesCell" }
        dynamicDataSource.dynamicCellConfigurationHandler = { _, _ in }
        return dynamicDataSource
    }
    
    func makeUpdatesDataSource() -> FetchedResultsCollectionViewPrefetchingDataSource<InstalledApp, UIImage>
    {
        let fetchRequest = InstalledApp.supportedUpdatesFetchRequest()
        fetchRequest.sortDescriptors = [NSSortDescriptor(keyPath: \InstalledApp.storeApp?.latestSupportedVersion?.date, ascending: false),
                                        NSSortDescriptor(keyPath: \InstalledApp.name, ascending: true)]
        fetchRequest.returnsObjectsAsFaults = false
        
        let dataSource = FetchedResultsCollectionViewPrefetchingDataSource<InstalledApp, UIImage>(fetchRequest: fetchRequest, managedObjectContext: DatabaseManager.shared.viewContext)
        dataSource.liveFetchLimit = maximumCollapsedUpdatesCount
        dataSource.cellIdentifierHandler = { _ in "UpdateCell" }
        dataSource.cellConfigurationHandler = { [weak self] (cell, installedApp, indexPath) in
            guard let self = self else { return }
            guard let app = installedApp.storeApp, let latestSupportedVersion = app.latestSupportedVersion else { return }
            
            let cell = cell as! UpdateCollectionViewCell
            cell.layoutMargins.left = self.view.layoutMargins.left
            cell.layoutMargins.right = self.view.layoutMargins.right
            
            cell.tintColor = CSSTheme.blue
            cell.versionDescriptionTextView.maximumNumberOfLines = 3
            cell.versionDescriptionTextView.text = latestSupportedVersion.localizedDescription
                ?? self.L("Không có mô tả chi tiết cho bản cập nhật này.", "No release notes available for this update.", "此更新暂无详细说明。")
            
            // Lấy Bundle ID thực tế sau khi ký và đã loại bỏ hậu tố Team ID của Apple
            let signedCleanID = self.cleanSignedBundleID(for: installedApp)
            if cell.bundleIdentifier != signedCleanID
            {
                cell.bundleIdentifier = signedCleanID
                cell.bannerView.iconImageView.image = nil
                cell.bannerView.iconImageView.isIndicatingActivity = true
            }
            
            cell.bannerView.button.isIndicatingActivity = false
            cell.bannerView.configure(for: app, action: .update)
            cell.bannerView.button.setTitle(self.L("CẬP NHẬT", "UPDATE", "更新"), for: .normal)
            
            var versionText = latestSupportedVersion.localizedVersion

            // Nếu là bản thân SideStore, lược bỏ số build để gọn gàng
            if app.bundleIdentifier == Bundle.Info.appbundleIdentifier,
               let version = SemanticVersion(latestSupportedVersion.version)
            {
                versionText = SemanticVersion(version.major, version.minor, version.patch, version.preRelease).description
            }
            
            let versionLine = String(format: self.L("Phiên bản %@", "Version %@", "版本 %@"), versionText)
            self.applyAppSubtitleWithBundleID(on: cell.bannerView, bundleID: signedCleanID, primarySubtitle: versionLine)

            let appName: String
            
            if ReleaseTrackType.betaTracks.contains(latestSupportedVersion.channel)
            {
                appName = String(format: self.L("%@ (Thử nghiệm)", "%@ (Beta)", "%@ (测试版)"), app.name)
            }
            else
            {
                appName = app.name
            }
            
            let versionDate = Date().relativeDateString(since: latestSupportedVersion.date)
            cell.bannerView.accessibilityLabel = String(
                format: self.L("Bản cập nhật %@ %@. Phát hành vào %@.", "%@ %@ update. Released %@.", "%@ %@ 更新。发布于 %@。"),
                appName,
                latestSupportedVersion.localizedVersion,
                versionDate
            )
            
            cell.bannerView.button.addTarget(self, action: #selector(MyAppsViewController.updateApp(_:)), for: .primaryActionTriggered)
            cell.bannerView.button.accessibilityLabel = String(format: self.L("Cập nhật %@", "Update %@", "更新 %@"), installedApp.name)
            
            if self.expandedAppUpdates.contains(app.bundleIdentifier)
            {
                cell.mode = .expanded
            }
            else
            {
                cell.mode = .collapsed
            }
            
            cell.versionDescriptionTextView.toggleButton.addTarget(self, action: #selector(MyAppsViewController.toggleUpdateCellMode(_:)), for: .primaryActionTriggered)

            self.styleAppCardCell(cell)
            cell.setNeedsLayout()
            cell.layoutIfNeeded()
        }
        dataSource.prefetchHandler = { (installedApp, indexPath) in
            guard let iconURL = installedApp.storeApp?.iconURL else { return nil }
            return try await ImagePipeline.shared.image(for: iconURL)
        }
        dataSource.prefetchCompletionHandler = { [weak self] (cell, image, indexPath, error) in
            let cell = cell as! UpdateCollectionViewCell
            cell.bannerView.iconImageView.isIndicatingActivity = false
            cell.bannerView.iconImageView.image = image
            
            // Ép lại nền trắng sáng và nút xanh chữ trắng ngay sau khi gán ảnh icon
            self?.styleAppCardCell(cell)
            
            if let error = error
            {
                debugLog("Error loading image: \(error)")
            }
        }
        
        return dataSource
    }
    
    func makeActiveAppsDataSource() -> FetchedResultsCollectionViewPrefetchingDataSource<InstalledApp, UIImage>
    {
        let fetchRequest = InstalledApp.activeAppsFetchRequest()
        fetchRequest.relationshipKeyPathsForPrefetching = [#keyPath(InstalledApp.storeApp)]
        fetchRequest.sortDescriptors = [NSSortDescriptor(keyPath: \InstalledApp.expirationDate, ascending: true),
                                        NSSortDescriptor(keyPath: \InstalledApp.refreshedDate, ascending: false),
                                        NSSortDescriptor(keyPath: \InstalledApp.name, ascending: true)]
        fetchRequest.returnsObjectsAsFaults = false
        
        let dataSource = FetchedResultsCollectionViewPrefetchingDataSource<InstalledApp, UIImage>(fetchRequest: fetchRequest, managedObjectContext: DatabaseManager.shared.viewContext)
        dataSource.cellIdentifierHandler = { _ in "AppCell" }
        dataSource.cellConfigurationHandler = { [weak self] (cell, installedApp, indexPath) in
            guard let self = self else { return }
            
            let cell = cell as! InstalledAppCollectionViewCell
            cell.layoutMargins.left = self.view.layoutMargins.left
            cell.layoutMargins.right = self.view.layoutMargins.right
            cell.tintColor = CSSTheme.blue
            
            cell.deactivateBadge?.isHidden = false
            
            if let dropIndexPath = self.dropDestinationIndexPath, dropIndexPath.section == Section.activeApps.rawValue && dropIndexPath.item == indexPath.item
            {
                cell.bannerView.alpha = 0.4
                
                cell.deactivateBadge?.alpha = 1.0
                cell.deactivateBadge?.transform = .identity
            }
            else
            {
                cell.bannerView.alpha = 1.0
                
                cell.deactivateBadge?.alpha = 0.0
                cell.deactivateBadge?.transform = CGAffineTransform.identity.scaledBy(x: 0.33, y: 0.33)
            }
            
            cell.bannerView.button.configure(for: installedApp)
            let rawButtonTitle = cell.bannerView.button.title(for: .normal) ?? ""
            let translatedButtonTitle = self.translateDynamicAppText(rawButtonTitle)
            cell.bannerView.button.isIndicatingActivity = false
            cell.bannerView.configure(for: installedApp, action: .custom(translatedButtonTitle))
            
            // Lấy Bundle ID thực tế sau khi SideStore đã ký chứng chỉ & đã loại bỏ hậu tố Team ID của Apple
            let signedCleanID = self.cleanSignedBundleID(for: installedApp)
            if cell.bundleIdentifier != signedCleanID
            {
                cell.bundleIdentifier = signedCleanID
                cell.bannerView.iconImageView.image = nil
                cell.bannerView.iconImageView.isIndicatingActivity = true
            }
            
            // Gắn Bundle ID thực tế (đã loại bỏ hậu tố Team ID) ngay dưới tên ứng dụng đã cài
            let defaultDeveloperSubtitle = cell.bannerView.subtitleLabel.text
            self.applyAppSubtitleWithBundleID(on: cell.bannerView, bundleID: signedCleanID, primarySubtitle: defaultDeveloperSubtitle)
            
            let currentDate = Date()
            let isExpired = currentDate > installedApp.expirationDate
            cell.bannerView.buttonLabel.isHidden = isExpired || installedApp.certificateStatus == .revoked
            cell.bannerView.buttonLabel.text = self.L("Hết hạn sau", "Expires in", "剩余时间")
            
            cell.bannerView.button.removeTarget(self, action: nil, for: .primaryActionTriggered)
            cell.bannerView.button.addTarget(self, action: #selector(MyAppsViewController.refreshApp(_:)), for: .primaryActionTriggered)
            
            cell.bannerView.button.accessibilityLabel = String(format: self.L("Làm mới %@", "Refresh %@", "续期 %@"), installedApp.name)
            
            if let storeApp = installedApp.storeApp, storeApp.isPledgeRequired, !storeApp.isPledged
            {
                cell.bannerView.button.isEnabled = false
                cell.bannerView.button.alpha = 0.5
            }
            else
            {
                cell.bannerView.button.isEnabled = true
                cell.bannerView.button.alpha = 1.0
            }
            
            self.styleAppCardCell(cell)
            cell.layoutIfNeeded()
            
            if let progress = AppManager.shared.refreshProgress(for: installedApp), progress.fractionCompleted < 1.0
            {
                cell.bannerView.button.progress = progress
            }
            else
            {
                cell.bannerView.button.progress = nil
            }
            
            // Đảm bảo sau khi gán progress, nút vẫn cố định nền xanh chữ trắng
            self.stylePillButton(cell.bannerView.button)
        }
        dataSource.prefetchHandler = { (item, indexPath) in
            return try await item.loadIcon()
        }
        dataSource.prefetchCompletionHandler = { [weak self] (cell, image, indexPath, error) in
            let cell = cell as! InstalledAppCollectionViewCell
            cell.bannerView.iconImageView.image = image
            cell.bannerView.iconImageView.isIndicatingActivity = false
            
            // Khoá cứng nền trắng và nút xanh chữ trắng ngay khi tải xong Icon ứng dụng
            self?.styleAppCardCell(cell)
        }
        
        return dataSource
    }
    
    func makeInactiveAppsDataSource() -> FetchedResultsCollectionViewPrefetchingDataSource<InstalledApp, UIImage>
    {
        let fetchRequest = InstalledApp.fetchRequest() as NSFetchRequest<InstalledApp>
        fetchRequest.relationshipKeyPathsForPrefetching = [#keyPath(InstalledApp.storeApp)]
        fetchRequest.predicate = NSPredicate(format: "%K == NO", #keyPath(InstalledApp.isActive))
        fetchRequest.sortDescriptors = [NSSortDescriptor(keyPath: \InstalledApp.expirationDate, ascending: true),
                                        NSSortDescriptor(keyPath: \InstalledApp.refreshedDate, ascending: false),
                                        NSSortDescriptor(keyPath: \InstalledApp.name, ascending: true)]
        fetchRequest.returnsObjectsAsFaults = false
        
        let dataSource = FetchedResultsCollectionViewPrefetchingDataSource<InstalledApp, UIImage>(fetchRequest: fetchRequest, managedObjectContext: DatabaseManager.shared.viewContext)
        dataSource.cellIdentifierHandler = { _ in "AppCell" }
        dataSource.cellConfigurationHandler = { [weak self] (cell, installedApp, indexPath) in
            guard let self = self else { return }
            
            let cell = cell as! InstalledAppCollectionViewCell
            cell.layoutMargins.left = self.view.layoutMargins.left
            cell.layoutMargins.right = self.view.layoutMargins.right
            cell.tintColor = CSSTheme.blue
            
            // Lấy Bundle ID thực tế sau khi SideStore đã ký chứng chỉ & đã loại bỏ hậu tố Team ID của Apple
            let signedCleanID = self.cleanSignedBundleID(for: installedApp)
            if cell.bundleIdentifier != signedCleanID
            {
                cell.bundleIdentifier = signedCleanID
                cell.bannerView.iconImageView.image = nil
                cell.bannerView.iconImageView.isIndicatingActivity = true
            }
            cell.bannerView.buttonLabel.isHidden = true
            cell.bannerView.alpha = 1.0
            
            cell.deactivateBadge?.isHidden = true
            cell.deactivateBadge?.alpha = 0.0
            cell.deactivateBadge?.transform = CGAffineTransform.identity.scaledBy(x: 0.5, y: 0.5)
            
            cell.bannerView.button.isIndicatingActivity = false
            cell.bannerView.configure(for: installedApp, action: .custom(self.L("KÍCH HOẠT", "ACTIVATE", "激活")))
            
            // Gắn Bundle ID thực tế (đã loại bỏ hậu tố Team ID) ngay dưới tên ứng dụng không hoạt động
            let defaultDeveloperSubtitle = cell.bannerView.subtitleLabel.text
            self.applyAppSubtitleWithBundleID(on: cell.bannerView, bundleID: signedCleanID, primarySubtitle: defaultDeveloperSubtitle)
            
            cell.bannerView.button.tintColor = CSSTheme.blue
            cell.bannerView.button.removeTarget(self, action: nil, for: .primaryActionTriggered)
            cell.bannerView.button.addTarget(self, action: #selector(MyAppsViewController.activateApp(_:)), for: .primaryActionTriggered)
            cell.bannerView.button.accessibilityLabel = String(format: self.L("Kích hoạt %@", "Activate %@", "激活 %@"), installedApp.name)
            
            if let storeApp = installedApp.storeApp, storeApp.isPledgeRequired, !storeApp.isPledged
            {
                cell.bannerView.button.isEnabled = false
                cell.bannerView.button.alpha = 0.5
            }
            else
            {
                cell.bannerView.button.isEnabled = true
                cell.bannerView.button.alpha = 1.0
            }
            
            self.styleAppCardCell(cell)
            cell.layoutIfNeeded()
            
            cell.bannerView.button.progress = nil
            
            if let progress = AppManager.shared.refreshProgress(for: installedApp), progress.fractionCompleted < 1.0
            {
                cell.bannerView.button.progress = progress
            }
            else
            {
                cell.bannerView.button.progress = nil
            }
            
            // Đảm bảo sau khi gán progress, nút vẫn cố định nền xanh chữ trắng
            self.stylePillButton(cell.bannerView.button)
        }
        dataSource.prefetchHandler = { (item, indexPath) in
            return try await item.loadIcon()
        }
        dataSource.prefetchCompletionHandler = { [weak self] (cell, image, indexPath, error) in
            let cell = cell as! InstalledAppCollectionViewCell
            cell.bannerView.iconImageView.image = image
            cell.bannerView.iconImageView.isIndicatingActivity = false
            
            // Khoá cứng nền trắng và nút xanh chữ trắng ngay khi tải xong Icon ứng dụng
            self?.styleAppCardCell(cell)
        }
        
        return dataSource
    }
    
    func updateDataSource()
    {
        do
        {
            if self.updatesDataSource.fetchedResultsController.fetchedObjects == nil
            {
                try self.updatesDataSource.fetchedResultsController.performFetch()
            }
        }
        catch
        {
            debugLog("[SideStore] Failed to fetch updates: \(error)")
        }
    }
}

private extension MyAppsViewController
{
    func update()
    {
        self.updateUnsupportedUpdates()
        
        if self.updatesDataSource.itemCount > 0
        {
            self.navigationController?.tabBarItem.badgeValue = String(describing: self.updatesDataSource.itemCount)
            UIApplication.shared.applicationIconBadgeNumber = Int(self.updatesDataSource.itemCount)
        }
        else
        {
            self.navigationController?.tabBarItem.badgeValue = nil
            UIApplication.shared.applicationIconBadgeNumber = 0
        }
    }
    
    func updateUnsupportedUpdates()
    {
        let predicate = NSPredicate(format: "%K == YES AND %K != nil", #keyPath(InstalledApp.isActive), #keyPath(InstalledApp.storeApp))
        let activeSourceApps = InstalledApp.all(satisfying: predicate, in: DatabaseManager.shared.viewContext)
                    
        let unsupportedUpdates = activeSourceApps.compactMap { (installedApp) -> StoreApp? in
            guard let storeApp = installedApp.storeApp, let appVersion = storeApp.latestAvailableVersion, !appVersion.isSupported else { return nil }
            return storeApp
        }
        
        self.unsupportedUpdates = Set(unsupportedUpdates)
    }
    
    func fetchAppIDs(force: Bool = false)
    {
        // Ngăn gọi chồng chéo nếu đang có 1 tiến trình đồng bộ App ID đang chạy
        guard !self.isFetchingAppIDs else { return }
        
        // Nếu không phải ép buộc (force) và chưa đủ 15 phút từ lần đồng bộ thành công trước đó thì bỏ qua
        if !force, let lastFetch = self.lastAppIDsFetchDate, Date().timeIntervalSince(lastFetch) < self.appIDsFetchCooldown
        {
            return
        }
        
        self.isFetchingAppIDs = true
        
        AppManager.shared.syncAppIDs { [weak self] (result) in
            do
            {
                _ = try result.get()
                Task { @MainActor [weak self] in
                    guard let self = self else { return }
                    self.isFetchingAppIDs = false
                    self.lastAppIDsFetchDate = Date()
                    
                    if self.activeTeam == nil
                    {
                        self.activeTeam = try? await AuthManager.shared.getAuthenticatedTeam()
                    }
                    self.collectionView.collectionViewLayout.invalidateLayout()
                    self.collectionView.reloadData()
                }
            }
            catch
            {
                Task { @MainActor [weak self] in
                    self?.isFetchingAppIDs = false
                }
                debugLog("Failed to fetch App IDs. \(error)")
            }
        }
    }
    
    @objc private func appIDsViewControllerDidDismiss(_ notification: Notification)
    {
        DispatchQueue.main.async {
            self.collectionView.collectionViewLayout.invalidateLayout()
            self.collectionView.reloadData()
            self.fetchAppIDs(force: true)
        }
    }
    
    func refresh(_ installedApps: [InstalledApp], completionHandler: @escaping ([String : Result<InstalledApp, Error>]) -> Void)
    {
        let group = AppManager.shared.refresh(installedApps, presentingViewController: self, group: self.isRefreshingAllApps ? self.refreshGroup : nil)
        group.completionHandler = { (results) in
            DispatchQueue.main.async {
                let failures = results.compactMapValues { (result) -> Error? in
                    switch result
                    {
                    case .failure(let error) where error is CancellationError: return nil
                    case .failure(let error): return error
                    case .success: return nil
                    }
                }
                
                guard !failures.isEmpty else { return }
                
                if let failure = failures.first, results.count == 1
                {
                    ToastView(error: failure.value).show(in: self)
                }
                else
                {
                    let localizedText: String
                    
                    if failures.count == 1
                    {
                        localizedText = self.L("Không thể làm mới 1 ứng dụng.", "Failed to refresh 1 app.", "无法续期 1 个应用。")
                    }
                    else
                    {
                        localizedText = String(
                            format: self.L("Không thể làm mới %@ ứng dụng.", "Failed to refresh %@ apps.", "无法续期 %@ 个应用。"),
                            NSNumber(value: failures.count)
                        )
                    }
                    
                    let error = failures.first?.value as NSError?
                    let detailText = error?.localizedFailure ?? error?.localizedFailureReason ?? error?.localizedDescription
                    
                    let toastView = ToastView(text: localizedText, detailText: detailText, opensLog: true)
                    toastView.preferredDuration = 4.0
                    toastView.show(in: self)
                }
            }
            
            self.refreshGroup = nil
            completionHandler(results)
        }
        
        self.refreshGroup = group
        
        if self.isRefreshingAllApps
        {
            self.reconfigureVisibleCells()
        }
    }
}

private extension MyAppsViewController
{
    @IBAction func toggleAppUpdates(_ sender: UIButton)
    {
        let visibleCells = self.collectionView.visibleCells
        
        self.collectionView.performBatchUpdates({
            
            self.isUpdateSectionCollapsed.toggle()
            
            UIView.animate(withDuration: 0.3, animations: {
                if self.isUpdateSectionCollapsed
                {
                    self.updatesDataSource.liveFetchLimit = maximumCollapsedUpdatesCount
                    self.expandedAppUpdates.removeAll()
                    
                    for case let cell as UpdateCollectionViewCell in visibleCells
                    {
                        cell.mode = .collapsed
                    }
                    
                    self.cachedUpdateSizes.removeAll()
                    
                    sender.titleLabel?.transform = .identity
                }
                else
                {
                    self.updatesDataSource.liveFetchLimit = 0
                    
                    sender.titleLabel?.transform = CGAffineTransform.identity.rotated(by: .pi)
                }
            })
            
            self.collectionView.collectionViewLayout.invalidateLayout()
            
        }, completion: nil)
    }
    
    @IBAction func toggleUpdateCellMode(_ sender: UIButton)
    {
        let point = self.collectionView.convert(sender.center, from: sender.superview)
        guard let indexPath = self.collectionView.indexPathForItem(at: point) else { return }
        
        let installedApp = self.dataSource.item(at: indexPath)
        
        let cell = self.collectionView.cellForItem(at: indexPath) as? UpdateCollectionViewCell
        
        if self.expandedAppUpdates.contains(installedApp.bundleIdentifier)
        {
            self.expandedAppUpdates.remove(installedApp.bundleIdentifier)
            cell?.mode = .collapsed
        }
        else
        {
            self.expandedAppUpdates.insert(installedApp.bundleIdentifier)
            cell?.mode = .expanded
        }
        
        self.cachedUpdateSizes[installedApp.bundleIdentifier] = nil
        
        UIView.animate(withDuration: 0.25) {
            self.collectionView.performBatchUpdates({
                self.collectionView.collectionViewLayout.invalidateLayout()
            }, completion: nil)
        }
    }
    
    @IBAction func refreshApp(_ sender: UIButton)
    {
        let point = self.collectionView.convert(sender.center, from: sender.superview)
        guard let indexPath = self.collectionView.indexPathForItem(at: point) else { return }
        
        let installedApp = self.dataSource.item(at: indexPath)
        self.refresh(installedApp)
    }
    
    @IBAction func refreshAllApps(_ sender: UIBarButtonItem)
    {
        Task { @MainActor in
            let installedApps = InstalledApp.fetchAppsForRefreshingAll(in: DatabaseManager.shared.viewContext)
            guard !installedApps.isEmpty else {
                let error: Error
                
                if let altstoreApp = InstalledApp.fetchAltStore(in: DatabaseManager.shared.viewContext),
                   let storeApp = altstoreApp.storeApp, storeApp.isPledgeRequired && !storeApp.isPledged
                {
                    error = OperationError.pledgeInactive(appName: altstoreApp.name)
                }
                else
                {
                    error = OperationError.noInstalledApps
                }
                
                let toastView = ToastView(error: error)
                toastView.show(in: self)
                return
            }
            
            self.isRefreshingAllApps = true
            if let activeAppsHeader = self.collectionView.supplementaryView(forElementKind: UICollectionView.elementKindSectionHeader, at: IndexPath(item: 0, section: Section.activeApps.rawValue)) as? InstalledAppsCollectionHeaderView {
                activeAppsHeader.button.isIndicatingActivity = true
                activeAppsHeader.button.accessibilityLabel = self.L("Đang làm mới", "Refreshing", "正在续期")
            }
            self.reconfigureVisibleCells()
            
            self.refresh(installedApps) { (result) in
                DispatchQueue.main.async {
                    self.isRefreshingAllApps = false
                    if let activeAppsHeader = self.collectionView.supplementaryView(forElementKind: UICollectionView.elementKindSectionHeader, at: IndexPath(item: 0, section: Section.activeApps.rawValue)) as? InstalledAppsCollectionHeaderView {
                        activeAppsHeader.button.isIndicatingActivity = false
                        activeAppsHeader.button.accessibilityLabel = nil
                    }
                    self.reconfigureVisibleCells()
                }
            }
            
            #if !os(tvOS)
            let interaction = INInteraction.refreshAllApps()
            do {
                try await interaction.donate()
            } catch {
                debugLog("Donate intent failed \(interaction.intent). \(error)")
            }
            #endif
        }
    }
    
    @IBAction func updateApp(_ sender: UIButton)
    {
        let point = self.collectionView.convert(sender.center, from: sender.superview)
        guard let indexPath = self.collectionView.indexPathForItem(at: point) else { return }
        
        let installedApp = self.dataSource.item(at: indexPath)
        
        let previousProgress = AppManager.shared.installationProgress(for: installedApp)
        guard previousProgress == nil else {
            previousProgress?.cancel()
            return
        }
        
        let progress = AppManager.shared.update(installedApp, presentingViewController: self) { (result) in
            DispatchQueue.main.async {
                switch result
                {
                case .failure(let error) where error is CancellationError:
                    self.collectionView.reloadItems(at: [indexPath])
                    
                case .failure(let error):
                    ToastView(error: error, opensLog: true).show(in: self)
                    
                    self.collectionView.reloadItems(at: [indexPath])
                    
                case .success:
                    debugLog("Updated app: \(installedApp.bundleIdentifier)")
                }
                
                self.update()
            }
        }
        
        if let pillButton = sender as? PillButton
        {
            pillButton.progress = progress
            self.stylePillButton(pillButton)
        }
    }
    
    @IBAction func sideloadApp(_ sender: UIBarButtonItem)
    {
        InstallAppDialog.presentSourceSelection(
            from: self,
            barButtonItem: sender,
            onChooseFiles: { [weak self] in
                #if !os(tvOS)
                self?.presentDocumentPicker()
                #else
                self?.presentTVWebTransfer()
                #endif
            },
            onConfirm: { [weak self] url in
                self?.sideloadApp(at: url) { _ in }
            }
        )
    }
    
    #if !os(tvOS)
    private func presentDocumentPicker()
    {
        let supportedTypes = UTType.types(tag: "ipa", tagClass: .filenameExtension, conformingTo: nil)
        
        let documentPickerViewController = UIDocumentPickerViewController(forOpeningContentTypes: supportedTypes, asCopy: true)
        documentPickerViewController.delegate = self
        self.present(documentPickerViewController, animated: true, completion: nil)
    }
    #else
    private func presentTVWebTransfer()
    {
        TVWebFileTransferManager.shared.startImport(
            acceptedExtensions: ["ipa"],
            title: L("Cài đặt tệp IPA", "Install IPA File", "安装 IPA 文件"),
            presentingVC: self
        ) { [weak self] fileURL in
            guard let fileURL = fileURL, let self else { return }
            InstallAppDialog.present(ipaURL: fileURL, from: self) { [weak self] in
                self?.sideloadApp(at: fileURL) { result in
                    debugLog("Sideloaded app at \(fileURL) with result: \(result)")
                }
            }
        }
    }
    #endif
    
    func sideloadApp(at url: URL, completion: @escaping (Result<Void, Error>) -> Void)
    {
        self.pendingImportURL = nil
        self.setSideloadingActivity(true)
        
        let group = AppManager.shared.install(.url(url), presentingViewController: self) { [weak self] result in
            Task { @MainActor in
                self?.setSideloadingActivity(false)
                self?.sideloadingProgressView.observedProgress = nil
                self?.sideloadingProgressView.setHidden(true, animated: true)
                
                switch result {
                case .success(let installedApp):
                    completion(.success(()))
                    installedApp.managedObjectContext?.perform {
                        debugLog("Successfully installed app: \(installedApp.bundleIdentifier)")
                    }
                    // Ép buộc cập nhật lại số lượng App ID ngay sau khi cài đặt thành công ứng dụng mới
                    self?.fetchAppIDs(force: true)
                case .failure(let error):
                    if error is CancellationError {
                        completion(.failure(OperationError.cancelled))
                    } else {
                        if let self {
                            ToastView(error: error, opensLog: true).show(in: self)
                        }
                        completion(.failure(error))
                    }
                }
            }
        }
        
        self.sideloadingProgress = group.progress
        self.sideloadingProgressView.progress = 0
        self.sideloadingProgressView.isHidden = false
        self.sideloadingProgressView.observedProgress = group.progress
    }
    
    @IBAction func activateApp(_ sender: UIButton)
    {
        let point = self.collectionView.convert(sender.center, from: sender.superview)
        guard let indexPath = self.collectionView.indexPathForItem(at: point) else { return }
        
        let installedApp = self.dataSource.item(at: indexPath)
        self.activate(installedApp)
    }
    
    @IBAction func deactivateApp(_ sender: UIButton)
    {
        let point = self.collectionView.convert(sender.center, from: sender.superview)
        guard let indexPath = self.collectionView.indexPathForItem(at: point) else { return }
        
        let installedApp = self.dataSource.item(at: indexPath)
        self.deactivate(installedApp)
    }
    
    @objc func presentInactiveAppsAlert()
    {
        var message: String
        
        if UserDefaults.standard.activeAppLimitIncludesExtensions
        {
            message = L(
                "Tài khoản ID Apple miễn phí chỉ được phép kích hoạt tối đa 3 ứng dụng và tiện ích mở rộng (App Extensions) cùng lúc. Các ứng dụng không hoạt động sẽ không tính vào giới hạn này, nhưng bạn cần kích hoạt lại chúng khi muốn mở.",
                "Free Apple Developer accounts are limited to 3 active apps and app extensions at a time. Inactive apps do not count towards this limit, and can be re-activated at any time.",
                "免费 Apple ID 账号同时最多只能激活 3 个应用和扩展插件 (App Extensions)。未激活的应用不计入此限制，您可以随时重新激活它们。"
            )
        }
        else
        {
            message = L(
                "Tài khoản ID Apple miễn phí chỉ được phép kích hoạt tối đa 3 ứng dụng cùng lúc. Các ứng dụng không hoạt động sẽ được tự động sao lưu dữ liệu và tạm gỡ khỏi màn hình chính để nhường chỗ, và sẽ được cài đặt lại nguyên vẹn dữ liệu khi bạn kích hoạt lại.",
                "Free Apple Developer accounts are limited to 3 active apps at a time. Deactivating an app backs up its data and removes it from your Home Screen to free up a slot, and you can re-activate it anytime with all data intact.",
                "免费 Apple ID 账号同时最多只能激活 3 个应用。停用应用会自动备份其数据并从主屏幕移除以腾出名额，重新激活时将完整恢复其数据。"
            )
            
            if UserDefaults.standard.isAppLimitDisabled
            {
                message += "\n\n"
                message += L(
                    "Nếu bạn đang bật tính năng mở khóa giới hạn 3 ứng dụng (MacDirtyCow / SparseRestore), bạn có thể kích hoạt tối đa lên đến 10 ứng dụng và tiện ích mở rộng.",
                    "With the 3-App Limit removed (via MacDirtyCow / SparseRestore), you can activate up to 10 apps and app extensions simultaneously.",
                    "如果您已开启解除 3 个应用限制功能 (MacDirtyCow / SparseRestore)，最多可同时激活 10 个应用及扩展。"
                )
            }
        }
                
        let alertController = UIAlertController(
            title: L("Ứng dụng không hoạt động là gì?", "What Are Inactive Apps?", "什么是未激活应用？"),
            message: message,
            preferredStyle: .alert
        )
        alertController.addAction(.ok)
        self.present(alertController, animated: true, completion: nil)
    }
    
    func updateCell(at indexPath: IndexPath)
    {
        guard let cell = collectionView.cellForItem(at: indexPath) as? InstalledAppCollectionViewCell else { return }
        
        let installedApp = self.dataSource.item(at: indexPath)
        self.dataSource.cellConfigurationHandler(cell, installedApp, indexPath)
        
        cell.bannerView.iconImageView.isIndicatingActivity = false
        self.styleAppCardCell(cell)
    }
    
    func reconfigureVisibleCells()
    {
        for indexPath in self.collectionView.indexPathsForVisibleItems
        {
            guard let section = Section(rawValue: indexPath.section) else { continue }
            switch section
            {
            case .activeApps, .inactiveApps:
                self.updateCell(at: indexPath)
            default:
                break
            }
        }
    }
    
    @objc func showHiddenUpdatesAlert(_ sender: UIButton)
    {
        guard !self.unsupportedUpdates.isEmpty else { return }
        
        let sortedHiddenUpdates = self.unsupportedUpdates.sorted(by: { $0.name.localizedStandardCompare($1.name) == .orderedAscending })
        
        let title = sortedHiddenUpdates.count == 1
            ? L("Có 1 bản cập nhật không tương thích", "1 Unsupported Update", "有 1 个不兼容的更新")
            : String(format: L("Có %@ bản cập nhật không tương thích", "%@ Unsupported Updates", "有 %@ 个不兼容的更新"), sortedHiddenUpdates.count as NSNumber)
        var message = String(
            format: L(
                "Các bản cập nhật dưới đây không hỗ trợ phiên bản iOS %@. Vui lòng cập nhật thiết bị lên phiên bản iOS phù hợp để cài đặt chúng.",
                "The following updates are not compatible with iOS %@. Update your device to a supported iOS version to install them.",
                "以下更新不支持当前 iOS %@ 版本。请将设备升级到兼容的 iOS 版本后再安装。"
            ),
            ProcessInfo.processInfo.operatingSystemVersion.stringValue
        )
        message += "\n"
        
        for storeApp in sortedHiddenUpdates
        {
            var title = storeApp.name
            if let appVersion = storeApp.latestAvailableVersion
            {
                title += " " + appVersion.localizedVersion
                
                var osVersion: String? = nil
                if let minOSVersion = appVersion.minOSVersion, !ProcessInfo.processInfo.isOperatingSystemAtLeast(minOSVersion)
                {
                    osVersion = String(format: L("Yêu cầu iOS %@ trở lên", "Requires iOS %@ or later", "需要 iOS %@ 或更高版本"), minOSVersion.stringValue)
                }
                else if let maxOSVersion = appVersion.maxOSVersion, ProcessInfo.processInfo.operatingSystemVersion > maxOSVersion
                {
                    osVersion = String(format: L("Yêu cầu iOS %@ trở xuống", "Requires iOS %@ or earlier", "需要 iOS %@ 或更早版本"), maxOSVersion.stringValue)
                }
                
                if let osVersion
                {
                    title += " (" + osVersion + ")"
                }
            }
            
            message += "\n• " + title
        }
        
        let alertController = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alertController.addAction(.ok)
        
        self.present(alertController, animated: true)
    }
}

private extension MyAppsViewController
{
    func open(_ installedApp: InstalledApp)
    {
        UIApplication.shared.open(installedApp.openAppURL) { success in
            guard !success else { return }
            
            ToastView(error: OperationError.openAppFailed(name: installedApp.name), opensLog: true).show(in: self)
        }
    }
    
    func refresh(_ installedApp: InstalledApp)
    {
        Task { @MainActor in
            let previousProgress = AppManager.shared.refreshProgress(for: installedApp)
            guard previousProgress == nil else { return }
            
            self.refresh([installedApp]) { (results) in
                if results.values.contains(where: { $0.error != nil })
                {
                    DispatchQueue.main.async {
                        self.reconfigureVisibleCells()
                    }
                }
                
                debugLog("Finished refreshing with results: \(results.map { ($0, $1.error?.localizedDescription ?? "success") })")
            }
        }
    }
    
    func resign(_ installedApp: InstalledApp, alternateIconMode: AlternateIconMode = .preserve)
    {
        Task { @MainActor in
            let previousProgress = AppManager.shared.refreshProgress(for: installedApp)
            guard previousProgress == nil else { return }
            
            AppManager.shared.resign(installedApp, alternateIconMode: alternateIconMode, presentingViewController: self) { (result) in
                switch result
                {
                case .failure(let error) where error is CancellationError:
                    debugLog("Resign app cancelled by user.")
                    DispatchQueue.main.async {
                        self.reconfigureVisibleCells()
                    }
                case .failure(let error):
                    debugLog("Failed to resign app: \(error)")
                    DispatchQueue.main.async {
                        ToastView(error: error, opensLog: true).show(in: self)
                        self.reconfigureVisibleCells()
                    }
                case .success(let app):
                    debugLog("Successfully resigned app: \(app.name)")
                }
            }
        }
    }
    
    func reinstallFromCache(_ installedApp: InstalledApp)
    {
        InstallAppDialog.present(installedApp: installedApp, from: self) { [weak self] in
            guard let self else { return }
            Task { @MainActor in
                let previousProgress = AppManager.shared.installationProgress(for: installedApp)
                guard previousProgress == nil else {
                    previousProgress?.cancel()
                    return
                }
                
                AppManager.shared.reinstall(installedApp, presentingViewController: self) { [weak self] (result) in
                    Task { @MainActor in
                        switch result
                        {
                        case .failure(let error) where error is CancellationError:
                            debugLog("Reinstall from cache cancelled.")
                            self?.reconfigureVisibleCells()
                        case .failure(let error):
                            debugLog("Failed to reinstall from cache: \(error)")
                            if let self {
                                ToastView(error: error, opensLog: true).show(in: self)
                            }
                            self?.reconfigureVisibleCells()
                        case .success(let app):
                            debugLog("Successfully reinstalled app from cache: \(app.name)")
                            self?.reconfigureVisibleCells()
                        }
                    }
                }
                self.reconfigureVisibleCells()
            }
        }
    }
    
    func reinstallFromSource(_ storeApp: StoreApp)
    {
        InstallAppDialog.present(storeApp: storeApp, from: self) { [weak self] in
            guard let self else { return }
            Task { @MainActor in
                let previousProgress = AppManager.shared.installationProgress(for: storeApp)
                guard previousProgress == nil else {
                    previousProgress?.cancel()
                    return
                }
                
                _ = AppManager.shared.install(.app(storeApp), presentingViewController: self) { [weak self] (result) in
                    Task { @MainActor in
                        switch result
                        {
                        case .failure(let error) where error is CancellationError:
                            debugLog("Reinstall from source cancelled.")
                            self?.reconfigureVisibleCells()
                        case .failure(let error):
                            debugLog("Failed to reinstall from source: \(error)")
                            if let self {
                                ToastView(error: error, opensLog: true).show(in: self)
                            }
                            self?.reconfigureVisibleCells()
                        case .success(let app):
                            debugLog("Successfully reinstalled app from source: \(app.name)")
                            self?.reconfigureVisibleCells()
                        }
                    }
                }
                self.reconfigureVisibleCells()
            }
        }
    }
    
    func activate(_ installedApp: InstalledApp)
    {
        Task { @MainActor in
            func finish(_ result: Result<InstalledApp, Error>)
            {
                do
                {
                    let app = try result.get()
                    app.managedObjectContext?.perform {
                        app.isActive = true
                        try? app.managedObjectContext?.save()
                    }
                }
                catch is CancellationError
                {
                    // Bỏ qua khi người dùng hủy
                }
                catch
                {
                    debugLog("Failed to activate app: \(error)")
                    
                    DispatchQueue.main.async {
                        ToastView(error: error, opensLog: true).show(in: self)
                    }
                }
            }
                    
            if !UserDefaults.standard.isAppLimitDisabled && UserDefaults.standard.activeAppsLimit != nil
            {
                self.promptToDeactivateApp(for: installedApp) { result in
                    installedApp.managedObjectContext?.perform {
                        switch result
                        {
                        case .failure(let error):
                            finish(.failure(error))
                            
                        case .success:
                            AppManager.shared.activate(installedApp, presentingViewController: self, completionHandler: finish(_:))
                        }
                    }
                }
            }
            else
            {
                AppManager.shared.activate(installedApp, presentingViewController: self, completionHandler: finish(_:))
            }
        }
    }

    private func promptToDeactivateApp(for installedApp: InstalledApp, completion: @escaping (Result<Void, Error>) -> Void) {
        guard let deactivationCandidates = AppManager.shared.appsToDeactivate(for: installedApp) else {
            return completion(.success(()))
        }

        let title: String
        let message: String

        if UserDefaults.standard.activeAppLimitIncludesExtensions {
            if installedApp.appExtensions.isEmpty {
                title = L("Không thể kích hoạt quá 3 ứng dụng", "Cannot Activate More Than 3 Apps", "无法同时激活超过 3 个应用")
                message = L(
                    "Tài khoản ID Apple miễn phí bị giới hạn tối đa 3 ứng dụng và tiện ích mở rộng hoạt động cùng lúc. Vui lòng chọn một ứng dụng bên dưới để tạm ngưng kích hoạt.",
                    "Free Apple Developer accounts are limited to 3 active apps and app extensions. Please choose an app below to deactivate.",
                    "免费 Apple ID 账号最多同时激活 3 个应用和扩展插件。请在下方选择一个应用以停用。"
                )
            } else {
                title = L("Vượt quá giới hạn 3 ứng dụng & tiện ích", "Exceeds 3 Active Apps & Extensions Limit", "超出 3 个应用及扩展限制")
                let extCount = installedApp.appExtensions.count
                message = String(
                    format: L(
                        "Tài khoản ID Apple miễn phí chỉ cho phép tối đa 3 ứng dụng và tiện ích mở rộng hoạt động, trong khi \"%@\" bao gồm thêm %@ tiện ích mở rộng. Vui lòng chọn ứng dụng để tạm ngưng kích hoạt.",
                        "Free Apple Developer accounts only allow up to 3 active apps and extensions, and \"%@\" includes %@ app extension(s). Please choose an app to deactivate.",
                        "免费 Apple ID 账号最多允许同时激活 3 个应用和扩展，而“%@”包含 %@ 个扩展插件。请选择要停用的应用。"
                    ),
                    installedApp.name,
                    NSNumber(value: extCount)
                )
            }
        } else {
            title = L("Không thể kích hoạt quá 3 ứng dụng", "Cannot Activate More Than 3 Apps", "无法同时激活超过 3 个应用")
            message = L(
                "Tài khoản ID Apple miễn phí bị giới hạn tối đa 3 ứng dụng hoạt động cùng lúc. Vui lòng chọn một ứng dụng bên dưới để tạm ngưng kích hoạt.",
                "Free Apple Developer accounts are limited to 3 active apps at a time. Please choose an app below to deactivate.",
                "免费 Apple ID 账号最多同时激活 3 个应用。请在下方选择一个应用以停用。"
            )
        }

        let alertController = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alertController.addAction(UIAlertAction(title: L("Hủy", "Cancel", "取消"), style: .cancel) { _ in
            completion(.failure(OperationError.cancelled))
        })

        for activeApp in deactivationCandidates {
            alertController.addAction(UIAlertAction(title: activeApp.name, style: .default) { [weak self] _ in
                guard let self else { return }
                activeApp.isActive = false

                AppManager.shared.deactivate(activeApp, presentingViewController: self) { result in
                    switch result {
                    case .failure(let error):
                        activeApp.managedObjectContext?.perform {
                            activeApp.isActive = true
                            completion(.failure(error))
                        }
                    case .success:
                        self.promptToDeactivateApp(for: installedApp, completion: completion)
                    }
                }
            })
        }

        self.present(alertController, animated: true)
    }

    func deactivate(_ installedApp: InstalledApp, completionHandler: ((Result<InstalledApp, Error>) -> Void)? = nil)
    {
        guard installedApp.isActive else { return }
        
        Task { @MainActor in
            AppManager.shared.deactivate(installedApp, presentingViewController: self) { (result) in
                do
                {
                    let app = try result.get()
                    try? app.managedObjectContext?.save()
                    
                    debugLog("Finished deactivating app: \(app.bundleIdentifier)")
                }
                catch is CancellationError
                {
                    // Bỏ qua
                }
                catch
                {
                    debugLog("Failed to deactivate app: \(error)")
                    
                    DispatchQueue.main.async {
                        ToastView(error: error, opensLog: true).show(in: self)
                    }
                }
                
                completionHandler?(result)
            }
        }
    }
    
    func deleteApp(_ installedApp: InstalledApp, completionHandler: ((Result<InstalledApp, Error>) -> Void)? = nil)
    {
        guard installedApp.isActive else { return }
        
        let appName = installedApp.name
        let title = String(format: L("Xóa ứng dụng “%@”?", "Delete “%@”?", "删除“%@”？"), appName)
        
        let message = String(
            format: L(
                "Thao tác này sẽ gỡ “%@” khỏi SideStore và xóa toàn bộ dữ liệu sao lưu của ứng dụng này.",
                "This will remove “%@” from SideStore and delete all of its backed-up data.",
                "此操作将从 SideStore 中移除“%@”并删除其所有备份数据。"
            ),
            appName
        )
        
        let contentVC = DeleteAppAlertViewController()
        
        let alertController = UIAlertController(
            title: title,
            message: message,
            preferredStyle: .alert
        )
        
        alertController.setValue(contentVC, forKey: "contentViewController")
        
        let cancelAction = UIAlertAction(title: L("Hủy", "Cancel", "取消"), style: .cancel, handler: nil)
        
        let actionTitleForState: (Bool) -> String = { [weak self] isChecked in
            guard let self else { return "" }
            return isChecked
                ? self.L("Xóa hoàn toàn", "Delete Completely", "彻底删除")
                : self.L("Gỡ khỏi danh sách", "Remove from List", "从列表中移除")
        }
        
        let confirmAction = UIAlertAction(title: actionTitleForState(contentVC.isChecked), style: .destructive) { [weak self] _ in
            guard let self else { return }
            let deleteFromDevice = contentVC.isChecked
            
            Task { @MainActor in
                if deleteFromDevice {
                    AppManager.shared.deleteApp(installedApp, presentingViewController: self) { (result) in
                        do
                        {
                            let app = try result.get()
                            try? app.managedObjectContext?.save()
                            
                            debugLog("Finished deleting app: \(app.bundleIdentifier)")
                        }
                        catch is CancellationError
                        {
                            // Bỏ qua
                        }
                        catch
                        {
                            debugLog("Failed to delete app: \(error)")
                            
                            DispatchQueue.main.async {
                                ToastView(error: error, opensLog: true).show(in: self)
                            }
                        }
                        
                        completionHandler?(result)
                    }
                } else {
                    AppManager.shared.removeApp(installedApp, presentingViewController: self) { (result) in
                        switch result
                        {
                        case .success:
                            debugLog("Finished removing app: \(installedApp.bundleIdentifier)")
                            completionHandler?(.success(installedApp))
                        case .failure(let error):
                            debugLog("Failed to remove app: \(error)")
                            
                            DispatchQueue.main.async {
                                ToastView(error: error, opensLog: true).show(in: self)
                            }
                            completionHandler?(.failure(error))
                        }
                    }
                }
            }
        }
        
        contentVC.onToggle = { [weak confirmAction] isChecked in
            confirmAction?.setValue(actionTitleForState(isChecked), forKey: "title")
        }
        
        alertController.addAction(cancelAction)
        alertController.addAction(confirmAction)
        
        self.present(alertController, animated: true, completion: nil)
    }
    
    func remove(_ installedApp: InstalledApp)
    {
        let title = String(format: L("Gỡ “%@” khỏi SideStore?", "Remove “%@” from SideStore?", "从 SideStore 移除“%@”？"), installedApp.name)
        let message: String
        
        if UserDefaults.standard.isLegacyDeactivationSupported
        {
            message = L(
                "Bạn cũng cần xóa biểu tượng ứng dụng trên Màn hình chính để gỡ cài đặt hoàn toàn.",
                "You must also delete the app icon from your Home Screen to completely uninstall it.",
                "您还需要在主屏幕上删除该应用图标才能彻底卸载。"
            )
        }
        else
        {
            message = L(
                "Thao tác này cũng sẽ xóa toàn bộ dữ liệu sao lưu của ứng dụng này.",
                "This will also delete all backed-up data for this app.",
                "此操作还将删除该应用的所有备份数据。"
            )
        }

        let alertController = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alertController.addAction(UIAlertAction(title: L("Hủy", "Cancel", "取消"), style: .cancel))
        alertController.addAction(UIAlertAction(title: L("Gỡ bỏ", "Remove", "移除"), style: .destructive, handler: { (action) in
            AppManager.shared.removeDeactivatedApp(installedApp) { (result) in
                switch result
                {
                case .success: break
                case .failure(let error):
                    DispatchQueue.main.async {
                        ToastView(error: error, opensLog: true).show(in: self)
                    }
                }
            }
        }))
        
        self.present(alertController, animated: true, completion: nil)
    }
    
    func backup(_ installedApp: InstalledApp)
    {
        debugLog("[UI] User clicked 'Back Up' for app: \(installedApp.bundleIdentifier)")
        Task { @MainActor in
            let title = self.L("Bắt đầu sao lưu?", "Start Backup?", "开始备份？")
            let message = self.L(
                "Thao tác này sẽ ghi đè lên bản sao lưu trước đó. Vui lòng giữ SideStore luôn mở cho đến khi quá trình sao lưu hoàn tất.",
                "This will overwrite any previous backup. Please keep SideStore open until the backup is complete.",
                "此操作将覆盖之前的备份。请在备份完成前保持 SideStore 处于打开状态。"
            )

            let alertController = UIAlertController(title: title, message: message, preferredStyle: .actionSheet)
            alertController.addAction(UIAlertAction(title: self.L("Hủy", "Cancel", "取消"), style: .cancel))
            
            let actionTitle = String(format: self.L("Sao lưu %@", "Back Up %@", "备份 %@"), installedApp.name)
            alertController.addAction(UIAlertAction(title: actionTitle, style: .default, handler: { (action) in
                debugLog("[UI] User confirmed backup dialog for app: \(installedApp.bundleIdentifier). Triggering AppManager.shared.backup.")
                AppManager.shared.backup(installedApp, presentingViewController: self) { (result) in
                    do
                    {
                        let app = try result.get()
                        try? app.managedObjectContext?.save()
                        
                        debugLog("Finished backing up app: \(app.bundleIdentifier)")
                    }
                    catch
                    {
                        debugLog("Failed to back up app: \(error)")
                        
                        DispatchQueue.main.async {
                            ToastView(error: error, opensLog: true).show(in: self)

                            self.reconfigureVisibleCells()
                        }
                    }
                }
                
                DispatchQueue.main.async {
                    self.reconfigureVisibleCells()
                }
            }))
            
            if let popoverController = alertController.popoverPresentationController {
                popoverController.sourceView = self.view
                popoverController.sourceRect = CGRect(x: self.view.bounds.midX, y: self.view.bounds.midY, width: 0, height: 0)
            }
            
            self.present(alertController, animated: true, completion: nil)
        }
    }
    
    func importBackup(for installedApp: InstalledApp, isZip: Bool = false){
        ImportExport.importBackup(presentingViewController: self, for: installedApp, isZip: isZip) { [weak self] result in
            guard let self else { return }
            var toast: ToastView
            switch(result){
            case .failure(let error):
                toast = ToastView(error: error, opensLog: false)
                break
            case .success:
                toast = ToastView(
                    text: String(format: self.L("Đã nhập bản sao lưu cho %@", "Imported backup for %@", "已导入 %@ 的备份"), installedApp.name),
                    detailText: self.L(
                        "Sử dụng tùy chọn 'Khôi phục bản sao lưu' để nạp dữ liệu vừa nhập vào ứng dụng.",
                        "Use the 'Restore Backup' option to load the imported data into the app.",
                        "请使用“恢复备份”选项将导入的数据加载到应用中。"
                    )
                )
            }
            DispatchQueue.main.async {
                toast.show(in: self)
            }
        }
    }
    
    private func getPreviousBackupURL(_ installedApp: InstalledApp) -> URL
    {
        let backupURL = FileManager.default.backupDirectoryURL(for: installedApp)!
        let backupBakURL = ImportExport.getPreviousBackupURL(backupURL)
        return backupBakURL
    }
    
    func restorePreviousBackup(for installedApp: InstalledApp){
        let backupURL = FileManager.default.backupDirectoryURL(for: installedApp)!
        let backupBakURL = ImportExport.getPreviousBackupURL(backupURL)
        
        if(FileManager.default.fileExists(atPath: backupURL.path)){
            try! FileManager.default.removeItem(at: backupURL)
        }
        
        try! FileManager.default.copyItem(at: backupBakURL, to: backupURL)
        
        restore(installedApp)
    }
    
    func restore(_ installedApp: InstalledApp)
    {
        Task { @MainActor in
            let message = String(
                format: self.L(
                    "Thao tác này sẽ thay thế toàn bộ dữ liệu hiện tại trong ứng dụng %@.",
                    "This will replace all current data in %@ with the backup.",
                    "此操作将使用备份替换 %@ 中的所有当前数据。"
                ),
                installedApp.name
            )
            let alertController = UIAlertController(
                title: self.L("Bạn có chắc chắn muốn khôi phục bản sao lưu này không?", "Are you sure you want to restore this backup?", "确定要恢复此备份吗？"),
                message: message,
                preferredStyle: .actionSheet
            )
            alertController.addAction(UIAlertAction(title: self.L("Hủy", "Cancel", "取消"), style: .cancel))
            alertController.addAction(UIAlertAction(title: self.L("Khôi phục bản sao lưu", "Restore Backup", "恢复备份"), style: .destructive, handler: { (action) in
                AppManager.shared.restore(installedApp, presentingViewController: self) { (result) in
                    do
                    {
                        let app = try result.get()
                        try? app.managedObjectContext?.save()
                        
                        debugLog("Finished restoring app: \(app.bundleIdentifier)")
                    }
                    catch
                    {
                        debugLog("Failed to restore app: \(error)")
                        
                        DispatchQueue.main.async {
                            ToastView(error: error, opensLog: true).show(in: self)
                        }
                    }
                }
                
                DispatchQueue.main.async {
                    self.collectionView.reloadSections([Section.activeApps.rawValue])
                }
            }))
            
            if let popoverController = alertController.popoverPresentationController {
                popoverController.sourceView = self.view
                popoverController.sourceRect = CGRect(x: self.view.bounds.midX, y: self.view.bounds.midY, width: 0, height: 0)
            }
            
            self.present(alertController, animated: true, completion: nil)
        }
    }
    
    func exportBackup(for installedApp: InstalledApp, asZip: Bool = false)
    {
        guard let backupURL = FileManager.default.backupDirectoryURL(for: installedApp) else { return }
        
        #if !os(tvOS)
        let exportURL: URL
        if asZip {
            let zipURL = FileManager.default.temporaryDirectory.appendingPathComponent("\(installedApp.name) Backup.zip")
            do {
                try FileManager.default.zipDirectory(at: backupURL, to: zipURL)
                exportURL = zipURL
            } catch {
                ToastView(error: error, opensLog: true).show(in: self)
                return
            }
        } else {
            exportURL = backupURL
        }
        
        let documentPicker = UIDocumentPickerViewController(forExporting: [exportURL], asCopy: true)
        self.present(documentPicker, animated: true, completion: nil)
        #else
        TVWebFileTransferManager.shared.startExport(
            fileURL: backupURL,
            title: L("Xuất bản sao lưu ứng dụng", "Export App Backup", "导出应用备份"),
            presentingVC: self
        )
        #endif
    }
    
    func deleteBackup(for installedApp: InstalledApp)
    {
        let alertController = UIAlertController(
            title: String(format: L("Xóa bản sao lưu của “%@”?", "Delete Backup for “%@”?", "删除“%@”的备份？"), installedApp.name),
            message: L(
                "Bạn có chắc chắn muốn xóa bản sao lưu của ứng dụng này không? Hành động này không thể hoàn tác.",
                "Are you sure you want to delete the backup for this app? This action cannot be undone.",
                "确定要删除该应用的备份吗？此操作无法撤销。"
            ),
            preferredStyle: .alert
        )
        alertController.addAction(UIAlertAction(title: L("Hủy", "Cancel", "取消"), style: .cancel))
        alertController.addAction(UIAlertAction(title: L("Xóa bản sao lưu", "Delete Backup", "删除备份"), style: .destructive) { [weak self] _ in
            guard let self = self else { return }
            do
            {
                try FileManager.default.deleteBackup(for: installedApp)
                self.collectionView.reloadData()
            }
            catch
            {
                debugLog("Failed to delete backup for \(installedApp.bundleIdentifier): \(error)")
                ToastView(error: error, opensLog: true).show(in: self)
            }
        })
        self.present(alertController, animated: true)
    }
    
    func showAppInfo(_ installedApp: InstalledApp)
    {
        let appInfoView = AppInfoView(installedApp: installedApp)
        let hostingController = UIHostingController(rootView: appInfoView)
        self.present(hostingController, animated: true, completion: nil)
    }
    
    func chooseIcon(for installedApp: InstalledApp)
    {
        #if !os(tvOS)
        self._imagePickerInstalledApp = installedApp
        
        let imagePicker = UIImagePickerController()
        imagePicker.delegate = self
        imagePicker.allowsEditing = true
        self.present(imagePicker, animated: true, completion: nil)
        #else
        TVWebFileTransferManager.shared.startImport(
            acceptedExtensions: ["png", "jpg", "jpeg"],
            title: L("Tải lên biểu tượng ứng dụng tùy chỉnh", "Upload Custom App Icon", "上传自定义应用图标"),
            presentingVC: self
        ) { [weak self] fileURL in
            guard let self = self, let fileURL = fileURL else { return }
            if let data = try? Data(contentsOf: fileURL), let image = UIImage(data: data) {
                DispatchQueue.main.async {
                    self.changeIcon(for: installedApp, to: image)
                }
            }
        }
        #endif
    }
    
    func changeIcon(for installedApp: InstalledApp, to image: UIImage?)
    {
        self.activeAppsDataSource.prefetchItemCache.removeObject(forKey: installedApp)
        self.inactiveAppsDataSource.prefetchItemCache.removeObject(forKey: installedApp)
        
        if let image = image
        {
            guard let icon = image.resizing(toFill: CGSize(width: 256, height: 256)),
                  let iconData = icon.pngData()
            else { return }
            
            let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("Staged_\(installedApp.bundleIdentifier)_Icon.png")
            do
            {
                try iconData.write(to: tempURL, options: .atomic)
                self.resign(installedApp, alternateIconMode: .set(tempURL))
            }
            catch
            {
                debugLog("Failed to write temporary icon file: \(error)")
                ToastView(error: error, opensLog: true).show(in: self)
                return
            }
        }
        else
        {
            self.resign(installedApp, alternateIconMode: .remove)
        }
    }

    func enableJIT(for installedApp: InstalledApp) {
        AppManager.shared.enableJIT(for: installedApp) { result in
            DispatchQueue.main.async {
                switch result {
                case .success:
                    break
                case .failure(let error):
                    ToastView(error: error, opensLog: true).show(in: self)
                    AppManager.shared.log(error, operation: .enableJIT, app: installedApp)
                }
            }
        }
    }
}

private extension MyAppsViewController
{
    @objc func didFetchSource(_ notification: Notification)
    {
        DispatchQueue.main.async {
            self.update()
        }
    }
    
    @objc func importApp(_ notification: Notification)
    {
        self.loadViewIfNeeded()
        
        guard let url = notification.userInfo?[AppDelegate.importAppDeepLinkURLKey] as? URL else { return }
        
        guard self.view.window != nil && self._viewDidAppear else {
            self.pendingImportURL = url
            return
        }
        
        self.presentImportDialog(for: url)
    }
    
    private func presentImportDialog(for url: URL)
    {
        InstallAppDialog.present(
            ipaURL: url,
            from: self,
            onConfirm: { [weak self] in
                self?.sideloadApp(at: url) { _ in }
            },
            onCancel: {}
        )
    }
    
    #if !os(tvOS)
    @objc func checkForUpdates(_ sender: UIRefreshControl)
    {
        self.performCheckForUpdates {
            sender.endRefreshing()
        }
    }
    #else
    @objc func checkForUpdates()
    {
        self.performCheckForUpdates(completion: nil)
    }
    #endif
    
    private func performCheckForUpdates(completion: (() -> Void)? = nil)
    {
        guard !self.isCheckingForUpdates else { return }
        self.isCheckingForUpdates = true
        
        Task.detached {
            do
            {
                async let result = try await AppManager.shared.fetchSources()
                                
                for await _ in NotificationCenter.default.notifications(named: AppManager.didFetchSourceNotification).map({ $0.name })
                {
                    break
                }
                
                do
                {
                    do
                    {
                        let (_, context) = try await result
                        
                        try await context.performAsync {
                            try context.save()
                        }
                    }
                    catch let error as AppManager.FetchSourcesError
                    {
                        debugLog("\(error)")
                        try await error.managedObjectContext?.performAsync {
                            try error.managedObjectContext?.save()
                        }
                        
                        throw error
                    }
                }
                catch let mergeError as MergeError
                {
                    guard let sourceID = mergeError.sourceID else { throw mergeError }
                    
                    let sanitizedError = (mergeError as NSError).sanitizedForSerialization()
                    await DatabaseManager.shared.persistentContainer.performBackgroundTask { context in
                        do
                        {
                            guard let source = Source.first(satisfying: NSPredicate(format: "%K == %@", #keyPath(Source.identifier), sourceID), in: context) else { return }
                            
                            source.error = sanitizedError
                            try context.save()
                        }
                        catch
                        {
                            debugLog("[SideStore] Failed to assign error \(sanitizedError.localizedErrorCode) to source \(sourceID). \(error)")
                        }
                    }
                    
                    throw mergeError
                }
            }
            catch let error as NSError
            {
                debugLog("\(error)")
                await MainActor.run {
                    let toastView = ToastView(error: error.withLocalizedTitle(Self.L("Không thể kiểm tra cập nhật", "Unable to Check for Updates", "无法检查更新")))
                    toastView.addTarget(nil, action: #selector(TabBarController.presentSources), for: .touchUpInside)
                    toastView.show(in: self)
                }
            }
            
            await MainActor.run {
                self.isCheckingForUpdates = false
                self.update()
                completion?()
            }
        }
    }
    
    @objc func didChangeAppIcon(_ notification: Notification)
    {
        guard let altStoreApp = InstalledApp.fetchAltStore(in: DatabaseManager.shared.viewContext) else { return }
        
        self.activeAppsDataSource.prefetchItemCache.removeObject(forKey: altStoreApp)
        self.inactiveAppsDataSource.prefetchItemCache.removeObject(forKey: altStoreApp)
        
        if let indexPath = self.activeAppsDataSource.fetchedResultsController.indexPath(forObject: altStoreApp)
        {
            let indexPath = IndexPath(item: indexPath.item, section: Section.activeApps.rawValue)
            
            self.collectionView.reconfigureItems(at: [indexPath])
        }
        
        if let indexPath = self.inactiveAppsDataSource.fetchedResultsController.indexPath(forObject: altStoreApp)
        {
            let indexPath = IndexPath(item: indexPath.item, section: Section.inactiveApps.rawValue)
            
            self.collectionView.reconfigureItems(at: [indexPath])
        }
    }
}

extension MyAppsViewController
{
    override func collectionView(_ collectionView: UICollectionView, willDisplay cell: UICollectionViewCell, forItemAt indexPath: IndexPath)
    {
        // Đảm bảo mỗi khi cell hiển thị trên màn hình (kể cả khi mới mở app, cuộn nhanh hoặc tái sử dụng), nền thẻ luôn trắng và nút chứa số ngày luôn nền xanh chữ trắng
        self.styleAppCardCell(cell)
    }
    
    override func collectionView(_ collectionView: UICollectionView, viewForSupplementaryElementOfKind kind: String, at indexPath: IndexPath) -> UICollectionReusableView
    {
        let section = Section(rawValue: indexPath.section)!
        
        switch section
        {
        case .noUpdates: return UICollectionReusableView()
        case .updates:
            let headerView = collectionView.dequeueReusableSupplementaryView(ofKind: UICollectionView.elementKindSectionHeader, withReuseIdentifier: "UpdatesHeader", for: indexPath) as! UpdatesCollectionHeaderView
            
            UIView.performWithoutAnimation {
                headerView.overrideUserInterfaceStyle = .light
                headerView.button.backgroundColor = CSSTheme.pillBg
                headerView.button.layer.borderWidth = 1.0
                headerView.button.layer.borderColor = CSSTheme.pillBorder.cgColor
                headerView.button.setTitle("▾", for: .normal)
                headerView.button.titleLabel?.font = UIFont.boldSystemFont(ofSize: 28)
                headerView.button.setTitleColor(CSSTheme.blue, for: .normal)
                headerView.button.addTarget(self, action: #selector(MyAppsViewController.toggleAppUpdates), for: .primaryActionTriggered)
                
                if self.isUpdateSectionCollapsed
                {
                    headerView.button.titleLabel?.transform = .identity
                }
                else
                {
                    headerView.button.titleLabel?.transform = CGAffineTransform.identity.rotated(by: .pi)
                }
                
                headerView.isHidden = (self.updatesDataSource.fetchedResultsController.fetchedObjects?.count ?? 0 <= maximumCollapsedUpdatesCount)
                
                headerView.button.layoutIfNeeded()
            }
            
            return headerView
            
        case .activeApps where kind == UICollectionView.elementKindSectionHeader:
            let headerView = collectionView.dequeueReusableSupplementaryView(ofKind: UICollectionView.elementKindSectionHeader, withReuseIdentifier: "ActiveAppsHeader", for: indexPath) as! InstalledAppsCollectionHeaderView
            
            UIView.performWithoutAnimation {
                headerView.layoutMargins.left = self.view.layoutMargins.left
                headerView.layoutMargins.right = self.view.layoutMargins.right
                
                if UserDefaults.standard.activeAppsLimit == nil || UserDefaults.standard.isAppLimitDisabled
                {
                    headerView.textLabel.text = self.L("ĐÃ CÀI ĐẶT", "INSTALLED", "已安装")
                }
                else
                {
                    headerView.textLabel.text = self.L("ĐANG HOẠT ĐỘNG", "ACTIVE", "已激活")
                }
                
                headerView.button.isIndicatingActivity = false
                headerView.button.activityIndicatorView.color = CSSTheme.blue
                headerView.button.setTitle(self.L("  Làm mới tất cả  ", "  Refresh All  ", "  全部续期  "), for: .normal)
                headerView.button.setTitleColor(CSSTheme.blue, for: .normal)
                headerView.button.titleLabel?.font = UIFont.systemFont(ofSize: 12.5, weight: .bold)
                headerView.button.backgroundColor = CSSTheme.pillBg
                headerView.button.layer.cornerRadius = 12
                headerView.button.layer.borderWidth = 1.0
                headerView.button.layer.borderColor = CSSTheme.pillBorder.cgColor
                headerView.button.addTarget(self, action: #selector(MyAppsViewController.refreshAllApps(_:)), for: .primaryActionTriggered)
                
                self.styleSectionHeader(headerView, showDoctorShortcut: true)
                
                headerView.button.layoutIfNeeded()
                
                if self.isRefreshingAllApps
                {
                    headerView.button.isIndicatingActivity = true
                    headerView.button.accessibilityLabel = self.L("Đang làm mới", "Refreshing", "正在续期")
                    headerView.button.accessibilityTraits.remove(.notEnabled)
                }
                else
                {
                    headerView.button.isIndicatingActivity = false
                    headerView.button.accessibilityLabel = nil
                }
            }
            
            return headerView
            
        case .inactiveApps where kind == UICollectionView.elementKindSectionHeader:
            let headerView = collectionView.dequeueReusableSupplementaryView(ofKind: UICollectionView.elementKindSectionHeader, withReuseIdentifier: "InactiveAppsHeader", for: indexPath) as! InstalledAppsCollectionHeaderView
            
            UIView.performWithoutAnimation {
                headerView.layoutMargins.left = self.view.layoutMargins.left
                headerView.layoutMargins.right = self.view.layoutMargins.right
                
                headerView.textLabel.text = self.L("KHÔNG HOẠT ĐỘNG", "INACTIVE", "未激活")
                self.styleSectionHeader(headerView, showDoctorShortcut: false)
                
                headerView.button.setTitle(nil, for: .normal)
                headerView.button.setImage(UIImage(systemName: "questionmark.circle.fill"), for: .normal)
                headerView.button.tintColor = CSSTheme.purple
                headerView.button.backgroundColor = .clear
                headerView.button.layer.borderWidth = 0
                headerView.button.addTarget(self, action: #selector(MyAppsViewController.presentInactiveAppsAlert), for: .primaryActionTriggered)
                
                headerView.isHidden = (self.inactiveAppsDataSource.itemCount == 0)
            }
            
            return headerView
            
        case .activeApps, .inactiveApps:
            let footerView = collectionView.dequeueReusableSupplementaryView(ofKind: UICollectionView.elementKindSectionFooter, withReuseIdentifier: "InstalledAppsFooter", for: indexPath) as! InstalledAppsCollectionFooterView
            
            // Dịch "View App IDs" sang 3 ngôn ngữ và thu gọn khung chứa nút bấm
            self.styleCompactAppIDsFooter(footerView)
            
            let managedTeam = self.resolveCurrentManagedTeam()
            guard let teamType = self.activeTeam?.type ?? managedTeam?.type else {
                footerView.textLabel.isHidden = true
                return footerView
            }
            
            switch teamType
            {
            case .free:
                if let managedTeam = managedTeam
                {
                    let registeredAppIDs = managedTeam.appIDs.count
                    let maximumAppIDCount = 10
                    let remainingAppIDs = max(0, maximumAppIDCount - registeredAppIDs)
                    
                    footerView.textLabel.text = String(
                        format: self.L("Còn lại %@ App ID khả dụng", "%@ App IDs Remaining", "剩余 %@ 个可用 App ID"),
                        NSNumber(value: remainingAppIDs)
                    )
                    footerView.textLabel.isHidden = false
                }
                else
                {
                    footerView.textLabel.isHidden = true
                }
                
            case .individual, .organization, .unknown:
                footerView.textLabel.isHidden = true
            @unknown default:
                footerView.textLabel.isHidden = true
            }
            
            return footerView
        }
    }
    
    override func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath)
    {
        if let cell = collectionView.cellForItem(at: indexPath) {
            UIView.animate(withDuration: 0.12, animations: {
                cell.transform = CGAffineTransform(scaleX: 0.97, y: 0.97)
            }) { _ in
                UIView.animate(withDuration: 0.3, delay: 0, usingSpringWithDamping: 0.5, initialSpringVelocity: 0.5, options: .curveEaseOut) {
                    cell.transform = .identity
                }
            }
        }
        
        let section = Section.allCases[indexPath.section]
        switch section
        {
        case .updates:
            guard let cell = collectionView.cellForItem(at: indexPath) else { break }
            self.performSegue(withIdentifier: "showUpdate", sender: cell)
            
        default: break
        }
    }
}

extension MyAppsViewController
{
    private func contextMenu(for installedApp: InstalledApp) -> UIMenu
    {
        var actions = [UIMenuElement]()
        
        let openAction = UIAction(title: L("Mở ứng dụng", "Open App", "打开应用"), image: UIImage(systemName: "arrow.up.forward.app")) { (action) in
            self.open(installedApp)
        }
        
        let openMenu = UIMenu(title: "", options: .displayInline, children: [openAction])
        
        let refreshAction = UIAction(title: L("Làm mới (Gia hạn)", "Refresh App", "续期应用"), image: UIImage(systemName: "arrow.clockwise")) { (action) in
            self.refresh(installedApp)
        }
        
        let resignAction = UIAction(title: L("Ký lại chứng chỉ", "Re-sign App", "重新签名"), image: UIImage(systemName: "signature")) { (action) in
            self.resign(installedApp)
        }
        
        let reinstallFromCacheAction = UIAction(title: L("Từ bộ nhớ đệm (Cache)", "From Cache", "从缓存重装"), image: UIImage(systemName: "signature")) { (action) in
            self.reinstallFromCache(installedApp)
        }
        
        var reinstallSubmenuActions: [UIMenuElement] = [reinstallFromCacheAction]
        if let storeApp = installedApp.storeApp
        {
            let reinstallFromSourceAction = UIAction(title: L("Tải lại từ Nguồn", "Download from Source", "从软件源重新下载"), image: UIImage(systemName: "icloud.and.arrow.down")) { [weak self] (action) in
                self?.reinstallFromSource(storeApp)
            }
            reinstallSubmenuActions.append(reinstallFromSourceAction)
        }
        let reinstallMenu = UIMenu(title: L("Cài đặt lại", "Reinstall", "重新安装"), image: UIImage(systemName: "arrow.triangle.2.circlepath"), children: reinstallSubmenuActions)
        
        let activateAction = UIAction(title: L("Kích hoạt", "Activate", "激活"), image: UIImage(systemName: "checkmark.circle")) { (action) in
            self.activate(installedApp)
        }
        
        let deactivateAction = UIAction(title: L("Hủy kích hoạt", "Deactivate", "停用"), image: UIImage(systemName: "xmark.circle"), attributes: .destructive) { (action) in
            self.deactivate(installedApp)
        }
        
        let deleteAppAction = UIAction(title: L("Xóa ứng dụng", "Delete App", "删除应用"), image: UIImage(systemName: "trash"), attributes: .destructive) { (action) in
            self.deleteApp(installedApp)
        }
        
        let removeAction = UIAction(title: L("Gỡ khỏi danh sách", "Remove from List", "从列表中移除"), image: UIImage(systemName: "trash"), attributes: .destructive) { (action) in
            self.remove(installedApp)
        }
        
        let jitAction = UIAction(title: L("Bật tăng tốc JIT", "Enable JIT", "启用 JIT 加速"), image: UIImage(systemName: "bolt")) { (action) in
            self.enableJIT(for: installedApp)
        }
        
        let backupAction = UIAction(title: L("Tạo bản sao lưu", "Create Backup", "创建备份"), image: UIImage(systemName: "doc.on.doc")) { (action) in
            self.backup(installedApp)
        }
        
        let exportRawBackupAction = UIAction(title: L("Xuất thư mục gốc (Raw)", "Export Raw Folder", "导出原始文件夹 (Raw)"), image: UIImage(systemName: "folder")) { (action) in
            self.exportBackup(for: installedApp, asZip: false)
        }
        
        let exportZipBackupAction = UIAction(title: L("Xuất tệp nén (ZIP)", "Export ZIP Archive", "导出压缩包 (ZIP)"), image: UIImage(systemName: "doc.zipper") ?? UIImage(systemName: "archivebox")) { (action) in
            self.exportBackup(for: installedApp, asZip: true)
        }
        
        let exportBackupMenu = UIMenu(title: L("Xuất bản sao lưu", "Export Backup", "导出备份"), image: UIImage(systemName: "arrow.up.doc"), children: [exportRawBackupAction, exportZipBackupAction])
        
        let importRawBackupAction = UIAction(title: L("Nhập thư mục gốc (Raw)", "Import Raw Folder", "导入原始文件夹 (Raw)"), image: UIImage(systemName: "folder")) { (action) in
            self.importBackup(for: installedApp, isZip: false)
        }
        
        let importZipBackupAction = UIAction(title: L("Nhập tệp nén (ZIP)", "Import ZIP Archive", "导入压缩包 (ZIP)"), image: UIImage(systemName: "doc.zipper") ?? UIImage(systemName: "archivebox")) { (action) in
            self.importBackup(for: installedApp, isZip: true)
        }
        
        let importBackupMenu = UIMenu(title: L("Nhập bản sao lưu", "Import Backup", "导入备份"), image: UIImage(systemName: "arrow.down.doc"), children: [importRawBackupAction, importZipBackupAction])
        
        let restoreBackupAction = UIAction(title: L("Khôi phục bản sao lưu", "Restore Backup", "恢复备份"), image: UIImage(systemName: "arrow.down.doc")) { (action) in
            self.restore(installedApp)
        }

        let restorePreviousBackupAction = UIAction(title: L("Khôi phục bản sao lưu liền trước", "Restore Previous Backup", "恢复上一次备份"), image: UIImage(systemName: "arrow.down.doc")) { (action) in
            self.restorePreviousBackup(for: installedApp)
        }
        
        let deleteBackupAction = UIAction(title: L("Xóa bản sao lưu", "Delete Backup", "删除备份"), image: UIImage(systemName: "trash"), attributes: .destructive) { (action) in
            self.deleteBackup(for: installedApp)
        }
        
        let chooseIconAction = UIAction(title: L("Chọn từ Thư viện ảnh", "Choose from Photos", "从相册选择"), image: UIImage(systemName: "photo")) { (action) in
            self.chooseIcon(for: installedApp)
        }
        
        let removeIconAction = UIAction(title: L("Khôi phục biểu tượng gốc", "Restore Default Icon", "恢复默认图标"), image: UIImage(systemName: "trash"), attributes: [.destructive]) { (action) in
            self.changeIcon(for: installedApp, to: nil)
        }
        
        let infoAction = UIAction(title: L("Thông tin chi tiết", "App Info", "应用详情"), image: UIImage(systemName: "info.circle")) { [weak self] (action) in
            self?.showAppInfo(installedApp)
        }
        
        var changeIconActions = [chooseIconAction]
        if installedApp.hasAlternateIcon
        {
            changeIconActions.append(removeIconAction)
        }
        
        let changeIconMenu = UIMenu(title: L("Đổi biểu tượng (Icon)", "Change App Icon", "更换应用图标"), image: UIImage(systemName: "photo"), children: changeIconActions)
        
        var backupSubmenuActions = [UIMenuElement]()
        
        if installedApp.isActive
        {
            backupSubmenuActions.append(backupAction)
        }
        else if UTType(installedApp.installedAppUTI) != nil, !UserDefaults.standard.isLegacyDeactivationSupported
        {
            backupSubmenuActions.append(backupAction)
        }
                
        if let backupDirectoryURL = FileManager.default.backupDirectoryURL(for: installedApp)
        {
            var backupExists = false
            var outError: NSError? = nil
            
            self.coordinator.coordinate(readingItemAt: backupDirectoryURL, options: [.withoutChanges], error: &outError) { (backupDirectoryURL) in

                #if DEBUG && targetEnvironment(simulator)
                backupExists = true
                #else
                backupExists = FileManager.default.fileExists(atPath: backupDirectoryURL.path)
                #endif
            }
            
            if backupExists
            {
                backupSubmenuActions.append(exportBackupMenu)
                
                if installedApp.isActive
                {
                    backupSubmenuActions.append(restoreBackupAction)
                }
                
                backupSubmenuActions.append(deleteBackupAction)
            }
            else if let error = outError
            {
                debugLog("Unable to check if backup exists: \(error)")
            }
        }
        
        if installedApp.isActive
        {
            backupSubmenuActions.append(importBackupMenu)
        }
        
        if FileManager.default.fileExists(atPath: getPreviousBackupURL(installedApp).path){
            backupSubmenuActions.append(restorePreviousBackupAction)
        }
        
        let backupMenu = UIMenu(title: L("Sao lưu & Khôi phục", "Backup & Restore", "备份与恢复"), image: UIImage(systemName: "archivebox"), children: backupSubmenuActions)
        
        let setProfileAction = UIAction(title: L("Đổi hồ sơ cấu hình (Profile)", "Change Provisioning Profile", "更换描述文件 (Profile)"), image: UIImage(systemName: "doc.badge.gearshape")) { [weak self] _ in
            self?.presentSetProfileAlert(for: installedApp)
        }
        
        let resetProfileAction = UIAction(title: L("Đặt lại hồ sơ mặc định", "Reset to Default Profile", "重置为默认描述文件"), image: UIImage(systemName: "arrow.counterclockwise")) { [weak self] _ in
            self?.resetProfile(for: installedApp)
        }
        
        var profileSubmenuActions: [UIMenuElement] = [setProfileAction]
        if ProfileManager.shared.getAssignedProfile(for: installedApp.bundleIdentifier) != nil || installedApp.certificateSerialNumber != nil {
            profileSubmenuActions.append(resetProfileAction)
        }
        let profileMenu = UIMenu(title: L("Hồ sơ cấu hình (Profile)", "Provisioning Profile", "描述文件 (Profile)"), image: UIImage(systemName: "doc.plaintext"), children: profileSubmenuActions)
        
        if installedApp.resignedBundleIdentifier.isAltStoreAppID
        {
            actions = [refreshAction, resignAction, reinstallMenu, profileMenu, changeIconMenu]
        }
        else
        {
            if installedApp.isActive
            {
                actions.append(openMenu)
                actions.append(refreshAction)
                actions.append(resignAction)
                actions.append(reinstallMenu)
                actions.append(profileMenu)
            }
            else
            {
                actions.append(activateAction)
                actions.append(resignAction)
                actions.append(reinstallMenu)
                actions.append(profileMenu)
            }
            
            if installedApp.isActive
            {
                actions.append(jitAction)
            }
            
            actions.append(changeIconMenu)
            
            if !backupSubmenuActions.isEmpty
            {
                actions.append(backupMenu)
            }
            
            if installedApp.isActive
            {
                if installedApp.bundleIdentifier != StoreApp.altstoreAppID
                {
                    actions.append(deactivateAction)
                    actions.append(deleteAppAction)
                }
            }
            
            #if DEBUG && targetEnvironment(simulator)
            if installedApp.bundleIdentifier != StoreApp.altstoreAppID
            {
                actions.append(removeAction)
            }
            #else
            
            if (UserDefaults.standard.legacySideloadedApps ?? []).contains(installedApp.bundleIdentifier)
            {
                actions.append(removeAction)
            }
            else if !UserDefaults.standard.isLegacyDeactivationSupported && !installedApp.isActive
            {
                actions.append(removeAction)
            }
            
            #endif
        }
        
        actions.append(infoAction)
        
        let orderedActions = [
            openMenu,
            refreshAction,
            resignAction,
            reinstallMenu,
            profileMenu,
            activateAction,
            jitAction,
            changeIconMenu,
            backupMenu,
            infoAction,
            deactivateAction,
            deleteAppAction,
            removeAction,
        ]
        
        actions = orderedActions.filter{ action in actions.contains(action)}
        
        var title: String?
                
        if let storeApp = installedApp.storeApp, storeApp.isPledgeRequired, !storeApp.isPledged
        {
            let error = OperationError.pledgeInactive(appName: installedApp.name)
            title = error.localizedDescription
            
            let allowedActions: Set<UIMenuElement> = [
                openMenu,
                deactivateAction,
                removeAction,
                backupMenu,
                infoAction
            ]
            
            for action in actions where !allowedActions.contains(action)
            {
                if let action = action as? UIAction
                {
                    action.attributes = .disabled
                }
                else if let menu = action as? UIMenu
                {
                    for case let action as UIAction in menu.children
                    {
                        action.attributes = .disabled
                    }
                }
            }
        }
        
        let menu = UIMenu(title: title ?? "", children: actions)
        return menu
    }
    
    #if !os(tvOS)
    override func collectionView(_ collectionView: UICollectionView, contextMenuConfigurationForItemAt indexPath: IndexPath, point: CGPoint) -> UIContextMenuConfiguration?
    {
        guard !self.isRefreshingAllApps else { return nil }
        
        let section = Section(rawValue: indexPath.section)!
        switch section
        {
        case .updates, .noUpdates: return nil
        case .activeApps, .inactiveApps:
            let installedApp = self.dataSource.item(at: indexPath)
            guard !AppManager.shared.isActivelyManagingApp(withBundleID: installedApp.bundleIdentifier) else { return nil }
            
            return UIContextMenuConfiguration(identifier: indexPath as NSIndexPath, previewProvider: nil) { (suggestedActions) -> UIMenu? in
                let menu = self.contextMenu(for: installedApp)
                return menu
            }
        }
    }
    
    override func collectionView(_ collectionView: UICollectionView, previewForHighlightingContextMenuWithConfiguration configuration: UIContextMenuConfiguration) -> UITargetedPreview?
    {
        guard let indexPath = configuration.identifier as? NSIndexPath else { return nil }
        guard let cell = collectionView.cellForItem(at: indexPath as IndexPath) as? InstalledAppCollectionViewCell else { return nil }
        
        let parameters = UIPreviewParameters()
        parameters.backgroundColor = .clear
        parameters.visiblePath = UIBezierPath(roundedRect: cell.bannerView.bounds, cornerRadius: cell.bannerView.layer.cornerRadius)
        
        let preview = UITargetedPreview(view: cell.bannerView, parameters: parameters)
        return preview
    }
    
    override func collectionView(_ collectionView: UICollectionView, previewForDismissingContextMenuWithConfiguration configuration: UIContextMenuConfiguration) -> UITargetedPreview?
    {
        return self.collectionView(collectionView, previewForHighlightingContextMenuWithConfiguration: configuration)
    }
    #endif
}

extension MyAppsViewController: UICollectionViewDelegateFlowLayout
{
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize
    {
        let section = Section.allCases[indexPath.section]
        switch section
        {
        case .noUpdates:
            return .zero
            
        case .updates:
            let item = self.dataSource.item(at: indexPath)
            
            if let previousHeight = self.cachedUpdateSizes[item.bundleIdentifier]
            {
                return previousHeight
            }
            
            self.prototypeUpdateCell.frame.size.width = collectionView.bounds.width
            
            self.dataSource.cellConfigurationHandler(self.prototypeUpdateCell, item, indexPath)
            
            let size = self.prototypeUpdateCell.systemLayoutSizeFitting(CGSize(width: collectionView.frame.width, height: UIView.layoutFittingCompressedSize.height),
                                                                        withHorizontalFittingPriority: .required,
                                                                        verticalFittingPriority: .fittingSizeLevel)
            
            self.cachedUpdateSizes[item.bundleIdentifier] = size
            return size
            
        case .activeApps, .inactiveApps:
            return CGSize(width: collectionView.bounds.width, height: 88)
        }
    }
    
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, referenceSizeForHeaderInSection section: Int) -> CGSize
    {
        let section = Section.allCases[section]
        switch section
        {
        case .noUpdates: return .zero
        case .updates:
            let height: CGFloat = (self.updatesDataSource.fetchedResultsController.fetchedObjects?.count ?? 0 > maximumCollapsedUpdatesCount) ? 28 : 0
            return CGSize(width: collectionView.bounds.width, height: height)
            
        case .activeApps: return CGSize(width: collectionView.bounds.width, height: 34)
        case .inactiveApps where self.inactiveAppsDataSource.itemCount == 0: return .zero
        case .inactiveApps: return CGSize(width: collectionView.bounds.width, height: 34)
        }
    }
    
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, referenceSizeForFooterInSection section: Int) -> CGSize
    {
        let section = Section.allCases[section]
        
        func appIDsFooterSize() -> CGSize
        {
            guard self.activeTeam != nil || self.resolveCurrentManagedTeam() != nil else { return .zero }
            // Đã thu gọn chiều cao khung Footer chứa nút "Xem danh sách App ID"
            return CGSize(width: collectionView.bounds.width, height: 48.0)
        }
        
        switch section
        {
        case .noUpdates: return .zero
        case .updates: return .zero
            
        case .activeApps where self.inactiveAppsDataSource.itemCount == 0: return appIDsFooterSize()
        case .activeApps: return .zero
            
        case .inactiveApps where self.inactiveAppsDataSource.itemCount == 0: return .zero
        case .inactiveApps: return appIDsFooterSize()
        }
    }
    
    func collectionView(_ myCV: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, insetForSectionAt section: Int) -> UIEdgeInsets
    {
        let section = Section.allCases[section]
        switch section
        {
        case .noUpdates: return .zero
        case .updates where self.updatesDataSource.itemCount == 0: return .zero
        default: return UIEdgeInsets(top: 12, left: 0, bottom: 20, right: 0)
        }
    }
}

#if !os(tvOS)
extension MyAppsViewController: UICollectionViewDragDelegate
{
    func collectionView(_ collectionView: UICollectionView, itemsForBeginning session: UIDragSession, at indexPath: IndexPath) -> [UIDragItem]
    {
        return []
    }
    
    func collectionView(_ collectionView: UICollectionView, dragPreviewParametersForItemAt indexPath: IndexPath) -> UIDragPreviewParameters?
    {
        guard let cell = collectionView.cellForItem(at: indexPath as IndexPath) as? InstalledAppCollectionViewCell else { return nil }
        
        let parameters = UIDragPreviewParameters()
        parameters.backgroundColor = .clear
        parameters.visiblePath = UIBezierPath(roundedRect: cell.bannerView.frame, cornerRadius: cell.bannerView.layer.cornerRadius)
        
        return parameters
    }
    
    func collectionView(_ collectionView: UICollectionView, dragSessionDidEnd session: UIDragSession)
    {
        let previousDestinationIndexPath = self.dropDestinationIndexPath
        self.dropDestinationIndexPath = nil
        
        if let indexPath = previousDestinationIndexPath
        {
            self.updateCell(at: indexPath)
        }
    }
}

extension MyAppsViewController: UICollectionViewDropDelegate
{
    func collectionView(_ collectionView: UICollectionView, canHandle session: UIDropSession) -> Bool
    {
        return session.localDragSession != nil
    }
    
    func collectionView(_ collectionView: UICollectionView, dropSessionDidUpdate session: UIDropSession, withDestinationIndexPath destinationIndexPath: IndexPath?) -> UICollectionViewDropProposal
    {
        guard
            !UserDefaults.standard.isAppLimitDisabled,
            let activeAppsLimit = UserDefaults.standard.activeAppsLimit,
            let installedApp = session.items.first?.localObject as? InstalledApp
        else { return UICollectionViewDropProposal(operation: .cancel) }
        
        guard
            let activeAppsHeaderAttributes = collectionView.layoutAttributesForSupplementaryElement(ofKind: UICollectionView.elementKindSectionHeader, at: IndexPath(item: 0, section: Section.activeApps.rawValue)),
            let inactiveAppsHeaderAttributes = collectionView.layoutAttributesForSupplementaryElement(ofKind: UICollectionView.elementKindSectionHeader, at: IndexPath(item: 0, section: Section.inactiveApps.rawValue))
        else { return UICollectionViewDropProposal(operation: .cancel) }
        
        var dropDestinationIndexPath: IndexPath? = nil
        
        defer
        {
            if dropDestinationIndexPath != self.dropDestinationIndexPath
            {
                let previousIndexPath = self.dropDestinationIndexPath
                self.dropDestinationIndexPath = dropDestinationIndexPath
                
                let indexPaths = [previousIndexPath, dropDestinationIndexPath].compactMap { $0 }
                
                let propertyAnimator = UIViewPropertyAnimator(springTimingParameters: UISpringTimingParameters()) {
                    for indexPath in indexPaths
                    {
                        self.updateCell(at: indexPath)
                    }
                }
                propertyAnimator.startAnimation()
            }
        }
        
        let point = session.location(in: collectionView)
        
        if installedApp.isActive
        {
            if point.y > inactiveAppsHeaderAttributes.frame.minY
            {
                return UICollectionViewDropProposal(operation: .copy, intent: .insertAtDestinationIndexPath)
            }
            else if point.y > activeAppsHeaderAttributes.frame.minY
            {
                return UICollectionViewDropProposal(operation: .move, intent: .insertAtDestinationIndexPath)
            }
            else
            {
                return UICollectionViewDropProposal(operation: .cancel)
            }
        }
        else
        {
            guard point.y > activeAppsHeaderAttributes.frame.minY else {
                return UICollectionViewDropProposal(operation: .cancel)
            }
            
            guard point.y < inactiveAppsHeaderAttributes.frame.minY else {
                return UICollectionViewDropProposal(operation: .move, intent: .insertAtDestinationIndexPath)
            }
            
            let activeAppsCount = (self.activeAppsDataSource.fetchedResultsController.fetchedObjects ?? []).map { $0.requiredActiveSlots }.reduce(0, +)
            let availableActiveApps = max(activeAppsLimit - activeAppsCount, 0)
            
            if installedApp.requiredActiveSlots <= availableActiveApps
            {
                return UICollectionViewDropProposal(operation: .copy, intent: .insertAtDestinationIndexPath)
            }
            else
            {
                guard let indexPath = collectionView.indexPathForItem(at: point), indexPath.section == Section.activeApps.rawValue else {
                    return UICollectionViewDropProposal(operation: .cancel)
                }
                
                let installedApp = self.dataSource.item(at: indexPath)
                guard installedApp.bundleIdentifier != StoreApp.altstoreAppID else {
                    return UICollectionViewDropProposal(operation: .forbidden, intent: .insertIntoDestinationIndexPath)
                }
                
                dropDestinationIndexPath = indexPath
                return UICollectionViewDropProposal(operation: .move, intent: .insertIntoDestinationIndexPath)
            }
        }
    }
    
    func collectionView(_ collectionView: UICollectionView, performDropWith coordinator: UICollectionViewDropCoordinator)
    {
        guard let installedApp = coordinator.session.items.first?.localObject as? InstalledApp else { return }
        guard let destinationIndexPath = coordinator.destinationIndexPath else { return }
        
        if installedApp.isActive
        {
            guard destinationIndexPath.section == Section.inactiveApps.rawValue else { return }
            self.deactivate(installedApp)
        }
        else
        {
            guard destinationIndexPath.section == Section.activeApps.rawValue else { return }
            
            switch coordinator.proposal.intent
            {
            case .insertIntoDestinationIndexPath:
                installedApp.isActive = true
                
                let previousInstalledApp = self.dataSource.item(at: destinationIndexPath)
                self.deactivate(previousInstalledApp) { (result) in
                    installedApp.managedObjectContext?.perform {
                        switch result
                        {
                        case .failure: installedApp.isActive = false
                        case .success: self.activate(installedApp)
                        }
                    }
                }
                
            case .insertAtDestinationIndexPath:
                self.activate(installedApp)
                
            case .unspecified: break
            @unknown default: break
            }
        }
    }
}
#endif

extension MyAppsViewController: NSFetchedResultsControllerDelegate
{
    func controllerWillChangeContent(_ controller: NSFetchedResultsController<NSFetchRequestResult>)
    {
        guard let dataSource = self.dataSource(for: controller) else { return }
        
        if self.collectionView.window != nil
        {
            switch dataSource
            {
            case self.activeAppsDataSource: self.didChangeActiveApps = false
            case self.updatesDataSource where !_viewDidAppear:
                self.collectionView.performBatchUpdates(nil, completion: nil)
                
            default: break
            }
        }
        
        dataSource.controllerWillChangeContent(controller)
    }
    
    func controller(_ controller: NSFetchedResultsController<NSFetchRequestResult>, didChange sectionInfo: NSFetchedResultsSectionInfo, atSectionIndex sectionIndex: Int, for type: NSFetchedResultsChangeType)
    {
        guard let dataSource = self.dataSource(for: controller) else { return }
        
        dataSource.controller(controller, didChange: sectionInfo, atSectionIndex: sectionIndex, for: type)
    }
    
    func controller(_ controller: NSFetchedResultsController<NSFetchRequestResult>, didChange anObject: Any, at indexPath: IndexPath?, for type: NSFetchedResultsChangeType, newIndexPath: IndexPath?)
    {
        guard let dataSource = self.dataSource(for: controller) else { return }
        
        switch dataSource
        {
        case self.activeAppsDataSource where type == .insert || type == .delete:
            self.didChangeActiveApps = true
            
        default: break
        }
        
        dataSource.controller(controller, didChange: anObject, at: indexPath, for: type, newIndexPath: newIndexPath)
    }
    
    func controllerDidChangeContent(_ controller: NSFetchedResultsController<NSFetchRequestResult>)
    {
        guard let dataSource = self.dataSource(for: controller) else { return }
        
        if self.collectionView.window != nil
        {
            switch dataSource
            {
            case self.activeAppsDataSource, self.inactiveAppsDataSource:
                DispatchQueue.main.async {
                    let inactiveAppsCount = self.inactiveAppsDataSource.itemCount
                    if (inactiveAppsCount == 0) != (self.previousInactiveAppsCount == 0)
                    {
                        self.previousInactiveAppsCount = inactiveAppsCount
                        if let headerView = self.collectionView.supplementaryView(forElementKind: UICollectionView.elementKindSectionHeader, at: IndexPath(item: 0, section: Section.inactiveApps.rawValue)) {
                            headerView.isHidden = (inactiveAppsCount == 0)
                        }
                        self.collectionView.collectionViewLayout.invalidateLayout()
                    }
                    else
                    {
                        self.previousInactiveAppsCount = inactiveAppsCount
                    }
                    
                    if dataSource == self.activeAppsDataSource && self.didChangeActiveApps {
                        self.update()
                    }
                }
                
            case self.updatesDataSource:
                let previousUpdateCount = self.collectionView.numberOfItems(inSection: Section.updates.rawValue)
                let updateCount = Int(self.updatesDataSource.itemCount)
                
                if previousUpdateCount > 0 && updateCount == 0
                {
                    self.updateUnsupportedUpdates()
                }
            
            default: break
            }
        }
        
        dataSource.controllerDidChangeContent(controller)
    }
    
    private func dataSource(for controller: NSFetchedResultsController<NSFetchRequestResult>) -> FetchedResultsCollectionViewPrefetchingDataSource<InstalledApp, UIImage>?
    {
        switch controller
        {
        case self.updatesDataSource.fetchedResultsController: return self.updatesDataSource
        case self.activeAppsDataSource.fetchedResultsController: return self.activeAppsDataSource
        case self.inactiveAppsDataSource.fetchedResultsController: return self.inactiveAppsDataSource
        default: return nil
        }
    }
}

#if !os(tvOS)
extension MyAppsViewController: UIDocumentPickerDelegate
{
    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL])
    {
        guard let fileURL = urls.first else { return }
        
        InstallAppDialog.present(ipaURL: fileURL, from: self) { [weak self] in
            self?.sideloadApp(at: fileURL) { (result) in
                debugLog("Sideloaded app at \(fileURL) with result: \(result)")
            }
        }
    }
}
#endif

extension MyAppsViewController: UIViewControllerPreviewingDelegate
{
    @available(iOS, deprecated: 13.0)
    func previewingContext(_ previewingContext: UIViewControllerPreviewing, viewControllerForLocation location: CGPoint) -> UIViewController?
    {
        guard
            let indexPath = self.collectionView.indexPathForItem(at: location),
            let cell = self.collectionView.cellForItem(at: indexPath)
        else { return nil }
        
        let section = Section.allCases[indexPath.section]
        switch section
        {
        case .updates:
            previewingContext.sourceRect = cell.frame
            
            let app = self.dataSource.item(at: indexPath)
            guard let storeApp = app.storeApp else { return nil}
            
            let appViewController = AppViewController.makeAppViewController(app: storeApp)
            return appViewController
            
        default: return nil
        }
    }
    
    @available(iOS, deprecated: 13.0)
    func previewingContext(_ previewingContext: UIViewControllerPreviewing, commit viewControllerToCommit: UIViewController)
    {
        let point = CGPoint(x: previewingContext.sourceRect.midX, y: previewingContext.sourceRect.midY)
        guard let indexPath = self.collectionView.indexPathForItem(at: point), let cell = self.collectionView.cellForItem(at: indexPath) else { return }
        
        self.performSegue(withIdentifier: "showUpdate", sender: cell)
    }
}

#if !os(tvOS)
extension MyAppsViewController: UIImagePickerControllerDelegate
{
    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any])
    {
        defer {
            picker.dismiss(animated: true, completion: nil)
            self._imagePickerInstalledApp = nil
        }
        
        guard let image = info[.editedImage] as? UIImage, let installedApp = self._imagePickerInstalledApp else { return }
        self.changeIcon(for: installedApp, to: image)
    }
    
    func imagePickerControllerDidCancel(_ picker: UIImagePickerController)
    {
        picker.dismiss(animated: true, completion: nil)
        self._imagePickerInstalledApp = nil
    }
}
#endif

extension MyAppsViewController {
    private func presentSetProfileAlert(for installedApp: InstalledApp) {
        let picker = SelectProfileViewController(installedApp: installedApp)
        picker.onSelectProfile = { [weak self] profile in
            self?.setProfile(profile, for: installedApp)
        }
        picker.present(from: self)
    }

    private func setProfile(_ profile: ALTProvisioningProfile, for installedApp: InstalledApp) {
        ProfileManager.shared.setAssignedProfile(profile, for: installedApp.bundleIdentifier)
        let matchingCert = ProfileManager.shared.getMatchingCertificate(for: profile)
        let context = DatabaseManager.shared.viewContext
        context.performAndWait {
            installedApp.certificateSerialNumber = matchingCert?.serialNumber
            try? context.save()
        }
        self.resign(installedApp)
    }

    private func resetProfile(for installedApp: InstalledApp) {
        ProfileManager.shared.setAssignedProfile(nil, for: installedApp.bundleIdentifier)
        let context = DatabaseManager.shared.viewContext
        context.performAndWait {
            installedApp.certificateSerialNumber = nil
            try? context.save()
        }
        self.resign(installedApp)
    }
}
