
//
//  ErrorLogViewController.swift
//  AltStore
//
//  Created by Riley Testut on 9/6/22.
//  Copyright © 2022 Riley Testut. All rights reserved.
//

@preconcurrency import UIKit
import CoreData
import Nuke
import SwiftUI

// MARK: - 🌐 HỆ THỐNG ĐA NGÔN NGỮ (VIỆT - ANH - TRUNG) ĐỒNG BỘ TỨC THÌ VỚI TAB CÀI ĐẶT
private enum ErrorLogLanguage: String {
    case vi = "vi"
    case en = "en"
    case zh = "zh"

    static var current: ErrorLogLanguage {
        let keys = ["AppLanguage", "SelectedLanguage", "SideStoreLanguage", "language", "app_language"]
        for key in keys {
            if let raw = UserDefaults.standard.string(forKey: key)?.lowercased(), !raw.isEmpty {
                if raw.hasPrefix("zh") || raw.contains("chinese") || raw.contains("중") || raw.contains("中") {
                    return .zh
                }
                if raw.hasPrefix("en") || raw.contains("english") {
                    return .en
                }
                if raw.hasPrefix("vi") || raw.contains("viet") {
                    return .vi
                }
            }
        }
        return .vi
    }

    var locale: Locale {
        switch self {
        case .vi: return Locale(identifier: "vi_VN")
        case .en: return Locale(identifier: "en_US")
        case .zh: return Locale(identifier: "zh_CN")
        }
    }
}

private struct ErrorLogL10n {
    static func tr(_ vi: String, _ en: String, _ zh: String) -> String {
        switch ErrorLogLanguage.current {
        case .vi: return vi
        case .en: return en
        case .zh: return zh
        }
    }

    // Hero Banner & Placeholder
    static var heroTitle: String {
        tr("Nhật Ký Lỗi Hệ Thống", "System Error Log", "系统错误日志")
    }
    static var heroSubtitle: String {
        tr(
            "Theo dõi và chẩn đoán chi tiết các sự cố phát sinh khi cài đặt IPA hoặc làm mới ứng dụng",
            "Track and diagnose issues that occur when installing IPAs or refreshing apps",
            "跟踪并详细诊断安装 IPA 或刷新应用时发生的问题"
        )
    }
    static var placeholderTitle: String {
        tr("✓ Hệ Thống Hoạt Động Ổn Định", "✓ System Running Smoothly", "✓ 系统运行稳定")
    }
    static var placeholderDetail: String {
        tr(
            "Nhật ký hiện đang trống.\nMọi sự cố phát sinh khi cài đặt IPA hoặc làm mới (Refresh) ứng dụng sẽ được ghi lại tại đây.",
            "The error log is currently empty.\nAny issues that occur while installing IPAs or refreshing apps will be recorded here.",
            "当前日志为空。\n安装 IPA 或刷新（Refresh）应用时发生的任何问题都将记录在此处。"
        )
    }

    // Buttons & Dates
    static var seeMore: String {
        tr("Xem thêm", "More", "展开")
    }
    static var today: String {
        tr("Hôm nay", "Today", "今天")
    }
    static var yesterday: String {
        tr("Hôm qua", "Yesterday", "昨天")
    }
    static var deleteAction: String {
        tr("Xóa", "Delete", "删除")
    }
    static var cancelAction: String {
        tr("Hủy", "Cancel", "取消")
    }

    // Alerts
    static var clearAllTitle: String {
        tr("Xóa toàn bộ nhật ký lỗi?", "Clear All Error Logs?", "清除所有错误日志？")
    }
    static var clearAllMessage: String {
        tr(
            "Thao tác này sẽ xóa vĩnh viễn tất cả lịch sử báo lỗi cài đặt IPA và làm mới ứng dụng.",
            "This will permanently delete all IPA installation and app refresh error history.",
            "此操作将永久删除所有 IPA 安装和应用刷新错误历史记录。"
        )
    }
    static var clearAllConfirmBarTitle: String {
        tr(
            "Bạn có chắc chắn muốn xóa toàn bộ nhật ký lỗi?",
            "Are you sure you want to clear all error logs?",
            "您确定要清除所有错误日志吗？"
        )
    }
    static var clearAllButton: String {
        tr("Xóa tất cả nhật ký", "Clear All Logs", "清除所有日志")
    }
    static var failedToClearTitle: String {
        tr("Không thể xóa nhật ký lỗi", "Failed to Clear Error Log", "无法清除错误日志")
    }

    // Context Menu
    static var contextMenuTitle: String {
        tr("Tùy chọn lỗi", "Error Options", "错误选项")
    }
    static var copyErrorMessage: String {
        tr("Sao chép nội dung lỗi", "Copy Error Message", "复制错误内容")
    }
    static var copyErrorCode: String {
        tr("Sao chép mã lỗi (Code)", "Copy Error Code", "复制错误代码")
    }
    static var searchFAQ: String {
        tr("Tra cứu hướng dẫn sửa lỗi (FAQ)", "Search FAQ & Troubleshooting", "查询常见问题与修复指南 (FAQ)")
    }
    static var viewMoreDetails: String {
        tr("Xem chi tiết kỹ thuật", "View Technical Details", "查看技术详情")
    }
    static var defaultFailureTitle: String {
        tr("Thao tác thất bại", "Operation Failed", "操作失败")
    }
}

// MARK: - 🎨 BỘ GIAO DIỆN CHUẨN CSS THEME (ĐỒNG BỘ 100% VỚI TOÀN BỘ ỨNG DỤNG & CHỮ ĐEN TUYỀN)
private struct ErrorLogCSSTheme {
    static let white = UIColor.white
    static let pureBlack = UIColor.black                                                      // #000000 (Chữ đen tuyền độ tương phản tuyệt đối)
    static let light = UIColor(red: 245/255, green: 248/255, blue: 255/255, alpha: 1.0)       // #f5f8ff (Đồng bộ innerRowBackground)
    static let border = UIColor(red: 220/255, green: 226/255, blue: 236/255, alpha: 1.0)      // #dce2ec (Viền chuẩn toàn hệ thống)
    static let innerBorder = UIColor(red: 222/255, green: 229/255, blue: 240/255, alpha: 1.0) // #dee5f0
    static let blue = UIColor(red: 0/255, green: 123/255, blue: 255/255, alpha: 1.0)          // #007bff (--primary-blue)
    static let purple = UIColor(red: 111/255, green: 66/255, blue: 193/255, alpha: 1.0)       // #6f42c1 (--primary-purple)
    static let green = UIColor(red: 40/255, green: 167/255, blue: 69/255, alpha: 1.0)         // #28a745 (--primary-green)
    static let magenta = UIColor(red: 255/255, green: 0/255, blue: 255/255, alpha: 1.0)       // #ff00ff
    static let danger = UIColor(red: 220/255, green: 53/255, blue: 69/255, alpha: 1.0)       // #dc3545
    static let dark = UIColor.black                                                           // #000000

    // Gradient Background (#f3e0ff -> #e0f7ff)
    static let bgGradientStart = UIColor(red: 243/255, green: 224/255, blue: 255/255, alpha: 1.0).cgColor
    static let bgGradientEnd = UIColor(red: 224/255, green: 247/255, blue: 255/255, alpha: 1.0).cgColor

    // Hero Gradient (rgba(0,123,255,.95) -> rgba(111,66,193,.92))
    static let heroStart = UIColor(red: 0/255, green: 123/255, blue: 255/255, alpha: 0.95).cgColor
    static let heroEnd = UIColor(red: 111/255, green: 66/255, blue: 193/255, alpha: 0.92).cgColor

    static let cornerRadius: CGFloat = 18.0
    static let innerCornerRadius: CGFloat = 14.0
    /// Khoảng cách lề ngang chuẩn từ mép màn hình vào khung Banner & khung Lỗi
    static let cardHorizontalInset: CGFloat = 16.0
    /// Khoảng cách đệm từ viền khung lỗi vào chữ bên trong
    static let cardInnerPadding: CGFloat = 16.0
}

// MARK: - 🌈 LỚP NỀN GRADIENT CỐ ĐỊNH
private final class ErrorLogGradientBackgroundView: UIView {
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
        self.isUserInteractionEnabled = false
        guard let gradientLayer = self.layer as? CAGradientLayer else { return }
        gradientLayer.colors = [ErrorLogCSSTheme.bgGradientStart, ErrorLogCSSTheme.bgGradientEnd]
        gradientLayer.startPoint = CGPoint(x: 0.0, y: 0.0)
        gradientLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
    }
}

// MARK: - ➖ THANH GẠCH CHÂN GRADIENT XANH - TÍM (38x3.5pt ĐỒNG BỘ TOÀN HỆ THỐNG)
private final class ErrorLogAccentUnderlineView: UIView {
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
        gradientLayer.colors = [ErrorLogCSSTheme.blue.cgColor, ErrorLogCSSTheme.purple.cgColor]
        gradientLayer.startPoint = CGPoint(x: 0.0, y: 0.5)
        gradientLayer.endPoint = CGPoint(x: 1.0, y: 0.5)
        layer.cornerRadius = 1.75
        clipsToBounds = true
    }
}

final class ErrorLogViewController: UITableViewController
{
    private lazy var dataSource = self.makeDataSource()
    private var expandedErrorIDs = Set<NSManagedObjectID>()

    private var heroGradientLayer: CAGradientLayer?
    private weak var heroClipView: UIView?
    private weak var heroTitleLabel: UILabel?
    private weak var heroSubtitleLabel: UILabel?
    private var floatingClearAllButton: UIButton?
    private var lastAppliedLanguage: ErrorLogLanguage = ErrorLogLanguage.current

    private var isScrolling = false {
        didSet {
            guard self.isScrolling != oldValue else { return }
            self.updateButtonInteractivity()
        }
    }

    private lazy var timeFormatter: DateFormatter = {
        let dateFormatter = DateFormatter()
        dateFormatter.locale = ErrorLogLanguage.current.locale
        dateFormatter.dateStyle = .none
        dateFormatter.timeStyle = .short
        return dateFormatter
    }()

    private lazy var sectionDateFormatter: DateFormatter = {
        let dateFormatter = DateFormatter()
        dateFormatter.locale = ErrorLogLanguage.current.locale
        dateFormatter.dateStyle = .medium
        dateFormatter.timeStyle = .none
        return dateFormatter
    }()

    // Giữ nguyên @IBOutlet để Storyboard không bao giờ bị lỗi runtime
    @IBOutlet private var exportLogButton: UIBarButtonItem?
    @IBOutlet private var clearLogButton: UIBarButtonItem!

    private var _exportedLogURL: URL?

    #if !os(tvOS)
    override var preferredStatusBarStyle: UIStatusBarStyle {
        return .darkContent
    }
    #endif

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func viewDidLoad()
    {
        super.viewDidLoad()
        
        // Khóa giao diện Light Mode chuẩn CSS để không bao giờ bị hệ thống ép về nền đen
        self.overrideUserInterfaceStyle = .light
        self.view.overrideUserInterfaceStyle = .light
        self.tableView.overrideUserInterfaceStyle = .light
        
        // Ẩn tiêu đề mặc định để đồng bộ giao diện tràn viền với SettingsViewController
        self.title = nil
        self.navigationItem.title = nil
        #if !os(tvOS)
        self.navigationItem.largeTitleDisplayMode = .never
        #endif
        
        // Đồng bộ lề ngang của TableView để cell.contentView trong kiểu .insetGrouped khớp 16pt với Banner
        self.tableView.cellLayoutMarginsFollowReadableWidth = false
        self.tableView.directionalLayoutMargins = NSDirectionalEdgeInsets(
            top: 0,
            leading: ErrorLogCSSTheme.cardHorizontalInset,
            bottom: 0,
            trailing: ErrorLogCSSTheme.cardHorizontalInset
        )
        
        self.tableView.dataSource = self.dataSource
        self.dataSource.contentView = self.tableView
        self.tableView.prefetchDataSource = self.dataSource
        
        self.exportLogButton?.activityIndicatorView.color = .white
        
        if #unavailable(iOS 15)
        {
            self.navigationItem.rightBarButtonItems = [self.clearLogButton]
        }
        
        self.tableView.contentInset.top = 0
        self.tableView.contentInset.bottom = 50
        if #available(iOS 15.0, tvOS 15.0, *) {
            self.tableView.sectionHeaderTopPadding = 0
        }
        
        // ✨ KÍCH HOẠT GIAO DIỆN CSS THEME & LẮNG NGHE ĐỒNG BỘ NGÔN NGỮ TỨC THÌ ✨
        self.applySmartWebCSSTheme()
        self.registerLanguageChangeObservers()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        self.navigationController?.setNavigationBarHidden(true, animated: animated)
        
        // Làm mới dữ liệu từ viewContext để các lỗi vừa ghi từ backgroundContext hiện lên ngay lập tức
        DatabaseManager.shared.viewContext.refreshAllObjects()
        try? self.dataSource.fetchedResultsController.performFetch()
        
        // Cập nhật ngôn ngữ tức thì khi quay lại từ tab Cài đặt
        self.refreshLocalizedUI()
        
        self.enforceBrightGradientBackground()
        self.setupFloatingClearAllButton()
        self.updateFloatingClearAllButtonState()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        self.floatingClearAllButton?.removeFromSuperview()
        self.floatingClearAllButton = nil
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if let clipView = self.heroClipView {
            self.heroGradientLayer?.frame = clipView.bounds
        }
        self.enforceBrightGradientBackground()
        self.updateFloatingClearAllButtonState()
    }

    override func prepare(for segue: UIStoryboardSegue, sender: Any?)
    {
        guard let loggedError = sender as? LoggedError, segue.identifier == "showErrorDetails" else { return }
        
        let navigationController = segue.destination as! UINavigationController
        
        let errorDetailsViewController = navigationController.viewControllers.first as! ErrorDetailsViewController
        errorDetailsViewController.loggedError = loggedError
    }

    @IBAction private func unwindFromErrorDetails(_ segue: UIStoryboardSegue)
    {
    }
}

// MARK: - 🔄 ĐỒNG BỘ NGÔN NGỮ TỨC THÌ VỚI TAB CÀI ĐẶT
private extension ErrorLogViewController
{
    func registerLanguageChangeObservers() {
        let notificationNames = [
            Notification.Name("AppLanguageDidChangeNotification"),
            Notification.Name("LanguageChangedNotification"),
            Notification.Name("SideStoreLanguageDidChange"),
            UserDefaults.didChangeNotification
        ]
        for name in notificationNames {
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(handleLanguageChangedNotification(_:)),
                name: name,
                object: nil
            )
        }
    }

    @objc func handleLanguageChangedNotification(_ notification: Notification) {
        if notification.name == UserDefaults.didChangeNotification {
            let currentLang = ErrorLogLanguage.current
            guard currentLang != self.lastAppliedLanguage else { return }
        }
        DispatchQueue.main.async { [weak self] in
            self?.refreshLocalizedUI()
        }
    }

    func refreshLocalizedUI() {
        let currentLang = ErrorLogLanguage.current
        self.lastAppliedLanguage = currentLang
        self.timeFormatter.locale = currentLang.locale
        self.sectionDateFormatter.locale = currentLang.locale

        self.heroTitleLabel?.text = ErrorLogL10n.heroTitle
        self.heroSubtitleLabel?.text = ErrorLogL10n.heroSubtitle

        if let placeholderView = self.dataSource.placeholderView {
            self.styleBrightPlaceholderView(placeholderView)
        }
        if let bgPlaceholder = self.tableView.backgroundView as? PlaceholderView {
            self.styleBrightPlaceholderView(bgPlaceholder)
        }

        self.tableView.reloadData()
        self.enforceBrightGradientBackground()
        self.updateFloatingClearAllButtonState()
    }
}

// MARK: - ✨ HỆ THỐNG GIAO DIỆN CSS THEME & ĐA NGÔN NGỮ THÔNG BÁO LỖI
private extension ErrorLogViewController
{
    func applySmartWebCSSTheme() {
        // 1. Đảm bảo nền Gradient sáng luôn hoạt động kể cả khi có hay không có dữ liệu
        self.enforceBrightGradientBackground()
        self.tableView.separatorStyle = .none

        // 2. Tạo Hero Banner gọn gàng
        self.setupCSSHeroBanner()
    }

    /// Hàm giữ cho nền sáng Gradient không bao giờ bị biến thành nền đen khi xóa hết nhật ký
    func enforceBrightGradientBackground() {
        let fallbackBrightColor = UIColor(red: 235/255, green: 238/255, blue: 255/255, alpha: 1.0)
        self.view.backgroundColor = fallbackBrightColor
        self.tableView.backgroundColor = fallbackBrightColor
        
        // Nếu dataSource đang gắn PlaceholderView làm backgroundView (khi danh sách trống)
        if let placeholder = self.tableView.backgroundView, !(placeholder is ErrorLogGradientBackgroundView) {
            placeholder.overrideUserInterfaceStyle = .light
            placeholder.backgroundColor = .clear
            
            let bgTag = 991122
            if let existingGradient = placeholder.viewWithTag(bgTag) {
                existingGradient.frame = placeholder.bounds
                placeholder.sendSubviewToBack(existingGradient)
            } else {
                let gradientBg = ErrorLogGradientBackgroundView(frame: placeholder.bounds)
                gradientBg.tag = bgTag
                gradientBg.autoresizingMask = [.flexibleWidth, .flexibleHeight]
                placeholder.insertSubview(gradientBg, at: 0)
            }
        } else if self.tableView.backgroundView == nil {
            let bgView = ErrorLogGradientBackgroundView(frame: UIScreen.main.bounds)
            bgView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            self.tableView.backgroundView = bgView
        }
    }

    /// Trang trí giao diện Placeholder (khi xóa hết nhật ký) hài hòa với nền sáng CSS & chữ đen tuyền
    func styleBrightPlaceholderView(_ placeholderView: PlaceholderView) {
        placeholderView.overrideUserInterfaceStyle = .light
        placeholderView.backgroundColor = .clear
        
        // Lót trực tiếp nền Gradient sáng vào dưới đáy của PlaceholderView
        let bgTag = 991122
        if placeholderView.viewWithTag(bgTag) == nil {
            let gradientBg = ErrorLogGradientBackgroundView(frame: UIScreen.main.bounds)
            gradientBg.tag = bgTag
            gradientBg.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            placeholderView.insertSubview(gradientBg, at: 0)
        }
        
        // Chỉnh màu chữ đen tuyền và xanh chủ đạo sắc nét trên nền sáng (đa ngôn ngữ)
        placeholderView.textLabel.text = ErrorLogL10n.placeholderTitle
        placeholderView.textLabel.textColor = ErrorLogCSSTheme.blue
        if let roundedDesc = UIFont.systemFont(ofSize: 19, weight: .heavy).fontDescriptor.withDesign(.rounded) {
            placeholderView.textLabel.font = UIFont(descriptor: roundedDesc, size: 19)
        } else {
            placeholderView.textLabel.font = UIFont.systemFont(ofSize: 19, weight: .heavy)
        }
        
        placeholderView.detailTextLabel.text = ErrorLogL10n.placeholderDetail
        placeholderView.detailTextLabel.textColor = ErrorLogCSSTheme.pureBlack
        placeholderView.detailTextLabel.font = UIFont.systemFont(ofSize: 14, weight: .semibold)
        
        // Tạo thẻ Card trắng chuẩn CSS bao quanh cụm thông báo trống để chữ luôn rõ ràng, sang trọng
        if let stackView = placeholderView.textLabel.superview {
            let cardTag = 991133
            if placeholderView.viewWithTag(cardTag) == nil {
                let cardBg = UIView()
                cardBg.tag = cardTag
                cardBg.translatesAutoresizingMaskIntoConstraints = false
                cardBg.backgroundColor = ErrorLogCSSTheme.white
                cardBg.layer.cornerRadius = ErrorLogCSSTheme.cornerRadius
                if #available(iOS 13.0, *) {
                    cardBg.layer.cornerCurve = .continuous
                }
                cardBg.layer.borderWidth = 1.1
                cardBg.layer.borderColor = ErrorLogCSSTheme.border.cgColor
                cardBg.layer.shadowColor = ErrorLogCSSTheme.blue.cgColor
                cardBg.layer.shadowOffset = CGSize(width: 0, height: 6)
                cardBg.layer.shadowRadius = 14
                cardBg.layer.shadowOpacity = 0.09
                cardBg.isUserInteractionEnabled = false
                
                placeholderView.insertSubview(cardBg, belowSubview: stackView)
                NSLayoutConstraint.activate([
                    cardBg.leadingAnchor.constraint(equalTo: stackView.leadingAnchor, constant: -20),
                    cardBg.trailingAnchor.constraint(equalTo: stackView.trailingAnchor, constant: 20),
                    cardBg.topAnchor.constraint(equalTo: stackView.topAnchor, constant: -24),
                    cardBg.bottomAnchor.constraint(equalTo: stackView.bottomAnchor, constant: 24)
                ])
            }
        }
    }

    func setupCSSHeroBanner() {
        let headerContainer = UIView(frame: CGRect(x: 0, y: 0, width: self.tableView.bounds.width, height: 118))
        headerContainer.backgroundColor = .clear
        
        let heroCard = UIView()
        heroCard.translatesAutoresizingMaskIntoConstraints = false
        heroCard.layer.cornerRadius = ErrorLogCSSTheme.cornerRadius
        if #available(iOS 13.0, *) {
            heroCard.layer.cornerCurve = .continuous
        }
        heroCard.layer.masksToBounds = false
        heroCard.layer.shadowColor = ErrorLogCSSTheme.blue.cgColor
        heroCard.layer.shadowOffset = CGSize(width: 0, height: 7)
        heroCard.layer.shadowRadius = 14
        heroCard.layer.shadowOpacity = 0.26

        let clipView = UIView()
        clipView.translatesAutoresizingMaskIntoConstraints = false
        clipView.layer.cornerRadius = ErrorLogCSSTheme.cornerRadius
        if #available(iOS 13.0, *) {
            clipView.layer.cornerCurve = .continuous
        }
        clipView.clipsToBounds = true
        clipView.layer.borderWidth = 1.2
        clipView.layer.borderColor = UIColor.white.withAlphaComponent(0.32).cgColor
        self.heroClipView = clipView
        
        let gradient = CAGradientLayer()
        gradient.colors = [ErrorLogCSSTheme.heroStart, ErrorLogCSSTheme.heroEnd]
        gradient.startPoint = CGPoint(x: 0, y: 0)
        gradient.endPoint = CGPoint(x: 1, y: 1)
        clipView.layer.insertSublayer(gradient, at: 0)
        self.heroGradientLayer = gradient

        // Vòng tròn kính mờ trang trí góc trên bên phải đồng bộ
        let decorCircle = UIView()
        decorCircle.translatesAutoresizingMaskIntoConstraints = false
        decorCircle.backgroundColor = UIColor.white.withAlphaComponent(0.12)
        decorCircle.layer.cornerRadius = 60
        decorCircle.isUserInteractionEnabled = false
        clipView.addSubview(decorCircle)

        // Hàng Tiêu đề + Icon kính mờ
        let titleStack = UIStackView()
        titleStack.translatesAutoresizingMaskIntoConstraints = false
        titleStack.axis = .horizontal
        titleStack.spacing = 8
        titleStack.alignment = .center

        let iconBadge = UIView()
        iconBadge.translatesAutoresizingMaskIntoConstraints = false
        iconBadge.backgroundColor = UIColor.white.withAlphaComponent(0.22)
        iconBadge.layer.cornerRadius = 15

        let iconView = UIImageView()
        iconView.translatesAutoresizingMaskIntoConstraints = false
        let iconSymConfig = UIImage.SymbolConfiguration(pointSize: 14, weight: .bold)
        iconView.image = UIImage(systemName: "exclamationmark.shield.fill", withConfiguration: iconSymConfig)
        iconView.tintColor = .white
        iconBadge.addSubview(iconView)
        
        let titleLabel = UILabel()
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = ErrorLogL10n.heroTitle
        if let roundedDesc = UIFont.systemFont(ofSize: 22, weight: .heavy).fontDescriptor.withDesign(.rounded) {
            titleLabel.font = UIFont(descriptor: roundedDesc, size: 22)
        } else {
            titleLabel.font = UIFont.systemFont(ofSize: 22, weight: .heavy)
        }
        titleLabel.textColor = ErrorLogCSSTheme.white
        titleLabel.textAlignment = .center
        titleLabel.layer.shadowColor = UIColor.black.cgColor
        titleLabel.layer.shadowOffset = CGSize(width: 0, height: 2)
        titleLabel.layer.shadowRadius = 4
        titleLabel.layer.shadowOpacity = 0.28
        self.heroTitleLabel = titleLabel

        titleStack.addArrangedSubview(iconBadge)
        titleStack.addArrangedSubview(titleLabel)
        
        let subLabel = UILabel()
        subLabel.translatesAutoresizingMaskIntoConstraints = false
        subLabel.text = ErrorLogL10n.heroSubtitle
        subLabel.font = UIFont.systemFont(ofSize: 13, weight: .semibold)
        subLabel.textColor = ErrorLogCSSTheme.white.withAlphaComponent(0.96)
        subLabel.textAlignment = .center
        subLabel.numberOfLines = 2
        self.heroSubtitleLabel = subLabel
        
        clipView.addSubview(titleStack)
        clipView.addSubview(subLabel)
        heroCard.addSubview(clipView)
        headerContainer.addSubview(heroCard)
        
        NSLayoutConstraint.activate([
            heroCard.leadingAnchor.constraint(equalTo: headerContainer.leadingAnchor, constant: ErrorLogCSSTheme.cardHorizontalInset),
            heroCard.trailingAnchor.constraint(equalTo: headerContainer.trailingAnchor, constant: -ErrorLogCSSTheme.cardHorizontalInset),
            heroCard.topAnchor.constraint(equalTo: headerContainer.topAnchor, constant: 12),
            heroCard.bottomAnchor.constraint(equalTo: headerContainer.bottomAnchor, constant: -6),

            clipView.leadingAnchor.constraint(equalTo: heroCard.leadingAnchor),
            clipView.trailingAnchor.constraint(equalTo: heroCard.trailingAnchor),
            clipView.topAnchor.constraint(equalTo: heroCard.topAnchor),
            clipView.bottomAnchor.constraint(equalTo: heroCard.bottomAnchor),

            decorCircle.widthAnchor.constraint(equalToConstant: 120),
            decorCircle.heightAnchor.constraint(equalToConstant: 120),
            decorCircle.trailingAnchor.constraint(equalTo: clipView.trailingAnchor, constant: 35),
            decorCircle.topAnchor.constraint(equalTo: clipView.topAnchor, constant: -45),

            iconBadge.widthAnchor.constraint(equalToConstant: 30),
            iconBadge.heightAnchor.constraint(equalToConstant: 30),
            iconView.centerXAnchor.constraint(equalTo: iconBadge.centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: iconBadge.centerYAnchor),
            
            titleStack.centerXAnchor.constraint(equalTo: clipView.centerXAnchor),
            titleStack.topAnchor.constraint(equalTo: clipView.topAnchor, constant: 18),
            
            subLabel.topAnchor.constraint(equalTo: titleStack.bottomAnchor, constant: 6),
            subLabel.leadingAnchor.constraint(equalTo: clipView.leadingAnchor, constant: 14),
            subLabel.trailingAnchor.constraint(equalTo: clipView.trailingAnchor, constant: -14)
        ])
        
        heroCard.alpha = 0
        heroCard.transform = CGAffineTransform(translationX: 0, y: -10)
        UIView.animate(withDuration: 0.5, delay: 0.05, usingSpringWithDamping: 0.85, initialSpringVelocity: 0.5, options: .curveEaseOut) {
            heroCard.alpha = 1
            heroCard.transform = .identity
        }
        
        self.tableView.tableHeaderView = headerContainer
    }

    // MARK: - 🗑️ NÚT ICON XOÁ TẤT CẢ TRÊN CÙNG BÊN PHẢI (ĐỐI XỨNG VỚI NÚT BACK TRÁI)
    func setupFloatingClearAllButton() {
        guard let nav = self.navigationController else { return }
        if self.floatingClearAllButton == nil {
            let btn = UIButton(type: .system)
            btn.translatesAutoresizingMaskIntoConstraints = false
            
            let config = UIImage.SymbolConfiguration(pointSize: 14, weight: .bold)
            btn.setImage(UIImage(systemName: "trash.fill", withConfiguration: config), for: .normal)
            btn.tintColor = ErrorLogCSSTheme.danger
            btn.backgroundColor = ErrorLogCSSTheme.white.withAlphaComponent(0.95)
            
            // Nút tròn nhỏ 34x34 cố định góc trên bên phải, đối xứng hoàn toàn với nút Back
            btn.layer.cornerRadius = 17
            btn.layer.borderWidth = 1.0
            btn.layer.borderColor = ErrorLogCSSTheme.border.cgColor
            btn.layer.shadowColor = UIColor.black.cgColor
            btn.layer.shadowOffset = CGSize(width: 0, height: 2)
            btn.layer.shadowRadius = 6
            btn.layer.shadowOpacity = 0.14
            
            btn.addTarget(self, action: #selector(handleFloatingClearAllTapped(_:)), for: .touchUpInside)
            nav.view.addSubview(btn)
            
            NSLayoutConstraint.activate([
                btn.trailingAnchor.constraint(equalTo: nav.view.safeAreaLayoutGuide.trailingAnchor, constant: -16),
                btn.topAnchor.constraint(equalTo: nav.view.safeAreaLayoutGuide.topAnchor, constant: 6),
                btn.widthAnchor.constraint(equalToConstant: 34),
                btn.heightAnchor.constraint(equalToConstant: 34)
            ])
            
            self.floatingClearAllButton = btn
        }
        
        if let btn = self.floatingClearAllButton {
            nav.view.bringSubviewToFront(btn)
        }
    }

    func updateFloatingClearAllButtonState() {
        guard let btn = self.floatingClearAllButton else { return }
        let hasErrors = (self.dataSource.fetchedResultsController.fetchedObjects?.isEmpty == false)
        btn.isEnabled = hasErrors
        btn.tintColor = hasErrors ? ErrorLogCSSTheme.danger : UIColor.systemGray3
        btn.alpha = 1.0
    }

    @objc func handleFloatingClearAllTapped(_ sender: UIButton) {
        UIView.animate(withDuration: 0.12, animations: {
            sender.transform = CGAffineTransform(scaleX: 0.88, y: 0.88)
        }) { _ in
            UIView.animate(withDuration: 0.25) {
                sender.transform = .identity
            }
        }
        
        let alertController = UIAlertController(
            title: ErrorLogL10n.clearAllTitle,
            message: ErrorLogL10n.clearAllMessage,
            preferredStyle: .actionSheet
        )
        alertController.popoverPresentationController?.sourceView = sender
        alertController.popoverPresentationController?.sourceRect = sender.bounds
        alertController.addAction(UIAlertAction(title: ErrorLogL10n.cancelAction, style: .cancel, handler: nil))
        alertController.addAction(UIAlertAction(title: ErrorLogL10n.clearAllButton, style: .destructive) { [weak self] _ in
            Task {
                await self?.clearLoggedErrors()
                await MainActor.run {
                    self?.enforceBrightGradientBackground()
                    self?.updateFloatingClearAllButtonState()
                }
            }
        })
        self.present(alertController, animated: true)
    }

    // MARK: - 🌐 BỘ DỊCH THÔNG MINH CÁC LỖI CÀI IPA & REFRESH (VIỆT - ANH - TRUNG)
    func resolveLocalizedFailureTitle(for loggedError: LoggedError) -> String {
        if let customFailure = (loggedError.userInfo[NSLocalizedFailureErrorKey] as? String) ??
                               (loggedError.userInfo[NSLocalizedFailureReasonErrorKey] as? String),
           !customFailure.isEmpty {
            return self.translateErrorFailureTitle(customFailure)
        }
        return self.translateErrorFailureTitle(loggedError.localizedFailure)
    }

    func translateErrorFailureTitle(_ text: String?) -> String {
        guard let text = text, !text.isEmpty else {
            return ErrorLogL10n.defaultFailureTitle
        }
        
        let lang = ErrorLogLanguage.current
        
        // Bảng đối chiếu 3 ngôn ngữ cho các tiêu đề lỗi cố định
        let exactDictionary: [(en: String, vi: String, zh: String)] = [
            ("Operation Failed", "Thao tác thất bại", "操作失败"),
            ("Failed to Refresh App", "Không thể làm mới ứng dụng", "无法刷新应用"),
            ("Failed to Refresh Apps", "Không thể làm mới các ứng dụng", "无法刷新应用"),
            ("Failed to Install App", "Không thể cài đặt ứng dụng (IPA)", "无法安装应用 (IPA)"),
            ("Failed to Sideload App", "Không thể cài đặt ứng dụng (Sideload)", "无法侧载安装应用"),
            ("Failed to Update App", "Không thể cập nhật ứng dụng", "无法更新应用"),
            ("Failed to Activate App", "Không thể kích hoạt ứng dụng", "无法激活应用"),
            ("Failed to Deactivate App", "Không thể hủy kích hoạt ứng dụng", "无法停用应用"),
            ("Failed to Backup App", "Không thể sao lưu ứng dụng", "无法备份应用"),
            ("Failed to Restore App", "Không thể khôi phục ứng dụng", "无法恢复应用"),
            ("Failed to Enable JIT", "Không thể kích hoạt JIT", "无法启用 JIT"),
            ("Failed to Remove App", "Không thể gỡ bỏ ứng dụng", "无法卸载应用"),
            ("Failed to Sign App", "Không thể ký chứng chỉ ứng dụng", "无法签名应用证书"),
            ("Failed to Verify App", "Không thể xác minh gói IPA", "无法验证 IPA 安装包"),
            ("Failed to Fetch Source", "Không thể tải dữ liệu nguồn (Source)", "无法获取软件源数据"),
            ("Failed to Log In", "Đăng nhập tài khoản thất bại", "登录账户失败"),
            ("Failed to Sign In", "Đăng nhập ID Apple thất bại", "登录 Apple ID 失败")
        ]
        
        for item in exactDictionary {
            if text == item.en || text == item.vi || text == item.zh {
                switch lang {
                case .vi: return item.vi
                case .en: return item.en
                case .zh: return item.zh
                }
            }
        }
        
        // Xử lý mẫu "<Action> <AppName> Failed" từ LoggedError.localizedFailure
        if text.hasSuffix(" Failed") {
            let withoutSuffix = String(text.dropLast(" Failed".count))
            let actionPrefixes: [(enPrefix: String, viPrefix: String, zhPrefix: String, zhSuffix: String)] = [
                ("Install ", "Lỗi cài đặt ", "安装 ", " 失败"),
                ("Resign ", "Lỗi ký lại ", "重签名 ", " 失败"),
                ("Update ", "Lỗi cập nhật ", "更新 ", " 失败"),
                ("Refresh ", "Lỗi làm mới ", "刷新 ", " 失败"),
                ("Activate ", "Lỗi kích hoạt ", "激活 ", " 失败"),
                ("Deactivate ", "Lỗi tắt kích hoạt ", "停用 ", " 失败"),
                ("Backup ", "Lỗi sao lưu ", "备份 ", " 失败"),
                ("Restore ", "Lỗi khôi phục ", "恢复 ", " 失败"),
                ("Remove ", "Lỗi gỡ cài đặt ", "卸载 ", " 失败"),
                ("Enable JIT for ", "Lỗi bật JIT cho ", "为 ", " 启用 JIT 失败")
            ]
            for item in actionPrefixes {
                if withoutSuffix.hasPrefix(item.enPrefix) {
                    let appName = String(withoutSuffix.dropFirst(item.enPrefix.count))
                    switch lang {
                    case .vi: return item.viPrefix + appName
                    case .en: return text
                    case .zh: return item.zhPrefix + appName + item.zhSuffix
                    }
                }
            }
        }
        
        // Xử lý mẫu tiền tố tiếng Anh hoặc tiếng Việt đã lưu sẵn
        let prefixReplacements: [(enPrefix: String, viPrefix: String, zhPrefix: String, zhSuffix: String)] = [
            ("Failed to Refresh ", "Lỗi làm mới ", "刷新 ", " 失败"),
            ("Failed to Install ", "Lỗi cài đặt ", "安装 ", " 失败"),
            ("Failed to Sideload ", "Lỗi cài đặt IPA ", "侧载安装 ", " 失败"),
            ("Failed to Update ", "Lỗi cập nhật ", "更新 ", " 失败"),
            ("Failed to Activate ", "Lỗi kích hoạt ", "激活 ", " 失败"),
            ("Failed to Deactivate ", "Lỗi tắt kích hoạt ", "停用 ", " 失败"),
            ("Failed to Backup ", "Lỗi sao lưu ", "备份 ", " 失败"),
            ("Failed to Restore ", "Lỗi khôi phục ", "恢复 ", " 失败"),
            ("Failed to Remove ", "Lỗi gỡ cài đặt ", "卸载 ", " 失败"),
            ("Failed to Enable JIT for ", "Lỗi bật JIT cho ", "为 ", " 启用 JIT 失败"),
            ("Could not install ", "Không thể cài đặt ", "无法安装 ", ""),
            ("Could not refresh ", "Không thể làm mới ", "无法刷新 ", "")
        ]
        
        for item in prefixReplacements {
            if text.hasPrefix(item.enPrefix) {
                let appName = String(text.dropFirst(item.enPrefix.count))
                switch lang {
                case .vi: return item.viPrefix + appName
                case .en: return item.enPrefix + appName
                case .zh: return item.zhPrefix + appName + item.zhSuffix
                }
            } else if text.hasPrefix(item.viPrefix) {
                let appName = String(text.dropFirst(item.viPrefix.count))
                switch lang {
                case .vi: return item.viPrefix + appName
                case .en: return item.enPrefix + appName
                case .zh: return item.zhPrefix + appName + item.zhSuffix
                }
            }
        }
        
        return text
    }

    func translateErrorDescriptionText(_ text: String) -> String {
        var result = text
        let lang = ErrorLogLanguage.current
        
        let phraseReplacements: [(en: String, vi: String, zh: String)] = [
            (
                "The operation couldn’t be completed.",
                "Thao tác không thể hoàn tất.",
                "操作无法完成。"
            ),
            (
                "The operation couldn't be completed.",
                "Thao tác không thể hoàn tất.",
                "操作无法完成。"
            ),
            (
                "Could not connect to server.",
                "Không thể kết nối tới máy chủ.",
                "无法连接到服务器。"
            ),
            (
                "The Internet connection appears to be offline.",
                "Kết nối mạng có vẻ đang bị ngắt.",
                "互联网连接似乎已断开。"
            ),
            (
                "A server with the specified hostname could not be found.",
                "Không tìm thấy máy chủ với tên miền được chỉ định.",
                "找不到指定主机名的服务器。"
            ),
            (
                "The request timed out.",
                "Yêu cầu kết nối đã quá thời gian chờ (Timeout).",
                "连接请求超时 (Timeout)。"
            ),
            (
                "Make sure you are connected to Wi-Fi and your VPN/StosVPN/LocalDevVPN is enabled.",
                "Hãy đảm bảo bạn đang bật Wi-Fi và đã kết nối VPN (StosVPN / WireGuard / LocalDevVPN).",
                "请确保您已连接 Wi-Fi 并已开启 VPN（StosVPN / WireGuard / LocalDevVPN）。"
            ),
            (
                "Unable to connect to device.",
                "Không thể kết nối với thiết bị. Hãy kiểm tra lại VPN hoặc tệp Pairing.",
                "无法连接到设备。请检查 VPN 或配对文件 (Pairing file)。"
            ),
            (
                "Invalid pairing file",
                "Tệp ghép đôi (Pairing file) không hợp lệ hoặc đã hết hạn",
                "配对文件 (Pairing file) 无效或已过期"
            ),
            (
                "No pairing file found",
                "Không tìm thấy tệp ghép đôi (Pairing file)",
                "未找到配对文件 (Pairing file)"
            ),
            (
                "Your session has expired. Please sign in again.",
                "Phiên đăng nhập ID Apple đã hết hạn. Vui lòng đăng nhập lại.",
                "您的 Apple ID 会话已过期，请重新登录。"
            ),
            (
                "Maximum number of App IDs reached",
                "Đã đạt giới hạn tối đa 10 App ID của tài khoản Apple miễn phí",
                "已达到免费 Apple 账户最多 10 个 App ID 的限制"
            ),
            (
                "You cannot activate more than 3 apps",
                "Tài khoản miễn phí không thể kích hoạt quá 3 ứng dụng cùng lúc",
                "免费账户无法同时激活超过 3 个应用"
            ),
            (
                "The app is invalid.",
                "Tệp ứng dụng (.ipa) không hợp lệ hoặc bị hỏng.",
                "应用程序文件 (.ipa) 无效或已损坏。"
            ),
            (
                "Failed to verify code signature",
                "Xác thực chữ ký số (Code Signature) thất bại",
                "验证代码签名 (Code Signature) 失败"
            ),
            (
                "Certificate has been revoked",
                "Chứng chỉ phát triển đã bị thu hồi (Revoked)",
                "开发者证书已被吊销 (Revoked)"
            ),
            (
                "Anisette error",
                "Lỗi máy chủ xác thực Anisette",
                "Anisette 验证服务器错误"
            ),
            (
                "Failed to fetch Anisette data",
                "Không thể lấy dữ liệu xác thực Anisette",
                "无法获取 Anisette 验证数据"
            )
        ]
        
        for item in phraseReplacements {
            let target: String
            switch lang {
            case .vi: target = item.vi
            case .en: target = item.en
            case .zh: target = item.zh
            }
            if result.contains(item.en) {
                result = result.replacingOccurrences(of: item.en, with: target)
            }
            if result.contains(item.vi) {
                result = result.replacingOccurrences(of: item.vi, with: target)
            }
            if result.contains(item.zh) {
                result = result.replacingOccurrences(of: item.zh, with: target)
            }
        }
        return result
    }

    // MARK: - 🃏 BÓC TÁCH VÀ ÁP DỤNG CARD CSS CHO TỪNG DÒNG LỖI (RỘNG BẰNG BANNER + CHỮ ĐEN TUYỀN)
    func styleInnerCardOfErrorCell(_ cell: ErrorLogTableViewCell, at indexPath: IndexPath, totalRows: Int) {
        cell.backgroundColor = .clear
        cell.contentView.backgroundColor = .clear
        cell.contentView.clipsToBounds = false
        cell.clipsToBounds = false
        
        // 1. Căn lề bên trong Cell rộng rãi, cách đều mép khung lỗi để các chữ nhỏ không bị sát lề
        cell.preservesSuperviewLayoutMargins = false
        cell.contentView.preservesSuperviewLayoutMargins = false
        let innerPadding = ErrorLogCSSTheme.cardInnerPadding
        cell.contentView.directionalLayoutMargins = NSDirectionalEdgeInsets(
            top: 14,
            leading: innerPadding,
            bottom: 14,
            trailing: innerPadding
        )
        
        // 2. Tạo khung Card trắng có chiều rộng bằng đúng khung chứa chữ "Nhật Ký Lỗi Hệ Thống"
        let cardTag = 8899
        let cardView: UIView
        if let existing = cell.contentView.viewWithTag(cardTag) {
            cardView = existing
        } else {
            let newCard = UIView()
            newCard.tag = cardTag
            newCard.translatesAutoresizingMaskIntoConstraints = false
            newCard.isUserInteractionEnabled = false
            cell.contentView.insertSubview(newCard, at: 0)
            cardView = newCard
        }
        
        // Neo trực tiếp chiều rộng của khung lỗi theo tableView.frameLayoutGuide (cách lề 16pt)
        let widthConstraintID = "ErrorCardExactBannerWidth"
        if !self.tableView.constraints.contains(where: { $0.identifier == widthConstraintID && ($0.firstItem === cardView || $0.secondItem === cardView) }) {
            let lead = cardView.leadingAnchor.constraint(equalTo: self.tableView.frameLayoutGuide.leadingAnchor, constant: ErrorLogCSSTheme.cardHorizontalInset)
            lead.identifier = widthConstraintID
            lead.priority = .required
            
            let trail = cardView.trailingAnchor.constraint(equalTo: self.tableView.frameLayoutGuide.trailingAnchor, constant: -ErrorLogCSSTheme.cardHorizontalInset)
            trail.identifier = widthConstraintID
            trail.priority = .required
            
            let fallbackLead = cardView.leadingAnchor.constraint(equalTo: cell.contentView.leadingAnchor)
            fallbackLead.priority = UILayoutPriority(750)
            
            let fallbackTrail = cardView.trailingAnchor.constraint(equalTo: cell.contentView.trailingAnchor)
            fallbackTrail.priority = UILayoutPriority(750)
            
            let top = cardView.topAnchor.constraint(equalTo: cell.contentView.topAnchor)
            let bottom = cardView.bottomAnchor.constraint(equalTo: cell.contentView.bottomAnchor)
            
            NSLayoutConstraint.activate([lead, trail, fallbackLead, fallbackTrail, top, bottom])
        }
        
        cardView.backgroundColor = ErrorLogCSSTheme.white
        if #available(iOS 13.0, *) {
            cardView.layer.cornerCurve = .continuous
        }
        
        var corners: CACornerMask = []
        if totalRows == 1 {
            corners = [.layerMinXMinYCorner, .layerMaxXMinYCorner, .layerMinXMaxYCorner, .layerMaxXMaxYCorner]
        } else if indexPath.row == 0 {
            corners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        } else if indexPath.row == totalRows - 1 {
            corners = [.layerMinXMaxYCorner, .layerMaxXMaxYCorner]
        }
        
        cardView.layer.cornerRadius = corners.isEmpty ? 0 : ErrorLogCSSTheme.cornerRadius
        cardView.layer.maskedCorners = corners
        cardView.layer.borderWidth = totalRows == 1 ? 1.1 : 0.6
        cardView.layer.borderColor = ErrorLogCSSTheme.border.cgColor
        
        cell.layer.masksToBounds = false
        cell.layer.shadowColor = ErrorLogCSSTheme.blue.cgColor
        cell.layer.shadowOffset = CGSize(width: 0, height: 6)
        cell.layer.shadowRadius = 14
        cell.layer.shadowOpacity = 0.08
        
        // 3. Đường kẻ phân cách tinh tế giữa các lỗi trong cùng một ngày (căn theo cardView)
        let sepTag = 8888
        cell.contentView.viewWithTag(sepTag)?.removeFromSuperview()
        if indexPath.row < totalRows - 1 {
            let sep = UIView()
            sep.tag = sepTag
            sep.backgroundColor = ErrorLogCSSTheme.border
            sep.translatesAutoresizingMaskIntoConstraints = false
            cell.contentView.addSubview(sep)
            NSLayoutConstraint.activate([
                sep.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: innerPadding),
                sep.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -innerPadding),
                sep.bottomAnchor.constraint(equalTo: cardView.bottomAnchor),
                sep.heightAnchor.constraint(equalToConstant: 1.0)
            ])
        }
        
        // 4. Làm đẹp và căn lề thoáng cho các chữ bên trong Cell (Chữ đen tuyền #000000)
        cell.errorFailureLabel.textColor = ErrorLogCSSTheme.pureBlack
        cell.errorFailureLabel.font = UIFont.systemFont(ofSize: 16, weight: .bold)
        
        cell.dateLabel.textColor = ErrorLogCSSTheme.blue
        cell.dateLabel.font = UIFont.systemFont(ofSize: 12.5, weight: .bold)
        
        // Tạo hiệu ứng Badge cho Mã lỗi (Error Code)
        cell.errorCodeLabel.textColor = ErrorLogCSSTheme.purple
        cell.errorCodeLabel.font = UIFont.monospacedSystemFont(ofSize: 11.5, weight: .bold)
        cell.errorCodeLabel.backgroundColor = ErrorLogCSSTheme.purple.withAlphaComponent(0.12)
        cell.errorCodeLabel.layer.cornerRadius = 7
        cell.errorCodeLabel.layer.masksToBounds = true
        
        // Căn lề chuẩn cho phần chữ mô tả lỗi để thẳng hàng với tiêu đề và hiển thị đen tuyền rõ nét
        cell.errorDescriptionTextView.textContainer.lineFragmentPadding = 0
        cell.errorDescriptionTextView.textContainerInset = UIEdgeInsets(top: 4, left: 2, bottom: 4, right: 2)
        cell.errorDescriptionTextView.textColor = ErrorLogCSSTheme.pureBlack
        cell.errorDescriptionTextView.font = UIFont.systemFont(ofSize: 13.8, weight: .medium)
        cell.errorDescriptionTextView.moreButton.setTitle(ErrorLogL10n.seeMore, for: .normal)
        cell.errorDescriptionTextView.moreButton.setTitleColor(ErrorLogCSSTheme.blue, for: .normal)
        cell.errorDescriptionTextView.moreButton.tintColor = ErrorLogCSSTheme.blue
        
        // Bo góc chuẩn iOS cho Icon ứng dụng bị lỗi
        cell.appIconImageView.layer.cornerRadius = 13
        if #available(iOS 13.0, *) {
            cell.appIconImageView.layer.cornerCurve = .continuous
        }
        cell.appIconImageView.layer.masksToBounds = true
        cell.appIconImageView.layer.borderColor = ErrorLogCSSTheme.border.cgColor
        cell.appIconImageView.layer.borderWidth = 1.0
        cell.appIconImageView.backgroundColor = ErrorLogCSSTheme.light
    }
}

private extension ErrorLogViewController
{
    func makeDataSource() -> FetchedResultsTableViewPrefetchingDataSource<LoggedError, UIImage>
    {
        let fetchRequest = LoggedError.fetchRequest() as NSFetchRequest<LoggedError>
        fetchRequest.sortDescriptors = [NSSortDescriptor(keyPath: \LoggedError.date, ascending: false)]
        fetchRequest.returnsObjectsAsFaults = false

        let fetchedResultsController = NSFetchedResultsController(
            fetchRequest: fetchRequest,
            managedObjectContext: DatabaseManager.shared.viewContext,
            sectionNameKeyPath: #keyPath(LoggedError.localizedDateString),
            cacheName: nil
        )
        
        let dataSource = FetchedResultsTableViewPrefetchingDataSource<LoggedError, UIImage>(fetchedResultsController: fetchedResultsController)
        dataSource.proxy = self
        dataSource.rowAnimation = .fade
        dataSource.cellConfigurationHandler = { [weak self] (cell, loggedError, indexPath) in
            guard let self else { return }
            
            let cell = cell as! ErrorLogTableViewCell
            self.timeFormatter.locale = ErrorLogLanguage.current.locale
            cell.dateLabel.text = self.timeFormatter.string(from: loggedError.date)
            cell.errorFailureLabel.text = self.resolveLocalizedFailureTitle(for: loggedError)
            cell.errorCodeLabel.text = "  \(loggedError.error.localizedErrorCode)  "
            
            let nsError = loggedError.error as NSError
            let rawDescription = [nsError.localizedDescription, nsError.localizedRecoverySuggestion].compactMap { $0 }.joined(separator: "\n\n")
            let errorDescription = self.translateErrorDescriptionText(rawDescription)
            
            cell.errorDescriptionTextView.text = errorDescription
            cell.errorDescriptionTextView.maximumNumberOfLines = 5
            cell.errorDescriptionTextView.isCollapsed = !self.expandedErrorIDs.contains(loggedError.objectID)
            cell.errorDescriptionTextView.moreButton.setTitle(ErrorLogL10n.seeMore, for: .normal)
            cell.errorDescriptionTextView.moreButton.addTarget(self, action: #selector(ErrorLogViewController.toggleCollapsingCell(_:)), for: .primaryActionTriggered)
            
            cell.appIconImageView.image = UIImage(systemName: "exclamationmark.triangle.fill")?.withTintColor(ErrorLogCSSTheme.purple.withAlphaComponent(0.75), renderingMode: .alwaysOriginal)
            cell.appIconImageView.contentMode = .scaleAspectFit
            cell.appIconImageView.isIndicatingActivity = true
            
            cell.menuButton.isHidden = true
            if #available(tvOS 17.0, *) {
                cell.menuButton.menu = nil
            }
            cell.selectionStyle = .none

            cell.accessibilityLabel = [cell.errorFailureLabel.text, cell.dateLabel.text, cell.errorCodeLabel.text, cell.errorDescriptionTextView.text].compactMap { $0 }.joined(separator: ". ")
            cell.errorDescriptionTextView.accessibilityLabel = cell.errorDescriptionTextView.text
            
            self.updateFloatingClearAllButtonState()
        }
        dataSource.prefetchHandler = { (loggedError, indexPath) in
            let (installedApp, iconURL) = await loggedError.managedObjectContext?.perform {
                (loggedError.installedApp, loggedError.storeApp?.iconURL)
            } ?? (nil, nil)
            
            if let installedApp {
                return try await installedApp.loadIcon()
            } else if let iconURL {
                return try await ImagePipeline.shared.image(for: iconURL)
            } else {
                return nil
            }
        }
        dataSource.prefetchCompletionHandler = { (cell, image, indexPath, error) in
            let cell = cell as! ErrorLogTableViewCell
            if let image = image {
                cell.appIconImageView.contentMode = .scaleAspectFill
                cell.appIconImageView.image = image
            } else {
                cell.appIconImageView.contentMode = .center
                let config = UIImage.SymbolConfiguration(pointSize: 20, weight: .bold)
                cell.appIconImageView.image = UIImage(systemName: "app.badge.checkmark", withConfiguration: config)?.withTintColor(ErrorLogCSSTheme.blue, renderingMode: .alwaysOriginal)
            }
            cell.appIconImageView.isIndicatingActivity = false
        }
        
        let placeholderView = PlaceholderView()
        self.styleBrightPlaceholderView(placeholderView)
        dataSource.placeholderView = placeholderView
        
        return dataSource
    }
}

private extension ErrorLogViewController
{
    @IBAction func toggleCollapsingCell(_ sender: UIButton)
    {
        let point = self.tableView.convert(sender.center, from: sender.superview)
        guard let indexPath = self.tableView.indexPathForRow(at: point), let cell = self.tableView.cellForRow(at: indexPath) as? ErrorLogTableViewCell else { return }

        let loggedError = self.dataSource.item(at: indexPath)
        
        if cell.errorDescriptionTextView.isCollapsed
        {
            self.expandedErrorIDs.remove(loggedError.objectID)
        }
        else
        {
            self.expandedErrorIDs.insert(loggedError.objectID)
        }
        
        self.tableView.performBatchUpdates {
            cell.layoutIfNeeded()
        }
    }

    enum LogView: String {
        case consoleLog = "console-log"

        func getLogPath() -> URL {
            let appDelegate = UIApplication.shared.delegate as! AppDelegate
            return appDelegate.consoleLog.logFileURL
        }
    }

    // Giữ lại @IBAction để đảm bảo an toàn kết nối với Storyboard nếu có
    @IBAction func showConsoleLogs(_ sender: UIBarButtonItem) {
        let consoleLogView = ConsoleLogView(logURL: (UIApplication.shared.delegate as! AppDelegate).consoleLog.logFileURL)
        let consoleLogController = UIHostingController(rootView: consoleLogView)
        
        #if !os(tvOS)
        consoleLogController.modalPresentationStyle = .pageSheet
        if let sheet = consoleLogController.sheetPresentationController {
            sheet.detents = [.medium(), .large()]
            sheet.prefersGrabberVisible = true
            sheet.selectedDetentIdentifier = .large
        }
        #endif
        
        present(consoleLogController, animated: true, completion: nil)
    }
        
    @IBAction func clearLoggedErrors(_ sender: UIBarButtonItem)
    {
        let alertController = UIAlertController(
            title: ErrorLogL10n.clearAllConfirmBarTitle,
            message: nil,
            preferredStyle: .actionSheet
        )
        alertController.popoverPresentationController?.barButtonItem = sender
        alertController.addAction(UIAlertAction(title: ErrorLogL10n.cancelAction, style: .cancel, handler: nil))
        alertController.addAction(UIAlertAction(title: ErrorLogL10n.clearAllButton, style: .destructive) { _ in
            Task {
                await self.clearLoggedErrors()
                await MainActor.run {
                    self.enforceBrightGradientBackground()
                    self.updateFloatingClearAllButtonState()
                }
            }
        })
        self.present(alertController, animated: true)
    }

    func clearLoggedErrors() async
    {
        do
        {
            try await DatabaseManager.shared.purgeLoggedErrors()
        }
        catch
        {
            let alertController = UIAlertController(
                title: ErrorLogL10n.failedToClearTitle,
                message: error.localizedDescription,
                preferredStyle: .alert
            )
            alertController.addAction(.ok)
            self.present(alertController, animated: true)
        }
    }

    func copyErrorMessage(for loggedError: LoggedError)
    {
        #if !os(tvOS)
        let nsError = loggedError.error as NSError
        let rawMessage = [nsError.localizedDescription, nsError.localizedRecoverySuggestion].compactMap { $0 }.joined(separator: "\n\n")
        
        UIPasteboard.general.string = self.translateErrorDescriptionText(rawMessage)
        #endif
    }

    func copyErrorCode(for loggedError: LoggedError)
    {
        #if !os(tvOS)
        let errorCode = loggedError.error.localizedErrorCode
        UIPasteboard.general.string = errorCode
        #endif
    }

    func searchFAQ(for loggedError: LoggedError)
    {
        let staticURL = AppConstants.URLs.errorCodesDocumentation
        self.openWebURL(staticURL, preferredTintColor: ErrorLogCSSTheme.blue)
    }

    func viewMoreDetails(for loggedError: LoggedError) {
        self.performSegue(withIdentifier: "showErrorDetails", sender: loggedError)
    }
}

extension ErrorLogViewController
{
    override func tableView(_ tableView: UITableView, willDisplay cell: UITableViewCell, forRowAt indexPath: IndexPath) {
        guard let errorCell = cell as? ErrorLogTableViewCell else { return }
        let totalRows = tableView.numberOfRows(inSection: indexPath.section)
        self.styleInnerCardOfErrorCell(errorCell, at: indexPath, totalRows: totalRows)
    }

    override func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        return 44.0
    }

    override func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        let headerTitle = self.tableView(tableView, titleForHeaderInSection: section) ?? ""
        
        let container = UIView()
        container.backgroundColor = .clear

        let iconBox = UIView()
        iconBox.translatesAutoresizingMaskIntoConstraints = false
        iconBox.backgroundColor = ErrorLogCSSTheme.blue.withAlphaComponent(0.14)
        iconBox.layer.cornerRadius = 6.5
        if #available(iOS 13.0, *) {
            iconBox.layer.cornerCurve = .continuous
        }

        let iconView = UIImageView()
        iconView.translatesAutoresizingMaskIntoConstraints = false
        let iconConfig = UIImage.SymbolConfiguration(pointSize: 11.5, weight: .heavy)
        iconView.image = UIImage(systemName: "calendar.badge.exclamationmark", withConfiguration: iconConfig)
            ?? UIImage(systemName: "calendar", withConfiguration: iconConfig)
        iconView.tintColor = ErrorLogCSSTheme.blue
        iconBox.addSubview(iconView)
        
        let titleLabel = UILabel()
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = headerTitle.uppercased()
        if let roundedDesc = UIFont.systemFont(ofSize: 14, weight: .heavy).fontDescriptor.withDesign(.rounded) {
            titleLabel.font = UIFont(descriptor: roundedDesc, size: 14)
        } else {
            titleLabel.font = UIFont.systemFont(ofSize: 14, weight: .heavy)
        }
        titleLabel.textColor = ErrorLogCSSTheme.blue
        
        let underline = ErrorLogAccentUnderlineView()
        underline.translatesAutoresizingMaskIntoConstraints = false
        
        container.addSubview(iconBox)
        container.addSubview(titleLabel)
        container.addSubview(underline)
        
        NSLayoutConstraint.activate([
            iconBox.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: ErrorLogCSSTheme.cardHorizontalInset + 4),
            iconBox.centerYAnchor.constraint(equalTo: container.centerYAnchor, constant: 1),
            iconBox.widthAnchor.constraint(equalToConstant: 22),
            iconBox.heightAnchor.constraint(equalToConstant: 22),

            iconView.centerXAnchor.constraint(equalTo: iconBox.centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: iconBox.centerYAnchor),

            titleLabel.leadingAnchor.constraint(equalTo: iconBox.trailingAnchor, constant: 7),
            titleLabel.centerYAnchor.constraint(equalTo: iconBox.centerYAnchor),
            
            underline.leadingAnchor.constraint(equalTo: iconBox.leadingAnchor),
            underline.topAnchor.constraint(equalTo: iconBox.bottomAnchor, constant: 4),
            underline.widthAnchor.constraint(equalToConstant: 38),
            underline.heightAnchor.constraint(equalToConstant: 3.5)
        ])
        
        return container
    }

    @available(tvOS 17.0, *)
    override func tableView(_ tableView: UITableView, contextMenuConfigurationForRowAt indexPath: IndexPath, point: CGPoint) -> UIContextMenuConfiguration?
    {
        let loggedError = self.dataSource.item(at: indexPath)
        return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { [weak self] _ in
            return UIMenu(title: ErrorLogL10n.contextMenuTitle, children: [
                UIAction(title: ErrorLogL10n.copyErrorMessage, image: UIImage(systemName: "doc.on.doc")) { [weak self] _ in
                    self?.copyErrorMessage(for: loggedError)
                },
                UIAction(title: ErrorLogL10n.copyErrorCode, image: UIImage(systemName: "number.square")) { [weak self] _ in
                    self?.copyErrorCode(for: loggedError)
                },
                UIAction(title: ErrorLogL10n.searchFAQ, image: UIImage(systemName: "magnifyingglass")) { [weak self] _ in
                    self?.searchFAQ(for: loggedError)
                },
                UIAction(title: ErrorLogL10n.viewMoreDetails, image: UIImage(systemName: "ellipsis.circle")) { [weak self] _ in
                    self?.viewMoreDetails(for: loggedError)
                },
            ])
        }
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath)
    {
        tableView.deselectRow(at: indexPath, animated: true)
        guard let cell = tableView.cellForRow(at: indexPath) as? ErrorLogTableViewCell else { return }
        
        UIView.animate(withDuration: 0.12, animations: {
            cell.transform = CGAffineTransform(scaleX: 0.98, y: 0.98)
        }) { _ in
            UIView.animate(withDuration: 0.25) {
                cell.transform = .identity
            }
        }
        
        if !cell.errorDescriptionTextView.moreButton.isHidden
        {
            self.toggleCollapsingCell(cell.errorDescriptionTextView.moreButton)
        }
        else
        {
            let loggedError = self.dataSource.item(at: indexPath)
            self.viewMoreDetails(for: loggedError)
        }
    }

    #if !os(tvOS)
    override func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration?
    {
        let deleteAction = UIContextualAction(style: .destructive, title: ErrorLogL10n.deleteAction) { [weak self] _, _, completion in
            guard let self = self else {
                completion(false)
                return
            }
            let loggedError = self.dataSource.item(at: indexPath)
            DatabaseManager.shared.persistentContainer.performBackgroundTask { context in
                do
                {
                    let loggedError = context.object(with: loggedError.objectID) as! LoggedError
                    context.delete(loggedError)
                    
                    try context.save()
                    DispatchQueue.main.async {
                        self.enforceBrightGradientBackground()
                        self.updateFloatingClearAllButtonState()
                        completion(true)
                    }
                }
                catch
                {
                    debugLog("[SideStore] Failed to delete LoggedError \(loggedError.objectID): \(error)")
                    DispatchQueue.main.async {
                        completion(false)
                    }
                }
            }
        }
        deleteAction.backgroundColor = ErrorLogCSSTheme.danger
        
        let configuration = UISwipeActionsConfiguration(actions: [deleteAction])
        configuration.performsFirstActionWithFullSwipe = false
        return configuration
    }
    #endif

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String?
    {
        let indexPath = IndexPath(row: 0, section: section)
        let loggedError = self.dataSource.item(at: indexPath)
        
        if Calendar.current.isDateInToday(loggedError.date)
        {
            return ErrorLogL10n.today
        }
        else if Calendar.current.isDateInYesterday(loggedError.date)
        {
            return ErrorLogL10n.yesterday
        }
        else
        {
            self.sectionDateFormatter.locale = ErrorLogLanguage.current.locale
            return self.sectionDateFormatter.string(from: loggedError.date)
        }
    }
}

extension ErrorLogViewController
{
    override func scrollViewWillBeginDragging(_ scrollView: UIScrollView)
    {
        self.isScrolling = true
    }

    override func scrollViewDidEndDecelerating(_ scrollView: UIScrollView)
    {
        self.isScrolling = false
    }

    override func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool)
    {
        guard !decelerate else { return }
        self.isScrolling = false
    }

    private func updateButtonInteractivity()
    {
        if #available(tvOS 17.0, *) {
            for case let cell as ErrorLogTableViewCell in self.tableView.visibleCells
            {
                if self.isScrolling
                {
                    cell.menuButton.showsMenuAsPrimaryAction = false
                }
                else
                {
                    cell.menuButton.showsMenuAsPrimaryAction = true
                }
            }
        }
    }
}
