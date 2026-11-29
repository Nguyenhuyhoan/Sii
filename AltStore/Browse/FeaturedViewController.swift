
//
//  FeaturedViewController.swift
//  AltStore
//
//  Created by Riley Testut on 11/8/23.
//  Copyright © 2023 Riley Testut. All rights reserved.
//

@preconcurrency import UIKit
import CoreData
@preconcurrency import Nuke

// MARK: - 🌍 BỘ ĐA NGÔN NGỮ ĐỒNG BỘ 100% VỚI TAB CÀI ĐẶT (VI / EN / ZH)
private enum FeaturedAppLanguage: String {
    case vi = "vi"
    case en = "en"
    case zh = "zh"

    static var current: FeaturedAppLanguage {
        let candidateKeys = [
            "SideStore_AppLanguage",
            "AppLanguage",
            "selectedLanguage",
            "SideStoreSelectedLanguage",
            "SideStoreLanguage",
            "language",
            "app_language",
            "AppleLanguages"
        ]
        for key in candidateKeys {
            if let raw = UserDefaults.standard.string(forKey: key)?.lowercased() {
                if raw.hasPrefix("en") { return .en }
                if raw.hasPrefix("zh") || raw.contains("hans") || raw.contains("hant") || raw.contains("cn") { return .zh }
                if raw.hasPrefix("vi") || raw.hasPrefix("vn") { return .vi }
            }
            if let arr = UserDefaults.standard.stringArray(forKey: key), let first = arr.first?.lowercased() {
                if first.hasPrefix("en") { return .en }
                if first.hasPrefix("zh") || first.contains("hans") { return .zh }
                if first.hasPrefix("vi") { return .vi }
            }
        }
        return .vi
    }
}

private enum FeaturedL10n {
    static let languageDidChangeNotification = Notification.Name("SideStoreLanguageDidChangeNotification")
    static let altLanguageDidChangeNotification = Notification.Name("AppLanguageDidChangeNotification")

    static func tr(_ vi: String, _ en: String, _ zh: String) -> String {
        switch FeaturedAppLanguage.current {
        case .vi: return vi
        case .en: return en
        case .zh: return zh
        }
    }

    // Tiêu đề & Thanh điều hướng
    static var navTitle: String { tr("Kho App Game", "App & Game Hub", "应用与游戏库") }
    static var tabBarTitle: String { tr("Kho App", "App Hub", "应用库") }
    static var downloadedButton: String { tr("📥 Đã tải", "📥 Saved", "📥 已下载") }
    static var sourcesButton: String { tr("➕ Nguồn", "➕ Sources", "➕ 软件源") }
    static var searchPlaceholder: String {
        tr("Tìm tên App, Game, tác giả, Bundle ID...",
           "Search App, Game, developer, Bundle ID...",
           "搜索应用、游戏、开发者、Bundle ID...")
    }
    static var quickPickSource: String { tr("🗂️ Chọn nguồn", "🗂️ Sources", "🗂️ 选择源") }

    static func sectionTitle(count: Int) -> String {
        tr("DANH SÁCH APP & GAME (\(count))",
           "APPS & GAMES LIST (\(count))",
           "应用与游戏列表 (\(count))")
    }

    static var defaultSectionTitle: String {
        tr("DANH SÁCH APP & GAME", "APPS & GAMES LIST", "应用与游戏列表")
    }

    static var defaultFilterPill: String {
        tr("🌐 Tất cả nguồn • Chạm để lọc nguồn",
           "🌐 All Sources • Tap to Filter",
           "🌐 全部软件源 • 点击筛选")
    }

    static func filterSyncingAll(enabledCount: Int, appsCount: Int) -> String {
        tr("🔄 Đang đồng bộ ngầm \(enabledCount) nguồn • Đã hiện \(appsCount) App",
           "🔄 Syncing \(enabledCount) sources • Showing \(appsCount) Apps",
           "🔄 后台同步 \(enabledCount) 个源 • 已显示 \(appsCount) 个应用")
    }

    static func filterMergedAll(enabledCount: Int, appsCount: Int) -> String {
        tr("🌐 Đang gộp \(enabledCount) nguồn lớn • \(appsCount) App/Game",
           "🌐 Merged \(enabledCount) sources • \(appsCount) Apps/Games",
           "🌐 已合并 \(enabledCount) 个源 • \(appsCount) 个应用/游戏")
    }

    static func filterSyncingSpecific(name: String) -> String {
        tr("🔄 Đang cập nhật: \(name)...",
           "🔄 Updating: \(name)...",
           "🔄 正在更新：\(name)...")
    }

    static func filterSpecific(name: String) -> String {
        tr("📌 Nguồn: \(name) (Chạm để đổi)",
           "📌 Source: \(name) (Tap to switch)",
           "📌 当前源：\(name)（点击切换）")
    }

    // Nút hành động trên Cell & Popup
    static var signApp: String { tr("✍️ KÝ APP", "✍️ SIGN APP", "✍️ 签名应用") }
    static var signAppNow: String { tr("✍️ KÝ APP NGAY", "✍️ SIGN APP NOW", "✍️ 立即签名") }
    static var downloadApp: String { tr("⬇️ TẢI VỀ", "⬇️ DOWNLOAD", "⬇️ 下载") }
    static var downloadIPA: String { tr("⬇️ TẢI VỀ IPA", "⬇️ DOWNLOAD IPA", "⬇️ 下载 IPA") }
    static var close: String { tr("Đóng", "Close", "关闭") }
    static var cancel: String { tr("Hủy", "Cancel", "取消") }
    static var delete: String { tr("Xóa", "Delete", "删除") }
    static var clearAll: String { tr("Xóa hết", "Clear All", "全部清空") }

    static func appFromSource(_ sourceName: String) -> String {
        tr("Ứng dụng từ nguồn \(sourceName)",
           "App provided by \(sourceName)",
           "来自 \(sourceName) 的应用")
    }

    static func versionAndSize(version: String, size: String) -> String {
        tr("Phiên bản v\(version) • \(size)",
           "Version v\(version) • \(size)",
           "版本 v\(version) • \(size)")
    }

    static func popupInfoText(dev: String, bundleID: String, size: String, source: String) -> String {
        tr("""
        👤 Tác giả: \(dev)
        🆔 Bundle ID: \(bundleID)
        💾 Dung lượng: \(size)
        📦 Nguồn: \(source)
        """,
        """
        👤 Developer: \(dev)
        🆔 Bundle ID: \(bundleID)
        💾 Size: \(size)
        📦 Source: \(source)
        """,
        """
        👤 开发者: \(dev)
        🆔 Bundle ID: \(bundleID)
        💾 大小: \(size)
        📦 来源: \(source)
        """)
    }

    // Màn hình File IPA đã tải
    static var downloadedManagerTitle: String { tr("File IPA Đã Tải", "Downloaded IPAs", "已下载的 IPA 文件") }
    static var downloadedEmptyText: String {
        tr("Chưa có file IPA nào được tải về.\nHãy bấm “⬇️ TẢI VỀ” ở ngoài để lưu IPA vào đây!",
           "No IPA files downloaded yet.\nTap “⬇️ DOWNLOAD” on any app to save its IPA here!",
           "暂无已下载的 IPA 文件。\n请在外部点击“⬇️ 下载”以保存 IPA 到此处！")
    }
    static var deleteAllIPAsTitle: String {
        tr("Xóa tất cả file IPA?", "Delete All IPA Files?", "删除所有 IPA 文件？")
    }
    static var deleteAllIPAsMessage: String {
        tr("Toàn bộ các file .ipa đã tải trong bộ nhớ sẽ bị xóa để giải phóng dung lượng.",
           "All downloaded .ipa files will be removed to free up storage space.",
           "存储中的所有已下载 .ipa 文件都将被删除以释放空间。")
    }
    static var confirmDeleteAll: String {
        tr("Xóa tất cả", "Delete All", "全部删除")
    }
    static func savedIPAsHeader(count: Int, totalSize: String) -> String {
        tr("ĐÃ LƯU \(count) FILE IPA • TỔNG DUNG LƯỢNG: \(totalSize)",
           "SAVED \(count) IPA FILES • TOTAL SIZE: \(totalSize)",
           "已保存 \(count) 个 IPA 文件 • 总大小：\(totalSize)")
    }
    static func fileSizeSubtitle(size: String, fileName: String) -> String {
        tr("Dung lượng: \(size)\n\(fileName)",
           "Size: \(size)\n\(fileName)",
           "大小：\(size)\n\(fileName)")
    }
    static var shareOrSaveToFiles: String {
        tr("📤 Chia sẻ / Lưu vào Tệp (Files)", "📤 Share / Save to Files", "📤 分享 / 保存到“文件”")
    }
    static var deleteThisIPA: String {
        tr("🗑️ Xóa file IPA này", "🗑️ Delete This IPA File", "🗑️ 删除此 IPA 文件")
    }

    // Màn hình Quản lý Nguồn
    static var sourcesManagerTitle: String { tr("Quản Lý Nguồn App", "Manage App Sources", "管理软件源") }
    static var sourcesSectionHeader: String {
        tr("CHẠM ĐỂ XEM RIÊNG • BẬT CÔNG TẮC ĐỂ GỘP CHUNG",
           "TAP TO VIEW ONLY • TOGGLE ON TO MERGE IN ALL",
           "点击单独查看 • 开启开关以合并显示")
    }
    static var addSourceTitle: String {
        tr("➕ Thêm Nguồn JSON Mới", "➕ Add New JSON Source", "➕ 添加新的 JSON 软件源")
    }
    static var addSourceMessage: String {
        tr("Nhập hoặc dán đường dẫn nguồn .json bạn muốn thêm:",
           "Enter or paste the .json repo URL you want to add:",
           "输入或粘贴您要添加的 .json 软件源链接：")
    }
    static var addSourceAction: String {
        tr("Thêm Nguồn", "Add Source", "添加源")
    }
    static var checkingSourceTitle: String {
        tr("⏳ Đang kiểm tra nguồn...", "⏳ Verifying source...", "⏳ 正在验证软件源...")
    }
    static var sourceAddedSuccessTitle: String {
        tr("✅ Đã thêm nguồn thành công!", "✅ Source Added Successfully!", "✅ 软件源添加成功！")
    }
    static func sourceAddedSuccessMessage(_ name: String) -> String {
        tr("Đã nạp nguồn “\(name)”.", "Loaded source “\(name)”.", "已加载软件源“\(name)”。")
    }
    static var viewNow: String { tr("Xem ngay", "View Now", "立即查看") }
    static var cannotAddSourceTitle: String {
        tr("Không thể thêm nguồn", "Unable to Add Source", "无法添加软件源")
    }

    // Chọn nguồn nhanh & Cảnh báo tải
    static var sourcePickerSheetTitle: String {
        tr("🗂️ Chế Độ Hiển Thị Nguồn App", "🗂️ Source Display Mode", "🗂️ 软件源显示模式")
    }
    static var sourcePickerSheetMessage: String {
        tr("Chọn xem gộp tất cả các nguồn hoặc lọc riêng từng kho ứng dụng:",
           "View all enabled sources merged together or filter by a specific repo:",
           "选择合并查看所有启用的源，或单独筛选某个应用源：")
    }
    static var allEnabledMergedOption: String {
        tr("🌐 Tất cả nguồn đang bật (Gộp chung)",
           "🌐 All Enabled Sources (Merged)",
           "🌐 所有已启用源（合并显示）")
    }
    static var manageOrAddSourceOption: String {
        tr("➕ Quản lý / Thêm nguồn JSON mới...",
           "➕ Manage / Add New JSON Source...",
           "➕ 管理 / 添加新 JSON 源...")
    }

    static var downloadErrorTitle: String {
        tr("Lỗi tải file IPA", "IPA Download Error", "下载 IPA 文件出错")
    }
    static func downloadingTitle(_ appName: String) -> String {
        tr("Đang tải \(appName)", "Downloading \(appName)", "正在下载 \(appName)")
    }
    static var cancelDownloadMessage: String {
        tr("Bạn có muốn hủy tải file IPA này không?",
           "Do you want to cancel downloading this IPA file?",
           "您确定要取消下载此 IPA 文件吗？")
    }
    static var continueDownload: String {
        tr("Tiếp tục tải", "Continue Download", "继续下载")
    }
    static var cancelDownloadAction: String {
        tr("Hủy tải", "Cancel Download", "取消下载")
    }
    static var fileNotFoundTitle: String {
        tr("Không tìm thấy file IPA", "IPA File Not Found", "未找到 IPA 文件")
    }
    static var fileNotFoundMessage: String {
        tr("File IPA đã bị xóa. Vui lòng tải lại.",
           "The IPA file was removed. Please download it again.",
           "IPA 文件已被删除，请重新下载。")
    }

    // Lỗi Parser / Network
    static var invalidURLMessage: String {
        tr("Địa chỉ URL không hợp lệ. Hãy nhập link bắt đầu bằng https://",
           "Invalid URL. Please enter a link starting with https://",
           "URL 地址无效。请输入以 https:// 开头的链接")
    }
    static func httpErrorMessage(_ code: Int) -> String {
        tr("Máy chủ phản hồi lỗi HTTP \(code)",
           "Server responded with HTTP error \(code)",
           "服务器返回 HTTP 错误 \(code)")
    }
    static var noValidAppsInJSON: String {
        tr("Không tìm thấy ứng dụng hợp lệ trong đường dẫn JSON này.",
           "No valid apps found in this JSON URL.",
           "在此 JSON 链接中未找到有效的应用。")
    }
    static func appsCountSubtitle(count: Int, host: String) -> String {
        tr("\(count) ứng dụng • \(host)",
           "\(count) apps • \(host)",
           "\(count) 个应用 • \(host)")
    }
    static var fallbackDownloadedSourceName: String {
        tr("File IPA Đã Tải", "Downloaded IPA", "已下载的 IPA")
    }
    static var newSourceDefaultName: String {
        tr("Nguồn Mới", "New Source", "新软件源")
    }
}

// MARK: - 🎨 BỘ GIAO DIỆN CHUẨN CSS THEME (ĐỒNG BỘ 100% VỚI NEWS, SETTINGS & MY APPS)
private struct FeaturedCSSTheme {
    static let primary = UIColor(red: 44/255, green: 62/255, blue: 80/255, alpha: 1.0)      // #2c3e50
    static let secondary = UIColor(red: 52/255, green: 73/255, blue: 94/255, alpha: 1.0)    // #34495e
    static let white = UIColor.white                                                        // #ffffff
    static let pureBlack = UIColor.black                                                    // #000000
    static let darkGray = UIColor(red: 55/255, green: 65/255, blue: 81/255, alpha: 1.0)     // #374151
    static let light = UIColor(red: 245/255, green: 248/255, blue: 255/255, alpha: 1.0)     // #f5f8ff
    static let border = UIColor(red: 220/255, green: 226/255, blue: 236/255, alpha: 1.0)    // #dce2ec
    static let cardBorder = UIColor(red: 230/255, green: 235/255, blue: 242/255, alpha: 1.0)// #e6ebf2
    static let innerBorder = UIColor(red: 222/255, green: 229/255, blue: 240/255, alpha: 1.0)// #dee5f0
    static let blue = UIColor(red: 0/255, green: 123/255, blue: 255/255, alpha: 1.0)        // #007bff
    static let purple = UIColor(red: 111/255, green: 66/255, blue: 193/255, alpha: 1.0)     // #6f42c1
    static let green = UIColor(red: 40/255, green: 167/255, blue: 69/255, alpha: 1.0)       // #28a745
    static let red = UIColor(red: 220/255, green: 53/255, blue: 69/255, alpha: 1.0)         // #dc3545
    static let infoBg = UIColor(red: 238/255, green: 245/255, blue: 255/255, alpha: 1.0)    // #eef5ff
    static let purplePillBg = UIColor(red: 243/255, green: 232/255, blue: 255/255, alpha: 1.0)

    /// Màu Gradient Hồng cho Icon tiêu đề (Giống hệt 100% với NewsViewController & SourcesViewController)
    static let pinkGradientStart = UIColor(red: 255/255, green: 90/255, blue: 165/255, alpha: 1.0).cgColor // #ff5aa5
    static let pinkGradientEnd = UIColor(red: 236/255, green: 38/255, blue: 143/255, alpha: 1.0).cgColor   // #ec268f

    static let bgGradientStart = UIColor(red: 243/255, green: 224/255, blue: 255/255, alpha: 1.0).cgColor
    static let bgGradientEnd = UIColor(red: 224/255, green: 247/255, blue: 255/255, alpha: 1.0).cgColor

    static let heroStart = UIColor(red: 0/255, green: 123/255, blue: 255/255, alpha: 0.92).cgColor
    static let heroEnd = UIColor(red: 111/255, green: 66/255, blue: 193/255, alpha: 0.90).cgColor
}

// MARK: - 🌸 HUY HIỆU ICON TIÊU ĐỀ TRÒN GRADIENT HỒNG (GIỐNG HỆT NEWSVIEWCONTROLLER)
private final class FeaturedPinkGradientIconBadgeView: UIView {
    private let gradientLayer = CAGradientLayer()
    private let iconImageView = UIImageView()
    private let badgeSize: CGFloat

    init(symbolName: String, badgeSize: CGFloat = 30, symbolSize: CGFloat = 14) {
        self.badgeSize = badgeSize
        super.init(frame: CGRect(x: 0, y: 0, width: badgeSize, height: badgeSize))
        setupBadge(symbolName: symbolName, symbolSize: symbolSize)
    }

    required init?(coder: NSCoder) {
        self.badgeSize = 30
        super.init(coder: coder)
        setupBadge(symbolName: "gamecontroller.fill", symbolSize: 14)
    }

    private func setupBadge(symbolName: String, symbolSize: CGFloat) {
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = .clear

        // Lớp nền Circle Gradient Hồng (#ff5aa5 -> #ec268f) từ góc trên trái xuống góc dưới phải
        gradientLayer.colors = [FeaturedCSSTheme.pinkGradientStart, FeaturedCSSTheme.pinkGradientEnd]
        gradientLayer.startPoint = CGPoint(x: 0.0, y: 0.0)
        gradientLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
        gradientLayer.cornerRadius = badgeSize / 2.0
        layer.insertSublayer(gradientLayer, at: 0)

        // Viền trắng mờ 0.65, độ dày 1.2pt giống hệt NewsViewController
        layer.cornerRadius = badgeSize / 2.0
        layer.borderWidth = 1.2
        layer.borderColor = UIColor.white.withAlphaComponent(0.65).cgColor
        layer.masksToBounds = true

        // Icon SF Symbol màu trắng độ đậm .bold ở chính giữa
        iconImageView.translatesAutoresizingMaskIntoConstraints = false
        let config = UIImage.SymbolConfiguration(pointSize: symbolSize, weight: .bold)
        iconImageView.image = UIImage(systemName: symbolName, withConfiguration: config)
        iconImageView.tintColor = .white
        iconImageView.contentMode = .scaleAspectFit
        addSubview(iconImageView)

        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: badgeSize),
            heightAnchor.constraint(equalToConstant: badgeSize),
            iconImageView.centerXAnchor.constraint(equalTo: centerXAnchor),
            iconImageView.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        gradientLayer.frame = bounds
        gradientLayer.cornerRadius = bounds.width / 2.0
        layer.cornerRadius = bounds.width / 2.0
        CATransaction.commit()
    }
}

// MARK: - 🌈 LỚP NỀN GRADIENT CỐ ĐỊNH CHUẨN CSS
private final class FeaturedGradientBackgroundView: UIView {
    override class var layerClass: AnyClass { CAGradientLayer.self }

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
        gradientLayer.colors = [FeaturedCSSTheme.bgGradientStart, FeaturedCSSTheme.bgGradientEnd]
        gradientLayer.startPoint = CGPoint(x: 0.0, y: 0.0)
        gradientLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
    }
}

// MARK: - 📦 CẤU TRÚC DỮ LIỆU NGUỒN & ỨNG DỤNG ĐA NĂNG (CODABLE LƯU SẴN Ổ CỨNG & SENDABLE)
private struct FeaturedRepoSource: Codable, Equatable, Sendable {
    let urlString: String
    var displayName: String
    var subtitle: String
    var iconURLString: String?
    var isEnabledInAllTab: Bool
    var isBuiltIn: Bool

    var normalizedID: String {
        Self.cleanURLString(urlString).lowercased()
    }

    var localizedDisplayName: String {
        switch normalizedID {
        case "https://raw.githubusercontent.com/dvntm0/altstore/main/repo.json":
            return FeaturedL10n.tr("Kho App & Game (dvntm0)", "Apps & Games Repo (dvntm0)", "应用与游戏源 (dvntm0)")
        case "https://community-apps.sidestore.io/sidecommunity.json":
            return FeaturedL10n.tr("Kho Giả Lập & Công Cụ (SideStore)", "Emulators & Tools (SideStore)", "模拟器与工具源 (SideStore)")
        case "https://wuxu1.github.io/wuxu-complete-plus.json":
            return FeaturedL10n.tr("Kho App Tổng Hợp (WuXu++)", "All-in-One Repo (WuXu++)", "综合应用源 (WuXu++)")
        case "https://repo.apptesters.org":
            return FeaturedL10n.tr("Kho IPA AppTesters", "AppTesters IPA Repo", "AppTesters IPA 源")
        case "https://ipa.cypwn.xyz/cypwn.json":
            return FeaturedL10n.tr("Kho App & Game Lớn (CyPwn IPA)", "Mega App & Game Repo (CyPwn)", "大型应用游戏源 (CyPwn)")
        case "https://raw.githubusercontent.com/swaggyp36000/trollstore-ipas/main/apps_esign.json":
            return FeaturedL10n.tr("Kho TrollStore IPAs (SwaggyP36000)", "TrollStore IPAs (SwaggyP36000)", "TrollStore IPA 源 (SwaggyP36000)")
        case "https://raw.githubusercontent.com/khcrysalis/feather/main/app-repo.json":
            return FeaturedL10n.tr("Kho Ứng Dụng Feather Repo", "Feather App Repo", "Feather 官方应用源")
        case "https://raw.githubusercontent.com/neoncat-og/trollstore-ipas/main/apps_esign.json":
            return FeaturedL10n.tr("Kho TrollStore IPAs (Neoncat-OG)", "TrollStore IPAs (Neoncat-OG)", "TrollStore IPA 源 (Neoncat-OG)")
        case "https://fastsign.dev/repo.lite.json":
            return FeaturedL10n.tr("Kho App FastSign Lite", "FastSign Lite Repo", "FastSign Lite 软件源")
        case "https://raw.githubusercontent.com/vizunchik/altstorerus/master/apps.json":
            return FeaturedL10n.tr("Kho App & Game (AltStoreRus)", "Apps & Games (AltStoreRus)", "应用与游戏源 (AltStoreRus)")
        case "https://driftywinds.github.io/repos/esign.json":
            return FeaturedL10n.tr("Kho IPA DriftyWinds", "DriftyWinds IPA Repo", "DriftyWinds IPA 源")
        case "https://quarksources.github.io/quantumsource%2b%2b.json":
            return FeaturedL10n.tr("Kho Game & Tweaked (Quantum++)", "Games & Tweaked (Quantum++)", "游戏与增强应用 (Quantum++)")
        case "https://wuxu1.github.io/wuxu-complete.json":
            return FeaturedL10n.tr("Kho Ứng Dụng Mở Rộng (WuXu Complete)", "Extended Apps (WuXu Complete)", "扩展应用源 (WuXu Complete)")
        case "https://burritosoftware.github.io/altstore/channels/burritosource.json":
            return FeaturedL10n.tr("Kho App Tweaked & Mod (Burrito)", "Tweaked & Mod Apps (Burrito)", "修改版应用源 (Burrito)")
        default:
            return displayName
        }
    }

    static func cleanURLString(_ raw: String) -> String {
        var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let invisibleChars: [Character] = ["\u{2060}", "\u{fffc}", "\u{200b}", "\u{200c}", "\u{200d}", "\u{feff}"]
        cleaned.removeAll { invisibleChars.contains($0) }
        return cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

private struct FeaturedAppItem: Codable, Equatable, Sendable {
    let uniqueKey: String
    let name: String
    let bundleIdentifier: String
    let developerName: String
    let version: String
    let versionDateString: String
    let downloadURL: URL
    let iconURL: URL?
    let sizeBytes: Int64
    let subtitle: String
    let localizedDescription: String
    let sourceName: String
    let sourceURLString: String
    let tintHex: String?

    var formattedSize: String {
        guard sizeBytes > 0 else { return "IPA" }
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: sizeBytes)
    }

    var safeFileName: String {
        let rawName = "\(name)_\(version)_\(bundleIdentifier)"
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "._-"))
        let sanitized = rawName.components(separatedBy: allowed.inverted).joined(separator: "_")
        let trimmed = String(sanitized.prefix(90))
        return trimmed.isEmpty ? "App_\(abs(uniqueKey.hashValue)).ipa" : "\(trimmed).ipa"
    }
}

private struct FeaturedDownloadedIPAEntry: Codable, Equatable, Sendable {
    let fileName: String
    let appName: String
    let bundleIdentifier: String
    let version: String
    let sourceName: String
    let downloadURLString: String
    let fileSize: Int64
    let downloadedDate: Date
    let iconURLString: String?

    var formattedSize: String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useGB, .useKB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: max(fileSize, 1024))
    }
}

// MARK: - 🧠 BỘ GIẢI MÃ ĐA NĂNG (UNIVERSAL JSON PARSER CHO MỌI CHUẨN REPO JSON)
private enum FeaturedUniversalRepoParser {
    static func parse(data: Data, fallbackSource: FeaturedRepoSource) -> (repoName: String, repoIcon: String?, apps: [FeaturedAppItem]) {
        guard !Task.isCancelled else {
            return (fallbackSource.displayName, fallbackSource.iconURLString, [])
        }

        guard let jsonObject = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]),
              let rootDict = jsonObject as? [String: Any] else {
            return (fallbackSource.displayName, fallbackSource.iconURLString, [])
        }

        let metaDict = rootDict["META"] as? [String: Any]
        let rawRepoName = (rootDict["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            ?? (metaDict?["repoName"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            ?? (rootDict["identifier"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            ?? fallbackSource.displayName
        let repoName = rawRepoName.isEmpty ? fallbackSource.displayName : rawRepoName

        let repoIcon = Self.cleanLink(rootDict["iconURL"] as? String)
            ?? Self.cleanLink(metaDict?["repoIcon"] as? String)
            ?? Self.cleanLink(rootDict["icon"] as? String)
            ?? Self.cleanLink(rootDict["headerURL"] as? String)
            ?? fallbackSource.iconURLString

        let repoTint = rootDict["tintColor"] as? String

        guard let rawApps = rootDict["apps"] as? [[String: Any]] else {
            return (repoName, repoIcon, [])
        }

        var parsedApps: [FeaturedAppItem] = []
        parsedApps.reserveCapacity(min(rawApps.count, 1200))

        for (idx, dict) in rawApps.enumerated() {
            if idx % 100 == 0 && Task.isCancelled {
                return (repoName, repoIcon, [])
            }

            let versionsArray = dict["versions"] as? [[String: Any]]
            let latestVersionDict = versionsArray?.first

            let rawDownloadURL = Self.cleanLink(dict["downloadURL"] as? String)
                ?? Self.cleanLink(latestVersionDict?["downloadURL"] as? String)
                ?? Self.cleanLink(dict["down"] as? String)
                ?? Self.cleanLink(latestVersionDict?["down"] as? String)
                ?? Self.cleanLink(dict["url"] as? String)

            guard let downloadStr = rawDownloadURL, let downloadURL = Self.makeSafeURL(from: downloadStr) else {
                continue
            }

            let rawBundleID = (dict["bundleIdentifier"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                ?? (dict["bundleID"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                ?? (dict["appID"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                ?? ""
            let bundleID = rawBundleID.isEmpty ? "app.sidestore.item.\(idx)" : rawBundleID

            var appName = (dict["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if appName.isEmpty {
                let lastComponent = downloadURL.deletingPathExtension().lastPathComponent.removingPercentEncoding ?? ""
                let cleanedComponent = lastComponent
                    .replacingOccurrences(of: "_", with: " ")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if !cleanedComponent.isEmpty {
                    appName = cleanedComponent
                } else {
                    appName = bundleID.components(separatedBy: ".").last ?? bundleID
                }
            }

            let version = (dict["version"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                ?? (latestVersionDict?["version"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                ?? (dict["absoluteVersion"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                ?? (latestVersionDict?["absoluteVersion"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                ?? "1.0"

            let dateStr = (dict["versionDate"] as? String)
                ?? (latestVersionDict?["date"] as? String)
                ?? (dict["fullDate"] as? String)
                ?? (dict["date"] as? String)
                ?? ""

            let sizeBytes: Int64 = Self.parseInt64(dict["size"])
                ?? Self.parseInt64(latestVersionDict?["size"])
                ?? 0

            let rawIcon = Self.cleanLink(dict["iconURL"] as? String)
                ?? Self.cleanLink(dict["icon"] as? String)
                ?? repoIcon
            let iconURL = rawIcon != nil ? Self.makeSafeURL(from: rawIcon!) : nil

            let devNameRaw = (dict["developerName"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                ?? (dict["author"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                ?? ""
            let developerName = devNameRaw.isEmpty ? repoName : devNameRaw

            let subtitle = (dict["subtitle"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let desc = (dict["localizedDescription"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                ?? (latestVersionDict?["localizedDescription"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                ?? (dict["versionDescription"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                ?? subtitle

            let tintHex = (dict["tintColor"] as? String) ?? repoTint
            let uniqueKey = "\(fallbackSource.normalizedID)|\(bundleID)|\(version)|\(downloadURL.absoluteString)"

            let item = FeaturedAppItem(
                uniqueKey: uniqueKey,
                name: appName,
                bundleIdentifier: bundleID,
                developerName: developerName,
                version: version,
                versionDateString: dateStr,
                downloadURL: downloadURL,
                iconURL: iconURL,
                sizeBytes: sizeBytes,
                subtitle: subtitle,
                localizedDescription: desc,
                sourceName: repoName,
                sourceURLString: fallbackSource.urlString,
                tintHex: tintHex
            )
            parsedApps.append(item)
        }

        return (repoName, repoIcon, parsedApps)
    }

    private static func cleanLink(_ raw: String?) -> String? {
        guard let raw = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else { return nil }
        return FeaturedRepoSource.cleanURLString(raw.replacingOccurrences(of: "\\/", with: "/"))
    }

    private static func makeSafeURL(from raw: String) -> URL? {
        if let url = URL(string: raw) { return url }
        if let encoded = raw.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
           let url = URL(string: encoded) {
            return url
        }
        return nil
    }

    private static func parseInt64(_ anyVal: Any?) -> Int64? {
        if let int64Val = anyVal as? Int64 { return int64Val }
        if let intVal = anyVal as? Int { return Int64(intVal) }
        if let numVal = anyVal as? NSNumber { return numVal.int64Value }
        if let strVal = anyVal as? String, let parsed = Int64(strVal.trimmingCharacters(in: .whitespacesAndNewlines)) {
            return parsed
        }
        return nil
    }
}

// MARK: - 📥 TRÌNH QUẢN LÝ TẢI IPA (% REALTIME) & KHO LƯU TRỮ FILE ĐÃ TẢI
@MainActor
private final class FeaturedIPADownloadCenter: NSObject, URLSessionDownloadDelegate {
    static let shared = FeaturedIPADownloadCenter()

    static let stateDidChangeNotification = Notification.Name("SideStoreFeaturedIPADownloadStateDidChange")
    static let progressDidChangeNotification = Notification.Name("SideStoreFeaturedIPADownloadProgressDidChange")

    struct ActiveDownload {
        let app: FeaturedAppItem
        let task: URLSessionDownloadTask
        var progress: Double
        var receivedBytes: Int64
        var totalBytes: Int64
    }

    private(set) var activeDownloads: [String: ActiveDownload] = [:]
    private var taskKeyMap: [Int: String] = [:]
    private(set) var downloadedEntries: [FeaturedDownloadedIPAEntry] = []

    private let metadataStorageKey = "SideStore_Hub_DownloadedIPAs_v2"
    private lazy var urlSession: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 3600
        return URLSession(configuration: config, delegate: self, delegateQueue: .main)
    }()

    var downloadsDirectoryURL: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let dir = docs.appendingPathComponent("DownloadedIPAs", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    private override init() {
        super.init()
        reloadDownloadedFiles()
    }

    func reloadDownloadedFiles() {
        let fm = FileManager.default
        let dir = downloadsDirectoryURL
        var savedEntries: [FeaturedDownloadedIPAEntry] = []
        if let data = UserDefaults.standard.data(forKey: metadataStorageKey),
           let decoded = try? JSONDecoder().decode([FeaturedDownloadedIPAEntry].self, from: data) {
            savedEntries = decoded
        }

        var validEntries: [FeaturedDownloadedIPAEntry] = []
        for entry in savedEntries {
            let fileURL = dir.appendingPathComponent(entry.fileName)
            if fm.fileExists(atPath: fileURL.path) {
                validEntries.append(entry)
            }
        }

        if let fileURLs = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.fileSizeKey, .creationDateKey], options: [.skipsHiddenFiles]) {
            for url in fileURLs where url.pathExtension.lowercased() == "ipa" {
                let fileName = url.lastPathComponent
                if !validEntries.contains(where: { $0.fileName == fileName }) {
                    let attrs = try? fm.attributesOfItem(atPath: url.path)
                    let size = (attrs?[.size] as? NSNumber)?.int64Value ?? 0
                    let date = (attrs?[.creationDate] as? Date) ?? Date()
                    let fallbackName = url.deletingPathExtension().lastPathComponent
                    validEntries.append(
                        FeaturedDownloadedIPAEntry(
                            fileName: fileName,
                            appName: fallbackName,
                            bundleIdentifier: "unknown.bundle.id",
                            version: "1.0",
                            sourceName: FeaturedL10n.fallbackDownloadedSourceName,
                            downloadURLString: fileName,
                            fileSize: size,
                            downloadedDate: date,
                            iconURLString: nil
                        )
                    )
                }
            }
        }

        validEntries.sort { $0.downloadedDate > $1.downloadedDate }
        self.downloadedEntries = validEntries
        saveMetadata()
    }

    private func saveMetadata() {
        if let encoded = try? JSONEncoder().encode(downloadedEntries) {
            UserDefaults.standard.set(encoded, forKey: metadataStorageKey)
        }
    }

    func localFileURL(for app: FeaturedAppItem) -> URL? {
        let key = app.downloadURL.absoluteString
        if let entry = downloadedEntries.first(where: {
            $0.downloadURLString == key ||
            ($0.bundleIdentifier == app.bundleIdentifier && $0.version == app.version && $0.appName == app.name)
        }) {
            let url = downloadsDirectoryURL.appendingPathComponent(entry.fileName)
            if FileManager.default.fileExists(atPath: url.path) {
                return url
            }
        }
        let defaultURL = downloadsDirectoryURL.appendingPathComponent(app.safeFileName)
        if FileManager.default.fileExists(atPath: defaultURL.path) {
            return defaultURL
        }
        return nil
    }

    func localFileURL(for entry: FeaturedDownloadedIPAEntry) -> URL {
        downloadsDirectoryURL.appendingPathComponent(entry.fileName)
    }

    func activeProgress(for app: FeaturedAppItem) -> Double? {
        activeDownloads[app.downloadURL.absoluteString]?.progress
    }

    func startDownload(for app: FeaturedAppItem) {
        let key = app.downloadURL.absoluteString
        guard activeDownloads[key] == nil else { return }

        var request = URLRequest(url: app.downloadURL)
        request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15", forHTTPHeaderField: "User-Agent")

        let task = urlSession.downloadTask(with: request)
        taskKeyMap[task.taskIdentifier] = key
        activeDownloads[key] = ActiveDownload(
            app: app,
            task: task,
            progress: 0.01,
            receivedBytes: 0,
            totalBytes: max(app.sizeBytes, 0)
        )
        task.resume()

        NotificationCenter.default.post(name: Self.stateDidChangeNotification, object: nil, userInfo: ["key": key])
    }

    func cancelDownload(for app: FeaturedAppItem) {
        let key = app.downloadURL.absoluteString
        guard let active = activeDownloads.removeValue(forKey: key) else { return }
        taskKeyMap.removeValue(forKey: active.task.taskIdentifier)
        active.task.cancel()
        NotificationCenter.default.post(name: Self.stateDidChangeNotification, object: nil, userInfo: ["key": key])
    }

    func deleteDownloadedFile(entry: FeaturedDownloadedIPAEntry) {
        let url = localFileURL(for: entry)
        try? FileManager.default.removeItem(at: url)
        downloadedEntries.removeAll { $0.fileName == entry.fileName }
        saveMetadata()
        NotificationCenter.default.post(name: Self.stateDidChangeNotification, object: nil)
    }

    func deleteAllDownloadedFiles() {
        for entry in downloadedEntries {
            let url = localFileURL(for: entry)
            try? FileManager.default.removeItem(at: url)
        }
        downloadedEntries.removeAll()
        saveMetadata()
        NotificationCenter.default.post(name: Self.stateDidChangeNotification, object: nil)
    }

    nonisolated func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        let taskID = downloadTask.taskIdentifier
        Task { @MainActor in
            guard let key = self.taskKeyMap[taskID], var active = self.activeDownloads[key] else { return }
            let expected = totalBytesExpectedToWrite > 0 ? totalBytesExpectedToWrite : active.app.sizeBytes
            let ratio: Double
            if expected > 0 {
                ratio = min(max(Double(totalBytesWritten) / Double(expected), 0.01), 0.99)
            } else {
                ratio = min(Double(totalBytesWritten) / Double(60 * 1024 * 1024), 0.95)
            }
            active.progress = ratio
            active.receivedBytes = totalBytesWritten
            active.totalBytes = expected
            self.activeDownloads[key] = active

            NotificationCenter.default.post(
                name: Self.progressDidChangeNotification,
                object: nil,
                userInfo: ["key": key, "progress": ratio]
            )
        }
    }

    nonisolated func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        let taskID = downloadTask.taskIdentifier
        let fm = FileManager.default
        let tempSavedURL = fm.temporaryDirectory.appendingPathComponent("sidestore_dl_\(UUID().uuidString).ipa")
        try? fm.removeItem(at: tempSavedURL)
        do {
            try fm.moveItem(at: location, to: tempSavedURL)
        } catch {
            return
        }

        Task { @MainActor in
            guard let key = self.taskKeyMap.removeValue(forKey: taskID),
                  let active = self.activeDownloads.removeValue(forKey: key) else {
                try? fm.removeItem(at: tempSavedURL)
                return
            }

            let app = active.app
            let destinationURL = self.downloadsDirectoryURL.appendingPathComponent(app.safeFileName)
            try? fm.removeItem(at: destinationURL)

            do {
                try fm.moveItem(at: tempSavedURL, to: destinationURL)
                let attrs = try? fm.attributesOfItem(atPath: destinationURL.path)
                let actualSize = (attrs?[.size] as? NSNumber)?.int64Value ?? app.sizeBytes

                let newEntry = FeaturedDownloadedIPAEntry(
                    fileName: app.safeFileName,
                    appName: app.name,
                    bundleIdentifier: app.bundleIdentifier,
                    version: app.version,
                    sourceName: app.sourceName,
                    downloadURLString: key,
                    fileSize: actualSize,
                    downloadedDate: Date(),
                    iconURLString: app.iconURL?.absoluteString
                )

                self.downloadedEntries.removeAll { $0.fileName == newEntry.fileName || $0.downloadURLString == key }
                self.downloadedEntries.insert(newEntry, at: 0)
                self.saveMetadata()

                let generator = UINotificationFeedbackGenerator()
                generator.notificationOccurred(.success)
            } catch {
                try? fm.removeItem(at: tempSavedURL)
            }

            NotificationCenter.default.post(name: Self.stateDidChangeNotification, object: nil, userInfo: ["key": key])
        }
    }

    nonisolated func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let error = error else { return }
        let taskID = task.taskIdentifier
        Task { @MainActor in
            guard let key = self.taskKeyMap.removeValue(forKey: taskID) else { return }
            self.activeDownloads.removeValue(forKey: key)
            if (error as NSError).code != NSURLErrorCancelled {
                NotificationCenter.default.post(
                    name: Self.stateDidChangeNotification,
                    object: nil,
                    userInfo: ["key": key, "error": error.localizedDescription]
                )
            } else {
                NotificationCenter.default.post(name: Self.stateDidChangeNotification, object: nil, userInfo: ["key": key])
            }
        }
    }
}

// MARK: - 🗂️ TRÌNH QUẢN LÝ NGUỒN (LƯU SẴN TRÊN Ổ CỨNG - MỞ LÀ HIỆN NGAY + ĐỒNG BỘ TRONG NỀN)
@MainActor
private final class FeaturedSmartRepoStoreManager {
    static let shared = FeaturedSmartRepoStoreManager()

    private let sourcesStorageKey = "SideStore_VNSourcesOnly_v6"
    private(set) var sources: [FeaturedRepoSource] = []
    private var memoryCache: [String: [FeaturedAppItem]] = [:]

    private lazy var diskCacheDirectoryURL: URL = {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!
        let dir = caches.appendingPathComponent("SideStoreRepoDiskCache_v2", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }()

    static let defaultLightSources: [FeaturedRepoSource] = [
        FeaturedRepoSource(
            urlString: "https://raw.githubusercontent.com/dvntm0/AltStore/main/repo.json",
            displayName: "Kho App & Game (dvntm0)",
            subtitle: "https://raw.githubusercontent.com/dvntm0/AltStore/main/repo.json",
            iconURLString: nil,
            isEnabledInAllTab: true,
            isBuiltIn: true
        ),
        FeaturedRepoSource(
            urlString: "https://community-apps.sidestore.io/sidecommunity.json",
            displayName: "Kho Giả Lập & Công Cụ (SideStore)",
            subtitle: "https://community-apps.sidestore.io/sidecommunity.json",
            iconURLString: "https://sidestore.io/assets/icon.png",
            isEnabledInAllTab: true,
            isBuiltIn: true
        ),
        FeaturedRepoSource(
            urlString: "https://wuxu1.github.io/wuxu-complete-plus.json",
            displayName: "Kho App Tổng Hợp (WuXu++)",
            subtitle: "https://wuxu1.github.io/wuxu-complete-plus.json",
            iconURLString: "https://i.imgur.com/stTk5jP.jpeg",
            isEnabledInAllTab: true,
            isBuiltIn: true
        ),
        FeaturedRepoSource(
            urlString: "https://repo.apptesters.org",
            displayName: "Kho IPA AppTesters",
            subtitle: "https://repo.apptesters.org",
            iconURLString: nil,
            isEnabledInAllTab: true,
            isBuiltIn: true
        ),
        FeaturedRepoSource(
            urlString: "https://ipa.cypwn.xyz/cypwn.json",
            displayName: "Kho App & Game Lớn (CyPwn IPA)",
            subtitle: "https://ipa.cypwn.xyz/cypwn.json",
            iconURLString: nil,
            isEnabledInAllTab: true,
            isBuiltIn: true
        ),
        FeaturedRepoSource(
            urlString: "https://raw.githubusercontent.com/swaggyP36000/TrollStore-IPAs/main/apps_esign.json",
            displayName: "Kho TrollStore IPAs (SwaggyP36000)",
            subtitle: "https://raw.githubusercontent.com/swaggyP36000/TrollStore-IPAs/main/apps_esign.json",
            iconURLString: nil,
            isEnabledInAllTab: true,
            isBuiltIn: true
        ),
        FeaturedRepoSource(
            urlString: "https://raw.githubusercontent.com/khcrysalis/Feather/main/app-repo.json",
            displayName: "Kho Ứng Dụng Feather Repo",
            subtitle: "https://raw.githubusercontent.com/khcrysalis/Feather/main/app-repo.json",
            iconURLString: nil,
            isEnabledInAllTab: true,
            isBuiltIn: true
        ),
        FeaturedRepoSource(
            urlString: "https://raw.githubusercontent.com/Neoncat-OG/TrollStore-IPAs/main/apps_esign.json",
            displayName: "Kho TrollStore IPAs (Neoncat-OG)",
            subtitle: "https://raw.githubusercontent.com/Neoncat-OG/TrollStore-IPAs/main/apps_esign.json",
            iconURLString: nil,
            isEnabledInAllTab: true,
            isBuiltIn: true
        ),
        FeaturedRepoSource(
            urlString: "https://fastsign.dev/repo.lite.json",
            displayName: "Kho App FastSign Lite",
            subtitle: "https://fastsign.dev/repo.lite.json",
            iconURLString: nil,
            isEnabledInAllTab: true,
            isBuiltIn: true
        ),
        FeaturedRepoSource(
            urlString: "https://raw.githubusercontent.com/vizunchik/AltStoreRus/master/apps.json",
            displayName: "Kho App & Game (AltStoreRus)",
            subtitle: "https://raw.githubusercontent.com/vizunchik/AltStoreRus/master/apps.json",
            iconURLString: nil,
            isEnabledInAllTab: true,
            isBuiltIn: true
        ),
        FeaturedRepoSource(
            urlString: "https://driftywinds.github.io/repos/esign.json",
            displayName: "Kho IPA DriftyWinds",
            subtitle: "https://driftywinds.github.io/repos/esign.json",
            iconURLString: nil,
            isEnabledInAllTab: true,
            isBuiltIn: true
        ),
        FeaturedRepoSource(
            urlString: "https://quarksources.github.io/quantumsource%2B%2B.json",
            displayName: "Kho Game & Tweaked (Quantum++)",
            subtitle: "https://quarksources.github.io/quantumsource%2B%2B.json",
            iconURLString: "https://quarksources.github.io/assets/ElementQ-Circled.png",
            isEnabledInAllTab: true,
            isBuiltIn: true
        ),
        FeaturedRepoSource(
            urlString: "https://wuxu1.github.io/wuxu-complete.json",
            displayName: "Kho Ứng Dụng Mở Rộng (WuXu Complete)",
            subtitle: "https://wuxu1.github.io/wuxu-complete.json",
            iconURLString: "https://i.imgur.com/stTk5jP.jpeg",
            isEnabledInAllTab: true,
            isBuiltIn: true
        ),
        FeaturedRepoSource(
            urlString: "https://burritosoftware.github.io/altstore/channels/burritosource.json",
            displayName: "Kho App Tweaked & Mod (Burrito)",
            subtitle: "https://burritosoftware.github.io/altstore/channels/burritosource.json",
            iconURLString: nil,
            isEnabledInAllTab: true,
            isBuiltIn: true
        )
    ]

    // Dữ liệu mồi (Preloaded Seed) đa ngôn ngữ giúp mở app lần đầu tiên cũng hiển thị danh sách ngay tức thì (0 giây)
    private static var instantBootstrapApps: [FeaturedAppItem] {
        [
            FeaturedAppItem(
                uniqueKey: "seed|com.rileytestut.Delta|1.6",
                name: "Delta - Game Emulator",
                bundleIdentifier: "com.rileytestut.Delta",
                developerName: "Riley Testut",
                version: "1.6",
                versionDateString: "2024-10-01",
                downloadURL: URL(string: "https://github.com/rileytestut/Delta/releases/download/v1.6/Delta.ipa")!,
                iconURL: URL(string: "https://f000.backblazeb2.com/file/altstore/apps/delta/icon.png"),
                sizeBytes: 33_554_432,
                subtitle: FeaturedL10n.tr(
                    "Giả lập GBA, NDS, N64, SNES, NES trên iOS",
                    "GBA, NDS, N64, SNES, NES Emulator on iOS",
                    "iOS 端 GBA、NDS、N64、SNES、NES 游戏模拟器"
                ),
                localizedDescription: FeaturedL10n.tr(
                    "Trình giả lập hệ máy Nintendo đa năng (GBA, GBC, NES, SNES, N64, NDS) hỗ trợ tay cầm và Cheat Codes.",
                    "All-in-one classic Nintendo emulator (GBA, GBC, NES, SNES, N64, NDS) with controller & cheat codes support.",
                    "全能型任天堂游戏模拟器（支持 GBA、GBC、NES、SNES、N64、NDS），支持手柄与金手指。"
                ),
                sourceName: FeaturedL10n.tr(
                    "Kho Giả Lập & Công Cụ (SideStore)",
                    "Emulators & Tools (SideStore)",
                    "模拟器与工具源 (SideStore)"
                ),
                sourceURLString: "https://community-apps.sidestore.io/sidecommunity.json",
                tintHex: "#8A2BE2"
            ),
            FeaturedAppItem(
                uniqueKey: "seed|org.ppsspp.ppsspp|1.17.1",
                name: "PPSSPP - PSP Emulator",
                bundleIdentifier: "org.ppsspp.ppsspp",
                developerName: "Henrik Rydgård",
                version: "1.17.1",
                versionDateString: "2024-09-15",
                downloadURL: URL(string: "https://github.com/hrydgard/ppsspp/releases/download/v1.17.1/PPSSPP.ipa")!,
                iconURL: URL(string: "https://www.ppsspp.org/static/img/platform/ios-icon.png"),
                sizeBytes: 28_311_552,
                subtitle: FeaturedL10n.tr(
                    "Giả lập PlayStation Portable (PSP) mượt mà",
                    "Smooth PlayStation Portable (PSP) Emulator",
                    "流畅的 PlayStation Portable (PSP) 模拟器"
                ),
                localizedDescription: FeaturedL10n.tr(
                    "Chơi mọi tựa game PSP tốc độ cao với độ phân giải Full HD/4K ngay trên iPhone & iPad.",
                    "Play PSP games at high speed with Full HD/4K upscaling directly on iPhone & iPad.",
                    "在 iPhone 和 iPad 上以全高清/4K 分辨率高速畅玩所有 PSP 游戏。"
                ),
                sourceName: FeaturedL10n.tr(
                    "Kho Giả Lập & Công Cụ (SideStore)",
                    "Emulators & Tools (SideStore)",
                    "模拟器与工具源 (SideStore)"
                ),
                sourceURLString: "https://community-apps.sidestore.io/sidecommunity.json",
                tintHex: "#007BFF"
            ),
            FeaturedAppItem(
                uniqueKey: "seed|com.utmapp.UTM-SE|4.5.4",
                name: "UTM SE - PC Virtual Machine",
                bundleIdentifier: "com.utmapp.UTM-SE",
                developerName: "Turing Software",
                version: "4.5.4",
                versionDateString: "2024-08-20",
                downloadURL: URL(string: "https://github.com/utmapp/UTM/releases/download/v4.5.4/UTM.SE.ipa")!,
                iconURL: URL(string: "https://raw.githubusercontent.com/utmapp/UTM/main/Platform/Assets.xcassets/AppIcon.appiconset/Icon-1024.png"),
                sizeBytes: 115_343_360,
                subtitle: FeaturedL10n.tr(
                    "Máy ảo chạy Windows & Linux không cần JIT",
                    "Run Windows & Linux VMs without JIT",
                    "无需 JIT 运行 Windows 与 Linux 虚拟机"
                ),
                localizedDescription: FeaturedL10n.tr(
                    "Giả lập hệ điều hành máy tính (Windows XP/7/10, Linux) trực tiếp trên iOS thông qua kiến trúc QEMU.",
                    "Emulate desktop operating systems (Windows XP/7/10, Linux) directly on iOS powered by QEMU.",
                    "基于 QEMU 架构直接在 iOS 上模拟运行桌面操作系统（Windows XP/7/10、Linux）。"
                ),
                sourceName: FeaturedL10n.tr(
                    "Kho Giả Lập & Công Cụ (SideStore)",
                    "Emulators & Tools (SideStore)",
                    "模拟器与工具源 (SideStore)"
                ),
                sourceURLString: "https://community-apps.sidestore.io/sidecommunity.json",
                tintHex: "#2c3e50"
            ),
            FeaturedAppItem(
                uniqueKey: "seed|kh.crysalis.feather|1.1.2",
                name: "Feather App Manager",
                bundleIdentifier: "kh.crysalis.feather",
                developerName: "khcrysalis",
                version: "1.1.2",
                versionDateString: "2024-11-01",
                downloadURL: URL(string: "https://github.com/khcrysalis/Feather/releases/latest/download/Feather.ipa")!,
                iconURL: URL(string: "https://raw.githubusercontent.com/khcrysalis/Feather/main/iOS/Resources/Assets.xcassets/AppIcon.appiconset/Feather_1024.png"),
                sizeBytes: 16_777_216,
                subtitle: FeaturedL10n.tr(
                    "Quản lý kho Repo & xử lý gói IPA tốc độ cao",
                    "Fast Repo Manager & IPA Package Tool",
                    "高速软件源管理与 IPA 包处理工具"
                ),
                localizedDescription: FeaturedL10n.tr(
                    "Công cụ quản lý gói IPA, chỉnh sửa thông tin Bundle ID và kho nguồn AltStore/ESign chuyên nghiệp.",
                    "Professional IPA package manager, Bundle ID editor, and AltStore/ESign repository utility.",
                    "专业的 IPA 包管理工具，支持修改 Bundle ID 以及管理 AltStore/ESign 软件源。"
                ),
                sourceName: FeaturedL10n.tr(
                    "Kho Ứng Dụng Feather Repo",
                    "Feather App Repo",
                    "Feather 官方应用源"
                ),
                sourceURLString: "https://raw.githubusercontent.com/khcrysalis/Feather/main/app-repo.json",
                tintHex: "#6f42c1"
            ),
            FeaturedAppItem(
                uniqueKey: "seed|com.burbn.instagram|350.0",
                name: "Instagram Rocket / Plus",
                bundleIdentifier: "com.burbn.instagram",
                developerName: "WuXu++",
                version: "350.0",
                versionDateString: "2024-11-10",
                downloadURL: URL(string: "https://github.com/SideStore/SideStore/releases/latest/download/SideStore.ipa")!,
                iconURL: URL(string: "https://is1-ssl.mzstatic.com/image/thumb/Purple221/v4/1c/9c/88/1c9c8812-307e-5662-6375-032db2da70e4/Prod-0-0-1x_U007emarketing-0-7-0-85-220.png/512x512bb.jpg"),
                sizeBytes: 148_897_792,
                subtitle: FeaturedL10n.tr(
                    "Tải ảnh, Reels, Story chất lượng gốc & ẩn đã xem",
                    "Download HD Photos, Reels, Stories & Ghost Mode",
                    "下载原画照片、Reels、快拍及隐身查看模式"
                ),
                localizedDescription: FeaturedL10n.tr(
                    "Bản mở rộng hỗ trợ tải video Reels, Story, ảnh chất lượng cao và xem tin nhắn ẩn danh.",
                    "Enhanced edition supporting high-quality Reels, Stories, photo downloads and anonymous message viewing.",
                    "增强版支持下载高清 Reels 视频、快拍、图片以及无痕查看消息。"
                ),
                sourceName: FeaturedL10n.tr(
                    "Kho App Tổng Hợp (WuXu++)",
                    "All-in-One Repo (WuXu++)",
                    "综合应用源 (WuXu++)"
                ),
                sourceURLString: "https://wuxu1.github.io/wuxu-complete-plus.json",
                tintHex: "#E1306C"
            ),
            FeaturedAppItem(
                uniqueKey: "seed|com.google.ios.youtube|19.45.1",
                name: "YouTube uYouEnhanced",
                bundleIdentifier: "com.google.ios.youtube",
                developerName: "dvntm0",
                version: "19.45.1",
                versionDateString: "2024-11-12",
                downloadURL: URL(string: "https://github.com/SideStore/SideStore/releases/latest/download/SideStore.ipa")!,
                iconURL: URL(string: "https://is1-ssl.mzstatic.com/image/thumb/Purple211/v4/68/74/33/68743375-50b4-2a0e-6902-2f0e3a2d4e8c/logo_youtube_color-0-0-1x_U007emarketing-0-0-0-7-0-0-sRGB-85-220.png/512x512bb.jpg"),
                sizeBytes: 162_529_280,
                subtitle: FeaturedL10n.tr(
                    "Chặn quảng cáo, phát nhạc tắt màn hình, SponsorBlock",
                    "Ad-block, Background Playback & SponsorBlock",
                    "去广告、后台播放、SponsorBlock 自动跳过赞助"
                ),
                localizedDescription: FeaturedL10n.tr(
                    "Trải nghiệm YouTube không quảng cáo, phát trong nền (PiP), tự động bỏ qua đoạn giới thiệu SponsorBlock và tải video.",
                    "Ad-free YouTube experience with background audio, PiP, SponsorBlock integration, and video downloading.",
                    "无广告 YouTube 体验，支持后台播放、画中画 (PiP)、SponsorBlock 自动跳过片头及视频下载。"
                ),
                sourceName: FeaturedL10n.tr(
                    "Kho App & Game (dvntm0)",
                    "Apps & Games Repo (dvntm0)",
                    "应用与游戏源 (dvntm0)"
                ),
                sourceURLString: "https://raw.githubusercontent.com/dvntm0/AltStore/main/repo.json",
                tintHex: "#FF0000"
            )
        ]
    }

    private init() {
        loadSavedSources()
        preloadDiskCacheIntoMemory()
    }

    private func loadSavedSources() {
        if let data = UserDefaults.standard.data(forKey: sourcesStorageKey),
           let decoded = try? JSONDecoder().decode([FeaturedRepoSource].self, from: data),
           !decoded.isEmpty {
            self.sources = decoded
        } else {
            self.sources = Self.defaultLightSources
            saveSources()
        }
    }

    private func diskCacheFileURL(for normalizedID: String) -> URL {
        var hash: UInt64 = 5381
        for byte in normalizedID.utf8 {
            hash = ((hash << 5) &+ hash) &+ UInt64(byte)
        }
        return diskCacheDirectoryURL.appendingPathComponent("repo_cache_\(hash).json")
    }

    private func preloadDiskCacheIntoMemory() {
        let decoder = JSONDecoder()
        for source in sources {
            let id = source.normalizedID
            let fileURL = diskCacheFileURL(for: id)
            if let data = try? Data(contentsOf: fileURL),
               let cachedItems = try? decoder.decode([FeaturedAppItem].self, from: data),
               !cachedItems.isEmpty {
                memoryCache[id] = cachedItems
            }
        }
    }

    private func saveSourceAppsToDiskCache(normalizedID: String, apps: [FeaturedAppItem]) {
        let fileURL = diskCacheFileURL(for: normalizedID)
        Task.detached(priority: .utility) {
            guard !Task.isCancelled else { return }
            if let encoded = try? JSONEncoder().encode(apps) {
                try? encoded.write(to: fileURL, options: .atomic)
            }
        }
    }

    func saveSources() {
        if let data = try? JSONEncoder().encode(sources) {
            UserDefaults.standard.set(data, forKey: sourcesStorageKey)
        }
    }

    func instantCachedAppsForEnabledSources() -> [FeaturedAppItem] {
        let enabledSources = sources.filter { $0.isEnabledInAllTab }
        var combined: [FeaturedAppItem] = []
        for src in enabledSources {
            if let apps = memoryCache[src.normalizedID], !apps.isEmpty {
                combined.append(contentsOf: apps)
            }
        }
        if combined.isEmpty && !enabledSources.isEmpty {
            return Self.instantBootstrapApps
        }
        return combined
    }

    func instantCachedApps(for source: FeaturedRepoSource) -> [FeaturedAppItem] {
        let id = source.normalizedID
        if let cached = memoryCache[id], !cached.isEmpty {
            return cached
        }
        let matchingBootstrap = Self.instantBootstrapApps.filter {
            $0.sourceURLString.lowercased() == id
        }
        return matchingBootstrap
    }

    func cachedApps(for source: FeaturedRepoSource) -> [FeaturedAppItem]? {
        memoryCache[source.normalizedID]
    }

    func toggleSourceInAllTab(at index: Int, enabled: Bool) {
        guard index >= 0 && index < sources.count else { return }
        sources[index].isEnabledInAllTab = enabled
        saveSources()
    }

    func removeSource(at index: Int) {
        guard index >= 0 && index < sources.count else { return }
        let removed = sources.remove(at: index)
        let id = removed.normalizedID
        memoryCache.removeValue(forKey: id)
        try? FileManager.default.removeItem(at: diskCacheFileURL(for: id))
        saveSources()
    }

    func addAndVerifyCustomSource(rawURLString: String) async -> Result<FeaturedRepoSource, Error> {
        let cleaned = FeaturedRepoSource.cleanURLString(rawURLString)
        guard let url = URL(string: cleaned), let scheme = url.scheme?.lowercased(), (scheme == "http" || scheme == "https") else {
            return .failure(NSError(domain: "SmartRepo", code: 400, userInfo: [NSLocalizedDescriptionKey: FeaturedL10n.invalidURLMessage]))
        }

        if let existingIndex = sources.firstIndex(where: { $0.normalizedID == cleaned.lowercased() }) {
            sources[existingIndex].isEnabledInAllTab = true
            saveSources()
            let existing = sources[existingIndex]
            _ = await fetchApps(for: existing, forceRefresh: true)
            return .success(existing)
        }

        let tempSource = FeaturedRepoSource(
            urlString: cleaned,
            displayName: url.host ?? FeaturedL10n.newSourceDefaultName,
            subtitle: cleaned,
            iconURLString: nil,
            isEnabledInAllTab: true,
            isBuiltIn: false
        )

        do {
            var request = URLRequest(url: url)
            request.timeoutInterval = 20
            request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X)", forHTTPHeaderField: "User-Agent")
            let (data, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                throw NSError(domain: "SmartRepo", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: FeaturedL10n.httpErrorMessage(http.statusCode)])
            }

            let parsed = await Task.detached(priority: .userInitiated) {
                FeaturedUniversalRepoParser.parse(data: data, fallbackSource: tempSource)
            }.value

            guard !parsed.apps.isEmpty else {
                throw NSError(domain: "SmartRepo", code: 422, userInfo: [NSLocalizedDescriptionKey: FeaturedL10n.noValidAppsInJSON])
            }

            let finalSource = FeaturedRepoSource(
                urlString: cleaned,
                displayName: parsed.repoName,
                subtitle: FeaturedL10n.appsCountSubtitle(count: parsed.apps.count, host: url.host ?? "Custom Repo"),
                iconURLString: parsed.repoIcon,
                isEnabledInAllTab: true,
                isBuiltIn: false
            )

            memoryCache[finalSource.normalizedID] = parsed.apps
            saveSourceAppsToDiskCache(normalizedID: finalSource.normalizedID, apps: parsed.apps)
            sources.insert(finalSource, at: 0)
            saveSources()
            return .success(finalSource)
        } catch {
            return .failure(error)
        }
    }

    func fetchApps(for source: FeaturedRepoSource, forceRefresh: Bool = false) async -> [FeaturedAppItem] {
        let id = source.normalizedID
        if Task.isCancelled {
            return memoryCache[id] ?? []
        }

        if !forceRefresh, let cached = memoryCache[id], !cached.isEmpty {
            return cached
        }

        let cleaned = FeaturedRepoSource.cleanURLString(source.urlString)
        guard let url = URL(string: cleaned) else { return memoryCache[id] ?? [] }

        do {
            var request = URLRequest(url: url)
            request.timeoutInterval = 22
            request.cachePolicy = forceRefresh ? .reloadIgnoringLocalCacheData : .useProtocolCachePolicy
            request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X)", forHTTPHeaderField: "User-Agent")

            let (data, response) = try await URLSession.shared.data(for: request)
            if Task.isCancelled {
                return memoryCache[id] ?? []
            }
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                return memoryCache[id] ?? []
            }

            let parseTask = Task.detached(priority: .utility) {
                FeaturedUniversalRepoParser.parse(data: data, fallbackSource: source)
            }
            let parsed = await withTaskCancellationHandler {
                await parseTask.value
            } onCancel: {
                parseTask.cancel()
            }

            if Task.isCancelled {
                return memoryCache[id] ?? []
            }

            if !parsed.apps.isEmpty {
                memoryCache[id] = parsed.apps
                saveSourceAppsToDiskCache(normalizedID: id, apps: parsed.apps)

                if let idx = sources.firstIndex(where: { $0.normalizedID == id }) {
                    if !parsed.repoName.isEmpty {
                        sources[idx].displayName = parsed.repoName
                    }
                    sources[idx].subtitle = FeaturedL10n.appsCountSubtitle(count: parsed.apps.count, host: url.host ?? "Repo")
                    if let icon = parsed.repoIcon, sources[idx].iconURLString == nil {
                        sources[idx].iconURLString = icon
                    }
                    saveSources()
                }
                return parsed.apps
            }
            return memoryCache[id] ?? []
        } catch {
            return memoryCache[id] ?? []
        }
    }
}

// MARK: - 🏷️ HEADER BANNER ĐỘC LẬP (.hero + ICON HỒNG ĐỒNG BỘ NEWSVIEWCONTROLLER + THANH TÌM KIẾM)
private final class FeaturedWebScrollHeaderView: UIView, UITextFieldDelegate {
    private let heroCard = UIView()
    private let heroGradient = CAGradientLayer()

    private let downloadedPillButton = UIButton(type: .system)
    private let sourcesPillButton = UIButton(type: .system)

    private let centerTitleStack = UIStackView()
    /// Huy hiệu Icon tròn Gradient Hồng + Icon tay cầm chơi game màu trắng giống hệt phong cách NewsViewController
    private let heroIconBadgeView = FeaturedPinkGradientIconBadgeView(
        symbolName: "gamecontroller.fill",
        badgeSize: 30,
        symbolSize: 13.5
    )
    private let heroTitleLabel = UILabel()
    private let loadingSpinner = UIActivityIndicatorView(style: .medium)

    private let filterStatusPillButton = UIButton(type: .system)

    // Khung tìm kiếm chính (36pt)
    private let searchBoxView = UIView()
    private let searchIconView = UIImageView()
    let searchTextField = UITextField()

    private let sectionRowStack = UIStackView()
    private let sectionLeftTitleStack = UIStackView()
    private let sectionIconBox = UIView()
    private let sectionIconImageView = UIImageView()
    private let sectionTitleLabel = UILabel()
    private let quickSwitchSourceButton = UIButton(type: .system)

    var onOpenDownloadsTapped: (() -> Void)?
    var onOpenSourcesTapped: (() -> Void)?
    var onFilterPillTapped: (() -> Void)?
    var onSearchTextChanged: ((String) -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupViews()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupViews()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        heroGradient.frame = heroCard.bounds
        CATransaction.commit()
    }

    private func setupViews() {
        backgroundColor = .clear

        // 1. Thẻ .hero Gradient
        heroCard.translatesAutoresizingMaskIntoConstraints = false
        heroCard.layer.cornerRadius = 16
        heroCard.layer.shadowColor = FeaturedCSSTheme.blue.cgColor
        heroCard.layer.shadowOffset = CGSize(width: 0, height: 6)
        heroCard.layer.shadowRadius = 14
        heroCard.layer.shadowOpacity = 0.22

        heroGradient.colors = [FeaturedCSSTheme.heroStart, FeaturedCSSTheme.heroEnd]
        heroGradient.startPoint = CGPoint(x: 0.0, y: 0.0)
        heroGradient.endPoint = CGPoint(x: 1.0, y: 1.0)
        heroGradient.cornerRadius = 16
        heroCard.layer.insertSublayer(heroGradient, at: 0)
        addSubview(heroCard)

        // Nút Đã tải (Nền trắng, chữ xanh)
        downloadedPillButton.translatesAutoresizingMaskIntoConstraints = false
        downloadedPillButton.setTitle(FeaturedL10n.downloadedButton, for: .normal)
        downloadedPillButton.setTitleColor(FeaturedCSSTheme.blue, for: .normal)
        downloadedPillButton.titleLabel?.font = UIFont.systemFont(ofSize: 12.5, weight: .heavy)
        downloadedPillButton.titleLabel?.lineBreakMode = .byClipping
        downloadedPillButton.backgroundColor = FeaturedCSSTheme.white
        downloadedPillButton.layer.cornerRadius = 15
        downloadedPillButton.contentEdgeInsets = UIEdgeInsets(top: 5, left: 10, bottom: 5, right: 10)
        downloadedPillButton.setContentCompressionResistancePriority(.required, for: .horizontal)
        downloadedPillButton.setContentHuggingPriority(.required, for: .horizontal)
        downloadedPillButton.addTarget(self, action: #selector(handleDownloadsTap), for: .touchUpInside)
        heroCard.addSubview(downloadedPillButton)

        // Nút Nguồn (Nền trắng đồng bộ 100% với nút Đã tải)
        sourcesPillButton.translatesAutoresizingMaskIntoConstraints = false
        sourcesPillButton.setTitle(FeaturedL10n.sourcesButton, for: .normal)
        sourcesPillButton.setTitleColor(FeaturedCSSTheme.blue, for: .normal)
        sourcesPillButton.titleLabel?.font = UIFont.systemFont(ofSize: 12.5, weight: .heavy)
        sourcesPillButton.titleLabel?.lineBreakMode = .byClipping
        sourcesPillButton.backgroundColor = FeaturedCSSTheme.white
        sourcesPillButton.layer.cornerRadius = 15
        sourcesPillButton.contentEdgeInsets = UIEdgeInsets(top: 5, left: 10, bottom: 5, right: 10)
        sourcesPillButton.setContentCompressionResistancePriority(.required, for: .horizontal)
        sourcesPillButton.setContentHuggingPriority(.required, for: .horizontal)
        sourcesPillButton.addTarget(self, action: #selector(handleSourcesTap), for: .touchUpInside)
        heroCard.addSubview(sourcesPillButton)

        centerTitleStack.translatesAutoresizingMaskIntoConstraints = false
        centerTitleStack.axis = .horizontal
        centerTitleStack.alignment = .center
        centerTitleStack.spacing = 8
        heroCard.addSubview(centerTitleStack)

        // Icon tròn nền Gradient Hồng (#ff5aa5 -> #ec268f) giống hệt NewsViewController
        centerTitleStack.addArrangedSubview(heroIconBadgeView)

        heroTitleLabel.text = FeaturedL10n.navTitle
        heroTitleLabel.font = UIFont.systemFont(ofSize: 17.5, weight: .heavy)
        heroTitleLabel.textColor = .white
        heroTitleLabel.adjustsFontSizeToFitWidth = true
        heroTitleLabel.minimumScaleFactor = 0.78
        heroTitleLabel.layer.shadowColor = UIColor.black.cgColor
        heroTitleLabel.layer.shadowOffset = CGSize(width: 0, height: 2)
        heroTitleLabel.layer.shadowRadius = 4
        heroTitleLabel.layer.shadowOpacity = 0.28
        centerTitleStack.addArrangedSubview(heroTitleLabel)

        loadingSpinner.color = .white
        loadingSpinner.transform = CGAffineTransform(scaleX: 0.78, y: 0.78)
        loadingSpinner.hidesWhenStopped = true
        centerTitleStack.addArrangedSubview(loadingSpinner)

        filterStatusPillButton.translatesAutoresizingMaskIntoConstraints = false
        filterStatusPillButton.setTitle(FeaturedL10n.defaultFilterPill, for: .normal)
        filterStatusPillButton.setTitleColor(.white, for: .normal)
        filterStatusPillButton.titleLabel?.font = UIFont.systemFont(ofSize: 12, weight: .bold)
        filterStatusPillButton.backgroundColor = UIColor.white.withAlphaComponent(0.18)
        filterStatusPillButton.layer.cornerRadius = 13
        filterStatusPillButton.layer.borderWidth = 1.0
        filterStatusPillButton.layer.borderColor = UIColor.white.withAlphaComponent(0.35).cgColor
        filterStatusPillButton.contentEdgeInsets = UIEdgeInsets(top: 4, left: 12, bottom: 4, right: 12)
        filterStatusPillButton.addTarget(self, action: #selector(handleFilterPillTap), for: .touchUpInside)
        heroCard.addSubview(filterStatusPillButton)

        // 2. Thanh tìm kiếm đơn gọn (Cao 36pt)
        searchBoxView.translatesAutoresizingMaskIntoConstraints = false
        searchBoxView.backgroundColor = FeaturedCSSTheme.white
        searchBoxView.layer.cornerRadius = 11
        searchBoxView.layer.borderWidth = 1.0
        searchBoxView.layer.borderColor = FeaturedCSSTheme.cardBorder.cgColor
        searchBoxView.layer.shadowColor = FeaturedCSSTheme.blue.cgColor
        searchBoxView.layer.shadowOffset = CGSize(width: 0, height: 2)
        searchBoxView.layer.shadowRadius = 6
        searchBoxView.layer.shadowOpacity = 0.04
        addSubview(searchBoxView)

        searchIconView.translatesAutoresizingMaskIntoConstraints = false
        searchIconView.image = UIImage(systemName: "magnifyingglass")
        searchIconView.tintColor = FeaturedCSSTheme.blue
        searchIconView.contentMode = .scaleAspectFit
        searchBoxView.addSubview(searchIconView)

        searchTextField.translatesAutoresizingMaskIntoConstraints = false
        searchTextField.font = UIFont.systemFont(ofSize: 13.5, weight: .medium)
        searchTextField.textColor = FeaturedCSSTheme.pureBlack
        searchTextField.clearButtonMode = .whileEditing
        searchTextField.returnKeyType = .done
        searchTextField.autocorrectionType = .no
        searchTextField.spellCheckingType = .no
        searchTextField.smartQuotesType = .no
        searchTextField.smartDashesType = .no
        searchTextField.autocapitalizationType = .none
        searchTextField.attributedPlaceholder = NSAttributedString(
            string: FeaturedL10n.searchPlaceholder,
            attributes: [.foregroundColor: FeaturedCSSTheme.darkGray.withAlphaComponent(0.6)]
        )
        searchTextField.delegate = self
        searchTextField.addTarget(self, action: #selector(handleTextFieldEditingChanged(_:)), for: .editingChanged)
        searchBoxView.addSubview(searchTextField)

        // 3. Hàng tiêu đề danh sách (Có ô Icon 24x24 bo góc 7pt nền xanh mờ 14% giống SectionHeaderView của NewsViewController)
        sectionRowStack.translatesAutoresizingMaskIntoConstraints = false
        sectionRowStack.axis = .horizontal
        sectionRowStack.alignment = .center
        sectionRowStack.distribution = .equalSpacing
        addSubview(sectionRowStack)

        sectionLeftTitleStack.axis = .horizontal
        sectionLeftTitleStack.alignment = .center
        sectionLeftTitleStack.spacing = 7

        sectionIconBox.translatesAutoresizingMaskIntoConstraints = false
        sectionIconBox.backgroundColor = FeaturedCSSTheme.blue.withAlphaComponent(0.14)
        sectionIconBox.layer.cornerRadius = 7
        sectionIconBox.layer.cornerCurve = .continuous

        sectionIconImageView.translatesAutoresizingMaskIntoConstraints = false
        let sectionIconCfg = UIImage.SymbolConfiguration(pointSize: 12.5, weight: .heavy)
        sectionIconImageView.image = UIImage(systemName: "square.grid.2x2.fill", withConfiguration: sectionIconCfg)
        sectionIconImageView.tintColor = FeaturedCSSTheme.blue
        sectionIconImageView.contentMode = .scaleAspectFit
        sectionIconBox.addSubview(sectionIconImageView)

        NSLayoutConstraint.activate([
            sectionIconBox.widthAnchor.constraint(equalToConstant: 24),
            sectionIconBox.heightAnchor.constraint(equalToConstant: 24),
            sectionIconImageView.centerXAnchor.constraint(equalTo: sectionIconBox.centerXAnchor),
            sectionIconImageView.centerYAnchor.constraint(equalTo: sectionIconBox.centerYAnchor)
        ])

        sectionLeftTitleStack.addArrangedSubview(sectionIconBox)

        sectionTitleLabel.font = UIFont.systemFont(ofSize: 13.5, weight: .heavy)
        sectionTitleLabel.textColor = FeaturedCSSTheme.blue
        sectionTitleLabel.text = FeaturedL10n.defaultSectionTitle
        sectionLeftTitleStack.addArrangedSubview(sectionTitleLabel)

        sectionRowStack.addArrangedSubview(sectionLeftTitleStack)

        quickSwitchSourceButton.setTitle(FeaturedL10n.quickPickSource, for: .normal)
        quickSwitchSourceButton.setTitleColor(FeaturedCSSTheme.purple, for: .normal)
        quickSwitchSourceButton.titleLabel?.font = UIFont.systemFont(ofSize: 12, weight: .bold)
        quickSwitchSourceButton.backgroundColor = FeaturedCSSTheme.purplePillBg
        quickSwitchSourceButton.layer.cornerRadius = 12
        quickSwitchSourceButton.layer.borderWidth = 0.8
        quickSwitchSourceButton.layer.borderColor = FeaturedCSSTheme.purple.withAlphaComponent(0.28).cgColor
        quickSwitchSourceButton.contentEdgeInsets = UIEdgeInsets(top: 4, left: 10, bottom: 4, right: 10)
        quickSwitchSourceButton.addTarget(self, action: #selector(handleFilterPillTap), for: .touchUpInside)
        sectionRowStack.addArrangedSubview(quickSwitchSourceButton)

        NSLayoutConstraint.activate([
            heroCard.topAnchor.constraint(equalTo: topAnchor, constant: 6),
            heroCard.leadingAnchor.constraint(equalTo: leadingAnchor),
            heroCard.trailingAnchor.constraint(equalTo: trailingAnchor),
            heroCard.heightAnchor.constraint(equalToConstant: 86),

            downloadedPillButton.leadingAnchor.constraint(equalTo: heroCard.leadingAnchor, constant: 10),
            downloadedPillButton.topAnchor.constraint(equalTo: heroCard.topAnchor, constant: 10),
            downloadedPillButton.heightAnchor.constraint(equalToConstant: 30),

            sourcesPillButton.trailingAnchor.constraint(equalTo: heroCard.trailingAnchor, constant: -10),
            sourcesPillButton.centerYAnchor.constraint(equalTo: downloadedPillButton.centerYAnchor),
            sourcesPillButton.heightAnchor.constraint(equalToConstant: 30),

            centerTitleStack.centerXAnchor.constraint(equalTo: heroCard.centerXAnchor),
            centerTitleStack.centerYAnchor.constraint(equalTo: downloadedPillButton.centerYAnchor),
            centerTitleStack.leadingAnchor.constraint(greaterThanOrEqualTo: downloadedPillButton.trailingAnchor, constant: 6),
            centerTitleStack.trailingAnchor.constraint(lessThanOrEqualTo: sourcesPillButton.leadingAnchor, constant: -6),

            filterStatusPillButton.centerXAnchor.constraint(equalTo: heroCard.centerXAnchor),
            filterStatusPillButton.bottomAnchor.constraint(equalTo: heroCard.bottomAnchor, constant: -9),
            filterStatusPillButton.heightAnchor.constraint(equalToConstant: 26),
            filterStatusPillButton.leadingAnchor.constraint(greaterThanOrEqualTo: heroCard.leadingAnchor, constant: 12),
            filterStatusPillButton.trailingAnchor.constraint(lessThanOrEqualTo: heroCard.trailingAnchor, constant: -12),

            searchBoxView.topAnchor.constraint(equalTo: heroCard.bottomAnchor, constant: 8),
            searchBoxView.leadingAnchor.constraint(equalTo: leadingAnchor),
            searchBoxView.trailingAnchor.constraint(equalTo: trailingAnchor),
            searchBoxView.heightAnchor.constraint(equalToConstant: 36),

            searchIconView.leadingAnchor.constraint(equalTo: searchBoxView.leadingAnchor, constant: 11),
            searchIconView.centerYAnchor.constraint(equalTo: searchBoxView.centerYAnchor),
            searchIconView.widthAnchor.constraint(equalToConstant: 15),
            searchIconView.heightAnchor.constraint(equalToConstant: 15),

            searchTextField.leadingAnchor.constraint(equalTo: searchIconView.trailingAnchor, constant: 8),
            searchTextField.trailingAnchor.constraint(equalTo: searchBoxView.trailingAnchor, constant: -8),
            searchTextField.topAnchor.constraint(equalTo: searchBoxView.topAnchor),
            searchTextField.bottomAnchor.constraint(equalTo: searchBoxView.bottomAnchor),

            sectionRowStack.topAnchor.constraint(equalTo: searchBoxView.bottomAnchor, constant: 8),
            sectionRowStack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
            sectionRowStack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
            sectionRowStack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4)
        ])
    }

    func updateHeaderState(
        isLoading: Bool,
        filterText: String,
        totalAppsCount: Int,
        downloadedCount: Int
    ) {
        if isLoading {
            loadingSpinner.startAnimating()
        } else {
            loadingSpinner.stopAnimating()
        }

        heroTitleLabel.text = FeaturedL10n.navTitle
        sourcesPillButton.setTitle(FeaturedL10n.sourcesButton, for: .normal)
        quickSwitchSourceButton.setTitle(FeaturedL10n.quickPickSource, for: .normal)
        searchTextField.attributedPlaceholder = NSAttributedString(
            string: FeaturedL10n.searchPlaceholder,
            attributes: [.foregroundColor: FeaturedCSSTheme.darkGray.withAlphaComponent(0.6)]
        )

        let dlTitle = downloadedCount > 0 ? "📥 (\(downloadedCount))" : FeaturedL10n.downloadedButton
        downloadedPillButton.setTitle(dlTitle, for: .normal)

        filterStatusPillButton.setTitle(filterText, for: .normal)
        sectionTitleLabel.text = FeaturedL10n.sectionTitle(count: totalAppsCount)
    }

    @objc private func handleTextFieldEditingChanged(_ sender: UITextField) {
        onSearchTextChanged?(sender.text ?? "")
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }

    @objc private func handleDownloadsTap() {
        onOpenDownloadsTapped?()
    }

    @objc private func handleSourcesTap() {
        onOpenSourcesTapped?()
    }

    @objc private func handleFilterPillTap() {
        onFilterPillTapped?()
    }
}

// MARK: - 📌 THANH NỔI THÔNG MINH KHI LƯỚT (MẶC ĐỊNH: ICON ĐÃ TẢI TRÁI + ICON TÌM KIẾM PHẢI ĐỒNG ĐIỆU; NHẤN ICON TÌM KIẾM -> MỞ KHUNG NHẬP; LƯỚT -> THU VỀ ICON)
private final class FeaturedCompactFloatingBarView: UIView, UITextFieldDelegate {
    private let downloadButtonContainer = UIView()
    private let downloadIconButton = UIButton(type: .system)
    private let badgeLabel = UILabel()

    // Nút Icon Tìm kiếm bên phải (đồng điệu 100% với nút Icon Đã tải bên trái)
    private let searchButtonContainer = UIView()
    private let searchIconButton = UIButton(type: .system)
    private let activeQueryDot = UIView()

    // Khung nhập tìm kiếm mở rộng khi nhấn vào Icon Tìm kiếm
    private let searchContainer = UIView()
    private let searchIconView = UIImageView()
    let searchTextField = UITextField()

    private var searchExpandedLeadingConstraint: NSLayoutConstraint!
    private var searchCollapsedWidthConstraint: NSLayoutConstraint!
    private(set) var isSearchExpanded: Bool = false

    var onOpenDownloadsTapped: (() -> Void)?
    var onSearchTextChanged: ((String) -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupViews()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupViews()
    }

    // Cho phép chạm xuyên qua khoảng trống ở giữa 2 icon để người dùng cuộn/bấm vào danh sách app bên dưới bình thường
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard !isHidden, alpha > 0.01 else { return nil }

        let downloadPoint = convert(point, to: downloadButtonContainer)
        if downloadButtonContainer.bounds.insetBy(dx: -6, dy: -6).contains(downloadPoint) {
            return super.hitTest(point, with: event) ?? downloadIconButton
        }

        if isSearchExpanded {
            let searchBoxPoint = convert(point, to: searchContainer)
            if searchContainer.bounds.insetBy(dx: -4, dy: -4).contains(searchBoxPoint) {
                return super.hitTest(point, with: event)
            }
        } else {
            let searchBtnPoint = convert(point, to: searchButtonContainer)
            if searchButtonContainer.bounds.insetBy(dx: -6, dy: -6).contains(searchBtnPoint) {
                return super.hitTest(point, with: event) ?? searchIconButton
            }
        }

        return nil
    }

    private func setupViews() {
        backgroundColor = .clear

        // 1. Nút nổi Icon Đã tải bên trái (Tròn 38x38pt, nền trắng tinh tế, có bóng nổi)
        downloadButtonContainer.translatesAutoresizingMaskIntoConstraints = false
        downloadButtonContainer.backgroundColor = FeaturedCSSTheme.white.withAlphaComponent(0.96)
        downloadButtonContainer.layer.cornerRadius = 19
        downloadButtonContainer.layer.borderWidth = 1.0
        downloadButtonContainer.layer.borderColor = FeaturedCSSTheme.cardBorder.cgColor
        downloadButtonContainer.layer.shadowColor = FeaturedCSSTheme.primary.cgColor
        downloadButtonContainer.layer.shadowOffset = CGSize(width: 0, height: 4)
        downloadButtonContainer.layer.shadowRadius = 10
        downloadButtonContainer.layer.shadowOpacity = 0.14
        addSubview(downloadButtonContainer)

        downloadIconButton.translatesAutoresizingMaskIntoConstraints = false
        let iconConfig = UIImage.SymbolConfiguration(pointSize: 16, weight: .bold)
        downloadIconButton.setImage(UIImage(systemName: "tray.and.arrow.down.fill", withConfiguration: iconConfig), for: .normal)
        downloadIconButton.tintColor = FeaturedCSSTheme.blue
        downloadIconButton.addTarget(self, action: #selector(handleDownloadTap), for: .touchUpInside)
        downloadButtonContainer.addSubview(downloadIconButton)

        badgeLabel.translatesAutoresizingMaskIntoConstraints = false
        badgeLabel.backgroundColor = FeaturedCSSTheme.blue
        badgeLabel.textColor = .white
        badgeLabel.font = UIFont.systemFont(ofSize: 10, weight: .heavy)
        badgeLabel.textAlignment = .center
        badgeLabel.layer.cornerRadius = 8.5
        badgeLabel.layer.masksToBounds = true
        badgeLabel.layer.borderWidth = 1.5
        badgeLabel.layer.borderColor = UIColor.white.cgColor
        badgeLabel.isHidden = true
        downloadButtonContainer.addSubview(badgeLabel)

        // 2. Nút nổi Icon Tìm kiếm bên phải (Đồng điệu 100% với nút Icon Đã tải: Tròn 38x38pt, nền trắng 0.96, viền & bóng giống hệt)
        searchButtonContainer.translatesAutoresizingMaskIntoConstraints = false
        searchButtonContainer.backgroundColor = FeaturedCSSTheme.white.withAlphaComponent(0.96)
        searchButtonContainer.layer.cornerRadius = 19
        searchButtonContainer.layer.borderWidth = 1.0
        searchButtonContainer.layer.borderColor = FeaturedCSSTheme.cardBorder.cgColor
        searchButtonContainer.layer.shadowColor = FeaturedCSSTheme.primary.cgColor
        searchButtonContainer.layer.shadowOffset = CGSize(width: 0, height: 4)
        searchButtonContainer.layer.shadowRadius = 10
        searchButtonContainer.layer.shadowOpacity = 0.14
        addSubview(searchButtonContainer)

        searchIconButton.translatesAutoresizingMaskIntoConstraints = false
        searchIconButton.setImage(UIImage(systemName: "magnifyingglass", withConfiguration: iconConfig), for: .normal)
        searchIconButton.tintColor = FeaturedCSSTheme.blue
        searchIconButton.addTarget(self, action: #selector(handleSearchIconTap), for: .touchUpInside)
        searchButtonContainer.addSubview(searchIconButton)

        // Chấm tròn nhỏ góc trên phải báo hiệu đang có từ khóa lọc (ví dụ đang lọc "Youtube")
        activeQueryDot.translatesAutoresizingMaskIntoConstraints = false
        activeQueryDot.backgroundColor = FeaturedCSSTheme.blue
        activeQueryDot.layer.cornerRadius = 5
        activeQueryDot.layer.borderWidth = 1.5
        activeQueryDot.layer.borderColor = UIColor.white.cgColor
        activeQueryDot.isHidden = true
        activeQueryDot.isUserInteractionEnabled = false
        searchButtonContainer.addSubview(activeQueryDot)

        // 3. Khung tìm kiếm mở rộng (chỉ hiện khi bấm vào Icon Tìm kiếm, thu gọn lại thành Icon khi lướt)
        searchContainer.translatesAutoresizingMaskIntoConstraints = false
        searchContainer.backgroundColor = FeaturedCSSTheme.white.withAlphaComponent(0.96)
        searchContainer.layer.cornerRadius = 19
        searchContainer.layer.borderWidth = 1.0
        searchContainer.layer.borderColor = FeaturedCSSTheme.cardBorder.cgColor
        searchContainer.layer.shadowColor = FeaturedCSSTheme.primary.cgColor
        searchContainer.layer.shadowOffset = CGSize(width: 0, height: 4)
        searchContainer.layer.shadowRadius = 10
        searchContainer.layer.shadowOpacity = 0.14
        searchContainer.alpha = 0.0
        searchContainer.isHidden = true
        addSubview(searchContainer)

        searchIconView.translatesAutoresizingMaskIntoConstraints = false
        let searchSymbolCfg = UIImage.SymbolConfiguration(pointSize: 15, weight: .bold)
        searchIconView.image = UIImage(systemName: "magnifyingglass", withConfiguration: searchSymbolCfg)
        searchIconView.tintColor = FeaturedCSSTheme.blue
        searchIconView.contentMode = .scaleAspectFit
        searchContainer.addSubview(searchIconView)

        searchTextField.translatesAutoresizingMaskIntoConstraints = false
        searchTextField.font = UIFont.systemFont(ofSize: 13.5, weight: .semibold)
        searchTextField.textColor = FeaturedCSSTheme.pureBlack
        searchTextField.clearButtonMode = .whileEditing
        searchTextField.returnKeyType = .done
        searchTextField.autocorrectionType = .no
        searchTextField.spellCheckingType = .no
        searchTextField.smartQuotesType = .no
        searchTextField.smartDashesType = .no
        searchTextField.autocapitalizationType = .none
        searchTextField.attributedPlaceholder = NSAttributedString(
            string: FeaturedL10n.searchPlaceholder,
            attributes: [.foregroundColor: FeaturedCSSTheme.darkGray.withAlphaComponent(0.6)]
        )
        searchTextField.delegate = self
        searchTextField.addTarget(self, action: #selector(handleTextChanged(_:)), for: .editingChanged)
        searchContainer.addSubview(searchTextField)

        searchExpandedLeadingConstraint = searchContainer.leadingAnchor.constraint(equalTo: downloadButtonContainer.trailingAnchor, constant: 8)
        searchCollapsedWidthConstraint = searchContainer.widthAnchor.constraint(equalToConstant: 38)

        NSLayoutConstraint.activate([
            // Nút Đã tải bên trái
            downloadButtonContainer.leadingAnchor.constraint(equalTo: leadingAnchor),
            downloadButtonContainer.centerYAnchor.constraint(equalTo: centerYAnchor),
            downloadButtonContainer.widthAnchor.constraint(equalToConstant: 38),
            downloadButtonContainer.heightAnchor.constraint(equalToConstant: 38),

            downloadIconButton.topAnchor.constraint(equalTo: downloadButtonContainer.topAnchor),
            downloadIconButton.leadingAnchor.constraint(equalTo: downloadButtonContainer.leadingAnchor),
            downloadIconButton.trailingAnchor.constraint(equalTo: downloadButtonContainer.trailingAnchor),
            downloadIconButton.bottomAnchor.constraint(equalTo: downloadButtonContainer.bottomAnchor),

            badgeLabel.topAnchor.constraint(equalTo: downloadButtonContainer.topAnchor, constant: -3),
            badgeLabel.trailingAnchor.constraint(equalTo: downloadButtonContainer.trailingAnchor, constant: 4),
            badgeLabel.heightAnchor.constraint(equalToConstant: 17),
            badgeLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 17),

            // Nút Icon Tìm kiếm bên phải
            searchButtonContainer.trailingAnchor.constraint(equalTo: trailingAnchor),
            searchButtonContainer.centerYAnchor.constraint(equalTo: centerYAnchor),
            searchButtonContainer.widthAnchor.constraint(equalToConstant: 38),
            searchButtonContainer.heightAnchor.constraint(equalToConstant: 38),

            searchIconButton.topAnchor.constraint(equalTo: searchButtonContainer.topAnchor),
            searchIconButton.leadingAnchor.constraint(equalTo: searchButtonContainer.leadingAnchor),
            searchIconButton.trailingAnchor.constraint(equalTo: searchButtonContainer.trailingAnchor),
            searchIconButton.bottomAnchor.constraint(equalTo: searchButtonContainer.bottomAnchor),

            activeQueryDot.topAnchor.constraint(equalTo: searchButtonContainer.topAnchor, constant: 2),
            activeQueryDot.trailingAnchor.constraint(equalTo: searchButtonContainer.trailingAnchor, constant: -2),
            activeQueryDot.widthAnchor.constraint(equalToConstant: 10),
            activeQueryDot.heightAnchor.constraint(equalToConstant: 10),

            // Khung nhập tìm kiếm (mặc định thu gọn ở bên phải)
            searchContainer.trailingAnchor.constraint(equalTo: trailingAnchor),
            searchContainer.centerYAnchor.constraint(equalTo: centerYAnchor),
            searchContainer.heightAnchor.constraint(equalToConstant: 38),
            searchCollapsedWidthConstraint,

            searchIconView.leadingAnchor.constraint(equalTo: searchContainer.leadingAnchor, constant: 13),
            searchIconView.centerYAnchor.constraint(equalTo: searchContainer.centerYAnchor),
            searchIconView.widthAnchor.constraint(equalToConstant: 16),
            searchIconView.heightAnchor.constraint(equalToConstant: 16),

            searchTextField.leadingAnchor.constraint(equalTo: searchIconView.trailingAnchor, constant: 8),
            searchTextField.trailingAnchor.constraint(equalTo: searchContainer.trailingAnchor, constant: -10),
            searchTextField.topAnchor.constraint(equalTo: searchContainer.topAnchor),
            searchTextField.bottomAnchor.constraint(equalTo: searchContainer.bottomAnchor)
        ])
    }

    func updateLocalization() {
        searchTextField.attributedPlaceholder = NSAttributedString(
            string: FeaturedL10n.searchPlaceholder,
            attributes: [.foregroundColor: FeaturedCSSTheme.darkGray.withAlphaComponent(0.6)]
        )
    }

    func updateDownloadedCount(_ count: Int) {
        if count > 0 {
            badgeLabel.isHidden = false
            badgeLabel.text = count > 99 ? "99+" : "\(count)"
        } else {
            badgeLabel.isHidden = true
        }
    }

    private func refreshActiveQueryDot() {
        let hasQuery = !(searchTextField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        activeQueryDot.isHidden = !hasQuery
    }

    /// Mở rộng khung nhập tìm kiếm khi nhấn vào Icon Tìm kiếm bên phải
    func expandSearchBox(animated: Bool = true, focusKeyboard: Bool = true) {
        guard !isSearchExpanded else {
            if focusKeyboard && !searchTextField.isFirstResponder {
                searchTextField.becomeFirstResponder()
            }
            return
        }
        isSearchExpanded = true
        searchContainer.isHidden = false

        searchCollapsedWidthConstraint.isActive = false
        searchExpandedLeadingConstraint.isActive = true

        let updates = {
            self.searchButtonContainer.alpha = 0.0
            self.searchButtonContainer.transform = CGAffineTransform(scaleX: 0.85, y: 0.85)
            self.searchContainer.alpha = 1.0
            self.layoutIfNeeded()
        }

        if animated {
            UIView.animate(withDuration: 0.22, delay: 0, options: [.curveEaseOut, .beginFromCurrentState], animations: updates) { _ in
                if self.isSearchExpanded {
                    self.searchButtonContainer.isHidden = true
                }
            }
        } else {
            updates()
            searchButtonContainer.isHidden = true
        }

        if focusKeyboard {
            searchTextField.becomeFirstResponder()
        }
    }

    /// Thu gọn khung nhập tìm kiếm trở về lại Icon Tìm kiếm bên phải (khi người dùng lướt lên/xuống)
    func collapseToIconsOnly(animated: Bool = true) {
        refreshActiveQueryDot()
        if searchTextField.isFirstResponder {
            searchTextField.resignFirstResponder()
        }
        guard isSearchExpanded else { return }
        isSearchExpanded = false

        searchButtonContainer.isHidden = false
        searchExpandedLeadingConstraint.isActive = false
        searchCollapsedWidthConstraint.isActive = true

        let updates = {
            self.searchContainer.alpha = 0.0
            self.searchButtonContainer.alpha = 1.0
            self.searchButtonContainer.transform = .identity
            self.layoutIfNeeded()
        }

        if animated {
            UIView.animate(withDuration: 0.20, delay: 0, options: [.curveEaseInOut, .beginFromCurrentState], animations: updates) { _ in
                if !self.isSearchExpanded {
                    self.searchContainer.isHidden = true
                }
            }
        } else {
            updates()
            searchContainer.isHidden = true
        }
    }

    @objc private func handleDownloadTap() {
        UIView.animate(withDuration: 0.1, animations: {
            self.downloadButtonContainer.transform = CGAffineTransform(scaleX: 0.92, y: 0.92)
        }) { _ in
            UIView.animate(withDuration: 0.15) {
                self.downloadButtonContainer.transform = .identity
            }
        }
        onOpenDownloadsTapped?()
    }

    @objc private func handleSearchIconTap() {
        UIView.animate(withDuration: 0.1, animations: {
            self.searchButtonContainer.transform = CGAffineTransform(scaleX: 0.92, y: 0.92)
        }) { _ in
            self.expandSearchBox(animated: true, focusKeyboard: true)
        }
    }

    @objc private func handleTextChanged(_ sender: UITextField) {
        refreshActiveQueryDot()
        onSearchTextChanged?(sender.text ?? "")
    }

    func syncTextSilently(_ text: String) {
        if searchTextField.text != text {
            searchTextField.text = text
        }
        refreshActiveQueryDot()
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }
}

// MARK: - 🃏 CELL HIỂN THỊ ỨNG DỤNG CHUẨN THẺ TRẮNG VIỀN CSS (#e6ebf2) - XỬ LÝ TỐT HÀNG 1 & HÀNG 2 KHÔNG BAO GIỜ ĐÈ KHUNG
private final class FeaturedHubAppCollectionViewCell: UICollectionViewCell {
    static let reuseIdentifier = "FeaturedHubAppCollectionViewCell"

    private let cardView = UIView()
    private let iconImageView = UIImageView()
    private let nameLabel = UILabel()
    private let bundleIDLabel = UILabel()
    private let metaLabel = UILabel()
    private let sourceBadgeView = UIView()
    private let sourceBadgeLabel = UILabel()
    private let descLabel = UILabel()
    private let actionButton = UIButton(type: .system)
    private let progressBarBg = UIView()
    private let progressBarFill = UIView()
    private var progressWidthConstraint: NSLayoutConstraint!

    private var currentDownloadKey: String?
    private var imageLoadTask: Task<Void, Never>?
    var onActionTapped: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupViews()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupViews()
    }

    deinit {
        imageLoadTask?.cancel()
    }

    private func setupViews() {
        backgroundColor = .clear
        contentView.backgroundColor = .clear

        cardView.translatesAutoresizingMaskIntoConstraints = false
        cardView.backgroundColor = FeaturedCSSTheme.white
        cardView.layer.cornerRadius = 16
        cardView.layer.borderWidth = 1.0
        cardView.layer.borderColor = FeaturedCSSTheme.cardBorder.cgColor
        cardView.layer.shadowColor = FeaturedCSSTheme.blue.cgColor
        cardView.layer.shadowOffset = CGSize(width: 0, height: 3)
        cardView.layer.shadowRadius = 10
        cardView.layer.shadowOpacity = 0.05
        cardView.clipsToBounds = true
        contentView.addSubview(cardView)

        iconImageView.translatesAutoresizingMaskIntoConstraints = false
        iconImageView.backgroundColor = FeaturedCSSTheme.light
        iconImageView.contentMode = .scaleAspectFill
        iconImageView.layer.cornerRadius = 13
        iconImageView.layer.borderWidth = 0.8
        iconImageView.layer.borderColor = FeaturedCSSTheme.innerBorder.cgColor
        iconImageView.clipsToBounds = true
        cardView.addSubview(iconImageView)

        nameLabel.translatesAutoresizingMaskIntoConstraints = false
        nameLabel.font = UIFont.systemFont(ofSize: 15, weight: .bold)
        nameLabel.textColor = FeaturedCSSTheme.pureBlack
        nameLabel.numberOfLines = 1
        cardView.addSubview(nameLabel)

        bundleIDLabel.translatesAutoresizingMaskIntoConstraints = false
        bundleIDLabel.font = UIFont.monospacedSystemFont(ofSize: 11, weight: .semibold)
        bundleIDLabel.textColor = FeaturedCSSTheme.blue
        bundleIDLabel.numberOfLines = 1
        bundleIDLabel.lineBreakMode = .byTruncatingMiddle
        cardView.addSubview(bundleIDLabel)

        metaLabel.translatesAutoresizingMaskIntoConstraints = false
        metaLabel.font = UIFont.systemFont(ofSize: 11.5, weight: .semibold)
        metaLabel.textColor = FeaturedCSSTheme.darkGray
        metaLabel.numberOfLines = 1
        cardView.addSubview(metaLabel)

        sourceBadgeView.translatesAutoresizingMaskIntoConstraints = false
        sourceBadgeView.backgroundColor = FeaturedCSSTheme.infoBg
        sourceBadgeView.layer.cornerRadius = 6
        sourceBadgeView.layer.borderWidth = 0.7
        sourceBadgeView.layer.borderColor = FeaturedCSSTheme.blue.withAlphaComponent(0.22).cgColor
        cardView.addSubview(sourceBadgeView)

        sourceBadgeLabel.translatesAutoresizingMaskIntoConstraints = false
        sourceBadgeLabel.font = UIFont.systemFont(ofSize: 10.5, weight: .bold)
        sourceBadgeLabel.textColor = FeaturedCSSTheme.blue
        sourceBadgeLabel.numberOfLines = 1
        sourceBadgeView.addSubview(sourceBadgeLabel)

        descLabel.translatesAutoresizingMaskIntoConstraints = false
        descLabel.font = UIFont.systemFont(ofSize: 12, weight: .regular)
        descLabel.textColor = FeaturedCSSTheme.darkGray
        descLabel.numberOfLines = 2
        descLabel.lineBreakMode = .byTruncatingTail
        descLabel.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        cardView.addSubview(descLabel)

        actionButton.translatesAutoresizingMaskIntoConstraints = false
        actionButton.titleLabel?.font = UIFont.systemFont(ofSize: 12, weight: .heavy)
        actionButton.layer.cornerRadius = 15
        actionButton.contentEdgeInsets = UIEdgeInsets(top: 6, left: 12, bottom: 6, right: 12)
        actionButton.addTarget(self, action: #selector(handleActionButtonTapped), for: .touchUpInside)
        cardView.addSubview(actionButton)

        progressBarBg.translatesAutoresizingMaskIntoConstraints = false
        progressBarBg.backgroundColor = FeaturedCSSTheme.blue.withAlphaComponent(0.12)
        progressBarBg.layer.cornerRadius = 2.0
        progressBarBg.clipsToBounds = true
        progressBarBg.isHidden = true
        cardView.addSubview(progressBarBg)

        progressBarFill.translatesAutoresizingMaskIntoConstraints = false
        progressBarFill.backgroundColor = FeaturedCSSTheme.blue
        progressBarFill.layer.cornerRadius = 2.0
        progressBarBg.addSubview(progressBarFill)

        progressWidthConstraint = progressBarFill.widthAnchor.constraint(equalToConstant: 0)

        NSLayoutConstraint.activate([
            cardView.topAnchor.constraint(equalTo: contentView.topAnchor),
            cardView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            cardView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            cardView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),

            iconImageView.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 12),
            iconImageView.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 10),
            iconImageView.widthAnchor.constraint(equalToConstant: 52),
            iconImageView.heightAnchor.constraint(equalToConstant: 52),

            actionButton.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -12),
            actionButton.centerYAnchor.constraint(equalTo: iconImageView.centerYAnchor),
            actionButton.heightAnchor.constraint(equalToConstant: 30),
            actionButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 92),

            nameLabel.topAnchor.constraint(equalTo: iconImageView.topAnchor, constant: -1),
            nameLabel.leadingAnchor.constraint(equalTo: iconImageView.trailingAnchor, constant: 10),
            nameLabel.trailingAnchor.constraint(lessThanOrEqualTo: actionButton.leadingAnchor, constant: -8),

            bundleIDLabel.topAnchor.constraint(equalTo: nameLabel.bottomAnchor, constant: 1),
            bundleIDLabel.leadingAnchor.constraint(equalTo: nameLabel.leadingAnchor),
            bundleIDLabel.trailingAnchor.constraint(lessThanOrEqualTo: actionButton.leadingAnchor, constant: -8),

            metaLabel.topAnchor.constraint(equalTo: bundleIDLabel.bottomAnchor, constant: 1),
            metaLabel.leadingAnchor.constraint(equalTo: nameLabel.leadingAnchor),
            metaLabel.trailingAnchor.constraint(lessThanOrEqualTo: actionButton.leadingAnchor, constant: -8),

            sourceBadgeView.topAnchor.constraint(equalTo: iconImageView.bottomAnchor, constant: 6),
            sourceBadgeView.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 12),
            sourceBadgeView.trailingAnchor.constraint(lessThanOrEqualTo: cardView.trailingAnchor, constant: -12),
            sourceBadgeView.heightAnchor.constraint(equalToConstant: 18),

            sourceBadgeLabel.leadingAnchor.constraint(equalTo: sourceBadgeView.leadingAnchor, constant: 6),
            sourceBadgeLabel.trailingAnchor.constraint(equalTo: sourceBadgeView.trailingAnchor, constant: -6),
            sourceBadgeLabel.centerYAnchor.constraint(equalTo: sourceBadgeView.centerYAnchor),

            descLabel.topAnchor.constraint(equalTo: sourceBadgeView.bottomAnchor, constant: 5),
            descLabel.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 12),
            descLabel.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -12),
            descLabel.bottomAnchor.constraint(lessThanOrEqualTo: cardView.bottomAnchor, constant: -10),

            progressBarBg.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 12),
            progressBarBg.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -12),
            progressBarBg.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -4),
            progressBarBg.heightAnchor.constraint(equalToConstant: 3.5),

            progressBarFill.leadingAnchor.constraint(equalTo: progressBarBg.leadingAnchor),
            progressBarFill.topAnchor.constraint(equalTo: progressBarBg.topAnchor),
            progressBarFill.bottomAnchor.constraint(equalTo: progressBarBg.bottomAnchor),
            progressWidthConstraint
        ])
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        imageLoadTask?.cancel()
        imageLoadTask = nil
        iconImageView.image = UIImage(systemName: "app.fill")?.withTintColor(FeaturedCSSTheme.blue.withAlphaComponent(0.35), renderingMode: .alwaysOriginal)
        currentDownloadKey = nil
    }

    @objc private func handleActionButtonTapped() {
        UIView.animate(withDuration: 0.1, animations: {
            self.actionButton.transform = CGAffineTransform(scaleX: 0.94, y: 0.94)
        }) { _ in
            UIView.animate(withDuration: 0.15) {
                self.actionButton.transform = .identity
            }
        }
        onActionTapped?()
    }

    func configure(with app: FeaturedAppItem, isDownloaded: Bool, activeProgress: Double?) {
        imageLoadTask?.cancel()
        let targetKey = app.downloadURL.absoluteString
        currentDownloadKey = targetKey
        nameLabel.text = app.name
        bundleIDLabel.text = app.bundleIdentifier
        metaLabel.text = "v\(app.version) • \(app.formattedSize) • \(app.developerName)"
        sourceBadgeLabel.text = "📦 \(app.sourceName)"

        let normalizedDesc = app.localizedDescription
            .replacingOccurrences(of: "\r\n", with: " ")
            .replacingOccurrences(of: "\r", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "#", with: "")
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")

        let displayDesc = normalizedDesc.isEmpty ? FeaturedL10n.appFromSource(app.sourceName) : normalizedDesc
        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.lineSpacing = 1.5
        paragraphStyle.lineBreakMode = .byTruncatingTail

        descLabel.attributedText = NSAttributedString(
            string: displayDesc,
            attributes: [
                .font: UIFont.systemFont(ofSize: 12, weight: .regular),
                .foregroundColor: FeaturedCSSTheme.darkGray,
                .paragraphStyle: paragraphStyle
            ]
        )

        iconImageView.image = UIImage(systemName: "app.badge.fill")?.withTintColor(FeaturedCSSTheme.blue.withAlphaComponent(0.35), renderingMode: .alwaysOriginal)
        if let iconURL = app.iconURL {
            imageLoadTask = Task { @MainActor [weak self] in
                guard let self, !Task.isCancelled else { return }
                if let image = try? await ImagePipeline.shared.image(for: iconURL) {
                    if !Task.isCancelled && self.currentDownloadKey == targetKey {
                        self.iconImageView.image = image
                    }
                }
            }
        }

        updateDownloadState(isDownloaded: isDownloaded, activeProgress: activeProgress)
    }

    func updateDownloadState(isDownloaded: Bool, activeProgress: Double?) {
        if let progress = activeProgress {
            let percent = Int((progress * 100).rounded())
            actionButton.setTitle("⏳ \(percent)%", for: .normal)
            actionButton.setTitleColor(FeaturedCSSTheme.blue, for: .normal)
            actionButton.backgroundColor = FeaturedCSSTheme.blue.withAlphaComponent(0.14)
            actionButton.layer.borderWidth = 1.2
            actionButton.layer.borderColor = FeaturedCSSTheme.blue.withAlphaComponent(0.45).cgColor

            progressBarBg.isHidden = false
            let maxWidth = max(bounds.width - 24, 100)
            progressWidthConstraint.constant = maxWidth * CGFloat(min(max(progress, 0.03), 1.0))
        } else if isDownloaded {
            actionButton.setTitle(FeaturedL10n.signApp, for: .normal)
            actionButton.setTitleColor(FeaturedCSSTheme.white, for: .normal)
            actionButton.backgroundColor = FeaturedCSSTheme.green
            actionButton.layer.borderWidth = 0
            progressBarBg.isHidden = true
        } else {
            actionButton.setTitle(FeaturedL10n.downloadApp, for: .normal)
            actionButton.setTitleColor(FeaturedCSSTheme.white, for: .normal)
            actionButton.backgroundColor = FeaturedCSSTheme.blue
            actionButton.layer.borderWidth = 0
            progressBarBg.isHidden = true
        }
    }
}

// MARK: - 📋 DATASOURCE RIÊNG CHO FEATURED SMART HUB (CHỈ QUẢN LÝ CELL, KHÔNG ĐỤNG TỚI HEADER)
@MainActor
private final class FeaturedSmartHubDataSource: NSObject, UICollectionViewDataSource {
    var items: [FeaturedAppItem] = []
    var onActionTapped: ((FeaturedAppItem) -> Void)?

    func numberOfSections(in collectionView: UICollectionView) -> Int {
        return 1
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return items.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(
            withReuseIdentifier: FeaturedHubAppCollectionViewCell.reuseIdentifier,
            for: indexPath
        ) as! FeaturedHubAppCollectionViewCell

        let app = items[indexPath.item]
        let isDownloaded = (FeaturedIPADownloadCenter.shared.localFileURL(for: app) != nil)
        let progress = FeaturedIPADownloadCenter.shared.activeProgress(for: app)

        cell.configure(with: app, isDownloaded: isDownloaded, activeProgress: progress)
        cell.onActionTapped = { [weak self] in
            self?.onActionTapped?(app)
        }
        return cell
    }
}

// MARK: - 🪟 KHUNG CHI TIẾT ĐẦY ĐỦ THÔNG TIN APP (CHIỀU RỘNG ĐÚNG 90% MÀN HÌNH)
@MainActor
private final class FeaturedAppFullInfoPopupViewController: UIViewController {
    private let app: FeaturedAppItem
    private let onPrimaryAction: () -> Void

    private let dimView = UIView()
    private let containerCard = UIView()
    private let iconImageView = UIImageView()
    private let nameLabel = UILabel()
    private let versionBadgeLabel = UILabel()
    private let infoBoxView = UIView()
    private let infoLabel = UILabel()
    private let descriptionTextView = UITextView()
    private let buttonStack = UIStackView()
    private let closeButton = UIButton(type: .system)
    private let actionButton = UIButton(type: .system)
    private var iconLoadTask: Task<Void, Never>?

    init(app: FeaturedAppItem, onPrimaryAction: @escaping () -> Void) {
        self.app = app
        self.onPrimaryAction = onPrimaryAction
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .overFullScreen
        modalTransitionStyle = .crossDissolve
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        iconLoadTask?.cancel()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        overrideUserInterfaceStyle = .light
        setupViews()
        populateAppData()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        iconLoadTask?.cancel()
        iconLoadTask = nil
    }

    private func setupViews() {
        view.backgroundColor = .clear

        dimView.translatesAutoresizingMaskIntoConstraints = false
        dimView.backgroundColor = UIColor.black.withAlphaComponent(0.45)
        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(closeTapped))
        dimView.addGestureRecognizer(tapGesture)
        view.addSubview(dimView)

        containerCard.translatesAutoresizingMaskIntoConstraints = false
        containerCard.backgroundColor = FeaturedCSSTheme.white
        containerCard.layer.cornerRadius = 20
        containerCard.layer.borderWidth = 1.0
        containerCard.layer.borderColor = FeaturedCSSTheme.cardBorder.cgColor
        containerCard.layer.shadowColor = UIColor.black.cgColor
        containerCard.layer.shadowOffset = CGSize(width: 0, height: 10)
        containerCard.layer.shadowRadius = 24
        containerCard.layer.shadowOpacity = 0.22
        view.addSubview(containerCard)

        iconImageView.translatesAutoresizingMaskIntoConstraints = false
        iconImageView.backgroundColor = FeaturedCSSTheme.light
        iconImageView.contentMode = .scaleAspectFill
        iconImageView.layer.cornerRadius = 15
        iconImageView.layer.borderWidth = 1.0
        iconImageView.layer.borderColor = FeaturedCSSTheme.innerBorder.cgColor
        iconImageView.clipsToBounds = true
        containerCard.addSubview(iconImageView)

        nameLabel.translatesAutoresizingMaskIntoConstraints = false
        nameLabel.font = UIFont.systemFont(ofSize: 17, weight: .heavy)
        nameLabel.textColor = FeaturedCSSTheme.pureBlack
        nameLabel.numberOfLines = 2
        containerCard.addSubview(nameLabel)

        versionBadgeLabel.translatesAutoresizingMaskIntoConstraints = false
        versionBadgeLabel.font = UIFont.systemFont(ofSize: 12.5, weight: .bold)
        versionBadgeLabel.textColor = FeaturedCSSTheme.blue
        containerCard.addSubview(versionBadgeLabel)

        infoBoxView.translatesAutoresizingMaskIntoConstraints = false
        infoBoxView.backgroundColor = FeaturedCSSTheme.light
        infoBoxView.layer.cornerRadius = 12
        infoBoxView.layer.borderWidth = 1.0
        infoBoxView.layer.borderColor = FeaturedCSSTheme.innerBorder.cgColor
        containerCard.addSubview(infoBoxView)

        infoLabel.translatesAutoresizingMaskIntoConstraints = false
        infoLabel.numberOfLines = 0
        infoBoxView.addSubview(infoLabel)

        descriptionTextView.translatesAutoresizingMaskIntoConstraints = false
        descriptionTextView.isEditable = false
        descriptionTextView.isSelectable = true
        descriptionTextView.backgroundColor = FeaturedCSSTheme.infoBg.withAlphaComponent(0.55)
        descriptionTextView.layer.cornerRadius = 12
        descriptionTextView.layer.borderWidth = 0.8
        descriptionTextView.layer.borderColor = FeaturedCSSTheme.innerBorder.cgColor
        descriptionTextView.textContainerInset = UIEdgeInsets(top: 10, left: 10, bottom: 10, right: 10)
        descriptionTextView.font = UIFont.systemFont(ofSize: 13.5, weight: .regular)
        descriptionTextView.textColor = FeaturedCSSTheme.darkGray
        containerCard.addSubview(descriptionTextView)

        buttonStack.translatesAutoresizingMaskIntoConstraints = false
        buttonStack.axis = .horizontal
        buttonStack.spacing = 10
        buttonStack.distribution = .fillEqually
        containerCard.addSubview(buttonStack)

        closeButton.setTitle(FeaturedL10n.close, for: .normal)
        closeButton.setTitleColor(FeaturedCSSTheme.darkGray, for: .normal)
        closeButton.titleLabel?.font = UIFont.systemFont(ofSize: 14, weight: .bold)
        closeButton.backgroundColor = FeaturedCSSTheme.light
        closeButton.layer.cornerRadius = 12
        closeButton.layer.borderWidth = 1.0
        closeButton.layer.borderColor = FeaturedCSSTheme.border.cgColor
        closeButton.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        buttonStack.addArrangedSubview(closeButton)

        actionButton.titleLabel?.font = UIFont.systemFont(ofSize: 14, weight: .heavy)
        actionButton.setTitleColor(.white, for: .normal)
        actionButton.layer.cornerRadius = 12
        actionButton.addTarget(self, action: #selector(primaryActionTapped), for: .touchUpInside)
        buttonStack.addArrangedSubview(actionButton)

        NSLayoutConstraint.activate([
            dimView.topAnchor.constraint(equalTo: view.topAnchor),
            dimView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            dimView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            dimView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            containerCard.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            containerCard.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            containerCard.widthAnchor.constraint(equalTo: view.widthAnchor, multiplier: 0.90),
            containerCard.heightAnchor.constraint(lessThanOrEqualTo: view.heightAnchor, multiplier: 0.82),

            iconImageView.topAnchor.constraint(equalTo: containerCard.topAnchor, constant: 16),
            iconImageView.leadingAnchor.constraint(equalTo: containerCard.leadingAnchor, constant: 16),
            iconImageView.widthAnchor.constraint(equalToConstant: 62),
            iconImageView.heightAnchor.constraint(equalToConstant: 62),

            nameLabel.topAnchor.constraint(equalTo: iconImageView.topAnchor, constant: 2),
            nameLabel.leadingAnchor.constraint(equalTo: iconImageView.trailingAnchor, constant: 12),
            nameLabel.trailingAnchor.constraint(equalTo: containerCard.trailingAnchor, constant: -16),

            versionBadgeLabel.topAnchor.constraint(equalTo: nameLabel.bottomAnchor, constant: 4),
            versionBadgeLabel.leadingAnchor.constraint(equalTo: nameLabel.leadingAnchor),
            versionBadgeLabel.trailingAnchor.constraint(equalTo: nameLabel.trailingAnchor),

            infoBoxView.topAnchor.constraint(equalTo: iconImageView.bottomAnchor, constant: 14),
            infoBoxView.leadingAnchor.constraint(equalTo: containerCard.leadingAnchor, constant: 16),
            infoBoxView.trailingAnchor.constraint(equalTo: containerCard.trailingAnchor, constant: -16),

            infoLabel.topAnchor.constraint(equalTo: infoBoxView.topAnchor, constant: 10),
            infoLabel.leadingAnchor.constraint(equalTo: infoBoxView.leadingAnchor, constant: 12),
            infoLabel.trailingAnchor.constraint(equalTo: infoBoxView.trailingAnchor, constant: -12),
            infoLabel.bottomAnchor.constraint(equalTo: infoBoxView.bottomAnchor, constant: -10),

            descriptionTextView.topAnchor.constraint(equalTo: infoBoxView.bottomAnchor, constant: 12),
            descriptionTextView.leadingAnchor.constraint(equalTo: containerCard.leadingAnchor, constant: 16),
            descriptionTextView.trailingAnchor.constraint(equalTo: containerCard.trailingAnchor, constant: -16),
            descriptionTextView.heightAnchor.constraint(equalToConstant: 165),

            buttonStack.topAnchor.constraint(equalTo: descriptionTextView.bottomAnchor, constant: 14),
            buttonStack.leadingAnchor.constraint(equalTo: containerCard.leadingAnchor, constant: 16),
            buttonStack.trailingAnchor.constraint(equalTo: containerCard.trailingAnchor, constant: -16),
            buttonStack.bottomAnchor.constraint(equalTo: containerCard.bottomAnchor, constant: -16),
            buttonStack.heightAnchor.constraint(equalToConstant: 42)
        ])
    }

    private func populateAppData() {
        nameLabel.text = app.name
        versionBadgeLabel.text = FeaturedL10n.versionAndSize(version: app.version, size: app.formattedSize)

        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 4

        let infoText = FeaturedL10n.popupInfoText(
            dev: app.developerName,
            bundleID: app.bundleIdentifier,
            size: app.formattedSize,
            source: app.sourceName
        )
        infoLabel.attributedText = NSAttributedString(
            string: infoText,
            attributes: [
                .font: UIFont.systemFont(ofSize: 13, weight: .semibold),
                .foregroundColor: FeaturedCSSTheme.primary,
                .paragraphStyle: paragraph
            ]
        )

        let cleanDescription = app.localizedDescription
            .replacingOccurrences(of: "\r\n", with: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        descriptionTextView.text = cleanDescription.isEmpty
            ? FeaturedL10n.appFromSource(app.sourceName)
            : cleanDescription

        iconImageView.image = UIImage(systemName: "app.badge.fill")?.withTintColor(FeaturedCSSTheme.blue.withAlphaComponent(0.35), renderingMode: .alwaysOriginal)
        if let iconURL = app.iconURL {
            iconLoadTask = Task { @MainActor [weak self] in
                guard let self, !Task.isCancelled else { return }
                if let image = try? await ImagePipeline.shared.image(for: iconURL) {
                    if !Task.isCancelled {
                        self.iconImageView.image = image
                    }
                }
            }
        }

        let isDownloaded = (FeaturedIPADownloadCenter.shared.localFileURL(for: app) != nil)
        if isDownloaded {
            actionButton.setTitle(FeaturedL10n.signAppNow, for: .normal)
            actionButton.backgroundColor = FeaturedCSSTheme.green
        } else {
            actionButton.setTitle(FeaturedL10n.downloadIPA, for: .normal)
            actionButton.backgroundColor = FeaturedCSSTheme.blue
        }
    }

    @objc private func closeTapped() {
        dismiss(animated: true)
    }

    @objc private func primaryActionTapped() {
        dismiss(animated: true) { [weak self] in
            self?.onPrimaryAction()
        }
    }
}

// MARK: - 🗂️ MÀN HÌNH QUẢN LÝ FILE ĐÃ TẢI VỀ (CÓ HUY HIỆU ICON HỒNG ĐỒNG BỘ)
@MainActor
private final class FeaturedDownloadedIPAsManagerViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    var onSelectSignIPA: ((FeaturedDownloadedIPAEntry) -> Void)?

    private let backgroundView = FeaturedGradientBackgroundView(frame: .zero)
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let emptyLabel = UILabel()
    private let heroGradientLayer = CAGradientLayer()
    private weak var heroCardRef: UIView?
    private weak var closeBtnRef: UIButton?
    private weak var titleLabelRef: UILabel?
    private weak var clearAllBtnRef: UIButton?
    private var entries: [FeaturedDownloadedIPAEntry] = []

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        overrideUserInterfaceStyle = .light
        navigationController?.setNavigationBarHidden(true, animated: false)

        backgroundView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(backgroundView)

        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.backgroundColor = .clear
        tableView.dataSource = self
        tableView.delegate = self
        tableView.rowHeight = 68
        if #available(iOS 15.0, *) {
            tableView.sectionHeaderTopPadding = 6
        }
        tableView.contentInset = UIEdgeInsets(top: 6, left: 0, bottom: 24, right: 0)
        view.addSubview(tableView)

        setupScrollableHeroHeader()

        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        emptyLabel.text = FeaturedL10n.downloadedEmptyText
        emptyLabel.font = UIFont.systemFont(ofSize: 14, weight: .medium)
        emptyLabel.textColor = FeaturedCSSTheme.darkGray
        emptyLabel.textAlignment = .center
        emptyLabel.numberOfLines = 0
        view.addSubview(emptyLabel)

        NSLayoutConstraint.activate([
            backgroundView.topAnchor.constraint(equalTo: view.topAnchor),
            backgroundView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            backgroundView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            backgroundView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            tableView.topAnchor.constraint(equalTo: view.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            emptyLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: 20),
            emptyLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 28),
            emptyLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -28)
        ])

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(reloadDataEntries),
            name: FeaturedIPADownloadCenter.stateDidChangeNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleLanguageChanged),
            name: FeaturedL10n.languageDidChangeNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleLanguageChanged),
            name: FeaturedL10n.altLanguageDidChangeNotification,
            object: nil
        )
        reloadDataEntries()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if let card = heroCardRef {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            heroGradientLayer.frame = card.bounds
            CATransaction.commit()
        }
    }

    private func setupScrollableHeroHeader() {
        let headerContainer = UIView(frame: CGRect(x: 0, y: 0, width: view.bounds.width, height: 70))
        headerContainer.backgroundColor = .clear

        let heroCard = UIView()
        heroCard.translatesAutoresizingMaskIntoConstraints = false
        heroCard.layer.cornerRadius = 16
        heroCard.layer.shadowColor = FeaturedCSSTheme.blue.cgColor
        heroCard.layer.shadowOffset = CGSize(width: 0, height: 5)
        heroCard.layer.shadowRadius = 12
        heroCard.layer.shadowOpacity = 0.20

        heroGradientLayer.colors = [FeaturedCSSTheme.heroStart, FeaturedCSSTheme.heroEnd]
        heroGradientLayer.startPoint = CGPoint(x: 0, y: 0)
        heroGradientLayer.endPoint = CGPoint(x: 1, y: 1)
        heroGradientLayer.cornerRadius = 16
        heroCard.layer.insertSublayer(heroGradientLayer, at: 0)
        headerContainer.addSubview(heroCard)
        self.heroCardRef = heroCard

        let closeBtn = UIButton(type: .system)
        closeBtn.translatesAutoresizingMaskIntoConstraints = false
        closeBtn.setTitle(FeaturedL10n.close, for: .normal)
        closeBtn.setTitleColor(FeaturedCSSTheme.blue, for: .normal)
        closeBtn.titleLabel?.font = UIFont.systemFont(ofSize: 13, weight: .bold)
        closeBtn.backgroundColor = FeaturedCSSTheme.white
        closeBtn.layer.cornerRadius = 14
        closeBtn.contentEdgeInsets = UIEdgeInsets(top: 5, left: 12, bottom: 5, right: 12)
        closeBtn.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        heroCard.addSubview(closeBtn)
        self.closeBtnRef = closeBtn

        let titleStack = UIStackView()
        titleStack.translatesAutoresizingMaskIntoConstraints = false
        titleStack.axis = .horizontal
        titleStack.alignment = .center
        titleStack.spacing = 7
        heroCard.addSubview(titleStack)

        let iconBadge = FeaturedPinkGradientIconBadgeView(
            symbolName: "tray.and.arrow.down.fill",
            badgeSize: 28,
            symbolSize: 12.5
        )
        titleStack.addArrangedSubview(iconBadge)

        let titleLabel = UILabel()
        titleLabel.text = FeaturedL10n.downloadedManagerTitle
        titleLabel.font = UIFont.systemFont(ofSize: 16.5, weight: .heavy)
        titleLabel.textColor = .white
        titleLabel.textAlignment = .center
        titleStack.addArrangedSubview(titleLabel)
        self.titleLabelRef = titleLabel

        let clearBtn = UIButton(type: .system)
        clearBtn.translatesAutoresizingMaskIntoConstraints = false
        clearBtn.setTitle(FeaturedL10n.clearAll, for: .normal)
        clearBtn.setTitleColor(.white, for: .normal)
        clearBtn.titleLabel?.font = UIFont.systemFont(ofSize: 12.5, weight: .bold)
        clearBtn.backgroundColor = FeaturedCSSTheme.red.withAlphaComponent(0.85)
        clearBtn.layer.cornerRadius = 14
        clearBtn.contentEdgeInsets = UIEdgeInsets(top: 5, left: 10, bottom: 5, right: 10)
        clearBtn.addTarget(self, action: #selector(clearAllTapped), for: .touchUpInside)
        heroCard.addSubview(clearBtn)
        self.clearAllBtnRef = clearBtn

        NSLayoutConstraint.activate([
            heroCard.topAnchor.constraint(equalTo: headerContainer.topAnchor, constant: 8),
            heroCard.leadingAnchor.constraint(equalTo: headerContainer.leadingAnchor, constant: 16),
            heroCard.trailingAnchor.constraint(equalTo: headerContainer.trailingAnchor, constant: -16),
            heroCard.bottomAnchor.constraint(equalTo: headerContainer.bottomAnchor, constant: -6),

            closeBtn.leadingAnchor.constraint(equalTo: heroCard.leadingAnchor, constant: 12),
            closeBtn.centerYAnchor.constraint(equalTo: heroCard.centerYAnchor),
            closeBtn.heightAnchor.constraint(equalToConstant: 28),

            clearBtn.trailingAnchor.constraint(equalTo: heroCard.trailingAnchor, constant: -12),
            clearBtn.centerYAnchor.constraint(equalTo: heroCard.centerYAnchor),
            clearBtn.heightAnchor.constraint(equalToConstant: 28),

            titleStack.centerXAnchor.constraint(equalTo: heroCard.centerXAnchor),
            titleStack.centerYAnchor.constraint(equalTo: heroCard.centerYAnchor),
            titleStack.leadingAnchor.constraint(greaterThanOrEqualTo: closeBtn.trailingAnchor, constant: 8),
            titleStack.trailingAnchor.constraint(lessThanOrEqualTo: clearBtn.leadingAnchor, constant: -8)
        ])

        tableView.tableHeaderView = headerContainer
    }

    @objc private func handleLanguageChanged() {
        closeBtnRef?.setTitle(FeaturedL10n.close, for: .normal)
        titleLabelRef?.text = FeaturedL10n.downloadedManagerTitle
        clearAllBtnRef?.setTitle(FeaturedL10n.clearAll, for: .normal)
        emptyLabel.text = FeaturedL10n.downloadedEmptyText
        tableView.reloadData()
    }

    @objc private func reloadDataEntries() {
        FeaturedIPADownloadCenter.shared.reloadDownloadedFiles()
        entries = FeaturedIPADownloadCenter.shared.downloadedEntries
        emptyLabel.isHidden = !entries.isEmpty
        clearAllBtnRef?.isEnabled = !entries.isEmpty
        clearAllBtnRef?.alpha = entries.isEmpty ? 0.4 : 1.0
        tableView.reloadData()
    }

    @objc private func closeTapped() {
        dismiss(animated: true)
    }

    @objc private func clearAllTapped() {
        let alert = UIAlertController(
            title: FeaturedL10n.deleteAllIPAsTitle,
            message: FeaturedL10n.deleteAllIPAsMessage,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: FeaturedL10n.cancel, style: .cancel))
        alert.addAction(UIAlertAction(title: FeaturedL10n.confirmDeleteAll, style: .destructive) { _ in
            FeaturedIPADownloadCenter.shared.deleteAllDownloadedFiles()
        })
        present(alert, animated: true)
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        entries.count
    }

    func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        guard !entries.isEmpty else { return nil }
        let totalBytes = entries.reduce(Int64(0)) { $0 + $1.fileSize }
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useGB]
        formatter.countStyle = .file

        let container = UIView()
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.text = FeaturedL10n.savedIPAsHeader(
            count: entries.count,
            totalSize: formatter.string(fromByteCount: totalBytes).uppercased()
        )
        label.font = UIFont.systemFont(ofSize: 12, weight: .heavy)
        label.textColor = FeaturedCSSTheme.primary
        container.addSubview(label)

        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 6),
            label.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -6),
            label.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -4),
            label.topAnchor.constraint(equalTo: container.topAnchor, constant: 4)
        ])
        return container
    }

    func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        entries.isEmpty ? 0.01 : 28
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cellId = "FeaturedDownloadedIPACell"
        let cell = tableView.dequeueReusableCell(withIdentifier: cellId) ?? UITableViewCell(style: .subtitle, reuseIdentifier: cellId)
        let entry = entries[indexPath.row]

        cell.backgroundColor = FeaturedCSSTheme.white
        cell.textLabel?.text = "\(entry.appName) (v\(entry.version))"
        cell.textLabel?.font = UIFont.systemFont(ofSize: 15, weight: .bold)
        cell.textLabel?.textColor = FeaturedCSSTheme.pureBlack

        cell.detailTextLabel?.text = "\(entry.formattedSize) • \(entry.bundleIdentifier)"
        cell.detailTextLabel?.font = UIFont.monospacedSystemFont(ofSize: 11.5, weight: .semibold)
        cell.detailTextLabel?.textColor = FeaturedCSSTheme.blue
        cell.imageView?.image = UIImage(systemName: "doc.zipper")?.withTintColor(FeaturedCSSTheme.blue, renderingMode: .alwaysOriginal)

        let signBtn = UIButton(type: .system)
        signBtn.setTitle(FeaturedL10n.signApp, for: .normal)
        signBtn.titleLabel?.font = UIFont.systemFont(ofSize: 12, weight: .heavy)
        signBtn.setTitleColor(.white, for: .normal)
        signBtn.backgroundColor = FeaturedCSSTheme.green
        signBtn.layer.cornerRadius = 14
        signBtn.frame = CGRect(x: 0, y: 0, width: 98, height: 30)
        signBtn.tag = indexPath.row
        signBtn.addTarget(self, action: #selector(signButtonTapped(_:)), for: .touchUpInside)
        cell.accessoryView = signBtn

        return cell
    }

    @objc private func signButtonTapped(_ sender: UIButton) {
        let row = sender.tag
        guard row >= 0 && row < entries.count else { return }
        let entry = entries[row]
        dismiss(animated: true) { [weak self] in
            self?.onSelectSignIPA?(entry)
        }
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let entry = entries[indexPath.row]
        presentCompactFileActionsModal(for: entry)
    }

    private func presentCompactFileActionsModal(for entry: FeaturedDownloadedIPAEntry) {
        let fileURL = FeaturedIPADownloadCenter.shared.localFileURL(for: entry)

        let modalVC = UIViewController()
        modalVC.modalPresentationStyle = .overFullScreen
        modalVC.modalTransitionStyle = .crossDissolve

        let dim = UIView()
        dim.translatesAutoresizingMaskIntoConstraints = false
        dim.backgroundColor = UIColor.black.withAlphaComponent(0.4)
        modalVC.view.addSubview(dim)

        let card = UIView()
        card.translatesAutoresizingMaskIntoConstraints = false
        card.backgroundColor = FeaturedCSSTheme.white
        card.layer.cornerRadius = 18
        card.layer.borderWidth = 1.0
        card.layer.borderColor = FeaturedCSSTheme.cardBorder.cgColor
        modalVC.view.addSubview(card)

        let titleLbl = UILabel()
        titleLbl.translatesAutoresizingMaskIntoConstraints = false
        titleLbl.text = "\(entry.appName) (v\(entry.version))"
        titleLbl.font = UIFont.systemFont(ofSize: 15, weight: .bold)
        titleLbl.textColor = FeaturedCSSTheme.pureBlack
        titleLbl.textAlignment = .center
        titleLbl.numberOfLines = 2
        card.addSubview(titleLbl)

        let subLbl = UILabel()
        subLbl.translatesAutoresizingMaskIntoConstraints = false
        subLbl.text = FeaturedL10n.fileSizeSubtitle(size: entry.formattedSize, fileName: entry.fileName)
        subLbl.font = UIFont.systemFont(ofSize: 12, weight: .medium)
        subLbl.textColor = FeaturedCSSTheme.darkGray
        subLbl.textAlignment = .center
        subLbl.numberOfLines = 2
        card.addSubview(subLbl)

        let shareBtn = UIButton(type: .system)
        shareBtn.translatesAutoresizingMaskIntoConstraints = false
        shareBtn.setTitle(FeaturedL10n.shareOrSaveToFiles, for: .normal)
        shareBtn.titleLabel?.font = UIFont.systemFont(ofSize: 13.5, weight: .semibold)
        shareBtn.setTitleColor(FeaturedCSSTheme.blue, for: .normal)
        shareBtn.backgroundColor = FeaturedCSSTheme.infoBg
        shareBtn.layer.cornerRadius = 11
        card.addSubview(shareBtn)

        let deleteBtn = UIButton(type: .system)
        deleteBtn.translatesAutoresizingMaskIntoConstraints = false
        deleteBtn.setTitle(FeaturedL10n.deleteThisIPA, for: .normal)
        deleteBtn.titleLabel?.font = UIFont.systemFont(ofSize: 13.5, weight: .semibold)
        deleteBtn.setTitleColor(FeaturedCSSTheme.red, for: .normal)
        deleteBtn.backgroundColor = FeaturedCSSTheme.red.withAlphaComponent(0.1)
        deleteBtn.layer.cornerRadius = 11
        card.addSubview(deleteBtn)

        let cancelBtn = UIButton(type: .system)
        cancelBtn.translatesAutoresizingMaskIntoConstraints = false
        cancelBtn.setTitle(FeaturedL10n.close, for: .normal)
        cancelBtn.titleLabel?.font = UIFont.systemFont(ofSize: 13.5, weight: .bold)
        cancelBtn.setTitleColor(FeaturedCSSTheme.darkGray, for: .normal)
        cancelBtn.backgroundColor = FeaturedCSSTheme.light
        cancelBtn.layer.cornerRadius = 11
        card.addSubview(cancelBtn)

        shareBtn.addAction(UIAction { [weak self, weak modalVC] _ in
            modalVC?.dismiss(animated: true) {
                guard let self else { return }
                let activityVC = UIActivityViewController(activityItems: [fileURL], applicationActivities: nil)
                if let popover = activityVC.popoverPresentationController {
                    popover.sourceView = self.view
                    popover.sourceRect = CGRect(x: self.view.bounds.midX, y: self.view.bounds.midY, width: 1, height: 1)
                }
                self.present(activityVC, animated: true)
            }
        }, for: .touchUpInside)

        deleteBtn.addAction(UIAction { [weak modalVC] _ in
            modalVC?.dismiss(animated: true) {
                FeaturedIPADownloadCenter.shared.deleteDownloadedFile(entry: entry)
            }
        }, for: .touchUpInside)

        cancelBtn.addAction(UIAction { [weak modalVC] _ in
            modalVC?.dismiss(animated: true)
        }, for: .touchUpInside)

        NSLayoutConstraint.activate([
            dim.topAnchor.constraint(equalTo: modalVC.view.topAnchor),
            dim.leadingAnchor.constraint(equalTo: modalVC.view.leadingAnchor),
            dim.trailingAnchor.constraint(equalTo: modalVC.view.trailingAnchor),
            dim.bottomAnchor.constraint(equalTo: modalVC.view.bottomAnchor),

            card.centerXAnchor.constraint(equalTo: modalVC.view.centerXAnchor),
            card.centerYAnchor.constraint(equalTo: modalVC.view.centerYAnchor),
            card.widthAnchor.constraint(equalTo: modalVC.view.widthAnchor, multiplier: 0.86),

            titleLbl.topAnchor.constraint(equalTo: card.topAnchor, constant: 16),
            titleLbl.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            titleLbl.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),

            subLbl.topAnchor.constraint(equalTo: titleLbl.bottomAnchor, constant: 4),
            subLbl.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            subLbl.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),

            shareBtn.topAnchor.constraint(equalTo: subLbl.bottomAnchor, constant: 14),
            shareBtn.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            shareBtn.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            shareBtn.heightAnchor.constraint(equalToConstant: 38),

            deleteBtn.topAnchor.constraint(equalTo: shareBtn.bottomAnchor, constant: 8),
            deleteBtn.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            deleteBtn.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            deleteBtn.heightAnchor.constraint(equalToConstant: 38),

            cancelBtn.topAnchor.constraint(equalTo: deleteBtn.bottomAnchor, constant: 8),
            cancelBtn.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            cancelBtn.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            cancelBtn.heightAnchor.constraint(equalToConstant: 38),
            cancelBtn.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14)
        ])

        present(modalVC, animated: true)
    }

    func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        let entry = entries[indexPath.row]
        let deleteAction = UIContextualAction(style: .destructive, title: FeaturedL10n.delete) { _, _, completion in
            FeaturedIPADownloadCenter.shared.deleteDownloadedFile(entry: entry)
            completion(true)
        }
        return UISwipeActionsConfiguration(actions: [deleteAction])
    }
}

// MARK: - ➕ MÀN HÌNH QUẢN LÝ & THÊM NGUỒN JSON (CÓ HUY HIỆU ICON HỒNG ĐỒNG BỘ)
@MainActor
private final class FeaturedSourcesHubManagerViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    var onSourcesChanged: ((FeaturedRepoSource?) -> Void)?

    private let backgroundView = FeaturedGradientBackgroundView(frame: .zero)
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let heroGradientLayer = CAGradientLayer()
    private weak var heroCardRef: UIView?
    private weak var closeBtnRef: UIButton?
    private weak var titleLabelRef: UILabel?

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        overrideUserInterfaceStyle = .light
        navigationController?.setNavigationBarHidden(true, animated: false)

        backgroundView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(backgroundView)

        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.backgroundColor = .clear
        tableView.dataSource = self
        tableView.delegate = self
        tableView.rowHeight = 66
        if #available(iOS 15.0, *) {
            tableView.sectionHeaderTopPadding = 6
        }
        tableView.contentInset = UIEdgeInsets(top: 6, left: 0, bottom: 24, right: 0)
        view.addSubview(tableView)

        setupScrollableHeroHeader()

        NSLayoutConstraint.activate([
            backgroundView.topAnchor.constraint(equalTo: view.topAnchor),
            backgroundView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            backgroundView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            backgroundView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            tableView.topAnchor.constraint(equalTo: view.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleLanguageChanged),
            name: FeaturedL10n.languageDidChangeNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleLanguageChanged),
            name: FeaturedL10n.altLanguageDidChangeNotification,
            object: nil
        )
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if let card = heroCardRef {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            heroGradientLayer.frame = card.bounds
            CATransaction.commit()
        }
    }

    private func setupScrollableHeroHeader() {
        let headerContainer = UIView(frame: CGRect(x: 0, y: 0, width: view.bounds.width, height: 70))
        headerContainer.backgroundColor = .clear

        let heroCard = UIView()
        heroCard.translatesAutoresizingMaskIntoConstraints = false
        heroCard.layer.cornerRadius = 16
        heroCard.layer.shadowColor = FeaturedCSSTheme.blue.cgColor
        heroCard.layer.shadowOffset = CGSize(width: 0, height: 5)
        heroCard.layer.shadowRadius = 12
        heroCard.layer.shadowOpacity = 0.20

        heroGradientLayer.colors = [FeaturedCSSTheme.heroStart, FeaturedCSSTheme.heroEnd]
        heroGradientLayer.startPoint = CGPoint(x: 0, y: 0)
        heroGradientLayer.endPoint = CGPoint(x: 1, y: 1)
        heroGradientLayer.cornerRadius = 16
        heroCard.layer.insertSublayer(heroGradientLayer, at: 0)
        headerContainer.addSubview(heroCard)
        self.heroCardRef = heroCard

        let closeBtn = UIButton(type: .system)
        closeBtn.translatesAutoresizingMaskIntoConstraints = false
        closeBtn.setTitle(FeaturedL10n.close, for: .normal)
        closeBtn.setTitleColor(FeaturedCSSTheme.blue, for: .normal)
        closeBtn.titleLabel?.font = UIFont.systemFont(ofSize: 13, weight: .bold)
        closeBtn.backgroundColor = FeaturedCSSTheme.white
        closeBtn.layer.cornerRadius = 14
        closeBtn.contentEdgeInsets = UIEdgeInsets(top: 5, left: 12, bottom: 5, right: 12)
        closeBtn.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        heroCard.addSubview(closeBtn)
        self.closeBtnRef = closeBtn

        let titleStack = UIStackView()
        titleStack.translatesAutoresizingMaskIntoConstraints = false
        titleStack.axis = .horizontal
        titleStack.alignment = .center
        titleStack.spacing = 7
        heroCard.addSubview(titleStack)

        let iconBadge = FeaturedPinkGradientIconBadgeView(
            symbolName: "server.rack",
            badgeSize: 28,
            symbolSize: 12.5
        )
        titleStack.addArrangedSubview(iconBadge)

        let titleLabel = UILabel()
        titleLabel.text = FeaturedL10n.sourcesManagerTitle
        titleLabel.font = UIFont.systemFont(ofSize: 16.5, weight: .heavy)
        titleLabel.textColor = .white
        titleLabel.textAlignment = .center
        titleStack.addArrangedSubview(titleLabel)
        self.titleLabelRef = titleLabel

        let addBtn = UIButton(type: .system)
        addBtn.translatesAutoresizingMaskIntoConstraints = false
        addBtn.setTitle("+", for: .normal)
        addBtn.setTitleColor(FeaturedCSSTheme.blue, for: .normal)
        addBtn.titleLabel?.font = UIFont.systemFont(ofSize: 18, weight: .heavy)
        addBtn.backgroundColor = FeaturedCSSTheme.white
        addBtn.layer.cornerRadius = 14
        addBtn.addTarget(self, action: #selector(promptAddSourceURL), for: .touchUpInside)
        heroCard.addSubview(addBtn)

        NSLayoutConstraint.activate([
            heroCard.topAnchor.constraint(equalTo: headerContainer.topAnchor, constant: 8),
            heroCard.leadingAnchor.constraint(equalTo: headerContainer.leadingAnchor, constant: 16),
            heroCard.trailingAnchor.constraint(equalTo: headerContainer.trailingAnchor, constant: -16),
            heroCard.bottomAnchor.constraint(equalTo: headerContainer.bottomAnchor, constant: -6),

            closeBtn.leadingAnchor.constraint(equalTo: heroCard.leadingAnchor, constant: 12),
            closeBtn.centerYAnchor.constraint(equalTo: heroCard.centerYAnchor),
            closeBtn.heightAnchor.constraint(equalToConstant: 28),

            addBtn.trailingAnchor.constraint(equalTo: heroCard.trailingAnchor, constant: -12),
            addBtn.centerYAnchor.constraint(equalTo: heroCard.centerYAnchor),
            addBtn.widthAnchor.constraint(equalToConstant: 28),
            addBtn.heightAnchor.constraint(equalToConstant: 28),

            titleStack.centerXAnchor.constraint(equalTo: heroCard.centerXAnchor),
            titleStack.centerYAnchor.constraint(equalTo: heroCard.centerYAnchor),
            titleStack.leadingAnchor.constraint(greaterThanOrEqualTo: closeBtn.trailingAnchor, constant: 8),
            titleStack.trailingAnchor.constraint(lessThanOrEqualTo: addBtn.leadingAnchor, constant: -8)
        ])

        tableView.tableHeaderView = headerContainer
    }

    @objc private func handleLanguageChanged() {
        closeBtnRef?.setTitle(FeaturedL10n.close, for: .normal)
        titleLabelRef?.text = FeaturedL10n.sourcesManagerTitle
        tableView.reloadData()
    }

    @objc private func closeTapped() {
        dismiss(animated: true)
    }

    @objc private func promptAddSourceURL() {
        let alert = UIAlertController(
            title: FeaturedL10n.addSourceTitle,
            message: FeaturedL10n.addSourceMessage,
            preferredStyle: .alert
        )
        alert.addTextField { tf in
            tf.placeholder = "https://example.com/repo.json"
            tf.keyboardType = .URL
            tf.autocapitalizationType = .none
            tf.autocorrectionType = .no
            if let clip = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
               clip.lowercased().hasPrefix("http") {
                tf.text = clip
            }
        }
        alert.addAction(UIAlertAction(title: FeaturedL10n.cancel, style: .cancel))
        alert.addAction(UIAlertAction(title: FeaturedL10n.addSourceAction, style: .default) { [weak self] _ in
            guard let self, let raw = alert.textFields?.first?.text, !raw.isEmpty else { return }
            self.performAddSource(rawURL: raw)
        })
        present(alert, animated: true)
    }

    private func performAddSource(rawURL: String) {
        let loadingAlert = UIAlertController(title: FeaturedL10n.checkingSourceTitle, message: rawURL, preferredStyle: .alert)
        present(loadingAlert, animated: true)

        Task { @MainActor in
            let result = await FeaturedSmartRepoStoreManager.shared.addAndVerifyCustomSource(rawURLString: rawURL)
            loadingAlert.dismiss(animated: true) { [weak self] in
                guard let self else { return }
                switch result {
                case .success(let addedSource):
                    self.tableView.reloadData()
                    self.onSourcesChanged?(addedSource)
                    let ok = UIAlertController(
                        title: FeaturedL10n.sourceAddedSuccessTitle,
                        message: FeaturedL10n.sourceAddedSuccessMessage(addedSource.localizedDisplayName),
                        preferredStyle: .alert
                    )
                    ok.addAction(UIAlertAction(title: FeaturedL10n.viewNow, style: .default) { _ in
                        self.dismiss(animated: true)
                    })
                    self.present(ok, animated: true)
                case .failure(let error):
                    let err = UIAlertController(title: FeaturedL10n.cannotAddSourceTitle, message: error.localizedDescription, preferredStyle: .alert)
                    err.addAction(UIAlertAction(title: FeaturedL10n.close, style: .cancel))
                    self.present(err, animated: true)
                }
            }
        }
    }

    func numberOfSections(in tableView: UITableView) -> Int {
        1
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        FeaturedSmartRepoStoreManager.shared.sources.count
    }

    func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        let container = UIView()
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.text = FeaturedL10n.sourcesSectionHeader
        label.font = UIFont.systemFont(ofSize: 12, weight: .heavy)
        label.textColor = FeaturedCSSTheme.primary
        container.addSubview(label)

        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 6),
            label.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -6),
            label.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -4),
            label.topAnchor.constraint(equalTo: container.topAnchor, constant: 4)
        ])
        return container
    }

    func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        28
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cellId = "FeaturedRepoSourceCell"
        let cell = tableView.dequeueReusableCell(withIdentifier: cellId) ?? UITableViewCell(style: .subtitle, reuseIdentifier: cellId)
        let source = FeaturedSmartRepoStoreManager.shared.sources[indexPath.row]

        cell.backgroundColor = FeaturedCSSTheme.white
        cell.textLabel?.text = source.localizedDisplayName
        cell.textLabel?.font = UIFont.systemFont(ofSize: 15, weight: .bold)
        cell.textLabel?.textColor = FeaturedCSSTheme.pureBlack

        cell.detailTextLabel?.text = source.subtitle
        cell.detailTextLabel?.font = UIFont.systemFont(ofSize: 12.5, weight: .regular)
        cell.detailTextLabel?.textColor = FeaturedCSSTheme.darkGray

        let toggle = UISwitch()
        toggle.isOn = source.isEnabledInAllTab
        toggle.onTintColor = FeaturedCSSTheme.blue
        toggle.transform = CGAffineTransform(scaleX: 0.9, y: 0.9)
        toggle.tag = indexPath.row
        toggle.addTarget(self, action: #selector(sourceSwitchChanged(_:)), for: .valueChanged)
        cell.accessoryView = toggle

        return cell
    }

    @objc private func sourceSwitchChanged(_ sender: UISwitch) {
        FeaturedSmartRepoStoreManager.shared.toggleSourceInAllTab(at: sender.tag, enabled: sender.isOn)
        onSourcesChanged?(nil)
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let source = FeaturedSmartRepoStoreManager.shared.sources[indexPath.row]
        dismiss(animated: true) { [weak self] in
            self?.onSourcesChanged?(source)
        }
    }

    func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        let deleteAction = UIContextualAction(style: .destructive, title: FeaturedL10n.delete) { [weak self] _, _, completion in
            FeaturedSmartRepoStoreManager.shared.removeSource(at: indexPath.row)
            tableView.deleteRows(at: [indexPath], with: .automatic)
            self?.onSourcesChanged?(nil)
            completion(true)
        }
        return UISwipeActionsConfiguration(actions: [deleteAction])
    }
}

// ============================================================================
// MARK: - 🚀 FEATUREDVIEWCONTROLLER (MỞ LÀ HIỆN LUÔN + 2 ICON NỔI THÔNG MINH KHI CUỘN)
// ============================================================================

class FeaturedViewController: UICollectionViewController, UICollectionViewDelegateFlowLayout
{
    private enum HubFilterSelection: Equatable {
        case allEnabled
        case specificSource(FeaturedRepoSource)
    }

    private lazy var smartHubDataSource: FeaturedSmartHubDataSource = {
        let ds = FeaturedSmartHubDataSource()
        ds.onActionTapped = { [weak self] app in
            self?.handleHubAppPrimaryAction(for: app)
        }
        return ds
    }()

    private var currentFilter: HubFilterSelection = .allEnabled
    private var allLoadedHubApps: [FeaturedAppItem] = []
    private var filteredHubApps: [FeaturedAppItem] = []
    private var displayedHubApps: [FeaturedAppItem] = []
    private let pageSize: Int = 60
    private var currentDisplayLimit: Int = 60
    private var currentSearchText: String = ""
    private var isFetchingSources: Bool = false
    private var backgroundSyncTask: Task<Void, Never>?
    private var lastAppliedLanguage: FeaturedAppLanguage = FeaturedAppLanguage.current

    private let hubBackgroundView = FeaturedGradientBackgroundView(frame: .zero)

    // Header View chính ở đầu trang (cuộn tự nhiên theo danh sách)
    private let persistentHeaderView = FeaturedWebScrollHeaderView(frame: .zero)
    private let headerHeight: CGFloat = 168

    // Thanh nổi thông minh cố định trên cùng khi lướt (Mặc định hiện 2 Icon: Đã tải bên trái + Tìm kiếm bên phải)
    private let compactFloatingBar = FeaturedCompactFloatingBarView(frame: .zero)
    private var isFloatingBarVisible: Bool = false

    // MARK: - Lifecycle

    deinit
    {
        self.backgroundSyncTask?.cancel()
        NotificationCenter.default.removeObserver(self)
    }

    override func viewDidLoad()
    {
        super.viewDidLoad()
        self.overrideUserInterfaceStyle = .light
        self.setupSmartHubMode()
    }

    override func viewWillAppear(_ animated: Bool)
    {
        super.viewWillAppear(animated)
        self.overrideUserInterfaceStyle = .light
        self.navigationController?.setNavigationBarHidden(true, animated: false)
        self.lastAppliedLanguage = FeaturedAppLanguage.current
        self.configureCompactNavigationTitle()
        self.compactFloatingBar.updateLocalization()
        self.refreshVisibleHeaderState()
        self.collectionView.reloadData()

        self.resumeSyncIfAnySourceUncached()
    }

    override func viewDidAppear(_ animated: Bool)
    {
        super.viewDidAppear(animated)
        self.navigationController?.setNavigationBarHidden(true, animated: false)
    }

    override func viewWillDisappear(_ animated: Bool)
    {
        super.viewWillDisappear(animated)
        self.dismissActiveKeyboards()

        if self.presentedViewController == nil {
            self.pauseBackgroundSyncIfNeeded()
        }
    }

    override func viewDidLayoutSubviews()
    {
        super.viewDidLayoutSubviews()
        let targetWidth = max(self.collectionView.bounds.width - 28, 280)
        let targetFrame = CGRect(x: 14, y: 0, width: targetWidth, height: self.headerHeight)
        if self.persistentHeaderView.frame != targetFrame {
            self.persistentHeaderView.frame = targetFrame
        }
    }
}

// ============================================================================
// MARK: - 🛠️ THIẾT LẬP GIAO DIỆN WEB SCROLL + 2 ICON NỔI THÔNG MINH
// ============================================================================

private extension FeaturedViewController
{
    func configureCompactNavigationTitle()
    {
        self.title = FeaturedL10n.navTitle
        self.navigationItem.title = FeaturedL10n.navTitle
        self.tabBarItem.title = FeaturedL10n.tabBarTitle
    }

    func setupSmartHubMode()
    {
        configureCompactNavigationTitle()
        self.navigationController?.setNavigationBarHidden(true, animated: false)

        #if !os(tvOS)
        self.navigationItem.searchController = nil
        self.navigationItem.largeTitleDisplayMode = .never
        #endif

        let flowLayout = UICollectionViewFlowLayout()
        flowLayout.scrollDirection = .vertical
        flowLayout.minimumLineSpacing = 10
        flowLayout.sectionHeadersPinToVisibleBounds = false
        flowLayout.sectionInset = UIEdgeInsets(top: self.headerHeight + 4, left: 14, bottom: 28, right: 14)
        self.collectionView.setCollectionViewLayout(flowLayout, animated: false)

        self.collectionView.backgroundView = self.hubBackgroundView
        self.collectionView.backgroundColor = .clear
        self.collectionView.alwaysBounceVertical = true
        self.collectionView.keyboardDismissMode = .none

        self.collectionView.register(
            FeaturedHubAppCollectionViewCell.self,
            forCellWithReuseIdentifier: FeaturedHubAppCollectionViewCell.reuseIdentifier
        )

        // 1. Gắn persistentHeaderView trực tiếp vào CollectionView
        self.collectionView.addSubview(self.persistentHeaderView)
        self.bindPersistentHeaderView()

        // 2. Gắn Thanh nổi thông minh (Compact Floating Bar) cố định trên cùng của View chính
        self.setupCompactFloatingBar()

        self.collectionView.dataSource = self.smartHubDataSource
        self.collectionView.delegate = self
        self.collectionView.prefetchDataSource = nil

        #if !os(tvOS)
        let refreshControl = UIRefreshControl(frame: .zero, primaryAction: UIAction { [weak self] _ in
            self?.forceRefreshCurrentSelection()
        })
        self.collectionView.refreshControl = refreshControl
        #endif

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleDownloadStateChanged(_:)),
            name: FeaturedIPADownloadCenter.stateDidChangeNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleDownloadProgressChanged(_:)),
            name: FeaturedIPADownloadCenter.progressDidChangeNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAppDidEnterBackground),
            name: UIApplication.didEnterBackgroundNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAppWillEnterForeground),
            name: UIApplication.willEnterForegroundNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleLanguageChangedNotification),
            name: FeaturedL10n.languageDidChangeNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleLanguageChangedNotification),
            name: FeaturedL10n.altLanguageDidChangeNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleUserDefaultsChanged),
            name: UserDefaults.didChangeNotification,
            object: nil
        )

        loadAppsForCurrentFilter(forceRefresh: false)
    }

    @objc func handleLanguageChangedNotification()
    {
        self.lastAppliedLanguage = FeaturedAppLanguage.current
        self.configureCompactNavigationTitle()
        self.compactFloatingBar.updateLocalization()
        self.refreshVisibleHeaderState()
        if self.isViewLoaded {
            self.collectionView.reloadData()
        }
    }

    @objc func handleUserDefaultsChanged()
    {
        let currentLang = FeaturedAppLanguage.current
        guard currentLang != self.lastAppliedLanguage else { return }
        self.handleLanguageChangedNotification()
    }

    @objc func handleAppDidEnterBackground()
    {
        pauseBackgroundSyncIfNeeded()
    }

    @objc func handleAppWillEnterForeground()
    {
        guard self.isViewLoaded && self.view.window != nil else { return }
        resumeSyncIfAnySourceUncached()
    }

    func pauseBackgroundSyncIfNeeded()
    {
        self.backgroundSyncTask?.cancel()
        self.backgroundSyncTask = nil
        if self.isFetchingSources {
            self.isFetchingSources = false
            #if !os(tvOS)
            self.collectionView.refreshControl?.endRefreshing()
            #endif
            self.refreshVisibleHeaderState()
        }
    }

    func resumeSyncIfAnySourceUncached()
    {
        guard !self.isFetchingSources, self.backgroundSyncTask == nil else { return }

        switch self.currentFilter {
        case .allEnabled:
            let enabledSources = FeaturedSmartRepoStoreManager.shared.sources.filter { $0.isEnabledInAllTab }
            let hasUncachedSource = enabledSources.contains {
                (FeaturedSmartRepoStoreManager.shared.cachedApps(for: $0)?.isEmpty ?? true)
            }
            if hasUncachedSource {
                self.loadAppsForCurrentFilter(forceRefresh: false)
            }
        case .specificSource(let source):
            if FeaturedSmartRepoStoreManager.shared.cachedApps(for: source)?.isEmpty ?? true {
                self.loadAppsForCurrentFilter(forceRefresh: false)
            }
        }
    }

    func setupCompactFloatingBar()
    {
        compactFloatingBar.translatesAutoresizingMaskIntoConstraints = false
        compactFloatingBar.alpha = 0
        compactFloatingBar.isHidden = true
        compactFloatingBar.transform = CGAffineTransform(translationX: 0, y: -14)
        self.view.addSubview(compactFloatingBar)

        NSLayoutConstraint.activate([
            compactFloatingBar.topAnchor.constraint(equalTo: self.view.safeAreaLayoutGuide.topAnchor, constant: 4),
            compactFloatingBar.leadingAnchor.constraint(equalTo: self.view.leadingAnchor, constant: 14),
            compactFloatingBar.trailingAnchor.constraint(equalTo: self.view.trailingAnchor, constant: -14),
            compactFloatingBar.heightAnchor.constraint(equalToConstant: 42)
        ])

        compactFloatingBar.onOpenDownloadsTapped = { [weak self] in
            self?.dismissActiveKeyboards()
            self?.openDownloadedIPAsManager()
        }

        compactFloatingBar.onSearchTextChanged = { [weak self] newText in
            guard let self else { return }
            if self.persistentHeaderView.searchTextField.text != newText {
                self.persistentHeaderView.searchTextField.text = newText
            }
            self.currentSearchText = newText
            self.currentDisplayLimit = self.pageSize
            self.applySearchAndPagination()
        }
    }

    func bindPersistentHeaderView()
    {
        self.persistentHeaderView.onSearchTextChanged = { [weak self] newText in
            guard let self else { return }
            self.compactFloatingBar.syncTextSilently(newText)
            self.currentSearchText = newText
            self.currentDisplayLimit = self.pageSize
            self.applySearchAndPagination()
        }

        self.persistentHeaderView.onOpenDownloadsTapped = { [weak self] in
            self?.dismissActiveKeyboards()
            self?.openDownloadedIPAsManager()
        }
        self.persistentHeaderView.onOpenSourcesTapped = { [weak self] in
            self?.dismissActiveKeyboards()
            self?.openSourcesHubManager()
        }
        self.persistentHeaderView.onFilterPillTapped = { [weak self] in
            self?.dismissActiveKeyboards()
            self?.presentQuickSourcePickerSheet()
        }

        refreshVisibleHeaderState()
    }

    func dismissActiveKeyboards()
    {
        if self.persistentHeaderView.searchTextField.isFirstResponder {
            self.persistentHeaderView.searchTextField.resignFirstResponder()
        }
        if self.compactFloatingBar.searchTextField.isFirstResponder {
            self.compactFloatingBar.searchTextField.resignFirstResponder()
        }
    }

    /// Ẩn/hiện thông minh:
    /// - Khi lướt xuống hoặc lướt lên (ngoài vùng đầu trang): Hiện 2 Icon (Đã tải bên trái + Tìm kiếm bên phải).
    /// - Khi lướt lên trên cùng: Hiện toàn diện Header gốc như mã cũ và ẩn 2 Icon.
    func updateFloatingBarVisibility(for scrollView: UIScrollView)
    {
        let topInset = scrollView.adjustedContentInset.top
        let offsetY = scrollView.contentOffset.y + topInset

        let shouldShowFloating = offsetY > 115

        guard shouldShowFloating != isFloatingBarVisible else { return }
        isFloatingBarVisible = shouldShowFloating

        if shouldShowFloating {
            // Nếu đang gõ ở thanh tìm kiếm trên cùng mà người dùng lướt xuống thì hạ bàn phím và hiển thị ở chế độ 2 Icon gọn gàng
            if self.persistentHeaderView.searchTextField.isFirstResponder {
                self.persistentHeaderView.searchTextField.resignFirstResponder()
            }
            self.compactFloatingBar.collapseToIconsOnly(animated: false)
            self.compactFloatingBar.isHidden = false

            UIView.animate(withDuration: 0.22, delay: 0, options: [.curveEaseOut, .beginFromCurrentState]) {
                self.compactFloatingBar.alpha = 1.0
                self.compactFloatingBar.transform = .identity
                self.persistentHeaderView.alpha = 0.0
            }
        } else {
            // Khi lướt lên trên cùng: Thu gọn khung tìm kiếm nổi (nếu đang mở), ẩn 2 icon và hiện lại toàn diện Header gốc
            self.compactFloatingBar.collapseToIconsOnly(animated: false)

            UIView.animate(withDuration: 0.20, delay: 0, options: [.curveEaseIn, .beginFromCurrentState], animations: {
                self.compactFloatingBar.alpha = 0.0
                self.compactFloatingBar.transform = CGAffineTransform(translationX: 0, y: -14)
                self.persistentHeaderView.alpha = 1.0
            }) { finished in
                if finished && !self.isFloatingBarVisible {
                    self.compactFloatingBar.isHidden = true
                }
            }
        }
    }

    func refreshVisibleHeaderState()
    {
        let dlCount = FeaturedIPADownloadCenter.shared.downloadedEntries.count
        let filterText: String
        switch currentFilter {
        case .allEnabled:
            let enabledCount = FeaturedSmartRepoStoreManager.shared.sources.filter { $0.isEnabledInAllTab }.count
            if isFetchingSources {
                filterText = FeaturedL10n.filterSyncingAll(enabledCount: enabledCount, appsCount: filteredHubApps.count)
            } else {
                filterText = FeaturedL10n.filterMergedAll(enabledCount: enabledCount, appsCount: filteredHubApps.count)
            }
        case .specificSource(let source):
            if isFetchingSources {
                filterText = FeaturedL10n.filterSyncingSpecific(name: source.localizedDisplayName)
            } else {
                filterText = FeaturedL10n.filterSpecific(name: source.localizedDisplayName)
            }
        }

        persistentHeaderView.updateHeaderState(
            isLoading: isFetchingSources,
            filterText: filterText,
            totalAppsCount: filteredHubApps.count,
            downloadedCount: dlCount
        )
        compactFloatingBar.updateDownloadedCount(dlCount)
    }

    func presentQuickSourcePickerSheet()
    {
        let sheet = UIAlertController(
            title: FeaturedL10n.sourcePickerSheetTitle,
            message: FeaturedL10n.sourcePickerSheetMessage,
            preferredStyle: .actionSheet
        )
        sheet.view.tintColor = FeaturedCSSTheme.blue

        sheet.addAction(UIAlertAction(title: FeaturedL10n.allEnabledMergedOption, style: .default) { [weak self] _ in
            guard let self else { return }
            self.currentFilter = .allEnabled
            self.loadAppsForCurrentFilter(forceRefresh: false)
        })

        for src in FeaturedSmartRepoStoreManager.shared.sources {
            let prefix = (currentFilter == .specificSource(src)) ? "✅ " : "📦 "
            sheet.addAction(UIAlertAction(title: "\(prefix)\(src.localizedDisplayName)", style: .default) { [weak self] _ in
                guard let self else { return }
                self.currentFilter = .specificSource(src)
                self.loadAppsForCurrentFilter(forceRefresh: false)
            })
        }

        sheet.addAction(UIAlertAction(title: FeaturedL10n.manageOrAddSourceOption, style: .default) { [weak self] _ in
            self?.openSourcesHubManager()
        })

        sheet.addAction(UIAlertAction(title: FeaturedL10n.close, style: .cancel))
        if let popover = sheet.popoverPresentationController {
            popover.sourceView = self.view
            popover.sourceRect = CGRect(x: self.view.bounds.midX, y: 100, width: 1, height: 1)
        }
        present(sheet, animated: true)
    }

    @objc func forceRefreshCurrentSelection()
    {
        loadAppsForCurrentFilter(forceRefresh: true)
    }

    func loadAppsForCurrentFilter(forceRefresh: Bool)
    {
        backgroundSyncTask?.cancel()
        backgroundSyncTask = nil

        switch currentFilter {
        case .allEnabled:
            let instantApps = FeaturedSmartRepoStoreManager.shared.instantCachedAppsForEnabledSources()
            if !instantApps.isEmpty {
                self.allLoadedHubApps = instantApps
                self.applySearchAndPagination()
            }

            let enabledSources = FeaturedSmartRepoStoreManager.shared.sources.filter { $0.isEnabledInAllTab }
            guard !enabledSources.isEmpty else {
                self.isFetchingSources = false
                #if !os(tvOS)
                self.collectionView.refreshControl?.endRefreshing()
                #endif
                self.refreshVisibleHeaderState()
                return
            }

            let needsNetworkSync = forceRefresh || enabledSources.contains {
                FeaturedSmartRepoStoreManager.shared.cachedApps(for: $0)?.isEmpty ?? true
            }
            guard needsNetworkSync else {
                self.isFetchingSources = false
                #if !os(tvOS)
                self.collectionView.refreshControl?.endRefreshing()
                #endif
                self.refreshVisibleHeaderState()
                return
            }

            self.isFetchingSources = true
            self.refreshVisibleHeaderState()

            backgroundSyncTask = Task { @MainActor [weak self] in
                guard let self, !Task.isCancelled else { return }

                var sourceBuckets: [String: [FeaturedAppItem]] = [:]
                for src in enabledSources {
                    if let cached = FeaturedSmartRepoStoreManager.shared.cachedApps(for: src), !cached.isEmpty {
                        sourceBuckets[src.normalizedID] = cached
                    }
                }

                await withTaskGroup(of: (String, [FeaturedAppItem]).self) { group in
                    for src in enabledSources {
                        if Task.isCancelled { break }
                        let shouldRefreshNetwork = forceRefresh || (FeaturedSmartRepoStoreManager.shared.cachedApps(for: src)?.isEmpty ?? true)
                        group.addTask {
                            if Task.isCancelled { return (src.normalizedID, []) }
                            let fetched = await FeaturedSmartRepoStoreManager.shared.fetchApps(for: src, forceRefresh: shouldRefreshNetwork)
                            return (src.normalizedID, fetched)
                        }
                    }

                    var lastUIRefreshTime = Date.distantPast
                    for await (normalizedID, fetchedApps) in group {
                        if Task.isCancelled {
                            group.cancelAll()
                            return
                        }
                        guard !fetchedApps.isEmpty else { continue }

                        let previousCount = sourceBuckets[normalizedID]?.count ?? 0
                        sourceBuckets[normalizedID] = fetchedApps

                        let now = Date()
                        if previousCount != fetchedApps.count || now.timeIntervalSince(lastUIRefreshTime) > 0.35 {
                            lastUIRefreshTime = now
                            var combined: [FeaturedAppItem] = []
                            for src in enabledSources {
                                if let list = sourceBuckets[src.normalizedID] {
                                    combined.append(contentsOf: list)
                                }
                            }
                            if !combined.isEmpty {
                                self.allLoadedHubApps = combined
                                self.applySearchAndPagination()
                            }
                        }
                    }
                }

                if Task.isCancelled { return }

                var finalCombined: [FeaturedAppItem] = []
                for src in enabledSources {
                    if let list = sourceBuckets[src.normalizedID] {
                        finalCombined.append(contentsOf: list)
                    }
                }
                if !finalCombined.isEmpty {
                    self.allLoadedHubApps = finalCombined
                }

                self.isFetchingSources = false
                self.backgroundSyncTask = nil
                #if !os(tvOS)
                self.collectionView.refreshControl?.endRefreshing()
                #endif
                self.applySearchAndPagination()
            }

        case .specificSource(let source):
            let instantApps = FeaturedSmartRepoStoreManager.shared.instantCachedApps(for: source)
            self.allLoadedHubApps = instantApps
            self.applySearchAndPagination()

            let shouldRefreshNetwork = forceRefresh || (FeaturedSmartRepoStoreManager.shared.cachedApps(for: source)?.isEmpty ?? true)
            guard shouldRefreshNetwork else {
                self.isFetchingSources = false
                #if !os(tvOS)
                self.collectionView.refreshControl?.endRefreshing()
                #endif
                self.refreshVisibleHeaderState()
                return
            }

            self.isFetchingSources = true
            self.refreshVisibleHeaderState()

            backgroundSyncTask = Task { @MainActor [weak self] in
                guard let self, !Task.isCancelled else { return }
                let apps = await FeaturedSmartRepoStoreManager.shared.fetchApps(for: source, forceRefresh: shouldRefreshNetwork)
                if Task.isCancelled { return }

                if !apps.isEmpty {
                    self.allLoadedHubApps = apps
                }
                self.isFetchingSources = false
                self.backgroundSyncTask = nil
                #if !os(tvOS)
                self.collectionView.refreshControl?.endRefreshing()
                #endif
                self.applySearchAndPagination()
            }
        }
    }

    func applySearchAndPagination()
    {
        let query = currentSearchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if query.isEmpty {
            filteredHubApps = allLoadedHubApps
        } else {
            filteredHubApps = allLoadedHubApps.filter { app in
                app.name.lowercased().contains(query) ||
                app.bundleIdentifier.lowercased().contains(query) ||
                app.developerName.lowercased().contains(query) ||
                app.sourceName.lowercased().contains(query) ||
                app.localizedDescription.lowercased().contains(query)
            }
        }

        let count = min(currentDisplayLimit, filteredHubApps.count)
        displayedHubApps = Array(filteredHubApps.prefix(count))
        smartHubDataSource.items = displayedHubApps
        refreshVisibleHeaderState()

        UIView.performWithoutAnimation {
            self.collectionView.reloadData()
        }
    }

    @objc func handleDownloadStateChanged(_ notification: Notification)
    {
        if let errorMsg = notification.userInfo?["error"] as? String,
           self.isViewLoaded && self.view.window != nil {
            let alert = UIAlertController(title: FeaturedL10n.downloadErrorTitle, message: errorMsg, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: FeaturedL10n.close, style: .cancel))
            present(alert, animated: true)
        }
        refreshVisibleHeaderState()
        if self.isViewLoaded && self.view.window != nil {
            collectionView.reloadData()
        }
    }

    @objc func handleDownloadProgressChanged(_ notification: Notification)
    {
        guard self.isViewLoaded && self.view.window != nil,
              let key = notification.userInfo?["key"] as? String,
              let progress = notification.userInfo?["progress"] as? Double else { return }

        for indexPath in collectionView.indexPathsForVisibleItems {
            guard indexPath.item < displayedHubApps.count else { continue }
            let app = displayedHubApps[indexPath.item]
            if app.downloadURL.absoluteString == key,
               let cell = collectionView.cellForItem(at: indexPath) as? FeaturedHubAppCollectionViewCell {
                cell.updateDownloadState(isDownloaded: false, activeProgress: progress)
            }
        }
    }

    @objc func openDownloadedIPAsManager()
    {
        let vc = FeaturedDownloadedIPAsManagerViewController()
        vc.onSelectSignIPA = { [weak self] entry in
            guard let self else { return }
            let fileURL = FeaturedIPADownloadCenter.shared.localFileURL(for: entry)
            self.switchToMyAppsAndSignIPA(fileURL: fileURL, appName: entry.appName)
        }
        let nav = UINavigationController(rootViewController: vc)
        nav.overrideUserInterfaceStyle = .light
        present(nav, animated: true)
    }

    @objc func openSourcesHubManager()
    {
        let vc = FeaturedSourcesHubManagerViewController()
        vc.onSourcesChanged = { [weak self] selectedOrAddedSource in
            guard let self else { return }
            if let source = selectedOrAddedSource {
                self.currentFilter = .specificSource(source)
            } else {
                self.currentFilter = .allEnabled
            }
            self.loadAppsForCurrentFilter(forceRefresh: false)
        }
        let nav = UINavigationController(rootViewController: vc)
        nav.overrideUserInterfaceStyle = .light
        present(nav, animated: true)
    }

    func handleHubAppPrimaryAction(for app: FeaturedAppItem)
    {
        if FeaturedIPADownloadCenter.shared.activeProgress(for: app) != nil {
            let alert = UIAlertController(
                title: FeaturedL10n.downloadingTitle(app.name),
                message: FeaturedL10n.cancelDownloadMessage,
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: FeaturedL10n.continueDownload, style: .cancel))
            alert.addAction(UIAlertAction(title: FeaturedL10n.cancelDownloadAction, style: .destructive) { _ in
                FeaturedIPADownloadCenter.shared.cancelDownload(for: app)
            })
            present(alert, animated: true)
            return
        }

        if let localURL = FeaturedIPADownloadCenter.shared.localFileURL(for: app) {
            switchToMyAppsAndSignIPA(fileURL: localURL, appName: app.name)
            return
        }

        FeaturedIPADownloadCenter.shared.startDownload(for: app)
    }

    func switchToMyAppsAndSignIPA(fileURL: URL, appName: String)
    {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            let alert = UIAlertController(
                title: FeaturedL10n.fileNotFoundTitle,
                message: FeaturedL10n.fileNotFoundMessage,
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: FeaturedL10n.close, style: .cancel))
            present(alert, animated: true)
            collectionView.reloadData()
            return
        }

        let tempInstallURL = FileManager.default.temporaryDirectory.appendingPathComponent(fileURL.lastPathComponent)
        try? FileManager.default.removeItem(at: tempInstallURL)
        try? FileManager.default.copyItem(at: fileURL, to: tempInstallURL)
        let targetURL = FileManager.default.fileExists(atPath: tempInstallURL.path) ? tempInstallURL : fileURL

        self.tabBarController?.selectedIndex = 3
        NotificationCenter.default.post(name: AppDelegate.importAppDeepLinkNotification, object: nil)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            if let appDelegate = UIApplication.shared.delegate {
                _ = appDelegate.application?(UIApplication.shared, open: targetURL, options: [:])
            }
        }
    }
}

// ============================================================================
// MARK: - 📋 COLLECTIONVIEW DELEGATE & FLOW LAYOUT
// ============================================================================

extension FeaturedViewController
{
    override func scrollViewDidScroll(_ scrollView: UIScrollView)
    {
        // Nếu người dùng đang kéo tay lướt lên/lướt xuống trong khi khung tìm kiếm nổi đang mở -> thu gọn ngay về lại Icon Tìm kiếm
        if scrollView.isTracking && self.compactFloatingBar.isSearchExpanded {
            self.compactFloatingBar.collapseToIconsOnly(animated: true)
        }
        updateFloatingBarVisibility(for: scrollView)
    }

    override func scrollViewWillBeginDragging(_ scrollView: UIScrollView)
    {
        // Khi người dùng bắt đầu chạm tay lướt lên hoặc lướt xuống tìm app:
        // Hạ bàn phím và nếu khung tìm kiếm nổi đang mở thì thu về lại Icon Tìm kiếm bên phải
        if scrollView.isTracking {
            dismissActiveKeyboards()
            if self.compactFloatingBar.isSearchExpanded {
                self.compactFloatingBar.collapseToIconsOnly(animated: true)
            }
        }
    }

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize
    {
        let width = max(collectionView.bounds.width - 28, 280)
        return CGSize(width: width, height: 132)
    }

    override func collectionView(_ collectionView: UICollectionView, willDisplay cell: UICollectionViewCell, forItemAt indexPath: IndexPath)
    {
        if indexPath.item >= self.displayedHubApps.count - 6 && self.displayedHubApps.count < self.filteredHubApps.count {
            self.currentDisplayLimit += self.pageSize
            let newCount = min(self.currentDisplayLimit, self.filteredHubApps.count)
            self.displayedHubApps = Array(self.filteredHubApps.prefix(newCount))
            self.smartHubDataSource.items = self.displayedHubApps
            DispatchQueue.main.async {
                UIView.performWithoutAnimation {
                    self.collectionView.reloadData()
                }
            }
        }
    }

    override func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath)
    {
        guard indexPath.item < self.displayedHubApps.count else { return }
        self.dismissActiveKeyboards()
        if self.compactFloatingBar.isSearchExpanded {
            self.compactFloatingBar.collapseToIconsOnly(animated: true)
        }
        let app = self.displayedHubApps[indexPath.item]

        let popupVC = FeaturedAppFullInfoPopupViewController(app: app) { [weak self] in
            self?.handleHubAppPrimaryAction(for: app)
        }
        present(popupVC, animated: true)
    }
}

// ============================================================================
// MARK: - 🔗 GIỮ NGUYÊN @IBSegueAction ĐỂ TƯƠNG THÍCH 100% VỚI MAIN.STORYBOARD
// ============================================================================

private extension FeaturedViewController
{
    @IBSegueAction
    func makeBrowseViewController(_ coder: NSCoder, sender: Any) -> UIViewController?
    {
        if let category = sender as? StoreCategory
        {
            let browseViewController = BrowseViewController(category: category, coder: coder)
            return browseViewController
        }
        else if let source = sender as? Source
        {
            let browseViewController = BrowseViewController(source: source, coder: coder)
            return browseViewController
        }
        else
        {
            let browseViewController = BrowseViewController(coder: coder)
            return browseViewController
        }
    }

    @IBSegueAction
    func makeSourceDetailViewController(_ coder: NSCoder, sender: Any?) -> UIViewController?
    {
        guard let source = sender as? Source else { return nil }

        let sourceDetailViewController = SourceDetailViewController(source: source, coder: coder)
        return sourceDetailViewController
    }
}
