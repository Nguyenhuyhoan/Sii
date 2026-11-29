
//
//  String+Localization.swift
//  AltStore
//
//  Created by Magesh K on 8/9/26.
//  Copyright © 2026 SideStore. All rights reserved.
//

import UIKit
import SwiftUI
import ObjectiveC
import Combine

// MARK: - 1. DANH SÁCH 4 NGÔN NGỮ HỖ TRỢ
public enum AppLanguage: String, CaseIterable {
    case vi = "vi"
    case en = "en"
    case zh = "zh"
    case ja = "ja"

    public var displayName: String {
        switch self {
        case .vi: return "🇻🇳 Tiếng Việt"
        case .en: return "🇺🇸 English"
        case .zh: return "🇨🇳 中文 (简体)"
        case .ja: return "🇯🇵 日本語"
        }
    }

    public var shortBadge: String {
        switch self {
        case .vi: return "🇻🇳 Tiếng Việt"
        case .en: return "🇺🇸 English"
        case .zh: return "🇨🇳 中文"
        case .ja: return "🇯🇵 日本語"
        }
    }

    public var subtitle: String {
        switch self {
        case .vi: return Polyglot.shared.t("Ngôn ngữ mặc định (Vietnamese)")
        case .en: return "English (United States)"
        case .zh: return "Simplified Chinese (简体中文)"
        case .ja: return "Japanese (日本語)"
        }
    }
}

// MARK: - 2. HỆ THỐNG DỊCH ĐA NGÔN NGỮ TỐC ĐỘ CAO (TRA CỨU 2 CHIỀU O(1))
public final class Polyglot: ObservableObject {
    public static let shared = Polyglot()
    public static let languageDidChangeNotification = Notification.Name("com.sidestore.PolyglotLanguageDidChange")
    private let storageKey = "com.sidestore.customAppLanguage"

    @Published public var current: AppLanguage {
        didSet {
            guard oldValue != current else { return }
            UserDefaults.standard.set(current.rawValue, forKey: storageKey)
            NotificationCenter.default.post(name: Self.languageDidChangeNotification, object: current)
        }
    }

    /// Bảng băm tra cứu ngược O(1): Chuyển bất kỳ bản dịch nào (EN / ZH / JA / VI) về lại Key gốc Tiếng Việt
    private static let reverseLookup: [String: String] = {
        var map: [String: String] = [:]
        map.reserveCapacity(dictionary.count * 4)
        for (viKey, langMap) in dictionary {
            map[viKey] = viKey
            for (_, translated) in langMap {
                map[translated] = viKey
            }
        }
        return map
    }()

    /// Bảng ánh xạ cụm từ động 2 chiều (giữ nguyên thứ tự ưu tiên từ dài đến ngắn)
    private static let reverseFragmentList: [(foreignText: String, viKey: String)] = {
        var list: [(String, String)] = []
        for (viKey, langMap) in fragmentDictionary {
            for (_, translated) in langMap where translated != viKey && !translated.isEmpty {
                list.append((translated, viKey))
            }
        }
        // Ưu tiên thay thế các cụm từ dài trước để tránh cắt nhầm từ con
        list.sort { $0.0.count > $1.0.count }
        return list
    }()

    private init() {
        if let saved = UserDefaults.standard.string(forKey: storageKey),
           let lang = AppLanguage(rawValue: saved) {
            self.current = lang
        } else {
            self.current = .vi
        }
        Self.activateGlobalTranslationHooks()
    }

    /// Đưa bất kỳ chuỗi nào (dù đang ở Tiếng Anh, Trung, Nhật hay Việt) về chuẩn gốc Tiếng Việt
    public func canonicalVietnamese(_ text: String) -> String {
        guard !text.isEmpty else { return text }

        // 1. Tra cứu chính xác O(1)
        if let exactVi = Self.reverseLookup[text] {
            return exactVi
        }

        // 2. Tra cứu sau khi cắt khoảng trắng thừa ở 2 đầu
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty, let trimmedVi = Self.reverseLookup[trimmed] {
            return text.replacingOccurrences(of: trimmed, with: trimmedVi)
        }

        // 3. Nếu chuỗi đã là key Tiếng Việt trong từ điển thì trả về ngay
        if Self.dictionary[text] != nil || Self.dictionary[trimmed] != nil {
            return text
        }

        // 4. Khôi phục các cụm từ động (Fragment) từ ngoại ngữ về lại Tiếng Việt
        var result = text
        for item in Self.reverseFragmentList {
            if result.contains(item.foreignText) {
                result = result.replacingOccurrences(of: item.foreignText, with: item.viKey)
            }
        }
        return result
    }

    /// Dịch chuỗi sang ngôn ngữ hiện tại (Hỗ trợ dịch 2 chiều và quay về Tiếng Việt 100%)
    public func t(_ text: String) -> String {
        guard !text.isEmpty else { return text }
        let lang = current

        // Bước 1: Luôn chuẩn hóa chuỗi đầu vào về Tiếng Việt gốc trước
        let viText = canonicalVietnamese(text)

        // Nếu ngôn ngữ đích là Tiếng Việt -> Trả về ngay chuỗi Tiếng Việt gốc!
        if lang == .vi {
            return viText
        }

        // Bước 2: Khớp chính xác toàn bộ chuỗi O(1)
        if let exactFull = Self.dictionary[viText]?[lang] {
            return exactFull
        }

        // Bước 3: Khớp chuỗi đã cắt khoảng trắng đầu/cuối
        let trimmed = viText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty, let exactTrimmed = Self.dictionary[trimmed]?[lang] {
            return viText.replacingOccurrences(of: trimmed, with: exactTrimmed)
        }

        // Bước 4: Khớp cụm từ động (Fragment) cho các câu có chứa biến số
        var result = viText
        for (viKey, translations) in Self.fragmentDictionary {
            if result.contains(viKey), let translated = translations[lang] {
                result = result.replacingOccurrences(of: viKey, with: translated)
            }
        }
        return result
    }

    // MARK: - BỘ TỪ ĐIỂN KHỚP CHÍNH XÁC (EXACT MATCH)
    private static let dictionary: [String: [AppLanguage: String]] = [
        // --- THANH TAB BAR & ĐIỀU HƯỚNG CHÍNH ---
        "Tin tức": [.en: "News", .zh: "新闻", .ja: "ニュース"],
        "Nguồn": [.en: "Sources", .zh: "软件源", .ja: "ソース"],
        "Cửa hàng": [.en: "Browse", .zh: "浏览", .ja: "ストア"],
        "Ứng dụng": [.en: "My Apps", .zh: "我的应用", .ja: "マイアプリ"],
        "Cài đặt": [.en: "Settings", .zh: "设置", .ja: "設定"],
        "Khám phá": [.en: "Browse", .zh: "浏览", .ja: "見つける"],
        "Ứng dụng của tôi": [.en: "My Apps", .zh: "我的应用", .ja: "マイアプリ"],

        // --- NÚT BẤM CHUNG ---
        "OK": [.en: "OK", .zh: "好", .ja: "OK"],
        "Xong": [.en: "Done", .zh: "完成", .ja: "完了"],
        "Hủy": [.en: "Cancel", .zh: "取消", .ja: "キャンセル"],
        "Huỷ": [.en: "Cancel", .zh: "取消", .ja: "キャンセル"],
        "Đóng": [.en: "Close", .zh: "关闭", .ja: "閉じる"],
        "Lưu": [.en: "Save", .zh: "保存", .ja: "保存"],
        "Xóa": [.en: "Delete", .zh: "删除", .ja: "削除"],
        "Xoá": [.en: "Delete", .zh: "删除", .ja: "削除"],
        "Gỡ bỏ": [.en: "Remove", .zh: "移除", .ja: "削除"],
        "Thêm": [.en: "Add", .zh: "添加", .ja: "追加"],
        "Sửa": [.en: "Edit", .zh: "编辑", .ja: "編集"],
        "Tiếp tục": [.en: "Continue", .zh: "继续", .ja: "続ける"],
        "Quay lại": [.en: "Back", .zh: "返回", .ja: "戻る"],
        "Thử lại": [.en: "Retry", .zh: "重试", .ja: "再試行"],
        "Cài đặt ngay": [.en: "Install Now", .zh: "立即安装", .ja: "今すぐインストール"],
        "Cập nhật": [.en: "Update", .zh: "更新", .ja: "アップデート"],
        "Mở": [.en: "Open", .zh: "打开", .ja: "開く"],
        "Sao chép": [.en: "Copy", .zh: "复制", .ja: "コピー"],
        "Đã sao chép": [.en: "Copied", .zh: "已复制", .ja: "コピーしました"],
        "Đã sao chép!": [.en: "Copied!", .zh: "已复制！", .ja: "コピーしました！"],
        "Chia sẻ": [.en: "Share", .zh: "分享", .ja: "共有"],
        "Chi tiết": [.en: "Details", .zh: "详情", .ja: "詳細"],
        "Xem thêm": [.en: "More", .zh: "更多", .ja: "さらに表示"],
        "Làm mới": [.en: "Refresh", .zh: "刷新", .ja: "更新"],
        "Làm mới tất cả": [.en: "Refresh All", .zh: "全部刷新", .ja: "すべて更新"],
        "Đặt lại": [.en: "Reset", .zh: "重置", .ja: "リセット"],
        "Mặc định": [.en: "Default", .zh: "默认", .ja: "デフォルト"],
        "Đã hiểu": [.en: "Got It", .zh: "知道了", .ja: "了解"],
        "Đồng ý": [.en: "Agree", .zh: "同意", .ja: "同意する"],
        "Xác nhận": [.en: "Confirm", .zh: "确认", .ja: "確認"],
        "Bỏ qua": [.en: "Skip", .zh: "跳过", .ja: "スキップ"],
        "Chọn": [.en: "Select", .zh: "选择", .ja: "選択"],
        "Tất cả": [.en: "All", .zh: "全部", .ja: "すべて"],

        // --- MÀN HÌNH CÀI ĐẶT (SETTINGS) & NGÔN NGỮ ---
        "Ngôn ngữ": [.en: "Language", .zh: "语言", .ja: "言語"],
        "Ngôn ngữ (Language)": [.en: "Language", .zh: "语言 (Language)", .ja: "言語 (Language)"],
        "Ngôn ngữ hiển thị": [.en: "Display Language", .zh: "显示语言", .ja: "表示言語"],
        "Chọn ngôn ngữ hiển thị": [.en: "Select Display Language", .zh: "选择显示语言", .ja: "表示言語を選択"],
        "CHỌN NGÔN NGỮ HIỂN THỊ": [.en: "SELECT DISPLAY LANGUAGE", .zh: "选择显示语言", .ja: "表示言語を選択"],
        "Ngôn ngữ mặc định (Vietnamese)": [.en: "Default Language (Vietnamese)", .zh: "默认语言 (越南语)", .ja: "デフォルト言語 (ベトナム語)"],
        "Ngôn ngữ được chọn sẽ áp dụng ngay lập tức cho giao diện ứng dụng.": [.en: "The selected language will be applied immediately to the app interface.", .zh: "所选语言将立即应用于应用界面。", .ja: "選択した言語はすぐにアプリ画面に適用されます。"],
        "Đang dùng": [.en: "Active", .zh: "当前使用", .ja: "使用中"],
        "✨ Tùy chỉnh & quản lý trải nghiệm cài đặt ứng dụng của bạn": [.en: "✨ Customize & manage your app installation experience", .zh: "✨ 自定义并管理您的应用安装体验", .ja: "✨ アプリのインストール環境をカスタマイズして管理"],
        "TÀI KHOẢN APPLE": [.en: "APPLE ACCOUNT", .zh: "APPLE 账户", .ja: "APPLE アカウント"],
        "ĐĂNG NHẬP APPLE ID": [.en: "APPLE ID SIGN IN", .zh: "登录 APPLE ID", .ja: "APPLE ID サインイン"],
        "TÀI KHOẢN PATREON": [.en: "PATREON ACCOUNT", .zh: "PATREON 账户", .ja: "PATREON アカウント"],
        "LÀM MỚI TRONG NỀN": [.en: "BACKGROUND REFRESH", .zh: "后台刷新", .ja: "バックグラウンド更新"],
        "CÀI ĐẶT & HỆ THỐNG": [.en: "SETTINGS & SYSTEM", .zh: "设置与系统", .ja: "設定とシステム"],
        "Họ tên": [.en: "Full Name", .zh: "姓名", .ja: "氏名"],
        "Email": [.en: "Email", .zh: "电子邮箱", .ja: "メール"],
        "Loại tài khoản": [.en: "Account Type", .zh: "账户类型", .ja: "アカウントの種類"],
        "Đăng nhập bằng ID Apple": [.en: "Sign in with Apple ID", .zh: "使用 Apple ID 登录", .ja: "Apple ID でサインイン"],
        "Đăng xuất": [.en: "Sign Out", .zh: "退出登录", .ja: "サインアウト"],
        "Liên kết tài khoản Patreon": [.en: "Link Patreon Account", .zh: "关联 Patreon 账户", .ja: "Patreon アカウントを連携"],
        "Làm mới ứng dụng trong nền": [.en: "Background App Refresh", .zh: "后台应用刷新", .ja: "App のバックグラウンド更新"],
        "Máy chủ Anisette": [.en: "Anisette Servers", .zh: "Anisette 服务器", .ja: "Anisette サーバー"],
        "Pairing & Thiết bị ghép nối": [.en: "Pairing & Devices", .zh: "配对与设备管理", .ja: "ペアリングとデバイス"],
        "Lịch sử làm mới ứng dụng": [.en: "App Refresh History", .zh: "应用刷新历史", .ja: "アプリ更新履歴"],
        "Cấu hình máy chủ SideJITServer": [.en: "SideJITServer Configuration", .zh: "配置 SideJITServer", .ja: "SideJITServer の設定"],
        "Quản lý chứng chỉ (Certificate)": [.en: "Certificate Management", .zh: "证书管理 (Certificate)", .ja: "証明書 (Certificate) 管理"],
        "Tùy chỉnh giao diện & người dùng": [.en: "UI & User Customizations", .zh: "界面与用户自定义", .ja: "UI とユーザー設定"],
        "Xem nhật ký lỗi hệ thống": [.en: "System Error Log", .zh: "查看系统错误日志", .ja: "システムエラーログを表示"],
        "Xóa bộ nhớ đệm (Cache)": [.en: "Clear Cache", .zh: "清除缓存 (Cache)", .ja: "キャッシュを消去"],
        "Tự động gia hạn ứng dụng khi thiết bị kết nối Wi-Fi để ứng dụng không bị hết hạn sau 7 ngày.": [.en: "Automatically refresh apps over Wi-Fi so they don't expire after 7 days.", .zh: "连接 Wi-Fi 时自动刷新应用，防止 7 天后过期。", .ja: "Wi-Fi 接続時にアプリを自動更新し、7日後の期限切れを防ぎます。"],
        "Bao gồm cấu hình máy chủ, tệp ghép nối (Pairing), chứng chỉ, lịch sử làm mới và bộ nhớ đệm.": [.en: "Includes server configs, pairing files, certificates, refresh history, and cache.", .zh: "包括服务器配置、配对文件、证书、刷新历史和缓存。", .ja: "サーバー設定、ペアリングファイル、証明書、更新履歴、キャッシュを含みます。"],
        "Đăng nhập bằng tài khoản Apple ID để kích hoạt tính năng cài đặt và tự động gia hạn ứng dụng.": [.en: "Sign in with your Apple ID to enable app installation and automatic refreshing.", .zh: "使用 Apple ID 登录以启用应用安装和自动刷新功能。", .ja: "Apple ID でサインインして、アプリのインストールと自動更新を有効にします。"],
        "Bạn có chắc chắn muốn xóa bộ nhớ đệm (Cache) của ứng dụng không?": [.en: "Are you sure you want to clear the app cache?", .zh: "您确定要清除应用缓存吗？", .ja: "アプリのキャッシュを消去してもよろしいですか？"],
        "Bạn có chắc chắn muốn gỡ bỏ cấu hình ứng dụng đã chọn không?": [.en: "Are you sure you want to remove the selected app configuration?", .zh: "您确定要移除所选的应用配置吗？", .ja: "選択したアプリ構成を削除してもよろしいですか？"],
        "Bản dịch Tiếng Việt được thực hiện bởi Huy Nguyễn": [.en: "English & Multilingual System by Huy Nguyen", .zh: "多语言系统与本地化由 Huy Nguyen 制作", .ja: "多言語システム・翻訳：Huy Nguyen"],
        "Không rõ": [.en: "Unknown", .zh: "未知", .ja: "不明"],

        // --- SHEET MÁY CHỦ ANISETTE & PAIRING ---
        "MÁY CHỦ ANISETTE CHÍNH": [.en: "PRIMARY ANISETTE SERVER", .zh: "主 ANISETTE 服务器", .ja: "メイン ANISETTE サーバー"],
        "MÁY CHỦ DỰ PHÒNG (BACKUP)": [.en: "BACKUP ANISETTE SERVER", .zh: "备用 ANISETTE 服务器", .ja: "バックアップサーバー"],
        "TÙY CHỌN KẾT NỐI": [.en: "CONNECTION OPTIONS", .zh: "连接选项", .ja: "接続オプション"],
        "Bạn có thể tự tạo máy chủ Anisette riêng để tăng độ ổn định khi đăng nhập Apple ID.": [.en: "You can host your own Anisette server to improve reliability when signing in with Apple ID.", .zh: "您可以自建 Anisette 服务器以提高登录 Apple ID 时的稳定性。", .ja: "独自の Anisette サーバーを構築して、Apple ID サインインの安定性を向上できます。"],
        "Tự động chuyển sang máy chủ dự phòng nếu máy chủ chính bị lỗi hoặc quá tải.": [.en: "Automatically switch to the backup server if the primary server fails or is overloaded.", .zh: "如果主服务器故障或过载，自动切换到备用服务器。", .ja: "メインサーバーがエラーまたは過負荷の場合、自動的にバックアップに切り替えます。"],
        "Bắt buộc dùng danh sách máy chủ của tôi": [.en: "Force Use My Server List", .zh: "强制使用我的服务器列表", .ja: "自分のサーバーリストを強制使用"],
        "Bỏ qua máy chủ mặc định và luôn ưu tiên danh sách máy chủ bạn đã chọn ở trên.": [.en: "Bypass default servers and always prioritize the servers you selected above.", .zh: "跳过默认服务器，始终优先使用您在上方选择的服务器。", .ja: "デフォルトサーバーを無視し、上で選択したサーバーを常に優先します。"],
        "Chọn từ danh sách máy chủ có sẵn": [.en: "Choose from Available Servers", .zh: "从可用服务器列表中选择", .ja: "利用可能なサーバーから選択"],
        "Chọn từ danh sách máy chủ dự phòng": [.en: "Choose from Backup Servers", .zh: "从备用服务器列表中选择", .ja: "バックアップサーバーから選択"],
        "Nhập URL máy chủ chính...": [.en: "Enter primary server URL...", .zh: "输入主服务器 URL...", .ja: "メインサーバーの URL を入力..."],
        "Nhập URL máy chủ dự phòng...": [.en: "Enter backup server URL...", .zh: "输入备用服务器 URL...", .ja: "バックアップサーバーの URL を入力..."],
        "Đang kiểm tra danh sách máy chủ...": [.en: "Checking server list...", .zh: "正在检查服务器列表...", .ja: "サーバーリストを確認中..."],
        "Không thể tải danh sách máy chủ": [.en: "Unable to load server list", .zh: "无法加载服务器列表", .ja: "サーバーリストを読み込めません"],
        "Đang chọn": [.en: "Selected", .zh: "已选择", .ja: "選択中"],
        "Chọn Máy chủ Chính": [.en: "Select Primary Server", .zh: "选择主服务器", .ja: "メインサーバーを選択"],
        "Chọn Máy chủ Dự phòng": [.en: "Select Backup Server", .zh: "选择备用服务器", .ja: "バックアップサーバーを選択"],
        "QUẢN LÝ TỆP GHÉP NỐI (PAIRING FILE)": [.en: "PAIRING FILE MANAGEMENT", .zh: "配对文件管理 (PAIRING FILE)", .ja: "ペアリングファイルの管理"],
        "CẤU HÌNH MẠNG & TƯỚNG LỬA (VPN / DNS)": [.en: "NETWORK & FIREWALL (VPN / DNS)", .zh: "网络与防火墙配置 (VPN / DNS)", .ja: "ネットワークとファイアウォール (VPN / DNS)"],
        "HƯỚNG DẪN TẠO TỆP GHÉP NỐI (IDEVICEPAIR)": [.en: "PAIRING FILE GUIDE (IDEVICEPAIR)", .zh: "配对文件生成指南 (IDEVICEPAIR)", .ja: "ペアリングファイル作成ガイド (IDEVICEPAIR)"],
        "HƯỚNG DẪN CẤU HÌNH STOSVPN": [.en: "STOSVPN CONFIGURATION GUIDE", .zh: "STOSVPN 配置指南", .ja: "STOSVPN 設定ガイド"],
        "Tệp ghép nối (Pairing File) là chìa khóa bắt buộc để ứng dụng giao tiếp với hệ thống cài đặt trên thiết bị của bạn.": [.en: "A pairing file is required for the app to communicate with the installation service on your device.", .zh: "配对文件是应用与设备安装服务通信的必需密钥。", .ja: "ペアリングファイルは、デバイスのインストールシステムと通信するために必須です。"],
        "Gỡ bỏ & Đặt lại tệp ghép nối (Pairing File)": [.en: "Remove & Reset Pairing File", .zh: "移除并重置配对文件", .ja: "ペアリングファイルを削除してリセット"],
        "Chọn tệp mới (.mobiledevicepairing / .plist) nếu gặp lỗi kết nối hoặc sau khi cập nhật iOS.": [.en: "Select a new file (.mobiledevicepairing / .plist) if you experience connection errors or after updating iOS.", .zh: "如果遇到连接错误或更新 iOS 后，请选择新的配对文件 (.mobiledevicepairing / .plist)。", .ja: "接続エラーが発生した場合や iOS アップデート後は、新しいファイルを選択してください。"],
        "Khuyến nghị bật để tăng tốc độ truyền tải khi cài đặt các tệp IPA dung lượng lớn.": [.en: "Recommended to speed up data transfer when installing large IPA files.", .zh: "建议开启，以加快安装大型 IPA 文件时的传输速度。", .ja: "大容量の IPA ファイルをインストールする際の転送速度を向上させるため、オンにすることをお勧めします。"],
        "Sử dụng VPN/DNS nội bộ": [.en: "Use Built-in VPN/DNS", .zh: "使用内置 VPN/DNS", .ja: "内蔵 VPN/DNS を使用"],
        "Bật tùy chọn này nếu bạn đang dùng giải pháp DNS/VPN thay thế thay vì StosVPN tiêu chuẩn.": [.en: "Enable this if you are using an alternative DNS/VPN solution instead of standard StosVPN.", .zh: "如果您使用替代 DNS/VPN 方案而非标准 StosVPN，请启用此项。", .ja: "標準の StosVPN の代わりに別の DNS/VPN を使用している場合はオンにしてください。"],
        "Xuất chứng chỉ gốc (Root Certificate)": [.en: "Export Root Certificate", .zh: "导出根证书 (Root Certificate)", .ja: "ルート証明書を書き出す"],
        "Sử dụng chứng chỉ này nếu bạn muốn tự cấu hình trình chặn/chuyển hướng DNS thủ công.": [.en: "Use this certificate if you want to manually configure a DNS interceptor/redirector.", .zh: "如果您想手动配置 DNS 拦截/重定向器，请使用此证书。", .ja: "DNS リダイレクトを手動で設定する場合は、この証明書を使用してください。"],
        "Tải xuống idevicepair": [.en: "Download idevicepair", .zh: "下载 idevicepair", .ja: "idevicepair をダウンロード"],
        "Gỡ bỏ tệp ghép nối?": [.en: "Remove Pairing File?", .zh: "移除配对文件？", .ja: "ペアリングファイルを削除しますか？"],
        "Sau khi gỡ bỏ, hệ thống sẽ mở trình chọn tệp để bạn nhập lại tệp ghép nối (.mobiledevicepairing / .plist) mới.": [.en: "After removal, the file picker will open so you can import a new pairing file (.mobiledevicepairing / .plist).", .zh: "移除后，系统将打开文件选择器以便您导入新的配对文件。", .ja: "削除後、新しいペアリングファイルを選択するためのファイルピッカーが開きます。"],
        "Gỡ & Chọn tệp mới": [.en: "Remove & Select New File", .zh: "移除并选择新文件", .ja: "削除して新しいファイルを選択"],

        // --- MÀN HÌNH ỨNG DỤNG CỦA TÔI (MY APPS) & CẬP NHẬT ---
        "Đang hoạt động": [.en: "Active", .zh: "使用中", .ja: "有効"],
        "Ngừng hoạt động": [.en: "Inactive", .zh: "未激活", .ja: "無効"],
        "Bản cập nhật khả dụng": [.en: "Updates Available", .zh: "可用更新", .ja: "アップデートあり"],
        "Tất cả ứng dụng đã được cập nhật": [.en: "All Apps Are Up to Date", .zh: "所有应用均已是最新版本", .ja: "すべてのアプリが最新です"],
        "Chưa có ứng dụng nào được cài đặt": [.en: "No Installed Apps", .zh: "尚未安装任何应用", .ja: "インストール済みのアプリはありません"],
        "Không có bản cập nhật nào": [.en: "No Updates Available", .zh: "暂无更新", .ja: "アップデートはありません"],
        "Đang cài đặt...": [.en: "Installing...", .zh: "正在安装...", .ja: "インストール中..."],
        "Đang làm mới...": [.en: "Refreshing...", .zh: "正在刷新...", .ja: "更新中..."],
        "Đang tải xuống...": [.en: "Downloading...", .zh: "正在下载...", .ja: "ダウンロード中..."],
        "Đang xử lý...": [.en: "Processing...", .zh: "正在处理...", .ja: "処理中..."],
        "Hết hạn": [.en: "Expired", .zh: "已过期", .ja: "期限切れ"],
        "Gỡ cài đặt": [.en: "Uninstall", .zh: "卸载", .ja: "アンインストール"],
        "Kích hoạt": [.en: "Activate", .zh: "激活", .ja: "有効化"],
        "Hủy kích hoạt": [.en: "Deactivate", .zh: "停用", .ja: "無効化"],
        "Sao lưu": [.en: "Backup", .zh: "备份", .ja: "バックアップ"],
        "Khôi phục": [.en: "Restore", .zh: "恢复", .ja: "復元"],
        "Kích hoạt JIT": [.en: "Enable JIT", .zh: "启用 JIT", .ja: "JIT を有効化"],
        "Mở ứng dụng": [.en: "Open App", .zh: "打开应用", .ja: "アプリを開く"],

        // --- MÀN HÌNH NGUỒN (SOURCES) & CỬA HÀNG (BROWSE) ---
        "Nguồn phần mềm": [.en: "Sources", .zh: "软件源", .ja: "ソース"],
        "Thêm nguồn": [.en: "Add Source", .zh: "添加软件源", .ja: "ソースを追加"],
        "Thêm nguồn mới": [.en: "Add New Source", .zh: "添加新软件源", .ja: "新しいソースを追加"],
        "Nguồn được đề xuất": [.en: "Recommended Sources", .zh: "推荐软件源", .ja: "おすすめのソース"],
        "Nguồn đã thêm": [.en: "Added Sources", .zh: "已添加软件源", .ja: "追加済みのソース"],
        "Tìm kiếm ứng dụng, nguồn...": [.en: "Search apps, sources...", .zh: "搜索应用、软件源...", .ja: "アプリやソースを検索..."],
        "Tìm kiếm": [.en: "Search", .zh: "搜索", .ja: "検索"],
        "Có gì mới": [.en: "What's New", .zh: "新功能", .ja: "新機能"],
        "Lịch sử phiên bản": [.en: "Version History", .zh: "版本历史", .ja: "バージョン履歴"],
        "Quyền riêng tư": [.en: "Privacy", .zh: "隐私权限", .ja: "プライバシー"],
        "Thông tin": [.en: "Information", .zh: "信息", .ja: "情報"],
        "Nhà phát triển": [.en: "Developer", .zh: "开发者", .ja: "デベロッパ"],
        "Kích thước": [.en: "Size", .zh: "大小", .ja: "サイズ"],
        "Danh mục": [.en: "Category", .zh: "分类", .ja: "カテゴリ"],
        "Tương thích": [.en: "Compatibility", .zh: "兼容性", .ja: "互換性"],
        "Ngôn ngữ hỗ trợ": [.en: "Languages", .zh: "支持语言", .ja: "言語"],
        "Xem trước": [.en: "Preview", .zh: "预览", .ja: "プレビュー"],
        "Ảnh chụp màn hình": [.en: "Screenshots", .zh: "屏幕截图", .ja: "スクリーンショット"],
        "Miễn phí": [.en: "Free", .zh: "免费", .ja: "無料"],
        "Nhận": [.en: "GET", .zh: "获取", .ja: "入手"],

        // --- ĐĂNG NHẬP APPLE ID & XÁC THỰC ---
        "Đăng nhập": [.en: "Sign In", .zh: "登录", .ja: "サインイン"],
        "Mật khẩu": [.en: "Password", .zh: "密码", .ja: "パスワード"],
        "Đang đăng nhập...": [.en: "Signing In...", .zh: "正在登录...", .ja: "サインイン中..."],
        "Mã xác thực hai yếu tố": [.en: "Two-Factor Authentication Code", .zh: "双重认证代码", .ja: "2ファクタ認証コード"],
        "Nhập mã xác thực": [.en: "Enter Verification Code", .zh: "输入验证码", .ja: "確認コードを入力"],

        // --- THÔNG BÁO LỖI & HỘP THOẠI (ALERTS) ---
        "Lỗi": [.en: "Error", .zh: "错误", .ja: "エラー"],
        "Cảnh báo": [.en: "Warning", .zh: "警告", .ja: "警告"],
        "Thành công": [.en: "Success", .zh: "成功", .ja: "成功"],
        "Thông báo": [.en: "Notice", .zh: "提示", .ja: "お知らせ"],
        "Không thể cài đặt ứng dụng": [.en: "Unable to Install App", .zh: "无法安装应用", .ja: "アプリをインストールできません"],
        "Không thể làm mới ứng dụng": [.en: "Unable to Refresh App", .zh: "无法刷新应用", .ja: "アプリを更新できません"],
        "Không thể kết nối tới máy chủ": [.en: "Unable to Connect to Server", .zh: "无法连接到服务器", .ja: "サーバーに接続できません"],
        "Đã xảy ra lỗi không xác định": [.en: "An unknown error occurred", .zh: "发生未知错误", .ja: "不明なエラーが発生しました"]
    ]

    // MARK: - BỘ TỪ ĐIỂN CỤM TỪ ĐỘNG (FRAGMENT MATCH - DÀNH CHO CHUỖI CÓ BIẾN SỐ)
    private static let fragmentDictionary: [(String, [AppLanguage: String])] = [
        ("Còn ", [.en: "Expires in ", .zh: "剩余 ", .ja: "残り "]),
        (" ngày", [.en: " days", .zh: " 天", .ja: " 日"]),
        (" giờ", [.en: " hours", .zh: " 小时", .ja: " 時間"]),
        (" phút", [.en: " minutes", .zh: " 分钟", .ja: " 分"]),
        ("Phiên bản ", [.en: "Version ", .zh: "版本 ", .ja: "バージョン "]),
        ("Bản dịch Tiếng Việt được thực hiện bởi Huy Nguyễn", [
            .en: "English & Multilingual System by Huy Nguyen",
            .zh: "多语言系统与本地化由 Huy Nguyen 制作",
            .ja: "多言語システム・翻訳：Huy Nguyen"
        ]),
        ("Cập nhật tất cả", [.en: "Update All", .zh: "全部更新", .ja: "すべてアップデート"]),
        ("Làm mới tất cả", [.en: "Refresh All", .zh: "全部刷新", .ja: "すべて更新"]),
        ("Đã hết hạn", [.en: "Expired", .zh: "已过期", .ja: "期限切れ"]),
        ("ứng dụng", [.en: "apps", .zh: "个应用", .ja: "個のアプリ"]),
        ("Tài khoản miễn phí (Free)", [.en: "Free Developer Account", .zh: "免费开发者账户 (Free)", .ja: "無料アカウント (Free)"]),
        ("Tài khoản trả phí (Paid)", [.en: "Paid Developer Account", .zh: "付费开发者账户 (Paid)", .ja: "有料アカウント (Paid)"])
    ]
}

// MARK: - 3. SWIZZLING LƯU TRỮ CHUỖI GỐC & TỰ ĐỘNG DỊCH 2 CHIỀU TOÀN CỤC
private var kOriginalTextKey: UInt8 = 0

extension Polyglot {
    fileprivate static var isSwizzled = false

    public static func activateGlobalTranslationHooks() {
        guard !isSwizzled else { return }
        isSwizzled = true

        swizzle(UILabel.self, #selector(setter: UILabel.text), #selector(UILabel.polyglot_setText(_:)))
        swizzle(UILabel.self, #selector(setter: UILabel.attributedText), #selector(UILabel.polyglot_setAttributedText(_:)))
        swizzle(UIButton.self, #selector(UIButton.setTitle(_:for:)), #selector(UIButton.polyglot_setTitle(_:for:)))
        swizzle(UINavigationItem.self, #selector(setter: UINavigationItem.title), #selector(UINavigationItem.polyglot_setTitle(_:)))
        swizzle(UIViewController.self, #selector(UIViewController.present(_:animated:completion:)), #selector(UIViewController.polyglot_present(_:animated:completion:)))
    }

    private static func swizzle(_ cls: AnyClass, _ original: Selector, _ replacement: Selector) {
        guard let origMethod = class_getInstanceMethod(cls, original),
              let replMethod = class_getInstanceMethod(cls, replacement) else { return }
        method_exchangeImplementations(origMethod, replMethod)
    }
}

extension UIView {
    /// Lưu lại văn bản gốc (Tiếng Việt chuẩn) để khi đổi qua lại giữa các ngôn ngữ không bao giờ bị mất gốc
    public var polyglotOriginalText: String? {
        get { objc_getAssociatedObject(self, &kOriginalTextKey) as? String }
        set { objc_setAssociatedObject(self, &kOriginalTextKey, newValue, .OBJC_ASSOCIATION_COPY_NONATOMIC) }
    }
}

extension UILabel {
    @objc fileprivate func polyglot_setText(_ text: String?) {
        guard let text = text, !text.isEmpty else {
            self.polyglot_setText(text)
            return
        }
        let canonical = Polyglot.shared.canonicalVietnamese(text)
        self.polyglotOriginalText = canonical
        self.polyglot_setText(Polyglot.shared.t(canonical))
    }

    @objc fileprivate func polyglot_setAttributedText(_ attributedText: NSAttributedString?) {
        guard let attr = attributedText else {
            self.polyglot_setAttributedText(nil)
            return
        }
        let mutable = NSMutableAttributedString(attributedString: attr)
        let fullString = mutable.string as NSString
        let cleanText = fullString.replacingOccurrences(of: "\u{FFFC}", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanText.isEmpty {
            let canonical = Polyglot.shared.canonicalVietnamese(cleanText)
            self.polyglotOriginalText = canonical
            let translated = Polyglot.shared.t(canonical)
            if translated != cleanText {
                let range = fullString.range(of: cleanText)
                if range.location != NSNotFound {
                    mutable.replaceCharacters(in: range, with: translated)
                }
            }
        }
        self.polyglot_setAttributedText(mutable)
    }
}

extension UIButton {
    @objc fileprivate func polyglot_setTitle(_ title: String?, for state: UIControl.State) {
        if let title = title, !title.isEmpty {
            let canonical = Polyglot.shared.canonicalVietnamese(title)
            self.polyglotOriginalText = canonical
            self.polyglot_setTitle(Polyglot.shared.t(canonical), for: state)
        } else {
            self.polyglot_setTitle(title, for: state)
        }
    }
}

extension UINavigationItem {
    @objc fileprivate func polyglot_setTitle(_ title: String?) {
        if let title = title, !title.isEmpty {
            let canonical = Polyglot.shared.canonicalVietnamese(title)
            self.polyglot_setTitle(Polyglot.shared.t(canonical))
        } else {
            self.polyglot_setTitle(title)
        }
    }
}

extension UIViewController {
    @objc fileprivate func polyglot_present(_ viewControllerToPresent: UIViewController, animated flag: Bool, completion: (() -> Void)? = nil) {
        if let alert = viewControllerToPresent as? UIAlertController {
            if let t = alert.title { alert.title = Polyglot.shared.t(t) }
            if let m = alert.message { alert.message = Polyglot.shared.t(m) }
        }
        self.polyglot_present(viewControllerToPresent, animated: flag, completion: completion)
    }
}

// MARK: - 4. EXTENSION HỖ TRỢ GỌI TRỰC TIẾP TRÊN STRING & HÀM HỆ THỐNG GỐC
public extension String {
    /// Trả về chuỗi đã được dịch sang ngôn ngữ hiện tại của ứng dụng
    var loc: String {
        return Polyglot.shared.t(self)
    }

    /// Khôi phục hàm khởi tạo chuỗi có định dạng gốc của SideStore/AltStore
    init(formatted: String, comment: String? = nil, _ args: String...) {
        let formatString = Polyglot.shared.t(NSLocalizedString(formatted, comment: comment ?? ""))
        self.init(format: formatString, arguments: args)
    }
}

/// Khôi phục hàm dịch chuỗi hệ thống gốc của SideStore/AltStore (kết hợp Polyglot)
public func systemLocalizedString(_ string: String) -> String {
    let bundle = Bundle(for: UIApplication.self)
    let localizedString = bundle.localizedString(forKey: string, value: "com.sidestore.SystemLocalizedStringNotFound", table: nil)
    if localizedString == "com.sidestore.SystemLocalizedStringNotFound" {
        return Polyglot.shared.t(NSLocalizedString(string, comment: ""))
    }
    return Polyglot.shared.t(localizedString)
}
