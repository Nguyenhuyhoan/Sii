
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
        case .vi: return "Ngôn ngữ mặc định (Vietnamese)"
        case .en: return "English (United States)"
        case .zh: return "Simplified Chinese (简体中文)"
        case .ja: return "Japanese (日本語)"
        }
    }
}

// MARK: - 2. HỆ THỐNG DỊCH ĐA NGÔN NGỮ TOÀN DIỆN (4 NGÔN NGỮ: VI, EN, ZH, JA)
public final class Polyglot {
    public static let shared = Polyglot()
    private let storageKey = "com.sidestore.customAppLanguage"

    private init() {
        Self.activateGlobalTranslationHooks()
    }

    public var current: AppLanguage {
        get {
            if let saved = UserDefaults.standard.string(forKey: storageKey),
               let lang = AppLanguage(rawValue: saved) {
                return lang
            }
            return .vi
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: storageKey)
            UserDefaults.standard.synchronize()
        }
    }

    public func t(_ text: String) -> String {
        let lang = current
        guard lang != .vi, !text.isEmpty else { return text }

        // 1. Khớp chính xác nguyên chuỗi
        if let exactFull = Self.dictionary[text]?[lang] {
            return exactFull
        }

        // 2. Khớp chuỗi đã cắt khoảng trắng đầu/cuối (giữ nguyên định dạng khoảng trắng quanh chuỗi)
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty, let exactTrimmed = Self.dictionary[trimmed]?[lang] {
            return text.replacingOccurrences(of: trimmed, with: exactTrimmed)
        }

        // 3. Khớp từng cụm từ động (Fragment) như tên máy chủ, dung lượng đệm, bộ đếm giây...
        var result = text
        for (viKey, translations) in Self.fragmentDictionary {
            if result.contains(viKey), let translated = translations[lang] {
                result = result.replacingOccurrences(of: viKey, with: translated)
            }
        }
        return result
    }

    // MARK: - 📚 TỪ ĐIỂN ĐẦY ĐỦ 100% CHO TAB CÀI ĐẶT & CÁC SHEET CON
    private static let dictionary: [String: [AppLanguage: String]] = [

        // =========================================================================
        // PHẦN A: GIAO DIỆN CHÍNH TAB CÀI ĐẶT (HERO BANNER, SECTIONS, ROWS, FOOTER)
        // =========================================================================
        "Cài đặt": [
            .en: "Settings",
            .zh: "设置",
            .ja: "設定"
        ],
        "✨ Tùy chỉnh & quản lý trải nghiệm cài đặt ứng dụng của bạn": [
            .en: "✨ Customize & manage your app installation experience",
            .zh: "✨ 自定义并管理您的应用安装体验",
            .ja: "✨ アプリのインストール体験をカスタマイズ・管理"
        ],
        "TÀI KHOẢN APPLE ID": [
            .en: "APPLE ID ACCOUNT",
            .zh: "APPLE ID 账户",
            .ja: "APPLE ID アカウント"
        ],
        "TÀI KHOẢN": [
            .en: "ACCOUNT",
            .zh: "账户",
            .ja: "アカウント"
        ],
        "TRUNG TÂM CÀI ĐẶT & HỆ THỐNG": [
            .en: "SETTINGS & SYSTEM CENTER",
            .zh: "设置与系统中心",
            .ja: "設定＆システムセンター"
        ],
        "Đăng nhập bằng ID Apple": [
            .en: "Sign in with Apple ID",
            .zh: "使用 Apple ID 登录",
            .ja: "Apple IDでサインイン"
        ],
        "Đăng nhập": [
            .en: "Sign In",
            .zh: "登录",
            .ja: "サインイン"
        ],
        "Đăng nhập bằng ID Apple của bạn để tải xuống và làm mới ứng dụng từ SideStore.": [
            .en: "Sign in with your Apple ID to download and refresh apps in SideStore.",
            .zh: "使用您的 Apple ID 登录以在 SideStore 中下载和刷新应用。",
            .ja: "Apple IDでサインインして、SideStoreからアプリをダウンロードおよび更新します。"
        ],
        "Quản lý máy chủ Anisette, tệp Pairing & thiết bị ghép nối, cấu hình chứng chỉ, tùy chỉnh giao diện và dọn dẹp bộ nhớ đệm để tối ưu hóa hiệu suất hoạt động của SideStore.": [
            .en: "Manage Anisette servers, Pairing files & paired devices, certificates, UI customizations, and clear cache to optimize SideStore performance.",
            .zh: "管理 Anisette 服务器、配对文件与配对设备、证书配置、界面自定义并清理缓存，以优化 SideStore 的运行性能。",
            .ja: "Anisetteサーバー、ペアリングファイルと接続デバイス、証明書設定、UIのカスタマイズ、キャッシュ消去を管理してSideStoreのパフォーマンスを最適化します。"
        ],
        "Ẩn ▲": [
            .en: "Hide ▲",
            .zh: "隐藏 ▲",
            .ja: "隠す ▲"
        ],
        "  Ẩn ▲  ": [
            .en: "  Hide ▲  ",
            .zh: "  隐藏 ▲  ",
            .ja: "  隠す ▲  "
        ],
        "Hiện ▼": [
            .en: "Show ▼",
            .zh: "显示 ▼",
            .ja: "表示 ▼"
        ],
        "  Hiện ▼  ": [
            .en: "  Show ▼  ",
            .zh: "  显示 ▼  ",
            .ja: "  表示 ▼  "
        ],
        "ĐĂNG XUẤT": [
            .en: "SIGN OUT",
            .zh: "退出登录",
            .ja: "サインアウト"
        ],
        "  ĐĂNG XUẤT  ": [
            .en: "  SIGN OUT  ",
            .zh: "  退出登录  ",
            .ja: "  サインアウト  "
        ],
        "Họ tên": [
            .en: "Name",
            .zh: "姓名",
            .ja: "名前"
        ],
        "Email": [
            .en: "Email",
            .zh: "电子邮箱",
            .ja: "メール"
        ],
        "Loại tài khoản": [
            .en: "Account Type",
            .zh: "账户类型",
            .ja: "アカウント種類"
        ],
        "Nhà phát triển Miễn phí": [
            .en: "Free Developer Account",
            .zh: "免费开发者账户",
            .ja: "無料開発者アカウント"
        ],
        "Tài khoản Miễn phí": [
            .en: "Free Account",
            .zh: "免费账户",
            .ja: "無料アカウント"
        ],
        "Nhà phát triển": [
            .en: "Developer Account",
            .zh: "开发者账户",
            .ja: "開発者アカウント"
        ],
        "Nhà phát triển Trả phí": [
            .en: "Paid Developer Account",
            .zh: "付费开发者账户",
            .ja: "有料開発者アカウント"
        ],
        "Cá nhân": [
            .en: "Individual",
            .zh: "个人",
            .ja: "個人"
        ],
        "Tổ chức": [
            .en: "Organization",
            .zh: "组织",
            .ja: "組織"
        ],
        "Không xác định": [
            .en: "Unknown",
            .zh: "未知",
            .ja: "不明"
        ],

        // --- Danh sách 9 mục trong Trung tâm cài đặt & hệ thống ---
        "Máy chủ Anisette": [
            .en: "Anisette Servers",
            .zh: "Anisette 服务器",
            .ja: "Anisette サーバー"
        ],
        "Máy Chủ Anisette": [
            .en: "Anisette Servers",
            .zh: "Anisette 服务器",
            .ja: "Anisette サーバー"
        ],
        "Pairing & Thiết bị ghép nối": [
            .en: "Pairing & Paired Devices",
            .zh: "配对与已配对设备",
            .ja: "ペアリングと接続済みデバイス"
        ],
        "Pairing & Thiết Bị Ghép Nối": [
            .en: "Pairing & Paired Devices",
            .zh: "配对与已配对设备",
            .ja: "ペアリングと接続済みデバイス"
        ],
        "Lịch sử làm mới ứng dụng": [
            .en: "App Refresh History",
            .zh: "应用刷新记录",
            .ja: "アプリの更新履歴"
        ],
        "Cấu hình máy chủ SideJITServer": [
            .en: "SideJITServer Configuration",
            .zh: "SideJITServer 服务器配置",
            .ja: "SideJITServer サーバー設定"
        ],
        "Quản lý chứng chỉ (Certificate)": [
            .en: "Certificate Management",
            .zh: "证书管理 (Certificate)",
            .ja: "証明書管理 (Certificate)"
        ],
        "Tùy chỉnh giao diện & người dùng": [
            .en: "UI & User Customizations",
            .zh: "界面与用户自定义",
            .ja: "UI＆ユーザーカスタマイズ"
        ],
        "Nhật ký lỗi hệ thống": [
            .en: "System Error Log",
            .zh: "系统错误日志",
            .ja: "システムエラーログ"
        ],
        "Xem nhật ký lỗi hệ thống": [
            .en: "View System Error Log",
            .zh: "查看系统错误日志",
            .ja: "システムエラーログを表示"
        ],
        "Ngôn ngữ": [
            .en: "Language",
            .zh: "语言",
            .ja: "言語"
        ],
        "Ngôn ngữ (Language)": [
            .en: "Language",
            .zh: "语言 (Language)",
            .ja: "言語 (Language)"
        ],
        "Xóa bộ nhớ đệm (Cache)": [
            .en: "Clear Cache",
            .zh: "清除缓存 (Cache)",
            .ja: "キャッシュを消去 (Cache)"
        ],
        "Xóa bộ nhớ đệm": [
            .en: "Clear Cache",
            .zh: "清除缓存",
            .ja: "キャッシュを消去"
        ],

        // --- Chân trang (Lời cảm ơn & Phiên bản) ---
        "❤️ LỜI CẢM ƠN & TRI ÂN": [
            .en: "❤️ SPECIAL THANKS & CREDITS",
            .zh: "❤️ 特别鸣谢与致敬",
            .ja: "❤️ スペシャルサンクス＆クレジット"
        ],
        """
        Tri ân đội ngũ phát triển & cộng đồng mã nguồn mở:
        SideStore Team (@sidestoreio) • Giao diện: @lit_ritt
        Nền tảng AltStore: Riley Testut & Cộng đồng
        """: [
            .en: """
            Special thanks to the development team & open-source community:
            SideStore Team (@sidestoreio) • UI Design: @lit_ritt
            AltStore Foundation: Riley Testut & Community
            """,
            .zh: """
            特别鸣谢开发团队与开源社区：
            SideStore Team (@sidestoreio) • 界面设计: @lit_ritt
            AltStore 基础框架: Riley Testut 与社区
            """,
            .ja: """
            開発チームとオープンソースコミュニティに感謝します：
            SideStore Team (@sidestoreio) • UIデザイン: @lit_ritt
            AltStore 基盤: Riley Testut & コミュニティ
            """
        ],
        "Đã sao chép phiên bản! ": [
            .en: "Version copied! ",
            .zh: "已复制版本信息！ ",
            .ja: "バージョンをコピーしました！ "
        ],
        "Đã sao chép phiên bản!": [
            .en: "Version copied!",
            .zh: "已复制版本信息！",
            .ja: "バージョンをコピーしました！"
        ],

        // =========================================================================
        // PHẦN B: SHEET CHỌN NGÔN NGỮ (SettingsLanguageSheetView)
        // =========================================================================
        "CHỌN NGÔN NGỮ HIỂN THỊ": [
            .en: "SELECT DISPLAY LANGUAGE",
            .zh: "选择显示语言",
            .ja: "表示言語を選択"
        ],
        "Ngôn ngữ được chọn sẽ áp dụng ngay lập tức cho giao diện ứng dụng.": [
            .en: "The selected language will be applied immediately to the app interface.",
            .zh: "所选语言将立即应用于应用界面。",
            .ja: "選択した言語はアプリのインターフェースに即座に適用されます。"
        ],
        "Ngôn ngữ mặc định (Vietnamese)": [
            .en: "Default Language (Vietnamese)",
            .zh: "默认语言 (越南语)",
            .ja: "デフォルト言語 (ベトナム語)"
        ],

        // =========================================================================
        // PHẦN C: SHEET MÁY CHỦ ANISETTE (SettingsAnisetteSheetView)
        // =========================================================================
        "Máy Chủ Anisette Ổn Định": [
            .en: "Anisette Server is Stable",
            .zh: "Anisette 服务器运行稳定",
            .ja: "Anisette サーバーは安定しています"
        ],
        "Đang Bật On-Device Anisette": [
            .en: "On-Device Anisette is Enabled",
            .zh: "已启用设备端 Anisette",
            .ja: "オンデバイス Anisette が有効です"
        ],
        "Không ổn định • Hãy tắt Use On-Device Anisette": [
            .en: "Unstable • Please turn off Use On-Device Anisette",
            .zh: "不稳定 • 请关闭 Use On-Device Anisette",
            .ja: "不安定 • Use On-Device Anisette をオフにしてください"
        ],
        "CHẾ ĐỘ XÁC THỰC ANISETTE": [
            .en: "ANISETTE AUTHENTICATION MODE",
            .zh: "ANISETTE 认证模式",
            .ja: "ANISETTE 認証モード"
        ],
        "Đang BẬT (Khuyên tắt để ổn định hơn)": [
            .en: "Currently ON (Turn off for better stability)",
            .zh: "当前已开启（建议关闭以提高稳定性）",
            .ja: "現在オン（安定性向上のためオフを推奨）"
        ],
        "(Nên Tắt Để Dễ Đăng Nhập)": [
            .en: "(Keep Off for Easier Sign-In)",
            .zh: "（建议保持关闭以便顺利登录）",
            .ja: "（サインインしやすくするためオフを推奨）"
        ],
        "(Tự Động Đổi Máy Chủ Khi Lỗi)": [
            .en: "(Automatically Switch Server on Error)",
            .zh: "（出错时自动切换服务器）",
            .ja: "（エラー時に自動でサーバーを切り替え）"
        ],
        "Đang Tắt “Nên chọn SideStore (New)”": [
            .en: "Currently Off “Recommended: SideStore (New)”",
            .zh: "当前已关闭“建议选择 SideStore (New)”",
            .ja: "現在オフ「SideStore (New) の選択を推奨」"
        ],
        "Tắt ngay Use On-Device Anisette": [
            .en: "Turn Off Use On-Device Anisette Now",
            .zh: "立即关闭 Use On-Device Anisette",
            .ja: "今すぐ Use On-Device Anisette をオフにする"
        ],
        "CHỌN MÁY CHỦ ANISETTE": [
            .en: "SELECT ANISETTE SERVER",
            .zh: "选择 ANISETTE 服务器",
            .ja: "ANISETTE サーバーを選択"
        ],
        "★ Khuyên dùng": [
            .en: "★ Recommended",
            .zh: "★ 推荐",
            .ja: "★ 推奨"
        ],
        "Đang dùng": [
            .en: "Active",
            .zh: "使用中",
            .ja: "使用中"
        ],
        "Hoặc nhập URL máy chủ tùy chỉnh:": [
            .en: "Or enter a custom server URL:",
            .zh: "或输入自定义服务器 URL：",
            .ja: "またはカスタムサーバーURLを入力："
        ],
        "Máy chủ tùy chỉnh": [
            .en: "Custom Server",
            .zh: "自定义服务器",
            .ja: "カスタムサーバー"
        ],
        "Lưu": [
            .en: "Save",
            .zh: "保存",
            .ja: "保存"
        ],
        "Xong": [
            .en: "Done",
            .zh: "完成",
            .ja: "完了"
        ],

        // =========================================================================
        // PHẦN D: SHEET PAIRING & THIẾT BỊ GHÉP NỐI (SettingsPairingSheetView)
        // =========================================================================
        "Xoá tệp Pairing?": [
            .en: "Delete Pairing File?",
            .zh: "删除配对文件？",
            .ja: "ペアリングファイルを削除しますか？"
        ],
        "Xoá": [
            .en: "Delete",
            .zh: "删除",
            .ja: "削除"
        ],
        "Huỷ": [
            .en: "Cancel",
            .zh: "取消",
            .ja: "キャンセル"
        ],
        "Hủy": [
            .en: "Cancel",
            .zh: "取消",
            .ja: "キャンセル"
        ],
        "Đã xoá toàn bộ tệp Pairing khỏi ứng dụng.": [
            .en: "All Pairing files have been deleted from the app.",
            .zh: "已从应用中删除所有配对文件。",
            .ja: "アプリからすべてのペアリングファイルを削除しました。"
        ],
        "Tệp Pairing hiện tại sẽ bị xoá hoàn toàn khỏi ứng dụng. Bạn sẽ cần ghép nối lại hoặc nhập tệp mới để cài đặt và gia hạn ứng dụng.": [
            .en: "The current Pairing file will be completely removed from the app. You will need to pair again or import a new file to install and refresh apps.",
            .zh: "当前配对文件将从应用中彻底删除。您需要重新配对或导入新文件才能安装和刷新应用。",
            .ja: "現在のペアリングファイルはアプリから完全に削除されます。アプリのインストールや更新を行うには、再ペアリングまたは新しいファイルの読み込みが必要です。"
        ],
        "Đã nạp và kích hoạt tệp Pairing thành công!": [
            .en: "Pairing file imported and activated successfully!",
            .zh: "配对文件已成功导入并激活！",
            .ja: "ペアリングファイルの読み込みと有効化に成功しました！"
        ],
        "Đã ghép nối và kích hoạt tệp Pairing thành công!": [
            .en: "Paired and activated Pairing file successfully!",
            .zh: "已成功配对并激活配对文件！",
            .ja: "ペアリングとペアリングファイルの有効化に成功しました！"
        ],
        "PHẦN 1: GHÉP NỐI TRỰC TIẾP TRÊN IOS 27": [
            .en: "PART 1: DIRECT PAIRING ON IOS 27",
            .zh: "第 1 部分：在 IOS 27 上直接配对",
            .ja: "パート 1：iOS 27 での直接ペアリング"
        ],
        "Tự tạo & kích hoạt Pairing trực tiếp không cần máy tính": [
            .en: "Generate & activate Pairing directly on device without a computer",
            .zh: "无需电脑，直接在设备上生成并激活配对文件",
            .ja: "パソコン不要でデバイス上で直接ペアリングを生成・有効化"
        ],
        "Bắt đầu phát tín hiệu ghép nối": [
            .en: "Start broadcasting pairing signal",
            .zh: "开始发送配对信号",
            .ja: "ペアリング信号の送信を開始"
        ],
        "Nhấn vào nút **\"Bắt đầu ghép nối trên iPhone\"** ở bên dưới để ứng dụng phát tín hiệu.": [
            .en: "Tap the **\"Start Pairing on iPhone\"** button below so the app starts broadcasting.",
            .zh: "点击下方的 **“在 iPhone 上开始配对”** 按钮以让应用发送配对信号。",
            .ja: "下の **「iPhoneでペアリングを開始」** ボタンをタップして信号を発信します。"
        ],
        "Mở Chế độ nhà phát triển trong Cài đặt": [
            .en: "Open Developer Mode in Settings",
            .zh: "在“设置”中打开开发者模式",
            .ja: "「設定」でデベロッパモードを開く"
        ],
        "Thoát ra màn hình chính (không vuốt tắt ứng dụng), mở **Cài đặt (Settings)** ➔ **Quyền riêng tư & Bảo mật** ➔ kéo xuống cuối chọn **Chế độ nhà phát triển (Developer Mode)**.": [
            .en: "Go to the Home Screen (do not force-close the app), open **Settings** ➔ **Privacy & Security** ➔ scroll to the bottom and select **Developer Mode**.",
            .zh: "返回主屏幕（请勿后台划掉应用），打开 **设置 (Settings)** ➔ **隐私与安全性** ➔ 滑到底部选择 **开发者模式 (Developer Mode)**。",
            .ja: "ホーム画面に戻り（アプリは終了しないでください）、**設定 (Settings)** ➔ **プライバシーとセキュリティ** ➔ 一番下までスクロールして **デベロッパモード (Developer Mode)** を選択します。"
        ],
        "Nhập mã PIN 6 chữ số (Tự động nạp & kích hoạt)": [
            .en: "Enter 6-digit PIN (Auto-import & activate)",
            .zh: "输入 6 位 PIN 码（自动导入并激活）",
            .ja: "6桁のPINコードを入力（自動読み込み＆有効化）"
        ],
        "Trong Chế độ nhà phát triển, xoá thiết bị ghép đôi cũ (nếu có), sau đó chạm vào **Pair with SideStore** và nhập mật khẩu màn hình. Xem **mã 6 chữ số** hiện từ ứng dụng này, nhập vào Cài đặt và nhấn **Ghép đôi**. Ứng dụng sẽ **tự động nạp và kích hoạt Pairing ngay lập tức**!": [
            .en: "In Developer Mode, remove any old paired device (if present), then tap **Pair with SideStore** and enter your screen passcode. Check the **6-digit code** shown by this app, enter it in Settings and tap **Pair**. The app will **automatically import and activate Pairing immediately**!",
            .zh: "在开发者模式中，删除旧的配对设备（如有），然后点击 **Pair with SideStore** 并输入锁屏密码。查看本应用显示的 **6 位数字代码**，在系统设置中输入并点击 **配对**。应用将 **立即自动导入并激活配对文件**！",
            .ja: "デベロッパモードで古いペアリング済みデバイスがあれば削除し、**Pair with SideStore** をタップして画面パスコードを入力します。このアプリに表示される **6桁のコード** を確認し、設定に入力して **ペアリング** を押します。アプリが **即座にペアリングを自動読み込み・有効化** します！"
        ],
        "Xuất tệp Pairing lưu dự phòng (Khuyên dùng)": [
            .en: "Export Pairing file for backup (Recommended)",
            .zh: "导出配对文件以备备份（推荐）",
            .ja: "バックアップ用にペアリングファイルを書き出す（推奨）"
        ],
        "Sau khi ghép nối xong, hãy nhấn nút **“Xuất tệp Pairing (Lưu dự phòng)”** (màu xanh lá) ➔ chọn **Lưu vào Tệp (Save to Files)** để cất giữ dự phòng khi cài lại ứng dụng.": [
            .en: "After pairing completes, tap the green **“Export Pairing File (Backup)”** button ➔ choose **Save to Files** to keep a backup in case you reinstall the app.",
            .zh: "配对完成后，请点击绿色的 **“导出配对文件（备份）”** 按钮 ➔ 选择 **存储到“文件” (Save to Files)**，以便重装应用时备用。",
            .ja: "ペアリング完了後、緑色の **「ペアリングファイルを書き出す（バックアップ）」** ボタンをタップ ➔ **“ファイル”に保存 (Save to Files)** を選択して、アプリ再インストール時に備えて保管してください。"
        ],
        "MÃ PIN GHÉP NỐI 6 CHỮ SỐ": [
            .en: "6-DIGIT PAIRING PIN CODE",
            .zh: "6 位数字配对 PIN 码",
            .ja: "6桁のペアリングPINコード"
        ],
        "Dừng ghép nối": [
            .en: "Stop Pairing",
            .zh: "停止配对",
            .ja: "ペアリングを停止"
        ],
        "Bắt đầu ghép nối trên iPhone": [
            .en: "Start Pairing on iPhone",
            .zh: "在 iPhone 上开始配对",
            .ja: "iPhoneでペアリングを開始"
        ],
        "Vui lòng hoàn tất Bước 2 & Bước 3 (nhập mã 6 chữ số trong Cài đặt ➔ Chế độ nhà phát triển) trước khi xuất tệp dự phòng.": [
            .en: "Please complete Step 2 & Step 3 (enter the 6-digit code in Settings ➔ Developer Mode) before exporting the backup file.",
            .zh: "在导出备份文件之前，请先完成第 2 步和第 3 步（在“设置”➔“开发者模式”中输入 6 位数字代码）。",
            .ja: "バックアップファイルを書き出す前に、ステップ2とステップ3（「設定」➔「デベロッパモード」で6桁のコードを入力）を完了してください。"
        ],
        "Xuất tệp Pairing (Lưu dự phòng)": [
            .en: "Export Pairing File (Backup)",
            .zh: "导出配对文件（备份）",
            .ja: "ペアリングファイルを書き出す（バックアップ）"
        ],
        "Nhập tệp Pairing có sẵn (Từ Tệp)": [
            .en: "Import Existing Pairing File (From Files)",
            .zh: "导入现有配对文件（从“文件”）",
            .ja: "既存のペアリングファイルを読み込む（ファイルから）"
        ],
        "Xoá tệp Pairing hiện tại": [
            .en: "Delete Current Pairing File",
            .zh: "删除当前配对文件",
            .ja: "現在のペアリングファイルを削除"
        ],
        "PHẦN 2: GHÉP NỐI QUA MÁY TÍNH DƯỚI IOS 27": [
            .en: "PART 2: PC PAIRING FOR BELOW IOS 27",
            .zh: "第 2 部分：IOS 27 以下通过电脑配对",
            .ja: "パート 2：iOS 27 未満でのパソコン経由ペアリング"
        ],
        "Tạo hoặc nạp tệp Pairing chuẩn từ Windows / macOS / Linux": [
            .en: "Generate or import a standard Pairing file from Windows / macOS / Linux",
            .zh: "从 Windows / macOS / Linux 生成或导入标准配对文件",
            .ja: "Windows / macOS / Linux から標準ペアリングファイルを生成または読み込む"
        ],
        "**Chuẩn bị bắt buộc:**\n• **Trên Windows:** Cài đặt **iTunes** & **iCloud** bản tải trực tiếp từ trang chủ Apple (**không** dùng bản Microsoft Store).\n• **Kết nối cáp:** Cắm cáp iPhone vào máy tính, **luôn mở khóa màn hình iPhone**, nhấn **Tin cậy (Trust)** và nhập mật khẩu màn hình khi được hỏi.\n• **Lưu ý quan trọng:** Mỗi khi đổi mật khẩu màn hình hoặc đặt lại cài đặt, tệp Pairing cũ sẽ hết hạn và cần tạo lại.": [
            .en: "**Required Preparation:**\n• **On Windows:** Install **iTunes** & **iCloud** downloaded directly from Apple's website (**do not** use the Microsoft Store versions).\n• **Cable Connection:** Plug your iPhone into the computer, **keep the iPhone screen unlocked**, tap **Trust**, and enter your passcode when prompted.\n• **Important Note:** Whenever you change your screen passcode or reset settings, the old Pairing file expires and must be regenerated.",
            .zh: "**必备准备：**\n• **Windows 系统：** 请安装从 Apple 官网直接下载的 **iTunes** 与 **iCloud**（**切勿**使用 Microsoft Store 版本）。\n• **数据线连接：** 将 iPhone 连接到电脑，**始终保持 iPhone 屏幕解锁**，在弹出提示时点击 **信任 (Trust)** 并输入锁屏密码。\n• **重要提示：** 每次更改锁屏密码或还原设置后，旧的配对文件都会失效，需要重新生成。",
            .ja: "**必須の準備：**\n• **Windowsの場合：** Apple公式サイトから直接ダウンロードした **iTunes** と **iCloud** をインストールしてください（Microsoft Store版は**使用しないでください**）。\n• **ケーブル接続：** iPhoneをPCに接続し、**iPhoneの画面ロックを常に解除した状態**で、表示されたら **信頼 (Trust)** をタップしてパスコードを入力します。\n• **重要な注意：** 画面パスコードの変更や設定のリセットを行うたびに古いペアリングファイルは無効になり、再作成が必要です。"
        ],
        "Cách 1: Dùng idevice_pair (Khuyên dùng chính thức)": [
            .en: "Method 1: Using idevice_pair (Officially Recommended)",
            .zh: "方法 1：使用 idevice_pair（官方推荐）",
            .ja: "方法 1：idevice_pair を使用する（公式推奨）"
        ],
        "• Tải và mở ứng dụng **idevice_pair** (Windows / macOS / Linux), chọn iPhone của bạn ở menu trên cùng.\n• Giữ màn hình iPhone mở khóa ở Màn hình chính ➔ nhấn nút **Generate** để tạo tệp.\n• **Nạp tự động:** Ở mục **App Management** bên dưới, nhấn nút **Install** cạnh **SideStore** (hoặc **LiveContainer**) để chép thẳng tệp Pairing vào ứng dụng.\n• **Lưu tệp dự phòng:** Nhấn **Export** để lưu tệp `.mobiledevicepairing` ra máy tính, gửi sang iPhone (qua AirDrop / Zalo / iCloud Drive) ➔ **Lưu vào Tệp** ➔ nhấn nút **“Nhập tệp Pairing”** bên dưới.": [
            .en: "• Download and open **idevice_pair** (Windows / macOS / Linux), then select your iPhone from the top menu.\n• Keep your iPhone unlocked on the Home Screen ➔ click **Generate** to create the file.\n• **Auto-Install:** Under **App Management** below, click **Install** next to **SideStore** (or **LiveContainer**) to copy the Pairing file directly into the app.\n• **Save Backup:** Click **Export** to save the `.mobiledevicepairing` file to your PC, send it to your iPhone (via AirDrop / iCloud Drive) ➔ **Save to Files** ➔ tap **“Import Pairing File”** below.",
            .zh: "• 下载并打开 **idevice_pair**（支持 Windows / macOS / Linux），在顶部菜单中选择您的 iPhone。\n• 保持 iPhone 解锁并停留在主屏幕 ➔ 点击 **Generate** 按钮生成文件。\n• **自动导入：** 在下方的 **App Management** 中，点击 **SideStore**（或 **LiveContainer**）旁的 **Install** 按钮，即可将配对文件直接写入应用。\n• **保存备份：** 点击 **Export** 将 `.mobiledevicepairing` 文件保存到电脑，发送到 iPhone（通过 AirDrop / iCloud Drive）➔ **存储到“文件”** ➔ 点击下方的 **“导入配对文件”** 按钮。",
            .ja: "• **idevice_pair**（Windows / macOS / Linux）をダウンロードして開き、上部メニューからご自身のiPhoneを選択します。\n• iPhoneのロックを解除してホーム画面を開いたままにし ➔ **Generate** ボタンを押してファイルを生成します。\n• **自動インストール：** 下部の **App Management** で、**SideStore**（または **LiveContainer**）の横にある **Install** を押すと、ペアリングファイルが直接アプリにコピーされます。\n• **バックアップ保存：** **Export** を押して `.mobiledevicepairing` ファイルをPCに保存し、iPhoneへ送信（AirDrop / iCloud Drive等）➔ **“ファイル”に保存** ➔ 下の **「ペアリングファイルを読み込む」** をタップします。"
        ],
        "Cách 2: Dùng iloader (Tự động cài đặt & nạp Pairing)": [
            .en: "Method 2: Using iloader (Auto-install & Pairing injection)",
            .zh: "方法 2：使用 iloader（自动安装与注入配对文件）",
            .ja: "方法 2：iloader を使用する（自動インストール＆ペアリング導入）"
        ],
        "• Tải và mở công cụ **iloader** trên máy tính, kết nối cáp với iPhone đã nhấn **Tin cậy (Trust)**.\n• Chọn mục **Manage / Install Pairing File** trong giao diện **iloader**, công cụ sẽ tự động tạo và chép thẳng tệp Pairing vào thư mục của **SideStore / LiveContainer** mà không cần thao tác thủ công.": [
            .en: "• Download and open **iloader** on your computer, and connect your iPhone via cable after tapping **Trust**.\n• Select **Manage / Install Pairing File** inside **iloader**; the tool will automatically generate and copy the Pairing file directly into **SideStore / LiveContainer** without manual steps.",
            .zh: "• 在电脑上下载并打开 **iloader** 工具，通过数据线连接已点击 **信任 (Trust)** 的 iPhone。\n• 在 **iloader** 界面中选择 **Manage / Install Pairing File**，工具会自动生成配对文件并直接写入 **SideStore / LiveContainer** 目录，无需手动操作。",
            .ja: "• パソコンで **iloader** をダウンロードして開き、**信頼 (Trust)** をタップ済みのiPhoneをケーブルで接続します。\n• **iloader** 内の **Manage / Install Pairing File** を選択すると、手動操作なしで自動的にペアリングファイルが生成され、**SideStore / LiveContainer** フォルダへ直接コピーされます。"
        ],
        "Cách 3: Dùng jitterbugpair (Công cụ dòng lệnh CLI)": [
            .en: "Method 3: Using jitterbugpair (Command-Line Tool)",
            .zh: "方法 3：使用 jitterbugpair（命令行工具 CLI）",
            .ja: "方法 3：jitterbugpair を使用する（コマンドラインツール CLI）"
        ],
        "• Tải và giải nén **jitterbugpair** (Windows / macOS / Linux).\n• Mở khóa màn hình iPhone ➔ chạy **`jitterbugpair.exe`** (Windows) hoặc mở Terminal chạy **`./jitterbugpair`** (macOS/Linux).\n• Công cụ sẽ xuất ra tệp **`<UDID>.mobiledevicepairing`** nằm cùng thư mục. Hãy gửi tệp đó sang iPhone ➔ chọn **Lưu vào Tệp (Save to Files)** ➔ nhấn nút **“Nhập tệp Pairing”** bên dưới.": [
            .en: "• Download and extract **jitterbugpair** (Windows / macOS / Linux).\n• Unlock your iPhone screen ➔ run **`jitterbugpair.exe`** (Windows) or run **`./jitterbugpair`** in Terminal (macOS/Linux).\n• The tool outputs **`<UDID>.mobiledevicepairing`** in the same folder. Send that file to your iPhone ➔ choose **Save to Files** ➔ tap **“Import Pairing File”** below.",
            .zh: "• 下载并解压 **jitterbugpair**（Windows / macOS / Linux）。\n• 解锁 iPhone 屏幕 ➔ 运行 **`jitterbugpair.exe`**（Windows）或在终端中运行 **`./jitterbugpair`**（macOS/Linux）。\n• 工具会在同目录下输出 **`<UDID>.mobiledevicepairing`** 文件。将该文件发送到 iPhone ➔ 选择 **存储到“文件” (Save to Files)** ➔ 点击下方的 **“导入配对文件”** 按钮。",
            .ja: "• **jitterbugpair**（Windows / macOS / Linux）をダウンロードして解凍します。\n• iPhoneの画面ロックを解除し ➔ **`jitterbugpair.exe`**（Windows）を実行するか、ターミナルで **`./jitterbugpair`**（macOS/Linux）を実行します。\n• 同じフォルダに **`<UDID>.mobiledevicepairing`** が出力されます。そのファイルをiPhoneに送信し ➔ **“ファイル”に保存 (Save to Files)** を選択 ➔ 下の **「ペアリングファイルを読み込む」** をタップします。"
        ],
        "Nhập tệp Pairing (Từ ứng dụng Tệp)": [
            .en: "Import Pairing File (From Files App)",
            .zh: "导入配对文件（从“文件”应用）",
            .ja: "ペアリングファイルを読み込む（ファイルAppから）"
        ],

        // =========================================================================
        // PHẦN E: CÁC HỘP THOẠI CẢNH BÁO (ALERTS, ĐĂNG XUẤT, XÓA CACHE, TOAST)
        // =========================================================================
        "Đăng xuất tài khoản": [
            .en: "Sign Out of Account",
            .zh: "退出账户",
            .ja: "アカウントからサインアウト"
        ],
        "Bạn có chắc chắn muốn đăng xuất không? Bạn sẽ không thể cài đặt hoặc làm mới ứng dụng sau khi đăng xuất.": [
            .en: "Are you sure you want to sign out? You will not be able to install or refresh apps after signing out.",
            .zh: "您确定要退出登录吗？退出后您将无法安装或刷新应用。",
            .ja: "本当にサインアウトしますか？サインアウト後はアプリのインストールや更新ができなくなります。"
        ],
        "Đăng xuất": [
            .en: "Sign Out",
            .zh: "退出登录",
            .ja: "サインアウト"
        ],
        "Đang tính toán…": [
            .en: "Calculating…",
            .zh: "正在计算…",
            .ja: "計算中…"
        ],
        "Dung lượng đệm: %@": [
            .en: "Cache Size: %@",
            .zh: "缓存大小：%@",
            .ja: "キャッシュサイズ：%@"
        ],
        "Thao tác này sẽ xóa toàn bộ tệp tạm thời cũng như bản sao lưu của các ứng dụng đã gỡ cài đặt.": [
            .en: "This will remove all temporary files as well as backups of uninstalled apps.",
            .zh: "此操作将清除所有临时文件以及已卸载应用的备份数据。",
            .ja: "これにより、すべての一時ファイルとアンインストール済みアプリのバックアップが削除されます。"
        ],
        "Không thể xóa bộ nhớ đệm": [
            .en: "Unable to Clear Cache",
            .zh: "无法清除缓存",
            .ja: "キャッシュを消去できません"
        ],
        "Đã lên lịch xóa Cơ sở dữ liệu ở lần mở tới": [
            .en: "Database recreation scheduled for next launch",
            .zh: "已安排在下次启动时重建数据库",
            .ja: "次回起動時にデータベースの再構築を予約しました"
        ],

        "Cấu Hình Anisette": [
            .en: "Anisette Configuration",
            .zh: "Anisette 配置",
            .ja: "Anisette 設定"
        ],
        "Tùy chỉnh định danh thiết bị & đồng bộ thông số xác thực ID Apple": [
            .en: "Customize device identity & sync Apple ID authentication parameters",
            .zh: "自定义设备标识并同步 Apple ID 认证参数",
            .ja: "デバイス識別情報のカスタマイズとApple ID認証パラメータの同期"
        ],
        "Giao diện Tương tác": [
            .en: "Interactive UI",
            .zh: "交互界面",
            .ja: "対話型UI"
        ],
        "Mã JSON Thô": [
            .en: "Raw JSON",
            .zh: "原始 JSON",
            .ja: "RAW JSON"
        ],

        // --- Mục 1: Thông tin trình khách chính ---
        "THÔNG TIN TRÌNH KHÁCH CHÍNH": [
            .en: "PRIMARY CLIENT INFORMATION",
            .zh: "主要客户端信息",
            .ja: "メインクライアント情報"
        ],
        "Thông tin Trình khách (Client Info)": [
            .en: "Client Info",
            .zh: "客户端信息 (Client Info)",
            .ja: "クライアント情報 (Client Info)"
        ],
        "Định danh Ứng dụng (User Agent)": [
            .en: "User Agent",
            .zh: "应用标识 (User Agent)",
            .ja: "ユーザーエージェント (User Agent)"
        ],

        // --- Mục 2: Thiết bị & Định danh ---
        "THIẾT BỊ & ĐỊNH DANH": [
            .en: "DEVICE & IDENTITY",
            .zh: "设备与标识",
            .ja: "デバイスと識別情報"
        ],
        "Mã định danh Thiết bị (Device UUID)": [
            .en: "Device UUID",
            .zh: "设备唯一标识符 (Device UUID)",
            .ja: "デバイス識別子 (Device UUID)"
        ],
        "UUID thiết bị do hệ thống tự tạo": [
            .en: "System-generated device UUID",
            .zh: "系统自动生成的设备 UUID",
            .ja: "システムによって自動生成されたデバイスUUID"
        ],
        "ID Người dùng Cục bộ (Local User ID)": [
            .en: "Local User ID",
            .zh: "本地用户 ID (Local User ID)",
            .ja: "ローカルユーザーID (Local User ID)"
        ],
        "Số Sê-ri Thiết bị (Serial Number)": [
            .en: "Device Serial Number",
            .zh: "设备序列号 (Serial Number)",
            .ja: "デバイスシリアル番号 (Serial Number)"
        ],
        "Thông tin Định tuyến (Routing Info)": [
            .en: "Routing Info",
            .zh: "路由信息 (Routing Info)",
            .ja: "ルーティング情報 (Routing Info)"
        ],

        // --- Mục 3: Môi trường & Vùng địa lý ---
        "MÔI TRƯỜNG & VÙNG ĐỊA LÝ": [
            .en: "ENVIRONMENT & REGION",
            .zh: "环境与地区",
            .ja: "環境と地域"
        ],
        "Ngôn ngữ & Khu vực (Locale)": [
            .en: "Language & Region (Locale)",
            .zh: "语言与区域 (Locale)",
            .ja: "言語と地域 (Locale)"
        ],
        "Múi giờ Hệ thống (Time Zone)": [
            .en: "System Time Zone",
            .zh: "系统时区 (Time Zone)",
            .ja: "システムタイムゾーン (Time Zone)"
        ],
        "VD: UTC, Asia/Ho_Chi_Minh": [
            .en: "e.g. UTC, America/New_York",
            .zh: "例如：UTC, Asia/Shanghai",
            .ja: "例：UTC, Asia/Tokyo"
        ],

        // --- Mục 4: Mã bảo mật động (Tự động tính toán) ---
        "MÃ BẢO MẬT ĐỘNG (TỰ ĐỘNG TÍNH TOÁN)": [
            .en: "DYNAMIC SECURITY TOKENS (AUTO-COMPUTED)",
            .zh: "动态安全令牌（自动计算）",
            .ja: "動的セキュリティトークン（自動計算）"
        ],
        "Mật khẩu Một lần (OTP)": [
            .en: "One-Time Password (OTP)",
            .zh: "一次性密码 (OTP)",
            .ja: "ワンタイムパスワード (OTP)"
        ],
        "Mã băm HMAC được bộ máy ADI tự động tính toán riêng cho mỗi yêu cầu": [
            .en: "HMAC hash automatically computed by the ADI engine for each request",
            .zh: "由 ADI 引擎针对每个请求自动计算的 HMAC 哈希值",
            .ja: "リクエストごとにADIエンジンによって自動計算されるHMACハッシュ"
        ],
        "Mã định danh Máy (Machine ID)": [
            .en: "Machine ID",
            .zh: "机器标识符 (Machine ID)",
            .ja: "マシンID (Machine ID)"
        ],
        "Định danh phần cứng được trích xuất từ tệp adi.pb và thông tin thiết bị": [
            .en: "Hardware identifier extracted from adi.pb and device information",
            .zh: "从 adi.pb 文件和设备信息中提取的硬件标识符",
            .ja: "adi.pbファイルとデバイス情報から抽出されたハードウェア識別子"
        ],
        "Thời gian Trình khách (Client Time)": [
            .en: "Client Time",
            .zh: "客户端时间 (Client Time)",
            .ja: "クライアント時間 (Client Time)"
        ],
        "Mốc thời gian chuẩn ISO8601 UTC khớp với thời điểm khởi tạo mã OTP": [
            .en: "ISO8601 UTC timestamp matching the exact OTP generation time",
            .zh: "与生成 OTP 时刻一致的 ISO8601 UTC 标准时间戳",
            .ja: "OTP生成時刻と一致するISO8601 UTC標準タイムスタンプ"
        ],

        // --- Nút lưu & Chế độ xem JSON thô ---
        "Lưu Cấu Hình Tùy Chỉnh": [
            .en: "Save Custom Configuration",
            .zh: "保存自定义配置",
            .ja: "カスタム設定を保存"
        ],
        "DỮ LIỆU CẤU HÌNH JSON THÔ": [
            .en: "RAW JSON CONFIGURATION DATA",
            .zh: "原始 JSON 配置数据",
            .ja: "RAW JSON 設定データ"
        ],
        "Lưu Mã JSON": [
            .en: "Save JSON Code",
            .zh: "保存 JSON 代码",
            .ja: "JSONコードを保存"
        ],

        // --- Mục Đồng bộ từ máy chủ Anisette ---
        "ĐỒNG BỘ TỪ MÁY CHỦ ANISETTE": [
            .en: "SYNC FROM ANISETTE SERVER",
            .zh: "从 ANISETTE 服务器同步",
            .ja: "ANISETTEサーバーから同期"
        ],
        "Đang hoạt động": [
            .en: "Active",
            .zh: "运行中",
            .ja: "稼働中"
        ],
        "Đã chép": [
            .en: "Copied",
            .zh: "已复制",
            .ja: "コピー済み"
        ],
        "Sao chép": [
            .en: "Copy",
            .zh: "复制",
            .ja: "コピー"
        ],
        "Áp Dụng Vào Cấu Hình Hiện Tại": [
            .en: "Apply to Current Configuration",
            .zh: "应用到当前配置",
            .ja: "現在の設定に適用"
        ],
        "Đồng bộ cấu hình máy chủ": [
            .en: "Sync Server Configuration",
            .zh: "同步服务器配置",
            .ja: "サーバー設定を同期"
        ],
        "Tải về": [
            .en: "Fetch",
            .zh: "获取",
            .ja: "取得"
        ],

        // --- Mục Quản lý & Khôi phục cấu hình ---
        "QUẢN LÝ & KHÔI PHỤC CẤU HÌNH": [
            .en: "MANAGE & RESTORE CONFIGURATION",
            .zh: "管理与恢复配置",
            .ja: "設定の管理と復元"
        ],
        "Nhập tệp JSON Cấu hình Anisette": [
            .en: "Import Anisette Config JSON File",
            .zh: "导入 Anisette 配置 JSON 文件",
            .ja: "Anisette設定JSONファイルを読み込む"
        ],
        "Nhập cấu hình từ tệp JSON": [
            .en: "Import Configuration from JSON File",
            .zh: "从 JSON 文件导入配置",
            .ja: "JSONファイルから設定を読み込む"
        ],
        "Xuất cấu hình ra tệp JSON": [
            .en: "Export Configuration to JSON File",
            .zh: "将配置导出为 JSON 文件",
            .ja: "設定をJSONファイルに書き出す"
        ],
        "Khôi phục về Mặc định": [
            .en: "Restore to Defaults",
            .zh: "恢复为默认设置",
            .ja: "デフォルトに復元"
        ],
        "Khôi phục về Mặc định?": [
            .en: "Restore to Defaults?",
            .zh: "恢复为默认设置？",
            .ja: "デフォルトに復元しますか？"
        ],
        "Khôi phục": [
            .en: "Restore",
            .zh: "恢复",
            .ja: "復元"
        ],
        "Thao tác này sẽ đặt lại toàn bộ thông số cấu hình Anisette Client về giá trị khuyến nghị ban đầu.": [
            .en: "This will reset all Anisette Client configuration parameters back to their recommended default values.",
            .zh: "此操作会将所有 Anisette 客户端配置参数重置为初始推荐值。",
            .ja: "これにより、すべてのAnisetteクライアント設定パラメータが推奨される初期値にリセットされます。"
        ],

        // --- Trạng thái Loading, Toast & Thông báo lỗi trong ViewModel ---
        "Đang xử lý...": [
            .en: "Processing...",
            .zh: "正在处理...",
            .ja: "処理中..."
        ],
        "Không thể chọn tệp": [
            .en: "Unable to Select File",
            .zh: "无法选择文件",
            .ja: "ファイルを選択できません"
        ],
        "Đã lưu cấu hình thành công!": [
            .en: "Configuration saved successfully!",
            .zh: "配置已成功保存！",
            .ja: "設定を正常に保存しました！"
        ],
        "Lỗi mã hóa dữ liệu": [
            .en: "Data Encoding Error",
            .zh: "数据编码错误",
            .ja: "データエンコードエラー"
        ],
        "Không thể mã hóa chuỗi JSON sang định dạng UTF-8.": [
            .en: "Unable to encode JSON string to UTF-8 format.",
            .zh: "无法将 JSON 字符串编码为 UTF-8 格式。",
            .ja: "JSON文字列をUTF-8形式にエンコードできませんでした。"
        ],
        "Đã lưu cấu hình JSON thành công!": [
            .en: "JSON configuration saved successfully!",
            .zh: "JSON 配置已成功保存！",
            .ja: "JSON設定を正常に保存しました！"
        ],
        "Cấu trúc JSON không hợp lệ": [
            .en: "Invalid JSON Structure",
            .zh: "无效的 JSON 结构",
            .ja: "無効なJSON構造です"
        ],
        "Đã khôi phục về cấu hình mặc định.": [
            .en: "Restored to default configuration.",
            .zh: "已恢复为默认配置。",
            .ja: "デフォルト設定に復元しました。"
        ],
        "Nhập cấu hình thành công!": [
            .en: "Configuration imported successfully!",
            .zh: "配置导入成功！",
            .ja: "設定の読み込みに成功しました！"
        ],
        "Nhập cấu hình thất bại": [
            .en: "Failed to Import Configuration",
            .zh: "导入配置失败",
            .ja: "設定の読み込みに失敗しました"
        ],
        "Xuất cấu hình thất bại": [
            .en: "Failed to Export Configuration",
            .zh: "导出配置失败",
            .ja: "設定の書き出しに失敗しました"
        ],
        "Chưa cấu hình địa chỉ máy chủ Anisette đang hoạt động.": [
            .en: "No active Anisette server URL is configured.",
            .zh: "尚未配置当前活动的 Anisette 服务器地址。",
            .ja: "有効なAnisetteサーバーURLが設定されていません。"
        ],
        "Phản hồi từ máy chủ không phải là định dạng JSON hợp lệ.": [
            .en: "The response from the server is not valid JSON.",
            .zh: "服务器返回的数据不是有效的 JSON 格式。",
            .ja: "サーバーからの応答が有効なJSON形式ではありません。"
        ],
        "Đã tải cấu hình từ máy chủ!": [
            .en: "Configuration fetched from server!",
            .zh: "已从服务器获取配置！",
            .ja: "サーバーから設定を取得しました！"
        ],
        "Không thể tải từ máy chủ": [
            .en: "Unable to Fetch from Server",
            .zh: "无法从服务器获取",
            .ja: "サーバーから取得できません"
        ],
        "Chưa có dữ liệu từ máy chủ": [
            .en: "No Server Data Available",
            .zh: "尚无服务器数据",
            .ja: "サーバーデータがありません"
        ],
        "Vui lòng bấm Tải về từ máy chủ trước.": [
            .en: "Please tap Fetch from the server first.",
            .zh: "请先点击从服务器“获取”。",
            .ja: "先にサーバーから「取得」をタップしてください。"
        ],
        "Đã áp dụng dữ liệu máy chủ vào cấu hình!": [
            .en: "Server data applied to configuration!",
            .zh: "已将服务器数据应用到配置中！",
            .ja: "サーバーデータを設定に適用しました！"
        ]

     
    ]

    // MARK: - 🧩 TỪ ĐIỂN CỤM TỪ ĐỘNG (DÙNG CHO CHUỖI CÓ BIẾN SỐ NHƯ HOST, VERSION, GIÂY...)
    private static let fragmentDictionary: [(String, [AppLanguage: String])] = [
        ("Ổn định • Máy chủ:", [
            .en: "Stable • Server:",
            .zh: "稳定 • 服务器:",
            .ja: "安定 • サーバー:"
        ]),
        ("Không ổn định • Hãy tắt Use On-Device Anisette", [
            .en: "Unstable • Please turn off Use On-Device Anisette",
            .zh: "不稳定 • 请关闭 Use On-Device Anisette",
            .ja: "不安定 • Use On-Device Anisette をオフにしてください"
        ]),
        ("Máy chủ tùy chỉnh", [
            .en: "Custom Server",
            .zh: "自定义服务器",
            .ja: "カスタムサーバー"
        ]),
        ("Phiên bản ", [
            .en: "Version ",
            .zh: "版本 ",
            .ja: "バージョン "
        ]),
        ("Bản dựng ", [
            .en: "Build ",
            .zh: "构建 ",
            .ja: "ビルド "
        ]),
        ("Dung lượng đệm: ", [
            .en: "Cache Size: ",
            .zh: "缓存大小：",
            .ja: "キャッシュサイズ："
        ]),
        ("Đang tính toán…", [
            .en: "Calculating…",
            .zh: "正在计算…",
            .ja: "計算中…"
        ]),
        ("Ứng dụng sẽ đóng sau ", [
            .en: "App will close in ",
            .zh: "应用将在 ",
            .ja: "アプリはあと "
        ]),
        (" giây...", [
            .en: " seconds...",
            .zh: " 秒后关闭...",
            .ja: " 秒で終了します..."
        ]),
         ("Máy chủ: ", [
            .en: "Server: ",
            .zh: "服务器：",
            .ja: "サーバー："
        ]),
        ("Đang hoạt động", [
            .en: "Active",
            .zh: "运行中",
            .ja: "稼働中"
        ])
    ]
}

// MARK: - 3. SWIZZLING TỰ ĐỘNG DỊCH TOÀN BỘ UIKIT & SWIFTUI (AN TOÀN, KHÔNG LỖI BUILD)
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

extension UILabel {
    @objc fileprivate func polyglot_setText(_ text: String?) {
        let _ = Polyglot.shared
        if let text = text {
            self.polyglot_setText(Polyglot.shared.t(text))
        } else {
            self.polyglot_setText(nil)
        }
    }

    @objc fileprivate func polyglot_setAttributedText(_ attributedText: NSAttributedString?) {
        let _ = Polyglot.shared
        guard let attr = attributedText, Polyglot.shared.current != .vi else {
            self.polyglot_setAttributedText(attributedText)
            return
        }
        let mutable = NSMutableAttributedString(attributedString: attr)
        let fullString = mutable.string as NSString
        let cleanText = fullString.replacingOccurrences(of: "\u{FFFC}", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanText.isEmpty {
            let translated = Polyglot.shared.t(cleanText)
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
        let _ = Polyglot.shared
        if let title = title {
            self.polyglot_setTitle(Polyglot.shared.t(title), for: state)
        } else {
            self.polyglot_setTitle(nil, for: state)
        }
    }
}

extension UINavigationItem {
    @objc fileprivate func polyglot_setTitle(_ title: String?) {
        let _ = Polyglot.shared
        if let title = title {
            self.polyglot_setTitle(Polyglot.shared.t(title))
        } else {
            self.polyglot_setTitle(nil)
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

// MARK: - 4. GIỮ NGUYÊN HÀM GỐC CỦA SIDESTORE (TRÁNH 100% LỖI BUILD IPA)
public extension String {
    init(formatted: String, comment: String? = nil, _ args: String...) {
        let _ = Polyglot.shared
        let localizedFormat = Polyglot.shared.t(NSLocalizedString(formatted, comment: comment ?? ""))
        self.init(format: localizedFormat, arguments: args)
    }
}

public func systemLocalizedString(_ string: String) -> String {
    let _ = Polyglot.shared
    let bundle = Bundle(for: UIApplication.self)
    let localizedString = bundle.localizedString(forKey: string, value: "com.sidestore.SystemLocalizedStringNotFound", table: nil)
    if localizedString == "com.sidestore.SystemLocalizedStringNotFound" {
        return Polyglot.shared.t(NSLocalizedString(string, comment: ""))
    }
    return Polyglot.shared.t(localizedString)
}
