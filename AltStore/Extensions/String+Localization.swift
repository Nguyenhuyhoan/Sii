
//
//  String+Localization.swift
//  AltStore
//
//  Created by Magesh K on 8/9/26.
//  Copyright © 2026 SideStore. All rights reserved.
//

import Foundation
import UIKit
import SwiftUI
import Combine
import ObjectiveC
import Darwin

public enum AppLanguage: String, CaseIterable, Sendable {
    case vi = "vi"
    case en = "en"
    case zh = "zh"

    public var displayName: String {
        switch self {
        case .vi: return "Tiếng Việt"
        case .en: return "English"
        case .zh: return "简体中文"
        }
    }

    public var flagDisplayName: String {
        switch self {
        case .vi: return "🇻🇳 Tiếng Việt"
        case .en: return "🇬🇧 English"
        case .zh: return "🇨🇳 简体中文"
        }
    }

    public var locale: Locale {
        switch self {
        case .vi: return Locale(identifier: "vi_VN")
        case .en: return Locale(identifier: "en_US")
        case .zh: return Locale(identifier: "zh_CN")
        }
    }
}

private enum LocalizationCatalog {
    typealias Triple = (vi: String, en: String, zh: String)

    static let preservedPrefixes: [String] = [
        "💊 ", "❌ ", "✅ ", "⚠️ ", "🩺 ", "⏳ ", "🔄 ", "🌐 ", "📌 ", "🗂️ ",
        "➕ ", "📥 ", "📤 ", "🗑️ ", "✍️ ", "⬇️ ", "🛜 ", "❤️ ", "✨ ",
        "★ ", "✦ ", "✓ ", "✕ ", "• "
    ]

    private static let part1_commonAndSettings: [Triple] = [
        ("Tin tức", "News", "动态"),
        ("Nguồn", "Sources", "软件源"),
        ("Ứng dụng", "My Apps", "我的应用"),
        ("Ứng dụng của tôi", "My Apps", "我的应用"),
        ("Khám phá", "Browse", "探索"),
        ("Duyệt", "Browse", "浏览"),
        ("Tổng quan", "Overview", "概览"),
        ("Sửa lỗi", "Troubleshoot", "故障排除"),
        ("Kho App", "Browse", "应用库"),
        ("Kho App Game", "App & Game Hub", "应用与游戏库"),
        ("Cài đặt", "Settings", "设置"),
        ("Tìm kiếm", "Search", "搜索"),
        ("Tìm kiếm...", "Search...", "搜索..."),
        ("Tìm kiếm…", "Search…", "搜索…"),
        ("Xong", "Done", "完成"),
        ("Lưu", "Save", "保存"),
        ("Hủy", "Cancel", "取消"),
        ("Huỷ", "Cancel", "取消"),
        ("Xoá", "Delete", "删除"),
        ("Xóa", "Delete", "删除"),
        ("Đóng", "Close", "关闭"),
        ("Tiếp tục", "Continue", "继续"),
        ("Thử lại", "Retry", "重试"),
        ("Làm mới", "Refresh", "刷新"),
        ("Làm mới tất cả", "Refresh All", "全部刷新"),
        ("Cập nhật", "Update", "更新"),
        ("Cập nhật tất cả", "Update All", "全部更新"),
        ("Mở", "Open", "打开"),
        ("Nhận", "Get", "获取"),
        ("Miễn phí", "Free", "免费"),
        ("MIỄN PHÍ", "FREE", "免费"),
        ("Cài đặt ứng dụng", "Install App", "安装应用"),
        ("Gỡ cài đặt", "Uninstall", "卸载"),
        ("Xóa ứng dụng", "Delete App", "删除应用"),
        ("Sao chép", "Copy", "复制"),
        ("Chia sẻ", "Share", "分享"),
        ("Chi tiết", "Details", "详情"),
        ("Thêm", "Add", "添加"),
        ("THÊM", "MORE", "更多"),
        ("Thêm nguồn", "Add Source", "添加软件源"),
        ("Thêm Nguồn", "Add Source", "添加软件源"),
        ("Xóa nguồn", "Remove Source", "移除软件源"),
        ("Sửa", "Edit", "编辑"),
        ("Quay lại", "Back", "返回"),
        ("Bật JIT", "Enable JIT", "启用 JIT"),
        ("Đồng ý", "OK", "确定"),
        ("Xác nhận", "Confirm", "确认"),

        ("Ngôn ngữ", "Language", "语言"),
        ("Chọn ngôn ngữ", "Select Language", "选择语言"),
        ("Ngôn ngữ hiển thị sẽ được đồng bộ ngay lập tức trên toàn bộ ứng dụng.", "The display language will be synced immediately across the entire app.", "显示语言将立即在整个应用中同步生效。"),
        ("Tùy chỉnh & quản lý trải nghiệm cài đặt ứng dụng của bạn", "Customize & manage your app installation experience", "自定义并管理您的应用安装体验"),
        ("TÀI KHOẢN APPLE ID", "APPLE ID ACCOUNT", "APPLE ID 账户"),
        ("Đăng nhập bằng ID Apple của bạn để tải xuống và làm mới ứng dụng từ SideStore.", "Sign in with your Apple ID to download and refresh apps with SideStore.", "使用您的 Apple ID 登录，以通过 SideStore 下载和刷新应用。"),
        ("TÀI KHOẢN", "ACCOUNT", "账户"),
        ("Ẩn ▲", "Hide ▲", "隐藏 ▲"),
        ("Hiện ▼", "Show ▼", "显示 ▼"),
        ("ĐĂNG XUẤT", "SIGN OUT", "退出登录"),
        ("Đăng xuất", "Sign Out", "退出登录"),
        ("TRUNG TÂM CÀI ĐẶT & HỆ THỐNG", "SETTINGS & SYSTEM CENTER", "设置与系统中心"),
        ("Quản lý máy chủ Anisette, tệp Pairing & thiết bị ghép nối, cấu hình chứng chỉ, tùy chỉnh giao diện và dọn dẹp bộ nhớ đệm để tối ưu hóa hiệu suất hoạt động của SideStore.", "Manage Anisette servers, Pairing files & paired devices, certificates, UI customizations, and clear cache to optimize SideStore performance.", "管理 Anisette 服务器、配对文件与已配对设备、配置证书、自定义界面并清理缓存以优化 SideStore 性能。"),
        ("LỜI CẢM ƠN & TRI ÂN", "SPECIAL THANKS & CREDITS", "特别鸣谢与致敬"),
        (
            "Tri ân đội ngũ phát triển & cộng đồng mã nguồn mở:\nSideStore Team (@sidestoreio) • Giao diện: @lit_ritt\nNền tảng AltStore: Riley Testut & Cộng đồng",
            "Special thanks to the developers & open-source community:\nSideStore Team (@sidestoreio) • UI Design: @lit_ritt\nAltStore Platform: Riley Testut & Community",
            "致敬开发团队与开源社区：\nSideStore Team (@sidestoreio) • 界面设计：@lit_ritt\nAltStore 平台：Riley Testut 与开源社区"
        ),
        ("Đã sao chép phiên bản!", "Version copied!", "版本号已复制！"),
        ("Đăng nhập bằng ID Apple", "Sign in with Apple ID", "使用 Apple ID 登录"),
        ("Đăng nhập", "Sign In", "登录"),
        ("ID Apple", "Apple ID", "Apple ID"),
        ("Mật khẩu", "Password", "密码"),
        ("Họ tên", "Name", "姓名"),
        ("Loại tài khoản", "Account Type", "账户类型"),
        ("Nhà phát triển Miễn phí", "Free Developer Account", "免费开发者账户"),
        ("Tài khoản Miễn phí", "Regular Account", "普通免费账户"),
        ("Nhà phát triển", "Developer Account", "开发者账户"),
        ("Nhà phát triển Trả phí", "Paid Developer Account", "付费开发者账户"),
        ("Cá nhân", "Individual", "个人"),
        ("Tổ chức", "Organization", "组织"),
        ("Không xác định", "Unknown", "未知"),

        ("Máy chủ Anisette", "Anisette Servers", "Anisette 服务器"),
        ("Máy Chủ Anisette", "Anisette Servers", "Anisette 服务器"),
        ("Pairing & Thiết bị ghép nối", "Pairing & Paired Devices", "配对文件与已配对设备"),
        ("Pairing & Thiết Bị Ghép Nối", "Pairing & Paired Devices", "配对文件与已配对设备"),
        ("Lịch sử làm mới ứng dụng", "Refresh Attempts", "应用刷新记录"),
        ("Cấu hình máy chủ SideJITServer", "Configure SideJITServer", "配置 SideJITServer 服务器"),
        ("Quản lý chứng chỉ (Certificate)", "Certificate Management", "证书管理 (Certificate)"),
        ("Tùy chỉnh giao diện & người dùng", "User Customizations", "界面与用户自定义"),
        ("Nhật ký lỗi hệ thống", "System Error Log", "系统错误日志"),
        ("Nhật Ký Lỗi Hệ Thống", "System Error Log", "系统错误日志"),
        ("Xem nhật ký lỗi hệ thống", "View System Error Log", "查看系统错误日志"),
        ("Xóa bộ nhớ đệm (Cache)", "Clear Cache", "清除缓存 (Cache)"),
        ("Đăng xuất tài khoản", "Sign Out", "退出账户"),
        ("Bạn có chắc chắn muốn đăng xuất không? Bạn sẽ không thể cài đặt hoặc làm mới ứng dụng sau khi đăng xuất.", "Are you sure you want to sign out? You will not be able to install or refresh apps after signing out.", "您确定要退出登录吗？退出后您将无法安装或刷新应用。"),
        ("Giữ chứng chỉ đăng ký (Signing Certificate)", "Keep Signing Certificate", "保留签名证书 (Signing Certificate)"),
        ("Giữ dữ liệu Anisette", "Keep Anisette Data", "保留 Anisette 数据"),
        ("Giữ tiêu đề Anisette (Anisette Headers)", "Keep Anisette Headers", "保留 Anisette 请求头 (Anisette Headers)"),
        ("Giữ cấu hình tiêu đề Anisette", "Keep Anisette Header Configuration", "保留 Anisette 请求头配置"),
        ("Giữ tiêu đề SideSign (SideSign Headers)", "Keep SideSign Headers", "保留 SideSign 请求头 (SideSign Headers)"),
        ("Đã lên lịch xóa Cơ sở dữ liệu ở lần mở tới", "Database reset scheduled for next launch", "已计划在下次启动时重置数据库"),
        ("Đang tính toán…", "Calculating…", "正在计算…"),
        ("Thao tác này sẽ xóa toàn bộ tệp tạm thời cũng như bản sao lưu của các ứng dụng đã gỡ cài đặt.", "This will remove all temporary files as well as backups of uninstalled apps.", "此操作将删除所有临时文件以及已卸载应用的备份数据。"),
        ("Xóa bộ nhớ đệm", "Clear Cache", "清除缓存"),
        ("Không thể xóa bộ nhớ đệm", "Unable to Clear Cache", "无法清除缓存"),

        ("Máy chủ tùy chỉnh", "Custom Server", "自定义服务器"),
        ("Không ổn định • Hãy tắt Use On-Device Anisette", "Unstable • Turn off Use On-Device Anisette", "不稳定 • 请关闭本地设备 Anisette (On-Device)"),
        ("Máy Chủ Anisette Ổn Định", "Anisette Server Stable", "Anisette 服务器稳定"),
        ("Đang Bật On-Device Anisette", "On-Device Anisette Enabled", "已开启本地设备 Anisette"),
        ("CHẾ ĐỘ XÁC THỰC ANISETTE", "ANISETTE AUTHENTICATION MODE", "ANISETTE 验证模式"),
        ("Đang BẬT (Khuyên tắt để ổn định hơn)", "ON (Recommended OFF for stability)", "已开启（建议关闭以提高稳定性）"),
        ("(Nên Tắt Để Dễ Đăng Nhập)", "(Recommended OFF for easier sign-in)", "（建议关闭以便更顺利登录）"),
        ("(Tự Động Đổi Máy Chủ Khi Lỗi)", "(Auto-switch server on error)", "（出错时自动切换服务器）"),
        ("Đang Tắt “Nên chọn SideStore (New)”", "OFF “Recommended: SideStore (New)”", "已关闭 “推荐选择：SideStore (New)”"),
        ("Tắt ngay Use On-Device Anisette", "Turn Off Use On-Device Anisette Now", "立即关闭本地设备 Anisette"),
        ("CHỌN MÁY CHỦ ANISETTE", "SELECT ANISETTE SERVER", "选择 ANISETTE 服务器"),
        ("Khuyên dùng", "Recommended", "推荐使用"),
        ("Đang dùng", "Active", "使用中"),
        ("Hoặc nhập URL máy chủ tùy chỉnh:", "Or enter a custom server URL:", "或输入自定义服务器 URL：")
    ]

    private static let part2_pairingAndGeneral: [Triple] = [
        ("Xoá tệp Pairing?", "Delete Pairing File?", "删除配对文件？"),
        ("Tệp Pairing hiện tại sẽ bị xoá hoàn toàn khỏi ứng dụng. Bạn sẽ cần ghép nối lại hoặc nhập tệp mới để cài đặt và gia hạn ứng dụng.", "The current Pairing file will be completely removed from the app. You will need to re-pair or import a new file to install and refresh apps.", "当前的配对文件将从应用中彻底删除。您需要重新配对或导入新文件才能安装和刷新应用。"),
        ("Đã xoá toàn bộ tệp Pairing khỏi ứng dụng.", "Removed all Pairing files from the app.", "已从应用中删除所有配对文件。"),
        ("Đã nạp và kích hoạt tệp Pairing thành công!", "Pairing file imported and activated successfully!", "配对文件导入并激活成功！"),
        ("Đã ghép nối và kích hoạt tệp Pairing thành công!", "Device paired and Pairing file activated successfully!", "设备配对并激活配对文件成功！"),
        ("Vui lòng hoàn tất Bước 2 & Bước 3 (nhập mã 6 chữ số trong Cài đặt ➔ Chế độ nhà phát triển) trước khi xuất tệp dự phòng.", "Please complete Step 2 & Step 3 (enter the 6-digit code in Settings ➔ Developer Mode) before exporting a backup file.", "在导出备份文件之前，请先完成第 2 步和第 3 步（在“设置 ➔ 开发者模式”中输入 6 位数配对码）。"),
        ("PHẦN 1: GHÉP NỐI TRỰC TIẾP TRÊN IOS 27", "PART 1: DIRECT PAIRING ON IOS 27", "第 1 部分：在 IOS 27 上直接配对"),
        ("Tự tạo & kích hoạt Pairing trực tiếp không cần máy tính", "Generate & activate Pairing directly without a computer", "无需电脑即可直接生成并激活配对文件"),
        ("Bắt đầu phát tín hiệu ghép nối", "Start broadcasting pairing signal", "开始广播配对信号"),
        ("Nhấn vào nút **\"Bắt đầu ghép nối trên iPhone\"** ở bên dưới để ứng dụng phát tín hiệu.", "Tap the **\"Start Pairing on iPhone\"** button below so the app broadcasts the pairing signal.", "点击下方的 **“在 iPhone 上开始配对”** 按钮，使应用发出配对广播信号。"),
        ("Mở Chế độ nhà phát triển trong Cài đặt", "Open Developer Mode in Settings", "在“设置”中打开开发者模式"),
        ("Thoát ra màn hình chính (không vuốt tắt ứng dụng), mở **Cài đặt (Settings)** ➔ **Quyền riêng tư & Bảo mật** ➔ kéo xuống cuối chọn **Chế độ nhà phát triển (Developer Mode)**.", "Return to the Home Screen (do not force-close the app), open **Settings** ➔ **Privacy & Security** ➔ scroll to the bottom and tap **Developer Mode**.", "返回主屏幕（请勿在后台划掉应用），打开 **设置 (Settings)** ➔ **隐私与安全性** ➔ 滑到底部选择 **开发者模式 (Developer Mode)**。"),
        ("Nhập mã PIN 6 chữ số (Tự động nạp & kích hoạt)", "Enter 6-digit PIN (Auto-import & activate)", "输入 6 位数 PIN 码（自动导入并激活）"),
        ("Trong Chế độ nhà phát triển, xoá thiết bị ghép đôi cũ (nếu có), sau đó chạm vào **Pair with SideStore** và nhập mật khẩu màn hình. Xem **mã 6 chữ số** hiện từ ứng dụng này, nhập vào Cài đặt và nhấn **Ghép đôi**. Ứng dụng sẽ **tự động nạp và kích hoạt Pairing ngay lập tức**!", "In Developer Mode, remove any old paired devices (if present), then tap **Pair with SideStore** and enter your device passcode. Check the **6-digit PIN** shown by this app, enter it in Settings, and tap **Pair**. The app will **automatically import and activate Pairing immediately**!", "在开发者模式中，移除旧的已配对设备（如有），点击 **Pair with SideStore** 并输入锁屏密码。查看本应用显示的 **6 位数配对码**，在设置中输入并点击 **配对**。应用将 **立即自动导入并激活配对文件**！"),
        ("Xuất tệp Pairing lưu dự phòng (Khuyên dùng)", "Export Pairing file as backup (Recommended)", "导出配对文件作为备份（推荐）"),
        ("Sau khi ghép nối xong, hãy nhấn nút **“Xuất tệp Pairing (Lưu dự phòng)”** (màu xanh lá) ➔ chọn **Lưu vào Tệp (Save to Files)** để cất giữ dự phòng khi cài lại ứng dụng.", "Once paired, tap the green **“Export Pairing File (Backup)”** button ➔ choose **Save to Files** to keep a safe backup when reinstalling the app.", "配对完成后，请点击绿色的 **“导出配对文件（保存备份）”** 按钮 ➔ 选择 **存储到“文件” (Save to Files)**，以便重装应用时备用。"),
        ("MÃ PIN GHÉP NỐI 6 CHỮ SỐ", "6-DIGIT PAIRING PIN CODE", "6 位数配对 PIN 码"),
        ("Dừng ghép nối", "Stop Pairing", "停止配对"),
        ("Bắt đầu ghép nối trên iPhone", "Start Pairing on iPhone", "在 iPhone 上开始配对"),
        ("Xuất tệp Pairing (Lưu dự phòng)", "Export Pairing File (Backup)", "导出配对文件（保存备份）"),
        ("Nhập tệp Pairing có sẵn (Từ Tệp)", "Import Existing Pairing File (From Files)", "导入现有配对文件（从“文件”）"),
        ("Xoá tệp Pairing hiện tại", "Delete Current Pairing File", "删除当前配对文件"),
        ("PHẦN 2: GHÉP NỐI QUA MÁY TÍNH DỚI IOS 27", "PART 2: COMPUTER PAIRING BELOW IOS 27", "第 2 部分：IOS 27 以下通过电脑配对"),
        ("PHẦN 2: GHÉP NỐI QUA MÁY TÍNH DƯỚI IOS 27", "PART 2: COMPUTER PAIRING BELOW IOS 27", "第 2 部分：IOS 27 以下通过电脑配对"),
        ("Tạo hoặc nạp tệp Pairing chuẩn từ Windows / macOS / Linux", "Generate or install a standard Pairing file from Windows / macOS / Linux", "在 Windows / macOS / Linux 上生成或导入标准配对文件"),
        ("**Chuẩn bị bắt buộc:**\n• **Trên Windows:** Cài đặt **iTunes** & **iCloud** bản tải trực tiếp từ trang chủ Apple (**không** dùng bản Microsoft Store).\n• **Kết nối cáp:** Cắm cáp iPhone vào máy tính, **luôn mở khóa màn hình iPhone**, nhấn **Tin cậy (Trust)** và nhập mật khẩu màn hình khi được hỏi.\n• **Lưu ý quan trọng:** Mỗi khi đổi mật khẩu màn hình hoặc đặt lại cài đặt, tệp Pairing cũ sẽ hết hạn và cần tạo lại.", "**Required Preparation:**\n• **On Windows:** Install **iTunes** & **iCloud** downloaded directly from Apple's website (**do not** use Microsoft Store versions).\n• **USB Connection:** Connect your iPhone to the computer via cable, **keep the iPhone screen unlocked**, tap **Trust**, and enter your passcode when prompted.\n• **Important Note:** Changing your device passcode or resetting settings invalidates old Pairing files and requires generating a new one.", "**必要准备：**\n• **Windows 系统：** 请安装从 Apple 官网直接下载的 **iTunes** 与 **iCloud**（**切勿**使用 Microsoft Store 版本）。\n• **数据线连接：** 将 iPhone 用数据线连接至电脑，**保持 iPhone 屏幕处于解锁状态**，弹出提示时点击 **信任 (Trust)** 并输入锁屏密码。\n• **重要提示：** 每次更改锁屏密码或还原设置后，旧配对文件将会失效，需要重新生成。"),
        ("Cách 1: Dùng idevice_pair (Khuyên dùng chính thức)", "Method 1: Using idevice_pair (Officially Recommended)", "方法 1：使用 idevice_pair（官方推荐）"),
        ("• Tải và mở ứng dụng **idevice_pair** (Windows / macOS / Linux), chọn iPhone của bạn ở menu trên cùng.\n• Giữ màn hình iPhone mở khóa ở Màn hình chính ➔ nhấn nút **Generate** để tạo tệp.\n• **Nạp tự động:** Ở mục **App Management** bên dưới, nhấn nút **Install** cạnh **SideStore** (hoặc **LiveContainer**) để chép thẳng tệp Pairing vào ứng dụng.\n• **Lưu tệp dự phòng:** Nhấn **Export** để lưu tệp `.mobiledevicepairing` ra máy tính, gửi sang iPhone (qua AirDrop / Zalo / iCloud Drive) ➔ **Lưu vào Tệp** ➔ nhấn nút **“Nhập tệp Pairing”** bên dưới.", "• Download and open **idevice_pair** (Windows / macOS / Linux) and select your iPhone from the top menu.\n• Keep your iPhone unlocked on the Home Screen ➔ click **Generate** to create the file.\n• **Auto-Install:** Under **App Management**, click **Install** next to **SideStore** (or **LiveContainer**) to copy the Pairing file directly into the app.\n• **Backup File:** Click **Export** to save the `.mobiledevicepairing` file, send it to your iPhone (via AirDrop / iCloud Drive) ➔ **Save to Files** ➔ tap **“Import Pairing File”** below.", "• 下载并打开 **idevice_pair**（支持 Windows / macOS / Linux），在顶部菜单选择您的 iPhone。\n• 保持 iPhone 解锁并停留在主屏幕 ➔ 点击 **Generate** 生成文件。\n• **自动导入：** 在下方的 **App Management** 区域，点击 **SideStore**（或 **LiveContainer**）旁边的 **Install**，将配对文件直接写入应用。\n• **保存备份：** 点击 **Export** 将 `.mobiledevicepairing` 保存到电脑，发送至 iPhone（通过 AirDrop / 微信 / iCloud Drive）➔ **存储到“文件”** ➔ 点击下方的 **“导入配对文件”** 按钮。"),
        ("Cách 2: Dùng iloader (Tự động cài đặt & nạp Pairing)", "Method 2: Using iloader (Auto-install & import Pairing)", "方法 2：使用 iloader（自动安装与导入配对文件）"),
        ("• Tải và mở công cụ **iloader** trên máy tính, kết nối cáp với iPhone đã nhấn **Tin cậy (Trust)**.\n• Chọn mục **Manage / Install Pairing File** trong giao diện **iloader**, công cụ sẽ tự động tạo và chép thẳng tệp Pairing vào thư mục của **SideStore / LiveContainer** mà không cần thao tác thủ công.", "• Download and open **iloader** on your computer and connect your **Trusted** iPhone via USB.\n• Select **Manage / Install Pairing File** inside **iloader}$; the tool will automatically generate and place the Pairing file directly into **SideStore / LiveContainer** with no manual steps required.".replacingOccurrences(of: "**iloader}$", with: "**iloader**"), "• 在电脑上下载并打开 **iloader** 工具，通过 USB 连接已点击 **信任 (Trust)** 的 iPhone。\n• 在 **iloader** 界面中选择 **Manage / Install Pairing File**，工具会自动生成配对文件并直接复制到 **SideStore / LiveContainer** 目录中，无需手动操作。"),
        ("Cách 3: Dùng jitterbugpair (Công cụ dòng lệnh CLI)", "Method 3: Using jitterbugpair (Command-Line Tool)", "方法 3：使用 jitterbugpair（命令行工具 CLI）"),
        ("• Tải và giải nén **jitterbugpair** (Windows / macOS / Linux).\n• Mở khóa màn hình iPhone ➔ chạy **`jitterbugpair.exe`** (Windows) hoặc mở Terminal chạy **`./jitterbugpair`** (macOS/Linux).\n• Công cụ sẽ xuất ra tệp **`<UDID>.mobiledevicepairing`** nằm cùng thư mục. Hãy gửi tệp đó sang iPhone ➔ chọn **Lưu vào Tệp (Save to Files)** ➔ nhấn nút **“Nhập tệp Pairing”** bên dưới.", "• Download and extract **jitterbugpair** (Windows / macOS / Linux).\n• Unlock your iPhone screen ➔ run **`jitterbugpair.exe`** (Windows) or run **`./jitterbugpair`** in Terminal (macOS/Linux).\n• It will output **`<UDID>.mobiledevicepairing`** in the same folder. Send that file to your iPhone ➔ **Save to Files** ➔ tap **“Import Pairing File”** below.", "• 下载并解压 **jitterbugpair**（Windows / macOS / Linux）。\n• 解锁 iPhone 屏幕 ➔ 运行 **`jitterbugpair.exe`**（Windows）或在终端运行 **`./jitterbugpair`**（macOS/Linux）。\n• 工具会在同级目录输出 **`<UDID>.mobiledevicepairing`** 文件。将该文件发送到 iPhone ➔ 选择 **存储到“文件” (Save to Files)** ➔ 点击下方的 **“导入配对文件”** 按钮。"),
        ("Nhập tệp Pairing (Từ ứng dụng Tệp)", "Import Pairing File (From Files App)", "导入配对文件（从“文件”应用）"),

        ("Đang hoạt động", "Active", "使用中"),
        ("Không hoạt động", "Inactive", "未激活"),
        ("Đã hết hạn", "Expired", "已过期"),
        ("Hết hạn", "Expired", "已过期"),
        ("Sắp hết hạn", "Expiring Soon", "即将过期"),
        ("ID Ứng dụng", "App IDs", "App ID"),
        ("Không có bản cập nhật", "No Updates Available", "暂无可用更新"),
        ("Bản cập nhật khả dụng", "Updates Available", "有可用更新"),
        ("Ứng dụng đã cài đặt", "Installed Apps", "已安装的应用"),
        ("ĐÃ CÀI ĐẶT", "INSTALLED", "已安装"),
        ("Ứng dụng nổi bật", "Featured Apps", "精选应用"),
        ("Tất cả ứng dụng", "All Apps", "所有应用"),
        ("Nguồn được đề xuất", "Recommended Sources", "推荐软件源"),
        ("Nguồn đã thêm", "Added Sources", "已添加的软件源"),
        ("Có gì mới", "What's New", "新功能"),
        ("Lịch sử phiên bản", "Version History", "版本历史记录"),
        ("Xem thêm", "More", "更多"),
        ("Thu gọn", "Less", "收起"),
        ("Xem tất cả", "See All", "查看全部"),
        ("Quyền riêng tư", "Privacy", "隐私"),
        ("Quyền ứng dụng", "App Permissions", "应用权限"),
        ("Thông tin", "Information", "信息"),
        ("Kích thước", "Size", "大小"),
        ("Danh mục", "Category", "分类"),
        ("Tương thích", "Compatibility", "兼容性"),
        ("Ảnh chụp màn hình", "Screenshots", "屏幕截图"),
        ("Sao lưu", "Backup", "备份"),
        ("Khôi phục", "Restore", "恢复"),
        ("Sao lưu dữ liệu", "Back Up", "备份数据"),
        ("Khôi phục bản sao lưu", "Restore Backup", "恢复备份"),
        ("Hủy kích hoạt", "Deactivate", "停用"),
        ("Kích hoạt", "Activate", "激活"),
        ("Chứng chỉ", "Certificates", "证书"),
        ("Thu hồi", "Revoke", "吊销"),
        ("Thu hồi chứng chỉ", "Revoke Certificate", "吊销证书"),
        ("Sắp xếp theo", "Sort By", "排序方式"),
        ("Mặc định", "Default", "默认"),
        ("Tên", "Title", "名称"),
        ("Gần đây", "Recent", "最近"),
        ("Thành công", "Success", "成功"),
        ("Thất bại", "Failed", "失败"),
        ("Lỗi", "Error", "错误"),
        ("Cảnh báo", "Warning", "警告"),
        ("Đang tải...", "Loading...", "正在加载..."),
        ("Đang tải…", "Loading…", "正在加载…"),
        ("Đang cài đặt...", "Installing...", "正在安装..."),
        ("Đang làm mới...", "Refreshing...", "正在刷新..."),
        ("Không có dữ liệu", "No Data", "暂无数据"),
        ("Không tìm thấy kết quả", "No Results Found", "未找到相关结果")
    ]

    private static let part3_systemDoctorAndCustomizations: [Triple] = [
        ("Bác Sĩ Hệ Thống", "System Doctor", "系统医生"),
        ("Bác Sĩ", "Doctor", "医生"),
        ("Bác Sĩ Hệ Thống • Khám lỗi VPN, Pairing & Chứng chỉ", "System Doctor • Diagnose VPN, Pairing & Certificates", "系统医生 • 诊断 VPN、配对文件与证书"),
        ("Khám bệnh toàn diện VPN, đường truyền 127.0.0.1, File Pairing, Anisette, Chứng chỉ & Chuẩn ID", "Comprehensive diagnostics for VPN, 127.0.0.1 tunnel, Pairing File, Anisette, Certificates & App IDs", "全面诊断 VPN、127.0.0.1 本地隧道、配对文件、Anisette、证书与 App ID 标准"),
        ("Mạng hiện tại: Wi-Fi (Kiểm tra trực tiếp không cần tắt 4G)", "Current Network: Wi-Fi (Direct check without disabling Cellular)", "当前网络：Wi-Fi（可直接检测，无需关闭蜂窝网络）"),
        ("NHẤP VÀO ĐÂY ĐỂ KHÁM BỆNH", "TAP HERE TO RUN DIAGNOSTICS", "点击此处开始系统诊断"),
        ("BÁC SĨ ĐANG KHÁM HỆ THỐNG...", "RUNNING SYSTEM DIAGNOSTICS...", "系统医生正在诊断中..."),
        ("KẾT QUẢ CHẨN ĐOÁN 6 HẠNG MỤC", "6-POINT DIAGNOSTIC RESULTS", "6 项核心诊断结果"),
        ("1. Kết nối LocalDevVPN", "1. LocalDevVPN Connection", "1. LocalDevVPN 连接状态"),
        ("2. Đường truyền ngầm & File Pairing", "2. Local Tunnel & Pairing File", "2. 本地隧道与配对文件"),
        ("3. Máy chủ Anisette (Đăng nhập / Làm mới)", "3. Anisette Server (Login / Refresh)", "3. Anisette 服务器（登录 / 刷新）"),
        ("4. Chứng chỉ gốc (Certificate)", "4. Root Signing Certificate", "4. 根签名证书 (Certificate)"),
        ("5. Đồng bộ Chứng chỉ các App đang cài", "5. Installed Apps Certificate Sync", "5. 已装应用证书同步状态"),
        ("6. Chuẩn Gộp ID Mở rộng (Tối ưu Làm mới)", "6. Unified Main Profile Standard (Refresh Optimization)", "6. 扩展组件合并单 ID 标准（刷新优化）"),
        ("PHÁC ĐỒ KHẮC PHỤC LỖI PHÁT HIỆN", "DETECTED ISSUES REMEDIATION PLAN", "异常问题修复方案"),
        ("Chờ khám", "Pending", "待检测"),
        ("Chưa kiểm tra", "Not checked", "尚未检测"),
        ("Bấm nút Khám bệnh phía trên để bắt đầu kiểm tra...", "Tap the Run Diagnostics button above to start checking...", "点击上方的诊断按钮开始全面检测..."),
        ("Đang khám...", "Checking...", "正在检测..."),
        ("Tốt • Ổn định", "Good • Stable", "良好 • 稳定"),
        ("Cần chú ý", "Attention", "需要注意"),
        ("Phát hiện lỗi", "Issue Detected", "检测到异常"),
        ("Đang quét giao diện mạng tun/utun của LocalDevVPN...", "Scanning LocalDevVPN tun/utun network interfaces...", "正在扫描 LocalDevVPN 的 tun/utun 网络接口..."),
        ("Chưa bật LocalDevVPN! Đã dừng kiểm tra.", "LocalDevVPN is not enabled! Diagnostics stopped.", "未开启 LocalDevVPN！诊断已停止。"),
        ("Đã bật LocalDevVPN (Đang dùng Wi-Fi)", "LocalDevVPN Enabled (Using Wi-Fi)", "已开启 LocalDevVPN（当前使用 Wi-Fi）"),
        ("Đã bật LocalDevVPN (Đang dùng 4G)", "LocalDevVPN Enabled (Using Cellular)", "已开启 LocalDevVPN（当前使用蜂窝网络）"),
        ("Chưa bật LocalDevVPN: Bạn hãy mở ứng dụng LocalDevVPN (hoặc StosVPN) lên và gạt nút Bật kết nối VPN, sau đó quay lại đây bấm Khám bệnh lại nhé!", "LocalDevVPN Not Enabled: Please open LocalDevVPN (or StosVPN) and turn on the VPN connection, then return here and run diagnostics again!", "未开启 LocalDevVPN：请打开 LocalDevVPN（或 StosVPN）应用并开启 VPN 连接开关，然后返回此处重新运行诊断！"),
        ("Tầng 1: Đang kiểm tra cấu trúc File Pairing...", "Layer 1: Checking Pairing File structure...", "第 1 层：正在检查配对文件结构..."),
        ("Thiếu File Pairing hoặc cấu trúc file bị hỏng (Cần cắm máy tính tạo lại)!", "Missing Pairing File or corrupted file structure (Regenerate via computer)!", "缺少配对文件或文件结构已损坏（需连接电脑重新生成）！"),
        ("Thiếu File Pairing: Hãy cắm iPhone/iPad vào máy tính, dùng idevicepair (hoặc jitterbugpair) để tạo lại file ghép nối rồi nạp lại vào ứng dụng.", "Missing Pairing File: Connect your iPhone/iPad to a computer, use idevicepair (or jitterbugpair) to generate a new pairing file, and import it into the app.", "缺少配对文件：请将 iPhone/iPad 连接至电脑，使用 idevice_pair（或 jitterbugpair）重新生成配对文件并导入应用。"),
        ("Không có Wi-Fi: Đang gọi Phím tắt TẮT 4G để kiểm tra đường truyền 127.0.0.1...", "No Wi-Fi: Running Turn Off Cellular shortcut to test 127.0.0.1 tunnel...", "无 Wi-Fi：正在调用“关闭蜂窝网络”快捷指令以测试 127.0.0.1 本地隧道..."),
        ("Tầng 2: Đang ping đường truyền ngầm lockdownd (Minimuxer)...", "Layer 2: Pinging lockdownd local tunnel (Minimuxer)...", "第 2 层：正在测试 lockdownd 本地隧道连通性 (Minimuxer)..."),
        ("Ghép nối & Đường truyền ngầm: Hoạt động hoàn hảo!", "Pairing & Local Tunnel: Working perfectly!", "配对与本地隧道：运行完美！"),
        ("Lỗi File Pairing hoặc Thiết bị đã ghép nối trên iPhone có vấn đề hoặc Kẹt đường truyền ngầm của iOS!", "Pairing File error, trusted device issue on iPhone, or stuck iOS local tunnel!", "配对文件错误、iPhone 信任设备异常或 iOS 本地隧道卡死！"),
        ("Kẹt đường truyền ngầm / Lỗi ghép nối: Hãy Khởi động lại (Restart) iPhone/iPad rồi thử lại. Nếu vẫn báo lỗi này, hãy cắm máy tính để thiết lập lại Thiết bị đã ghép nối (Trust) và tạo lại Pairing File mới!", "Stuck Tunnel / Pairing Issue: Please restart your iPhone/iPad and try again. If the error persists, connect to a computer to re-trust the device and generate a new Pairing File!", "本地隧道卡死 / 配对错误：请先重启 iPhone/iPad 后重试。若仍然报错，请连接电脑重新信任设备并生成新的配对文件！"),
        ("Đang gọi Phím tắt BẬT LẠI 4G để kiểm tra Máy chủ Anisette...", "Running Turn On Cellular shortcut to test Anisette Server...", "正在调用“开启蜂窝网络”快捷指令以检测 Anisette 服务器..."),
        ("Đang kiểm tra gói dữ liệu bảo mật từ Máy chủ Anisette...", "Checking security headers from Anisette Server...", "正在校验 Anisette 服务器返回的安全请求头..."),
        ("Máy chủ Anisette đang lỗi dữ liệu (Không trả về định dạng JSON hợp lệ).", "Anisette Server data error (Invalid JSON response).", "Anisette 服务器数据异常（未返回有效的 JSON 格式）。"),
        ("Máy chủ Anisette đang lỗi dữ liệu (Dù máy chủ vẫn mở nhưng thiếu mã X-Apple-I-MD / X-Apple-I-MD-M, không thể dùng để Refresh). Vui lòng vào Cài đặt -> Máy chủ Anisette đổi máy chủ khác!", "Anisette Server data error (Server is online but missing X-Apple-I-MD / X-Apple-I-MD-M headers required for Refresh). Please go to Settings -> Anisette Server to switch servers!", "Anisette 服务器数据异常（服务器在线但缺少 X-Apple-I-MD / X-Apple-I-MD-M 验证头，无法用于刷新）。请前往“设置 -> Anisette 服务器”切换其他节点！"),
        ("Lỗi Máy chủ Anisette: Máy chủ hiện tại không trả về đủ mã bảo mật (X-Apple-I-MD / machineID) để Làm mới App. Vui lòng vào tab Cài đặt -> Máy chủ Anisette để đổi sang máy chủ khác!", "Anisette Server Error: The current server did not return required security headers (X-Apple-I-MD / machineID) for App Refresh. Please go to Settings -> Anisette Server and choose another server!", "Anisette 服务器错误：当前服务器未返回刷新应用所需的完整安全头（X-Apple-I-MD / machineID）。请前往“设置 -> Anisette 服务器”更换其他服务器！"),
        ("Đang kiểm tra Chứng chỉ phát triển và Tài khoản Apple ID...", "Checking Developer Certificate and Apple ID Account...", "正在检查开发者证书与 Apple ID 账户状态..."),
        ("Chứng chỉ lỗi hoặc chưa đăng nhập tài khoản Apple ID!", "Certificate error or Apple ID account not signed in!", "证书异常或尚未登录 Apple ID 账户！"),
        ("Lỗi Chứng chỉ gốc: Chưa có chứng chỉ hợp lệ hoặc bạn chưa đăng nhập Apple ID. Hãy vào tab Cài đặt -> Tài khoản để đăng nhập lại và làm mới ứng dụng.", "Root Certificate Error: No valid certificate found or you are not signed in to an Apple ID. Go to Settings -> Account to sign in again and refresh your apps.", "根证书错误：未找到有效证书或您尚未登录 Apple ID。请前往“设置 -> 账户”重新登录并刷新应用。"),
        ("Đang quét và đối chiếu chứng chỉ của toàn bộ ứng dụng đã cài...", "Scanning and verifying certificates of all installed apps...", "正在扫描并比对所有已安装应用的证书..."),
        ("Không thể đối chiếu do chưa có Chứng chỉ gốc ở Bước 4.", "Cannot verify because no Root Certificate was found in Step 4.", "因第 4 步未找到有效根证书，无法进行比对。"),
        ("Đang kiểm tra cấu trúc ID và Phần mở rộng (App Extensions) của các ứng dụng...", "Checking App ID structure and App Extensions of installed apps...", "正在检查已安装应用的 App ID 结构与应用扩展 (App Extensions)..."),
        ("Hệ thống đang dùng chuẩn gộp 1 ID chính mới nhất (Tối ưu làm mới & Tiết kiệm App ID).", "System is using the latest unified 1-Main-ID standard (Optimized refresh & App ID saving).", "系统正在使用最新的单主 ID 合并标准（优化刷新速度并节省 App ID 配额）。"),
        ("Chuẩn ID mới: Tất cả ứng dụng đều dùng 1 ID chính duy nhất (Giữ mở rộng ăn theo, làm mới siêu ổn định).", "New ID Standard: All apps use a single Main ID (Extensions attached to main profile, ultra-stable refresh).", "新 ID 标准：所有应用均使用唯一主 ID（扩展组件共享主描述文件，刷新极其稳定）。"),

        ("Tùy Chỉnh Người Dùng", "User Customizations", "用户自定义"),
        ("Thiết lập chuyên sâu quy trình cài đặt, xác minh và làm mới ứng dụng", "Advanced configuration for app installation, verification, and refresh workflows", "深度配置应用安装、校验与刷新工作流程"),
        ("DỮ LIỆU ĐỊNH DANH ANISETTE", "ANISETTE IDENTITY DATA", "ANISETTE 身份数据"),
        ("Anisette trực tiếp trên thiết bị", "On-Device Anisette", "本地设备生成 Anisette"),
        ("Chạy trình giả lập định danh ngay trên máy thay vì dùng máy chủ từ xa", "Run identity provisioning directly on-device instead of using a remote server", "直接在设备本地运行身份签名生成，而不使用远程服务器"),
        ("Cấu hình máy khách Anisette", "Anisette Client Configuration", "Anisette 客户端配置"),
        ("Xem và quản lý thông tin định danh thiết bị cùng dữ liệu cấp phép Anisette", "View and manage device identity info and Anisette provisioning data", "查看并管理设备身份信息及 Anisette 授权数据"),
        ("Đặt lại dữ liệu adi.pb", "Reset adi.pb Data", "重置 adi.pb 数据"),
        ("Xoá dữ liệu cấp phép Anisette cục bộ khỏi Chuỗi khóa bảo mật", "Remove local Anisette provisioning data from Keychain", "从钥匙串中清除本地 Anisette 授权数据"),
        ("CÀI ĐẶT CHUNG", "GENERAL SETTINGS", "通用设置"),
        ("Tùy chỉnh tệp cấu hình Info.plist", "Customize Info.plist", "自定义 Info.plist 配置文件"),
        ("Tùy chỉnh Mã định danh ứng dụng (ID)", "Customize App Bundle ID", "自定义应用包标识符 (Bundle ID)"),
        ("Tùy chỉnh Tiện ích mở rộng", "Customize App Extensions", "自定义应用扩展组件"),
        ("Chế độ nhập tệp mặc định", "Default App Import Mode", "默认导入模式"),
        ("Xác nhận trước khi cài đặt ứng dụng", "Confirm Before Installing Apps", "安装应用前确认"),
        ("Hiển thị hộp thoại xác nhận trước khi cài đặt hoặc nhập tệp ứng dụng", "Show a confirmation dialog before installing or importing app files", "在安装或导入应用文件前显示确认对话框"),
        ("Xoá tùy chỉnh khi gỡ cài đặt", "Clear Customizations on Uninstall", "卸载时清除自定义配置"),
        ("Đặt lại hồ sơ cấp phép, chứng chỉ tùy chỉnh và dữ liệu phụ khi xoá ứng dụng", "Reset provisioning profiles, custom certificates, and auxiliary data when uninstalling apps", "删除应用时重置描述文件、自定义证书和附加数据"),
        ("Tự động mở ứng dụng sau khi cài xong", "Auto-Launch App After Install", "安装完成后自动打开应用"),
        ("Tự động khởi chạy ứng dụng ngay sau khi quá trình cài đặt hoàn tất", "Automatically launch the app as soon as installation completes", "在安装过程完成后立即自动启动该应用"),
        ("Tự động sửa định danh Nhóm ứng dụng", "Auto-Fix App Group IDs", "自动修复应用组标识符 (App Group)"),
        ("Bắt buộc đối với tài khoản nhà phát triển miễn phí", "Required for free developer accounts", "免费开发者账户必须开启"),
        ("Tự động sửa lỗi lệch chữ hoa/thường trong Nhóm ứng dụng", "Automatically fix case sensitivity mismatches in App Group IDs", "自动修复应用组 ID 中的大小写不匹配问题"),
        ("Tùy chỉnh Biểu tượng ứng dụng", "Customize App Icon", "自定义应用图标"),
        ("Hỏi chọn biểu tượng thay thế trước khi cài đặt", "Prompt to choose an alternate icon before installation", "安装前询问是否选择替换图标"),
        ("XÁC MINH ỨNG DỤNG", "APP VERIFICATION", "应用校验"),
        ("Tắt tất cả bước xác minh", "Disable All Verifications", "关闭所有校验步骤"),
        ("Kiểm tra Mã định danh gói (ID ứng dụng)", "Verify Bundle Identifier (App ID)", "检查应用包标识符 (Bundle ID)"),
        ("Kiểm tra phiên bản hệ điều hành iOS", "Verify iOS Version Compatibility", "检查 iOS 系统版本兼容性"),
        ("Kiểm tra phiên bản ứng dụng", "Verify App Version", "检查应用版本"),
        ("Kiểm tra quyền truy cập ứng dụng", "Verify App Permissions", "检查应用权限请求"),
        ("LÀM MỚI QUA MẠNG DI ĐỘNG (4G/5G)", "CELLULAR REFRESH (4G/5G)", "通过蜂窝移动网络刷新 (4G/5G)"),
        ("Làm mới qua mạng di động (4G/5G)", "Refresh Over Cellular (4G/5G)", "通过蜂窝移动网络刷新 (4G/5G)"),
        ("Tự động bật/tắt dữ liệu di động qua ứng dụng Phím tắt trong quá trình gia hạn", "Automatically toggle cellular data via Shortcuts during app refresh", "在续期刷新过程中通过“快捷指令”自动开关蜂窝移动数据"),
        ("2 phím tắt cần thiết để làm mới ứng dụng qua 4G:", "2 shortcuts required for refreshing apps over Cellular:", "通过 4G/5G 刷新应用所需的 2 个快捷指令："),
        ("Bật 4G", "Turn On Cellular", "开启蜂窝网络"),
        ("Tắt 4G", "Turn Off Cellular", "关闭蜂窝网络"),
        ("Tên phím tắt Bật mạng di động", "Turn On Cellular Shortcut Name", "开启移动数据快捷指令名称"),
        ("Nhập tên chính xác của phím tắt Bật 4G trong ứng dụng Phím tắt (mặc định: TurnOnData)", "Enter the exact name of the Turn On Cellular shortcut in the Shortcuts app (default: TurnOnData)", "输入“快捷指令”中开启移动数据的准确名称（默认：TurnOnData）"),
        ("Tên phím tắt Tắt mạng di động", "Turn Off Cellular Shortcut Name", "关闭移动数据快捷指令名称"),
        ("Nhập tên chính xác của phím tắt Tắt 4G trong ứng dụng Phím tắt (mặc định: TurnOffData)", "Enter the exact name of the Turn Off Cellular shortcut in the Shortcuts app (default: TurnOffData)", "输入“快捷指令”中关闭移动数据的准确名称（默认：TurnOffData）"),
        ("NHÂN KẾT NỐI MINIMUXER", "MINIMUXER GATEWAY BACKEND", "MINIMUXER 连接内核"),
        ("Cổ điển (Legacy)", "Legacy", "传统模式 (Legacy)"),
        ("Hiện đại (Modern)", "Modern", "现代模式 (Modern)"),
        ("Tiêu chuẩn", "Standard", "标准"),
        ("Nguyên bản (Native)", "Native", "原生 (Native)"),
        ("Nhân Rust", "Rust Backend", "Rust 内核"),
        ("Nhân C", "C Backend", "C 内核"),
        ("Nhân Swift", "Swift Backend", "Swift 内核"),
        ("Giao thức idevice", "idevice Protocol", "idevice 协议"),
        ("Giao thức usbmuxd", "usbmuxd Protocol", "usbmuxd 协议"),
        ("Hỏi người dùng", "Prompt User", "询问用户"),
        ("Dùng hồ sơ chính", "Use Main Profile", "使用主描述文件"),
        ("Luôn hỏi", "Always Ask", "总是询问"),
        ("Giữ nguyên", "Keep", "保留"),
        ("Giữ tất cả", "Keep All", "全部保留"),
        ("Giữ tiện ích", "Keep Extensions", "保留扩展组件"),
        ("Xoá bỏ", "Remove", "移除"),
        ("Xoá tất cả", "Clear All", "全部清除"),
        ("Xoá tiện ích", "Remove Extensions", "移除扩展组件"),
        ("Đăng ký hồ sơ mới", "Register New", "注册新描述文件"),
        ("Tạo hồ sơ riêng", "Create Separate Profiles", "创建独立描述文件"),
        ("Tự động", "Automatic", "自动"),
        ("Không dùng", "None", "不使用"),
        ("Tắt", "Off", "关闭"),
        ("Đã tắt", "Disabled", "已禁用"),
        ("Đã bật", "Enabled", "已启用"),
        ("Tệp (Files)", "Files", "文件 (Files)"),
        ("Tệp tin", "File", "文件"),
        ("Ứng dụng Tệp", "Files App", "“文件”应用"),
        ("Liên kết URL", "URL", "URL 链接"),
        ("Liên kết mạng", "Web URL", "网络链接"),
        ("Liên kết", "Link", "链接"),
        ("Cần Khởi Động Lại", "Restart Required", "需要重启应用"),
        ("Khởi động lại ngay", "Restart Now", "立即重启"),
        ("Việc thay đổi cấu hình Anisette sẽ làm mất hiệu lực dữ liệu Anisette hiện tại và tài khoản của bạn sẽ được đăng xuất.\n\nThao tác này yêu cầu khởi động lại ứng dụng, bạn có muốn tiếp tục không?", "Changing the Anisette configuration will invalidate your current Anisette data and sign out your account.\n\nThis action requires restarting the app. Do you want to continue?", "更改 Anisette 配置将使当前的 Anisette 数据失效，并退出您的账户登录。\n\n此操作需要重启应用，是否继续？"),
        ("Thay đổi nhân kết nối Minimuxer yêu cầu khởi động lại SideStore. Nếu nhấn Huỷ, thay đổi sẽ không được lưu.", "Changing the Minimuxer backend requires restarting SideStore. If you tap Cancel, the change will not be saved.", "更改 Minimuxer 连接内核需要重启 SideStore。如果点击取消，更改将不会被保存。"),
        ("Thao tác này sẽ đăng xuất ID Apple của bạn khỏi SideStore và xoá dữ liệu adi.pb đã cấp phép khỏi Chuỗi khóa bảo mật. Chứng chỉ ký hiện tại của bạn vẫn sẽ được giữ nguyên.", "This will sign out your Apple ID from SideStore and remove provisioned adi.pb data from Keychain. Your current signing certificate will be preserved.", "此操作将从 SideStore 退出您的 Apple ID，并从钥匙串中移除已授权的 adi.pb 数据。您当前的签名证书仍将保留。"),
        ("Đặt lại & Đăng xuất", "Reset & Sign Out", "重置并退出登录"),
        ("Đã đăng xuất ID Apple. Bây giờ bạn có thể đăng nhập lại với dữ liệu cấp phép mới.", "Signed out of Apple ID. You can now sign in again with new provisioning data.", "已退出 Apple ID。现在您可以使用新的授权数据重新登录。"),
        ("Đã đăng xuất ID Apple. Đã đặt lại adi.pb và cấu hình tiêu đề về mặc định.", "Signed out of Apple ID. Reset adi.pb and restored header configuration to default.", "已退出 Apple ID。已重置 adi.pb 并将请求头配置恢复为默认值。"),
        ("Đã xoá dữ liệu adi.pb!", "Cleared adi.pb data!", "已清除 adi.pb 数据！")
    ]

    private static let part4_refreshSideJITNewsAndPipeline: [Triple] = [
        ("Lịch Sử Làm Mới", "Refresh History", "刷新历史记录"),
        ("Theo dõi chi tiết các lần tự động gia hạn & làm mới ứng dụng", "Track detailed auto-renewal & app refresh history", "详细追踪自动续期与应用刷新记录"),
        ("Chưa Có Lịch Sử Làm Mới", "No Refresh History Yet", "暂无刷新历史记录"),
        ("Lịch sử làm mới hiện đang trống.\nKhi bạn sử dụng SideStore, hệ thống sẽ tự động ghi lại chi tiết các lần gia hạn ứng dụng tại đây.", "Refresh history is currently empty.\nAs you use SideStore, the system will automatically record app renewal details here.", "刷新记录目前为空。\n当您使用 SideStore 时，系统会自动在此处记录每次应用续期的详细信息。"),
        ("Xoá toàn bộ lịch sử?", "Clear All History?", "清空所有记录？"),
        ("Đã xoá toàn bộ lịch sử làm mới", "Cleared all refresh history", "已清空所有刷新记录"),
        ("Tất cả ứng dụng đã được gia hạn thành công.", "All apps were refreshed successfully.", "所有应用均已成功续期刷新。"),
        ("Đã xảy ra lỗi không xác định trong quá trình làm mới.", "An unknown error occurred during the refresh process.", "刷新过程中发生了未知错误。"),
        ("Đang dò tìm Bonjour…", "Discovering Bonjour…", "正在通过 Bonjour 搜索…"),
        ("Đang kiểm tra kết nối…", "Checking connection…", "正在检查连接…"),
        ("Không thể kết nối", "Unable to Connect", "无法连接"),
        ("Kích hoạt biên dịch JIT tốc độ cao cho ứng dụng trên iOS 17+", "Enable high-speed JIT compilation for apps on iOS 17+", "为 iOS 17+ 上的应用开启高速 JIT 即时编译"),
        ("KÍCH HOẠT DỊCH VỤ", "SERVICE ACTIVATION", "服务激活"),
        ("Bật máy chủ SideJITServer", "Enable SideJITServer", "启用 SideJITServer 服务器"),
        ("Bắt buộc để kích hoạt JIT trên iOS 17 trở lên", "Required to enable JIT on iOS 17 and later", "在 iOS 17 及更高版本上启用 JIT 所必需"),
        ("TRẠNG THÁI KẾT NỐI", "CONNECTION STATUS", "连接状态"),
        ("Trạng thái", "Status", "状态"),
        ("Địa chỉ phân giải", "Resolved Address", "解析地址"),
        ("Đang phân giải…", "Resolving…", "正在解析…"),
        ("Sao chép địa chỉ", "Copy Address", "复制地址"),
        ("Chế độ phân giải", "Resolution Mode", "解析模式"),
        ("Tự động (Bonjour mDNS)", "Automatic (Bonjour mDNS)", "自动 (Bonjour mDNS)"),
        ("Thủ công (Tùy chỉnh)", "Manual (Custom)", "手动（自定义）"),
        ("ĐỊA CHỈ MÁY CHỦ", "SERVER ADDRESS", "服务器地址"),
        ("Để trống ô này nếu bạn muốn tự động tìm kiếm máy chủ SideJITServer trong mạng nội bộ thông qua giao thức Bonjour.", "Leave this field blank to automatically discover SideJITServer on your local network via Bonjour.", "留空此项可通过 Bonjour 协议在局域网内自动发现 SideJITServer 服务器。"),
        ("CHẨN ĐÁN & CÔNG CỤ", "DIAGNOSTICS & TOOLS", "诊断与工具"),
        ("CHẨN ĐOÁN & CÔNG CỤ", "DIAGNOSTICS & TOOLS", "诊断与工具"),
        ("Kiểm tra kết nối (Ping)", "Test Connection (Ping)", "测试连接 (Ping)"),
        ("Làm mới bộ nhớ đệm thiết bị (/re/)", "Refresh Device Cache (/re/)", "刷新设备缓存 (/re/)"),
        ("Kiểm tra thông tin phiên bản (/ver/)", "Check Version Info (/ver/)", "检查版本信息 (/ver/)"),
        ("PHẢN HỒI MỚI NHẤT TỪ MÁY CHỦ", "LATEST SERVER RESPONSE", "服务器最新响应"),
        ("Sao chép phản hồi", "Copy Response", "复制响应内容"),
        ("Đã sao chép vào bộ nhớ tạm!", "Copied to clipboard!", "已复制到剪贴板！"),
        ("URL không hợp lệ", "Invalid URL", "无效的 URL"),
        ("<dữ liệu nhị phân>", "<binary data>", "<二进制数据>"),
        ("THÔNG TIN GIỚI THIỆU", "ABOUT", "关于说明"),
        ("Cơ chế hoạt động của SideJITServer", "How SideJITServer Works", "SideJITServer 工作原理"),
        ("SideJITServer giúp gắn dịch vụ debugserver của Apple từ máy tính vào các ứng dụng đang chạy trên iOS 17+ thông qua mạng Wi-Fi nội bộ hoặc cáp USB.", "SideJITServer attaches Apple's debugserver from your computer to running apps on iOS 17+ over local Wi-Fi or USB.", "SideJITServer 可通过局域网 Wi-Fi 或 USB 数据线，将电脑上的 Apple debugserver 附加到 iOS 17+ 正在运行的应用上。"),
        ("Khi SideStore yêu cầu bật JIT, SideJITServer sẽ gửi tín hiệu gỡ lỗi và kích hoạt thực thi Just-In-Time (JIT) ngay lập tức.", "When SideStore requests JIT, SideJITServer sends a debug signal and enables Just-In-Time (JIT) execution immediately.", "当 SideStore 请求开启 JIT 时，SideJITServer 会立即发送调试信号并激活即时编译 (JIT) 执行权限。"),

        ("Chạm để phát video hướng dẫn", "Tap to play video guide", "点击播放视频教程"),
        ("HƯỚNG DẪN VIDEO", "VIDEO GUIDE", "视频教程"),
        ("Xem video hướng dẫn chi tiết bên dưới để thực hiện từng bước trực quan và chính xác nhất.", "Watch the detailed video guide below to follow each step visually and accurately.", "观看下方的详细视频教程，直观准确地按步骤完成操作。"),
        ("Tin tức & Sửa lỗi", "News & Troubleshooting", "动态与故障排除"),
        ("Cẩm nang khắc phục sự cố do cộng đồng mạng chia sẻ", "Community-shared troubleshooting handbook & guides", "社区分享的故障排查手册与实用教程"),
        ("TỔNG HỢP CÁC DANH MỤC", "ALL CATEGORIES", "所有分类汇总"),
        ("Mới nhất ▲", "Newest ▲", "最新 ▲"),
        ("Nhấn để xem chi tiết hướng dẫn đầy đủ và hình ảnh minh họa...", "Tap to view full step-by-step instructions and illustrations...", "点击查看完整步骤说明与图文演示..."),
        ("MỚI NHẤT", "NEWEST", "最新"),
        ("Không thể tải hình ảnh minh họa", "Unable to load illustration image", "无法加载演示图片"),
        ("Thử tải lại ảnh", "Retry Loading Image", "重新加载图片"),
        ("Chờ tải xong bạn chọn Lưu Vào Tệp để lưu file", "Wait for download to finish, then select Save to Files to save", "等待下载完成后，请选择“存储到文件”保存文件"),
        ("Lưu Vào Tệp", "Save to Files", "存储到“文件”"),
        ("Nhấn Vào Đây Để Tải Về", "Tap Here to Download", "点击此处下载"),
        ("Đang Tải Về", "Downloading...", "正在下载..."),
        ("Mọi cách khắc phục không đảm bảo thành công 100%, bạn cần kiên nhẫn và thực hiện lại nhiều lần.", "Troubleshooting methods are not 100% guaranteed; please be patient and try multiple times if needed.", "所有排错方案均无法保证 100% 一次成功，请保持耐心并多次尝试。"),
        ("HƯỚNG DẪN & KHẮC PHỤC SỰ CỐ", "TROUBLESHOOTING & GUIDE", "使用教程与故障排除"),
        ("Nội dung hướng dẫn đang được cập nhật.", "Guide content is currently being updated.", "教程内容正在更新中。"),
        ("Dữ liệu hướng dẫn được đồng bộ trực tiếp từ hệ thống máy chủ\nKéo xuống để cập nhật các hướng dẫn mới nhất", "Guide data is synced directly from the server\nPull down to refresh the latest guides", "教程数据直接与服务器实时同步\n下拉即可刷新获取最新教程"),
        ("Tải Lại Hướng Dẫn", "Reload Guides", "重新加载教程"),
        ("Đang tải danh sách hướng dẫn...", "Loading guides list...", "正在加载教程列表..."),
        ("Vui lòng chờ trong giây lát khi hệ thống đồng bộ nội dung mới nhất.", "Please wait a moment while the system syncs the latest content.", "系统正在同步最新内容，请稍候。"),
        ("Đường dẫn cấu hình hướng dẫn không hợp lệ.", "Invalid guide configuration URL.", "教程配置链接无效。"),
        ("Hiện chưa có bài viết hướng dẫn nào trong tệp cấu hình.", "There are currently no guide articles in the configuration file.", "配置文件中目前暂无教程文章。"),
        ("Không thể kết nối tới máy chủ GitHub. Vui lòng kiểm tra kết nối mạng và thử lại.", "Unable to connect to GitHub server. Please check your network connection and try again.", "无法连接到 GitHub 服务器，请检查网络连接后重试。"),
        ("Chưa tải được dữ liệu", "Failed to Load Data", "未能加载数据"),
        ("Tổng quan & Tính năng", "Overview & Features", "概览与功能"),
        ("Tự động làm mới ứng dụng qua 4G/5G & Hướng dẫn Phím tắt", "Auto-refresh apps over 4G/5G & Shortcuts Guide", "通过 4G/5G 自动刷新应用与快捷指令指南"),
        ("PHÍM TẮT & LÀM MỚI 4G", "SHORTCUTS & 4G REFRESH", "快捷指令与 4G 刷新"),
        ("Bật 'Cellular Refresh' và thêm các phím tắt để tự động gia hạn ứng dụng trực tiếp qua mạng 4G/5G.", "Enable 'Cellular Refresh' and add shortcuts to automatically refresh apps directly over 4G/5G.", "启用“蜂窝网络刷新”并添加快捷指令，即可直接通过 4G/5G 网络自动续期应用。"),
        ("Cellular Refresh (Refresh Qua 4G)", "Cellular Refresh (Refresh over 4G)", "Cellular Refresh（通过 4G/5G 刷新）"),
        ("Đã bật mặc định", "Enabled by default", "已默认开启"),
        ("Chưa bật", "Disabled", "未开启"),
        ("Phím tắt Tắt 4G", "Turn Off 4G Shortcut", "关闭蜂窝网络快捷指令"),
        ("Phím tắt Bật 4G", "Turn On 4G Shortcut", "开启蜂窝网络快捷指令"),
        ("Tự động làm mới App (6:00 sáng)", "Auto Refresh Apps (6:00 AM)", "自动刷新应用（早上 6:00）"),
        ("Tự động làm mới App (15:00 chiều)", "Auto Refresh Apps (3:00 PM)", "自动刷新应用（下午 15:00）"),
        ("HƯỚNG DẪN TỰ ĐỘNG HÓA", "AUTOMATION GUIDE", "自动化设置指南"),
        ("BƯỚC 1", "STEP 1", "第 1 步"),
        ("Mở Phím Tắt mục Auto Refresh 4G (Auto Refresh 4G 2) và nhấn vào dấu xổ xuống:", "Open the Shortcuts app, find Auto Refresh 4G (Auto Refresh 4G 2), and tap the dropdown arrow:", "打开“快捷指令”应用，找到 Auto Refresh 4G (Auto Refresh 4G 2) 并点击展开箭头："),
        ("BƯỚC 2", "STEP 2", "第 2 步"),
        ("Bật nút Tự động hóa:", "Turn on the Automation toggle:", "打开自动化开关："),
        ("Đang tải ảnh...", "Loading image...", "正在加载图片..."),
        ("Không tải được ảnh. Vui lòng kiểm tra mạng.", "Failed to load image. Please check your network connection.", "图片加载失败，请检查网络连接。"),
        ("HƯỚNG DẪN VIDEO PHÍM TẮT", "SHORTCUT VIDEO GUIDE", "快捷指令视频教程"),
        ("Nếu phím tắt tải về không tương thích với phiên bản iOS trên máy của bạn, bạn có thể xem video bên dưới để tự tạo phím tắt.", "If the downloaded shortcut is incompatible with your iOS version, watch the video below to create it yourself.", "如果下载的快捷指令与您的 iOS 版本不兼容，您可以观看下方视频手动创建快捷指令。"),

        ("Chọn Định Danh (App ID)", "Select App ID", "选择应用标识符 (App ID)"),
        ("Tự động gộp mọi tiện ích mở rộng vào 1 ID chính duy nhất", "Automatically merge all app extensions into a single main App ID", "自动将所有应用扩展组件合并到唯一的主 App ID 中"),
        ("Dùng ID gốc của IPA", "Use Original IPA Bundle ID", "使用 IPA 原始 Bundle ID"),
        ("Dùng lại ID cũ", "Reuse Existing App ID", "复用已有的旧 App ID"),
        ("Hiện không có ID cũ nào rảnh rỗi ngoài các ứng dụng đang hoạt động.", "No unused App IDs are currently available outside of active apps.", "除当前激活的应用外，暂无空闲可用的旧 App ID。"),
        ("Cài đè lên App", "Overwrite Existing App", "覆盖已安装的应用"),
        ("Chưa có ứng dụng nào trên máy có thể cài đè.", "No installed apps available to overwrite.", "设备上暂无可覆盖安装的应用。"),
        ("Cài đè", "Overwrite", "覆盖安装"),
        ("Tự nhập Bundle ID tùy chỉnh khác", "Enter Custom Bundle ID", "手动输入其他自定义 Bundle ID"),
        ("Bắt đầu Cài Đặt", "Start Installation", "开始安装"),
        ("Hủy cài đặt", "Cancel Installation", "取消安装"),
        ("Tiện Ích Mở Rộng (Extensions)", "App Extensions", "应用扩展组件 (Extensions)"),
        ("Chọn phương thức xử lý App ID cho các tiện ích đi kèm", "Choose how to handle App IDs for bundled app extensions", "选择随附扩展组件的 App ID 处理方式"),
        ("Giữ tất cả 1 cách thông minh", "Smart Keep All", "智能保留全部"),
        ("Giữ nguyên tất cả tiện ích chỉ dùng 1 App ID", "Keep all extensions using only 1 main App ID", "保留全部扩展组件且仅占用 1 个主 App ID"),
        ("Giữ tất cả và tạo App ID riêng", "Keep All with Separate App IDs", "保留全部并创建独立 App ID"),
        ("Đăng ký từng App ID riêng cho mỗi tiện ích (Tốn nhiều ID)", "Register a separate App ID for each extension (Uses more IDs)", "为每个扩展单独注册 App ID（消耗更多 ID 配额）"),
        ("Tùy chọn từng tiện ích...", "Choose Extensions Manually...", "手动选择各个扩展组件..."),
        ("Chọn các tiện ích muốn giữ hoặc gỡ bỏ", "Select which extensions to keep or remove", "勾选要保留或移除的扩展组件"),
        ("Gỡ bỏ tất cả tiện ích", "Remove All Extensions", "移除所有扩展组件"),
        ("Chỉ cài ứng dụng chính, chỉ dùng 1 App ID", "Install main app only, using 1 App ID", "仅安装主应用，仅使用 1 个 App ID"),
        ("Không Khớp Bundle ID", "Bundle ID Mismatch", "Bundle ID 不匹配"),
        ("PipelineHandler: Không thể kiểm tra quyền vì màn hình hiển thị không khả dụng", "PipelineHandler: Cannot review permissions because presenter is unavailable", "PipelineHandler：由于演示视图不可用，无法检查权限"),
        ("Không thể mở danh sách tiện ích mở rộng.", "Could not open the app extensions list.", "无法打开应用扩展组件列表。"),
        ("Phiên Bản iOS Không Hỗ Trợ", "Unsupported iOS Version", "不支持的 iOS 版本"),
        ("Bạn có muốn tải xuống phiên bản cuối cùng tương thích với thiết bị này không?", "Would you like to download the last compatible version for this device?", "您想下载兼容此设备的最后一个历史版本吗？"),
        ("Hoàn Tất Làm Mới", "Finish Refreshing", "完成刷新"),
        ("Để hoàn tất quá trình làm mới, SideStore cần được chuyển xuống chạy nền. Bạn có thể tự thoát ra Màn hình chính hoặc bấm \"Tiếp tục\" bên dưới, sau đó mở lại SideStore.", "To complete the refresh process, SideStore needs to enter the background. You can swipe to the Home Screen yourself or tap \"Continue\" below, then reopen SideStore.", "为完成刷新流程，SideStore 需要切换至后台运行。您可以手动返回主屏幕或点击下方的“继续”，随后重新打开 SideStore。"),
        ("Mã định danh nhóm nhà phát triển (Team ID) đang trống.", "Developer Team ID is empty.", "开发者团队标识符 (Team ID) 为空。"),
        ("Sai Lệch App Group", "App Group Mismatch", "应用组 (App Group) 不匹配"),
        ("Sửa & Tiếp tục", "Fix & Continue", "修复并继续"),
        ("Giữ nguyên gốc", "Keep Original", "保持原样"),
        ("Tùy Chỉnh Biểu Tượng", "Customize App Icon", "自定义应用图标"),
        ("Chọn từ Thư viện ảnh", "Choose from Photos", "从相册中选择"),
        ("Tải lên Biểu tượng Tùy chỉnh", "Upload Custom Icon", "上传自定义图标"),
        ("Giữ biểu tượng gốc", "Keep Original Icon", "保留原始图标"),
        ("Chọn Hồ Sơ Cấu Hình", "Select Provisioning Profile", "选择配置描述文件"),
        ("Mặc định (Hồ sơ nhóm tự động)", "Default (Automatic Team Profile)", "默认（自动团队描述文件）"),
        ("Sẵn sàng", "Ready", "就绪"),
        ("Thiếu khóa", "Missing Key", "缺少私钥")
    ]

    private static let part5_installedAppsAndBrowse: [Triple] = [
        ("Quản lý, cài đặt tệp .ipa & gia hạn ứng dụng dễ dàng", "Easily manage, install .ipa files & refresh your apps", "轻松管理、安装 .ipa 文件并为您的应用续期"),
        ("Chuyển qua LiveContainer", "Switch to LiveContainer", "转换至 LiveContainer"),
        ("Không tìm thấy LiveContainer", "LiveContainer Not Found", "未找到 LiveContainer"),
        ("Bản cài đặt này chưa được gộp hoặc chưa cài đặt LiveContainer.", "This installation is not merged with LiveContainer or LiveContainer is not installed.", "当前版本未集成 LiveContainer 或尚未安装 LiveContainer。"),
        ("Hết hạn sau", "Expires in", "剩余时间"),
        ("Đã thu hồi", "Revoked", "已吊销"),
        ("Xem danh sách App ID", "View App IDs", "查看 App ID 列表"),
        ("Đang làm mới", "Refreshing", "正在刷新"),
        ("Không có mô tả chi tiết cho bản cập nhật này.", "No detailed description available for this update.", "本次更新暂无详细说明。"),
        ("Không thể làm mới 1 ứng dụng.", "Failed to refresh 1 app.", "1 个应用刷新失败。"),
        ("Không thể kiểm tra cập nhật", "Could Not Check for Updates", "无法检查更新"),
        ("Cài đặt tệp IPA", "Install IPA File", "安装 IPA 文件"),
        ("Xuất bản sao lưu ứng dụng", "Export App Backup", "导出应用备份"),
        ("Tải lên biểu tượng ứng dụng tùy chỉnh", "Upload Custom App Icon", "上传自定义应用图标"),
        ("Ứng dụng không hoạt động là gì?", "What Are Inactive Apps?", "什么是未激活应用？"),
        ("Tài khoản ID Apple miễn phí chỉ được phép kích hoạt tối đa 3 ứng dụng và tiện ích mở rộng (App Extensions) cùng lúc. Các ứng dụng không hoạt động sẽ không tính vào giới hạn này, nhưng bạn cần kích hoạt lại chúng khi muốn mở.", "Free Apple Developer accounts are limited to 3 active apps and app extensions at a time. Inactive apps don't count towards this limit, but you must reactivate them before opening.", "免费 Apple ID 账户同时最多只能激活 3 个应用及应用扩展 (App Extensions)。未激活的应用不计入此限制，但在打开前需要重新激活。"),
        ("Tài khoản ID Apple miễn phí chỉ được phép kích hoạt tối đa 3 ứng dụng cùng lúc. Các ứng dụng không hoạt động sẽ được tự động sao lưu dữ liệu và tạm gỡ khỏi màn hình chính để nhường chỗ, và sẽ được cài đặt lại nguyên vẹn dữ liệu khi bạn kích hoạt lại.", "Free Apple Developer accounts are limited to 3 active apps at a time. Inactive apps have their data automatically backed up and are temporarily removed from the Home Screen to free up slots, and will be restored with all data intact when reactivated.", "免费 Apple ID 账户同时最多只能激活 3 个应用。停用的应用会自动备份数据并暂时从主屏幕移除以腾出名额，重新激活时将完整恢复所有数据。"),
        ("Nếu bạn đang bật tính năng mở khóa giới hạn 3 ứng dụng (MacDirtyCow / SparseRestore), bạn có thể kích hoạt tối đa lên đến 10 ứng dụng và tiện ích mở rộng.", "If you have the 3-app limit bypass enabled (MacDirtyCow / SparseRestore), you can activate up to 10 apps and app extensions simultaneously.", "如果您已开启突破 3 应用限制功能（MacDirtyCow / SparseRestore），最多可同时激活 10 个应用和扩展组件。"),
        ("Tài khoản ID Apple miễn phí chỉ được phép kích hoạt tối đa 3 ứng dụng cùng lúc. Các ứng dụng không hoạt động sẽ được tự động sao lưu dữ liệu và tạm gỡ khỏi màn hình chính để nhường chỗ, và sẽ được cài đặt lại nguyên vẹn dữ liệu khi bạn kích hoạt lại.\n\nNếu bạn đang bật tính năng mở khóa giới hạn 3 ứng dụng (MacDirtyCow / SparseRestore), bạn có thể kích hoạt tối đa lên đến 10 ứng dụng và tiện ích mở rộng.", "Free Apple Developer accounts are limited to 3 active apps at a time. Inactive apps have their data automatically backed up and are temporarily removed from the Home Screen to free up slots, and will be restored with all data intact when reactivated.\n\nIf you have the 3-app limit bypass enabled (MacDirtyCow / SparseRestore), you can activate up to 10 apps and app extensions simultaneously.", "免费 Apple ID 账户同时最多只能激活 3 个应用。停用的应用会自动备份数据并暂时从主屏幕移除以腾出名额，重新激活时将完整恢复所有数据。\n\n如果您已开启突破 3 应用限制功能（MacDirtyCow / SparseRestore），最多可同时激活 10 个应用和扩展组件。"),
        ("Không thể kích hoạt quá 3 ứng dụng", "Cannot Activate More Than 3 Apps", "无法同时激活超过 3 个应用"),
        ("Tài khoản ID Apple miễn phí bị giới hạn tối đa 3 ứng dụng và tiện ích mở rộng hoạt động cùng lúc. Vui lòng chọn một ứng dụng bên dưới để tạm ngưng kích hoạt.", "Free Apple Developer accounts are limited to 3 active apps and app extensions at a time. Please choose an app below to deactivate.", "免费 Apple ID 账户限制同时最多激活 3 个应用及扩展组件。请在下方选择一个应用将其停用。"),
        ("Vượt quá giới hạn 3 ứng dụng & tiện ích", "3-App & Extension Limit Exceeded", "超出 3 个应用与扩展限制"),
        ("Tài khoản ID Apple miễn phí bị giới hạn tối đa 3 ứng dụng hoạt động cùng lúc. Vui lòng chọn một ứng dụng bên dưới để tạm ngưng kích hoạt.", "Free Apple Developer accounts are limited to 3 active apps at a time. Please choose an app below to deactivate.", "免费 Apple ID 账户限制同时最多激活 3 个应用。请在下方选择一个应用将其停用。"),
        ("Có 1 bản cập nhật không tương thích", "1 Incompatible Update Available", "有 1 个不兼容的更新"),
        ("Xóa hoàn toàn", "Delete Completely", "彻底删除"),
        ("Gỡ khỏi danh sách", "Remove from List", "从列表中移除"),
        ("Gỡ bỏ", "Remove", "移除"),
        ("Bạn cũng cần xóa biểu tượng ứng dụng trên Màn hình chính để gỡ cài đặt hoàn toàn.", "You must also delete the app icon from the Home Screen to completely uninstall it.", "您还需要从主屏幕上删除该应用图标以完成彻底卸载。"),
        ("Thao tác này cũng sẽ xóa toàn bộ dữ liệu sao lưu của ứng dụng này.", "This will also delete all backed-up data for this app.", "此操作还将删除该应用的所有备份数据。"),
        ("Bắt đầu sao lưu?", "Start Backup?", "开始备份？"),
        ("Thao tác này sẽ ghi đè lên bản sao lưu trước đó. Vui lòng giữ SideStore luôn mở cho đến khi quá trình sao lưu hoàn tất.", "This will overwrite the previous backup. Please keep SideStore open until the backup process is complete.", "此操作将覆盖之前的备份。在备份完成前，请保持 SideStore 处于打开状态。"),
        ("Sử dụng tùy chọn 'Khôi phục bản sao lưu' để nạp dữ liệu vừa nhập vào ứng dụng.", "Use the 'Restore Backup' option to load the imported data into the app.", "请使用“恢复备份”选项将刚刚导入的数据加载到应用中。"),
        ("Bạn có chắc chắn muốn khôi phục bản sao lưu này không?", "Are you sure you want to restore this backup?", "您确定要恢复此备份吗？"),
        ("Bạn có chắc chắn muốn xóa bản sao lưu của ứng dụng này không? Hành động này không thể hoàn tác.", "Are you sure you want to delete this app's backup? This action cannot be undone.", "您确定要删除该应用的备份吗？此操作无法撤销。"),
        ("Xóa bản sao lưu", "Delete Backup", "删除备份"),
        ("Mở ứng dụng", "Open App", "打开应用"),
        ("Làm mới (Gia hạn)", "Refresh", "刷新（续期）"),
        ("Ký lại chứng chỉ", "Re-sign", "重新签名"),
        ("Từ bộ nhớ đệm (Cache)", "From Cache", "从缓存安装"),
        ("Tải lại từ Nguồn", "Download from Source", "从软件源重新下载"),
        ("Cài đặt lại", "Reinstall", "重新安装"),
        ("Bật tăng tốc JIT", "Enable JIT", "开启 JIT 加速"),
        ("Tạo bản sao lưu", "Back Up", "创建备份"),
        ("Xuất thư mục gốc (Raw)", "Export Raw Directory", "导出原始目录 (Raw)"),
        ("Xuất tệp nén (ZIP)", "Export ZIP Archive", "导出压缩包 (ZIP)"),
        ("Xuất bản sao lưu", "Export Backup", "导出备份"),
        ("Nhập thư mục gốc (Raw)", "Import Raw Directory", "导入原始目录 (Raw)"),
        ("Nhập tệp nén (ZIP)", "Import ZIP Archive", "导入压缩包 (ZIP)"),
        ("Nhập bản sao lưu", "Import Backup", "导入备份"),
        ("Khôi phục bản sao lưu liền trước", "Restore Previous Backup", "恢复上一次备份"),
        ("Khôi phục biểu tượng gốc", "Restore Original Icon", "恢复原始图标"),
        ("Thông tin chi tiết", "App Info", "应用详情"),
        ("Đổi biểu tượng (Icon)", "Change Icon", "更换图标 (Icon)"),
        ("Sao lưu & Khôi phục", "Backup & Restore", "备份与恢复"),
        ("Đổi hồ sơ cấu hình (Profile)", "Change Provisioning Profile", "更换配置描述文件 (Profile)"),
        ("Đặt lại hồ sơ mặc định", "Reset to Default Profile", "重置为默认描述文件"),
        ("Hồ sơ cấu hình (Profile)", "Provisioning Profile", "配置描述文件 (Profile)"),

        ("File IPA Đã Tải", "Downloaded IPAs", "已下载的 IPA 文件"),
        ("Quản Lý Nguồn App", "Manage App Sources", "管理软件源"),
        ("Đã tải", "Downloads", "已下载"),
        ("Tất cả nguồn • Chạm để lọc nguồn", "All Sources • Tap to Filter", "全部软件源 • 点击筛选"),
        ("Tìm tên App, Game, tác giả, Bundle ID...", "Search apps, games, developers, Bundle ID...", "搜索应用、游戏、开发者、Bundle ID..."),
        ("DANH SÁCH APP & GAME", "APPS & GAMES LIST", "应用与游戏列表"),
        ("Chọn nguồn", "Select Source", "选择软件源"),
        ("KÝ APP", "SIGN APP", "签名安装"),
        ("TẢI VỀ", "DOWNLOAD", "下载"),
        ("KÝ APP NGAY", "SIGN APP NOW", "立即签名安装"),
        ("TẢI VỀ IPA", "DOWNLOAD IPA", "下载 IPA"),
        ("Chưa có file IPA nào được tải về.\nHãy bấm “⬇️ TẢI VỀ” ở ngoài để lưu IPA vào đây!", "No IPA files downloaded yet.\nTap “⬇️ DOWNLOAD” on any app to save its IPA here!", "尚未下载任何 IPA 文件。\n点击任意应用旁的“⬇️ 下载”即可将 IPA 保存在此处！"),
        ("Xóa hết", "Clear All", "全部清空"),
        ("Xóa tất cả file IPA?", "Delete All IPA Files?", "删除所有 IPA 文件？"),
        ("Toàn bộ các file .ipa đã tải trong bộ nhớ sẽ bị xóa để giải phóng dung lượng.", "All downloaded .ipa files in local storage will be permanently deleted to free up space.", "本地存储中所有已下载的 .ipa 文件将被删除以释放空间。"),
        ("Xóa tất cả", "Delete All", "全部删除"),
        ("Chia sẻ / Lưu vào Tệp (Files)", "Share / Save to Files", "分享 / 存储到“文件”"),
        ("Xóa file IPA này", "Delete This IPA File", "删除此 IPA 文件"),
        ("Nguồn Mới", "New Source", "新软件源"),
        ("CHẠM ĐỂ XEM RIÊNG • BẬT CÔNG TẮC ĐỂ GỘP CHUNG", "TAP TO VIEW ONLY • TOGGLE SWITCH TO MERGE IN ALL", "点击单独查看 • 开启开关以合并显示"),
        ("Thêm Nguồn JSON Mới", "Add New JSON Source", "添加新 JSON 软件源"),
        ("Nhập hoặc dán đường dẫn nguồn .json bạn muốn thêm:", "Enter or paste the .json source URL you want to add:", "输入或粘贴您要添加的 .json 软件源链接："),
        ("Đang kiểm tra nguồn...", "Verifying source...", "正在验证软件源..."),
        ("Đã thêm nguồn thành công!", "Source Added Successfully!", "软件源添加成功！"),
        ("Xem ngay", "View Now", "立即查看"),
        ("Không thể thêm nguồn", "Unable to Add Source", "无法添加软件源"),
        ("Địa chỉ URL không hợp lệ. Hãy nhập link bắt đầu bằng https://", "Invalid URL address. Please enter a link starting with https://", "URL 地址无效，请输入以 https:// 开头的链接"),
        ("Không tìm thấy ứng dụng hợp lệ trong đường dẫn JSON này.", "No valid apps found in this JSON URL.", "在此 JSON 链接中未找到有效的应用。"),
        ("Chế Độ Hiển Thị Nguồn App", "Source Display Mode", "软件源显示模式"),
        ("Chọn xem gộp tất cả các nguồn hoặc lọc riêng từng kho ứng dụng:", "Choose to merge all enabled sources or filter by a specific repository:", "选择合并显示所有已启用的软件源，或按单个软件源筛选："),
        ("Tất cả nguồn đang bật (Gộp chung)", "All Enabled Sources (Merged)", "所有已启用软件源（合并显示）"),
        ("Quản lý / Thêm nguồn JSON mới...", "Manage / Add New JSON Source...", "管理 / 添加新 JSON 软件源..."),
        ("Lỗi tải file IPA", "Failed to Download IPA", "下载 IPA 文件失败"),
        ("Bạn có muốn hủy tải file IPA này không?", "Do you want to cancel downloading this IPA file?", "您要取消下载此 IPA 文件吗？"),
        ("Tiếp tục tải", "Continue Download", "继续下载"),
        ("Hủy tải", "Cancel Download", "取消下载"),
        ("Không tìm thấy file IPA", "IPA File Not Found", "未找到 IPA 文件"),
        ("File IPA đã bị xóa. Vui lòng tải lại.", "The IPA file has been removed. Please download it again.", "该 IPA 文件已被移除，请重新下载。"),
        ("Giả lập GBA, NDS, N64, SNES, NES trên iOS", "GBA, NDS, N64, SNES, NES emulator for iOS", "iOS 上的 GBA、NDS、N64、SNES、NES 模拟器"),
        ("Trình giả lập hệ máy Nintendo đa năng (GBA, GBC, NES, SNES, N64, NDS) hỗ trợ tay cầm và Cheat Codes.", "All-in-one Nintendo console emulator (GBA, GBC, NES, SNES, N64, NDS) with controller and cheat code support.", "全能型任天堂主机模拟器（支持 GBA、GBC、NES、SNES、N64、NDS），支持手柄连接与金手指作弊码。"),
        ("Giả lập PlayStation Portable (PSP) mượt mà", "Smooth PlayStation Portable (PSP) emulator", "流畅的 PlayStation Portable (PSP) 模拟器"),
        ("Chơi mọi tựa game PSP tốc độ cao với độ phân giải Full HD/4K ngay trên iPhone & iPad.", "Play PSP games at high speed with Full HD/4K resolution right on your iPhone & iPad.", "在 iPhone 与 iPad 上以全高清/4K 分辨率高速畅玩所有 PSP 游戏。"),
        ("Máy ảo chạy Windows & Linux không cần JIT", "Run Windows & Linux virtual machines without JIT", "无需 JIT 运行 Windows 与 Linux 虚拟机"),
        ("Giả lập hệ điều hành máy tính (Windows XP/7/10, Linux) trực tiếp trên iOS thông qua kiến trúc QEMU.", "Emulate desktop operating systems (Windows XP/7/10, Linux) directly on iOS powered by QEMU.", "基于 QEMU 架构，直接在 iOS 上模拟运行桌面操作系统（Windows XP/7/10、Linux）。"),
        ("Quản lý kho Repo & xử lý gói IPA tốc độ cao", "High-speed repo manager & IPA package tool", "高速软件源管理与 IPA 解包签名工具"),
        ("Công cụ quản lý gói IPA, chỉnh sửa thông tin Bundle ID và kho nguồn AltStore/ESign chuyên nghiệp.", "Professional IPA package manager, Bundle ID editor, and AltStore/ESign repository tool.", "专业的 IPA 安装包管理、Bundle ID 信息修改及 AltStore/ESign 软件源管理工具。"),
        ("Tải ảnh, Reels, Story chất lượng gốc & ẩn đã xem", "Download original quality photos, Reels, Stories & hide seen status", "下载原画质照片、Reels、快拍并隐藏已读状态"),
        ("Bản mở rộng hỗ trợ tải video Reels, Story, ảnh chất lượng cao và xem tin nhắn ẩn danh.", "Enhanced edition supporting high-quality Reels, Story, photo downloads and anonymous message viewing.", "增强版本，支持高清下载 Reels 视频、快拍、照片以及无痕查看消息。"),
        ("Chặn quảng cáo, phát nhạc tắt màn hình, SponsorBlock", "Block ads, background playback & SponsorBlock", "拦截广告、后台熄屏播放与 SponsorBlock"),
        ("Trải nghiệm YouTube không quảng cáo, phát trong nền (PiP), tự động bỏ qua đoạn giới thiệu SponsorBlock và tải video.", "Experience ad-free YouTube, background playback (PiP), automatic SponsorBlock skipping, and video downloads.", "畅享无广告 YouTube 体验，支持后台画中画播放 (PiP)、SponsorBlock 自动跳过赞助片段及视频下载。")
    ]

    private static let part6_anisetteCertsAndErrorLogs: [Triple] = [
        ("Cấu Hình Anisette", "Anisette Configuration", "Anisette 配置"),
        ("Tùy chỉnh định danh thiết bị & đồng bộ thông số xác thực ID Apple", "Customize device identifiers & sync Apple ID authentication parameters", "自定义设备标识符并同步 Apple ID 验证参数"),
        ("Giao diện Tương tác", "Interactive UI", "交互界面"),
        ("Mã JSON Thô", "Raw JSON", "原始 JSON 代码"),
        ("THÔNG TIN TRÌNH KHÁCH CHÍNH", "PRIMARY CLIENT INFORMATION", "主要客户端信息"),
        ("THIẾT BỊ & ĐỊNH DANH", "DEVICE & IDENTIFIERS", "设备与标识符"),
        ("MÔI TRƯỜNG & VÙNG ĐỊA LÝ", "ENVIRONMENT & REGION", "环境与区域设置"),
        ("MÃ BẢO MẬT ĐỘNG (TỰ ĐỘNG TÍNH TOÁN)", "DYNAMIC SECURITY TOKENS (AUTO-COMPUTED)", "动态安全令牌（自动计算）"),
        ("DỮ LIỆU CẤU HÌNH JSON THÔ", "RAW JSON CONFIGURATION DATA", "原始 JSON 配置数据"),
        ("ĐỒNG BỘ TỪ MÁY CHỦ ANISETTE", "SYNC FROM ANISETTE SERVER", "从 ANISETTE 服务器同步"),
        ("QUẢN LÝ & KHÔI PHỤC CẤU HÌNH", "MANAGE & RESTORE CONFIGURATION", "管理与恢复配置"),
        ("Thông tin Trình khách (Client Info)", "Client Info", "客户端信息 (Client Info)"),
        ("Định danh Ứng dụng (User Agent)", "User Agent", "用户代理 (User Agent)"),
        ("Mã định danh Thiết bị (Device UUID)", "Device UUID", "设备唯一标识符 (Device UUID)"),
        ("UUID thiết bị do hệ thống tự tạo", "System-generated Device UUID", "系统自动生成的设备 UUID"),
        ("ID Người dùng Cục bộ (Local User ID)", "Local User ID", "本地用户 ID (Local User ID)"),
        ("Số Sê-ri Thiết bị (Serial Number)", "Device Serial Number", "设备序列号 (Serial Number)"),
        ("Thông tin Định tuyến (Routing Info)", "Routing Info", "路由信息 (Routing Info)"),
        ("Ngôn ngữ & Khu vực (Locale)", "Language & Region (Locale)", "语言与地区 (Locale)"),
        ("Múi giờ Hệ thống (Time Zone)", "System Time Zone", "系统时区 (Time Zone)"),
        ("VD: UTC, Asia/Ho_Chi_Minh", "e.g. UTC, Asia/Ho_Chi_Minh", "例如：UTC, Asia/Shanghai"),
        ("Mật khẩu Một lần (OTP)", "One-Time Password (OTP)", "一次性密码 (OTP)"),
        ("Mã băm HMAC được bộ máy ADI tự động tính toán riêng cho mỗi yêu cầu", "HMAC hash automatically computed by the ADI engine for each request", "由 ADI 引擎针对每次请求自动计算的 HMAC 哈希值"),
        ("Mã định danh Máy (Machine ID)", "Machine ID", "机器标识符 (Machine ID)"),
        ("Định danh phần cứng được trích xuất từ tệp adi.pb và thông tin thiết bị", "Hardware identifier extracted from adi.pb and device information", "从 adi.pb 文件和设备信息中提取的硬件标识符"),
        ("Thời gian Trình khách (Client Time)", "Client Time", "客户端时间 (Client Time)"),
        ("Mốc thời gian chuẩn ISO8601 UTC khớp với thời điểm khởi tạo mã OTP", "Standard ISO8601 UTC timestamp matching OTP generation time", "与 OTP 生成时间匹配的标准 ISO8601 UTC 时间戳"),
        ("Lưu Cấu Hình Tùy Chỉnh", "Save Custom Configuration", "保存自定义配置"),
        ("Lưu Mã JSON", "Save JSON Code", "保存 JSON 代码"),
        ("Đã chép", "Copied", "已复制"),
        ("Áp Dụng Vào Cấu Hình Hiện Tại", "Apply to Current Configuration", "应用到当前配置"),
        ("Đồng bộ cấu hình máy chủ", "Sync Server Configuration", "同步服务器配置"),
        ("Tải về", "Fetch", "获取"),
        ("Nhập tệp JSON Cấu hình Anisette", "Import Anisette Config JSON File", "导入 Anisette 配置 JSON 文件"),
        ("Nhập cấu hình từ tệp JSON", "Import Configuration from JSON File", "从 JSON 文件导入配置"),
        ("Xuất cấu hình ra tệp JSON", "Export Configuration to JSON File", "导出配置为 JSON 文件"),
        ("Khôi phục về Mặc định", "Restore to Defaults", "恢复为默认设置"),
        ("Khôi phục về Mặc định?", "Restore to Defaults?", "恢复为默认设置？"),
        ("Thao tác này sẽ đặt lại toàn bộ thông số cấu hình Anisette Client về giá trị khuyến nghị ban đầu.", "This will reset all Anisette Client configuration parameters back to their recommended default values.", "此操作会将所有 Anisette 客户端配置参数重置为初始推荐默认值。"),
        ("Đang xử lý...", "Processing...", "正在处理..."),
        ("Đã lưu cấu hình thành công!", "Configuration saved successfully!", "配置保存成功！"),
        ("Lỗi mã hóa dữ liệu", "Data Encoding Error", "数据编码错误"),
        ("Không thể mã hóa chuỗi JSON sang định dạng UTF-8.", "Unable to encode JSON string to UTF-8 format.", "无法将 JSON 字符串编码为 UTF-8 格式。"),
        ("Đã lưu cấu hình JSON thành công!", "JSON configuration saved successfully!", "JSON 配置保存成功！"),
        ("Cấu trúc JSON không hợp lệ", "Invalid JSON Structure", "JSON 结构无效"),
        ("Đã khôi phục về cấu hình mặc định.", "Restored to default configuration.", "已恢复为默认配置。"),
        ("Nhập cấu hình thành công!", "Configuration imported successfully!", "配置导入成功！"),
        ("Nhập cấu hình thất bại", "Failed to Import Configuration", "导入配置失败"),
        ("Xuất cấu hình thất bại", "Failed to Export Configuration", "导出配置失败"),
        ("Chưa cấu hình địa chỉ máy chủ Anisette đang hoạt động.", "No active Anisette server URL configured.", "尚未配置正在使用的 Anisette 服务器地址。"),
        ("Phản hồi từ máy chủ không phải là định dạng JSON hợp lệ.", "Server response is not valid JSON.", "服务器返回的数据不是有效的 JSON 格式。"),
        ("Đã tải cấu hình từ máy chủ!", "Fetched configuration from server!", "已从服务器获取配置！"),
        ("Không thể tải từ máy chủ", "Unable to Fetch from Server", "无法从服务器获取"),
        ("Chưa có dữ liệu từ máy chủ", "No Server Data Available", "暂无服务器数据"),
        ("Vui lòng bấm Tải về từ máy chủ trước.", "Please tap Fetch from server first.", "请先点击从服务器“获取”。"),
        ("Đã áp dụng dữ liệu máy chủ vào cấu hình!", "Applied server data to configuration!", "已将服务器数据应用到当前配置！"),
        ("Không thể chọn tệp", "Unable to Select File", "无法选择文件"),

        ("Quản Lý Chứng Chỉ", "Certificate Management", "证书管理"),
        ("Tạo mới, nhập tệp .p12 và quản lý chứng chỉ ký ứng dụng của bạn", "Create new, import .p12 files, and manage your app signing certificates", "新建、导入 .p12 文件并管理您的应用签名证书"),
        ("Tạo mới", "Create New", "新建"),
        ("Nhập tệp", "Import File", "导入文件"),
        ("Đang ẩn", "Hidden", "已隐藏"),
        ("Hiển thị", "Visible", "显示"),
        ("Ẩn/Hiện thông tin nhạy cảm", "Show/Hide Sensitive Information", "显示/隐藏敏感信息"),
        ("Tạo chứng chỉ", "Create Certificate", "创建证书"),
        ("Nhập chứng chỉ", "Import Certificate", "导入证书"),
        ("Nhập khóa riêng tư (.der/.pem)", "Import Private Key (.der/.pem)", "导入私钥 (.der/.pem)"),
        ("tệp chứng chỉ", "certificate file", "证书文件"),
        ("khóa riêng tư", "private key", "私钥"),
        ("Đã xảy ra lỗi", "An Error Occurred", "发生错误"),
        ("Đã xảy ra lỗi không xác định.", "An unknown error occurred.", "发生了未知错误。"),
        ("Hủy kích hoạt chứng chỉ", "Deactivate Certificate", "停用证书"),
        ("Bạn có chắc chắn muốn hủy kích hoạt chứng chỉ ký ứng dụng đang dùng trên thiết bị này không?", "Are you sure you want to deactivate the active signing certificate on this device?", "您确定要停用此设备上当前正在使用的应用签名证书吗？"),
        ("Xóa chứng chỉ", "Delete Certificate", "删除证书"),
        ("Bạn có chắc chắn muốn xóa chứng chỉ này khỏi bộ nhớ cục bộ của thiết bị không?", "Are you sure you want to delete this certificate from local storage?", "您确定要从设备本地存储中删除此证书吗？"),
        ("Mật khẩu giải mã chứng chỉ", "Certificate Decryption Password", "证书解密密码"),
        ("Nhập mật khẩu...", "Enter password...", "输入密码..."),
        ("Nhập", "Submit", "提交"),
        ("Kết quả nhập chứng chỉ", "Certificate Import Summary", "证书导入结果"),
        ("Xem chi tiết lỗi", "View Error Details", "查看错误详情"),
        ("Danh sách lỗi khi nhập", "Import Errors List", "导入错误列表"),
        ("Đặt mật khẩu xuất chứng chỉ", "Set Certificate Export Password", "设置证书导出密码"),
        ("Nhập mật khẩu bảo vệ...", "Enter protection password...", "输入保护密码..."),
        ("Xuất (.p12)", "Export (.p12)", "导出 (.p12)"),
        ("Thiết lập mật khẩu để mã hóa và bảo vệ tệp chứng chỉ .p12 khi xuất ra ngoài.", "Set a password to encrypt and protect the exported .p12 certificate file.", "设置密码以加密并保护导出的 .p12 证书文件。"),
        ("Xóa khóa riêng tư (Private Key)", "Clear Private Key", "清除私钥 (Private Key)"),
        ("Xóa khóa", "Clear Key", "清除私钥"),
        ("Bạn có chắc chắn muốn thu hồi chứng chỉ này không? Thao tác này sẽ xóa vĩnh viễn chứng chỉ trên máy chủ của Apple.", "Are you sure you want to revoke this certificate? This will permanently revoke it on Apple's servers.", "您确定要吊销此证书吗？此操作将在 Apple 服务器上永久吊销该证书。"),
        ("Khởi Tạo Chứng Chỉ Mới", "Create New Certificate", "创建新证书"),
        ("Đăng ký chứng chỉ trực tiếp với máy chủ Apple và lưu khóa riêng tư trên máy", "Register a certificate directly with Apple servers and store the private key locally", "直接向 Apple 服务器注册证书并在本机保存私钥"),
        ("THÔNG TIN CHỨNG CHỈ", "CERTIFICATE INFORMATION", "证书信息"),
        ("Loại chứng chỉ", "Certificate Type", "证书类型"),
        ("Tên thiết bị", "Machine Name", "设备名称"),
        ("Nhập tên thiết bị...", "Enter machine name...", "输入设备名称..."),
        ("Loại chứng chỉ này yêu cầu Tài khoản Nhà phát triển Apple trả phí (Paid Developer Account).", "This certificate type requires a Paid Apple Developer Account.", "此证书类型需要付费的 Apple 开发者账户 (Paid Developer Account)。"),
        ("Chạm vào tên loại chứng chỉ màu tím để đổi loại khác và đặt tên thiết bị dễ nhớ để quản lý.", "Tap the purple certificate type to switch types and enter a recognizable machine name.", "点击紫色的证书类型名称可切换其他类型，并设置便于识别的设备名称以便管理。"),
        ("Tạo chứng chỉ mới", "New Certificate", "新建证书"),
        ("Tạo ngay", "Create Now", "立即创建"),
        ("Phát triển Apple (Apple Development)", "Apple Development", "Apple 开发 (Apple Development)"),
        ("Phân phối Apple (Apple Distribution)", "Apple Distribution", "Apple 分发 (Apple Distribution)"),
        ("Phát triển ứng dụng iOS (iOS Development)", "iOS App Development", "iOS 应用开发 (iOS Development)"),
        ("Phát triển ứng dụng iOS", "iOS App Development", "iOS 应用开发"),
        ("Phân phối iOS (App Store & Ad Hoc)", "iOS Distribution (App Store & Ad Hoc)", "iOS 分发 (App Store & Ad Hoc)"),
        ("Phát triển ứng dụng Mac (Mac Development)", "Mac Development", "Mac 应用开发 (Mac Development)"),
        ("Phát triển ứng dụng Mac", "Mac Development", "Mac 应用开发"),
        ("Phân phối ứng dụng Mac (Mac App Distribution)", "Mac App Distribution", "Mac 应用分发 (Mac App Distribution)"),
        ("Phân phối ứng dụng Mac", "Mac App Distribution", "Mac 应用分发"),
        ("Bộ cài đặt Mac (Mac Installer Distribution)", "Mac Installer Distribution", "Mac 安装包分发 (Mac Installer Distribution)"),
        ("Phân phối bộ cài đặt Mac", "Mac Installer Distribution", "Mac 安装包分发"),
        ("Ứng dụng Developer ID (Developer ID App)", "Developer ID Application", "Developer ID 应用 (Developer ID App)"),
        ("Ứng dụng Developer ID", "Developer ID Application", "Developer ID 应用"),
        ("Bộ cài đặt Developer ID", "Developer ID Installer", "Developer ID 安装包"),
        ("Chứng chỉ ký đang dùng", "Active Signing Certificate", "当前使用的签名证书"),
        ("Chưa có chứng chỉ nào đang kích hoạt", "No Active Signing Certificate", "暂无激活的签名证书"),
        ("Hãy chọn một chứng chỉ có sẵn khóa riêng tư ở danh sách bên dưới để kích hoạt ký ứng dụng.", "Select a certificate with a private key from the list below to activate app signing.", "请从下方列表中选择一个包含私钥的证书以激活应用签名。"),
        ("Danh sách chứng chỉ", "Certificates List", "证书列表"),
        ("TẤT CẢ CHỨNG CHỈ", "ALL CERTIFICATES", "所有证书"),
        ("Chưa có chứng chỉ nào", "No Certificates Found", "未找到任何证书"),
        ("Nhấn nút + để tạo chứng chỉ mới hoặc nhập tệp chứng chỉ .p12 có sẵn.", "Tap + to create a new certificate or import an existing .p12 certificate file.", "点击 + 按钮新建证书，或导入现有的 .p12 证书文件。"),
        ("Dùng để ký", "Use for Signing", "用于签名"),
        ("Kích hoạt ký", "Activate for Signing", "激活用于签名"),
        ("Đang dùng để ký", "Active for Signing", "正用于签名"),
        ("Có khóa riêng tư", "Private Key Available", "包含私钥"),
        ("Có khóa", "Has Key", "有私钥"),
        ("Không có khóa riêng tư", "Missing Private Key", "缺少私钥"),
        ("Thêm khóa riêng tư (Từ tệp)", "Add Private Key (From File)", "添加私钥（从文件）"),
        ("Thêm khóa riêng tư (Dán văn bản)", "Add Private Key (Paste Text)", "添加私钥（粘贴文本）"),
        ("Nhập khóa từ tệp", "Import Key from File", "从文件导入私钥"),
        ("Dán mã khóa PEM", "Paste PEM Key", "粘贴 PEM 私钥"),
        ("Nhập Khóa Riêng Tư (PEM)", "Import Private Key (PEM)", "导入私钥 (PEM)"),
        ("Dán nội dung khóa riêng tư định dạng PEM (-----BEGIN PRIVATE KEY-----) vào khung bên dưới:", "Paste the PEM-formatted private key (-----BEGIN PRIVATE KEY-----) below:", "请将 PEM 格式的私钥内容 (-----BEGIN PRIVATE KEY-----) 粘贴到下方文本框："),
        ("Lưu khóa", "Save Key", "保存私钥"),
        ("Giữ bản sao trên thiết bị", "Keep Local Copy", "保留设备本地副本"),
        ("Giữ lại chứng chỉ trên máy sau khi thu hồi", "Keep local certificate after revoking", "吊销后仍在本机保留证书副本"),
        ("Chi Tiết Chứng Chỉ", "Certificate Details", "证书详情"),
        ("Chi tiết chứng chỉ", "Certificate Details", "证书详情"),
        ("Số Sê-ri", "Serial Number", "序列号"),
        ("Số Sê-ri (Hex)", "Serial Number (Hex)", "序列号 (Hex)"),
        ("Số Sê-ri (Thập phân)", "Serial Number (Decimal)", "序列号（十进制）"),
        ("Ngày hết hạn", "Expiration Date", "过期日期"),
        ("Ngày yêu cầu", "Requested Date", "申请日期"),
        ("Nền tảng", "Platform", "平台"),
        ("Mã định danh", "Identifier", "标识符"),
        ("Mã thiết bị", "Machine Identifier", "设备标识符"),
        ("Người yêu cầu", "Requester", "申请人"),
        ("Email người yêu cầu", "Requester Email", "申请人邮箱"),
        ("Chủ sở hữu", "Owner", "所有者"),
        ("Xuất chứng chỉ (.cer)", "Export Certificate (.cer)", "导出证书 (.cer)"),
        ("Xuất chứng chỉ (.pem)", "Export Certificate (.pem)", "导出证书 (.pem)"),
        ("Xuất chứng chỉ & khóa (.p12)", "Export Certificate & Key (.p12)", "导出证书与私钥 (.p12)"),
        ("Xuất khóa riêng tư (.pem)", "Export Private Key (.pem)", "导出私钥 (.pem)"),

        ("Theo dõi và chẩn đoán chi tiết các sự cố phát sinh khi cài đặt IPA hoặc làm mới ứng dụng", "Track and diagnose issues that occur when installing IPAs or refreshing apps", "跟踪并详细诊断安装 IPA 或刷新应用时发生的问题"),
        ("Hệ Thống Hoạt Động Ổn Định", "System Running Smoothly", "系统运行稳定"),
        ("Nhật ký hiện đang trống.\nMọi sự cố phát sinh khi cài đặt IPA hoặc làm mới (Refresh) ứng dụng sẽ được ghi lại tại đây.", "The error log is currently empty.\nAny issues encountered while installing IPAs or refreshing apps will be recorded here.", "当前错误日志为空。\n安装 IPA 或刷新应用时遇到的任何异常都会记录在此处。"),
        ("Xóa toàn bộ nhật ký lỗi?", "Clear All Error Logs?", "清空所有错误日志？"),
        ("Thao tác này sẽ xóa vĩnh viễn tất cả lịch sử báo lỗi cài đặt IPA và làm mới ứng dụng.", "This will permanently delete all recorded IPA installation and app refresh error logs.", "此操作将永久删除所有已记录的 IPA 安装及应用刷新错误日志。"),
        ("Bạn có chắc chắn muốn xóa toàn bộ nhật ký lỗi?", "Are you sure you want to clear all error logs?", "您确定要清空所有错误日志吗？"),
        ("Xóa tất cả nhật ký", "Clear All Logs", "清空所有日志"),
        ("Không thể xóa nhật ký lỗi", "Unable to Clear Error Log", "无法清空错误日志"),
        ("Tùy chọn lỗi", "Error Options", "错误操作选项"),
        ("Sao chép nội dung lỗi", "Copy Error Message", "复制错误信息"),
        ("Sao chép mã lỗi (Code)", "Copy Error Code", "复制错误代码 (Code)"),
        ("Tra cứu hướng dẫn sửa lỗi (FAQ)", "Search Error FAQ", "查询排错指南 (FAQ)"),
        ("Xem chi tiết kỹ thuật", "View Technical Details", "查看技术详情"),
        ("Hôm nay", "Today", "今天"),
        ("Hôm qua", "Yesterday", "昨天"),
        ("Thao tác thất bại", "Operation Failed", "操作失败"),
        ("Không thể làm mới ứng dụng", "Failed to Refresh App", "无法刷新应用"),
        ("Không thể làm mới các ứng dụng", "Failed to Refresh Apps", "无法刷新应用"),
        ("Không thể cài đặt ứng dụng (IPA)", "Failed to Install App", "无法安装应用 (IPA)"),
        ("Không thể cài đặt ứng dụng (Sideload)", "Failed to Sideload App", "无法侧载安装应用"),
        ("Không thể cập nhật ứng dụng", "Failed to Update App", "无法更新应用"),
        ("Không thể kích hoạt ứng dụng", "Failed to Activate App", "无法激活应用"),
        ("Không thể hủy kích hoạt ứng dụng", "Failed to Deactivate App", "无法停用应用"),
        ("Không thể sao lưu ứng dụng", "Failed to Backup App", "无法备份应用"),
        ("Không thể khôi phục ứng dụng", "Failed to Restore App", "无法恢复应用"),
        ("Không thể kích hoạt JIT", "Failed to Enable JIT", "无法启用 JIT"),
        ("Không thể gỡ bỏ ứng dụng", "Failed to Remove App", "无法移除应用"),
        ("Không thể ký chứng chỉ ứng dụng", "Failed to Sign App", "无法签名应用"),
        ("Không thể xác minh gói IPA", "Failed to Verify App", "无法验证 IPA 安装包"),
        ("Không thể tải dữ liệu nguồn (Source)", "Failed to Fetch Source", "无法获取软件源数据"),
        ("Đăng nhập tài khoản thất bại", "Failed to Log In", "账户登录失败"),
        ("Đăng nhập ID Apple thất bại", "Failed to Sign In", "Apple ID 登录失败")
    ]

    private static let rawFragments: [Triple] = [
        ("Hết hạn sau ", "Expires in ", "剩余 "),
        ("Còn ", "Expires in ", "剩余 "),
        ("1 ngày", "1 day", "1 天"),
        (" NGÀY", " DAYS", " 天"),
        (" ngày", " days", " 天"),
        ("1 giờ", "1 hour", "1 小时"),
        (" GIỜ", " HRS", " 小时"),
        (" giờ", " hours", " 小时"),
        ("1 phút", "1 minute", "1 分钟"),
        (" PHÚT", " MINS", " 分钟"),
        (" phút", " minutes", " 分钟"),
        (" giây...", " seconds...", " 秒..."),
        (" giây", " seconds", " 秒"),
        ("Ổn định • Máy chủ: ", "Stable • Server: ", "稳定 • 服务器："),
        ("Máy chủ tùy chỉnh (", "Custom Server (", "自定义服务器 ("),
        ("Dung lượng đệm: ", "Cache Size: ", "缓存大小："),
        ("Ứng dụng sẽ đóng sau ", "App will close in ", "应用将在 "),
        ("Phiên bản v", "Version v", "版本 v"),
        ("Phiên bản ", "Version ", "版本 "),
        ("(Bản dựng ", "(Build ", "(构建版本 "),
        ("Cập nhật lên ", "Update to ", "更新至 "),
        ("Đã cập nhật ", "Updated ", "已更新 "),
        ("Đã đặt lại adi.pb (giữ tiêu đề Anisette: ", "Reset adi.pb (keep Anisette headers: ", "已重置 adi.pb（保留 Anisette 请求头："),
        (") và đăng xuất", ") and signed out", "）并退出登录"),

        ("Cảnh báo Anisette: ", "Anisette Warning: ", "Anisette 警告："),
        ("Địa chỉ Máy chủ Anisette không hợp lệ: ", "Invalid Anisette Server URL: ", "无效的 Anisette 服务器地址："),
        ("Máy chủ Anisette phản hồi lỗi HTTP ", "Anisette Server returned HTTP error ", "Anisette 服务器返回 HTTP 错误 "),
        ("). Vui lòng đổi máy chủ khác!", "). Please switch to another server!", ")。请更换其他服务器！"),
        (" [Đang bật Anisette Nội bộ + Server ", " [On-Device Anisette + Server ", " [已开启本地 Anisette + 服务器 "),
        ("Đủ MD/MD-M/machineID", "Full MD/MD-M/machineID", "MD/MD-M/machineID 完整"),
        ("Đủ MD/MD-M", "Full MD/MD-M", "MD/MD-M 完整"),
        ("Rất tốt (", "Excellent (", "极佳 ("),
        ("Không kết nối được máy chủ phụ (", "Could not reach secondary server (", "无法连接备用服务器 ("),
        ("), nhưng máy đang bật chế độ Anisette Nội bộ (On-Device).", "), but On-Device Anisette is enabled.", ")，但设备已启用本地生成 Anisette 模式。"),
        ("Không thể kết nối tới Máy chủ Anisette (", "Unable to connect to Anisette Server (", "无法连接到 Anisette 服务器 ("),
        ("). Vui lòng kiểm tra mạng hoặc đổi máy chủ khác!", "). Please check your network or switch to another server!", ")。请检查网络或更换其他服务器！"),
        ("Đã đăng nhập Apple ID", "Apple ID Signed In", "Apple ID 已登录"),
        ("Chứng chỉ lưu sẵn", "Cached Certificate", "已缓存证书"),
        ("Hợp lệ (", "Valid (", "有效 ("),
        ("5. App đang cài (", "5. Installed Apps (", "5. 已装应用 ("),
        (" ứng dụng)", " apps)", " 个应用)"),
        ("Đồng bộ ứng dụng: Tất cả ", "App Sync: All ", "应用同步：全部 "),
        (" app đều dùng đúng chứng chỉ hiện tại.", " apps are using the current active certificate.", " 个应用均已使用当前激活的证书。"),
        ("Phát hiện lệch chứng chỉ ở ứng dụng: [", "Certificate mismatch detected in apps: [", "检测到以下应用证书不匹配：["),
        ("Ứng dụng [", "App(s) [", "应用 ["),
        ("] đang dùng chứng chỉ cũ (khác với chứng chỉ gốc hiện tại): Bạn hãy quay lại màn hình Ứng dụng, nhấn giữ lâu vào ứng dụng [", "] are using an old certificate (different from the current root certificate): Please return to My Apps, long-press [", "] 正在使用旧证书（与当前根证书不同）：请返回“我的应用”页面，长按 ["),
        ("] và chọn Ký lại / Làm mới để nạp lại chứng chỉ mới nhé!", "] and select Resign / Refresh to apply the new certificate!", "] 并选择“重新签名 / 刷新”以应用新证书！"),
        ("Phát hiện ứng dụng cài theo cấu trúc tách nhiều ID cũ: [", "Detected apps installed with legacy multi-ID structure: [", "检测到按旧版多 ID 拆分结构安装的应用：["),
        ("Chuẩn hóa cấu trúc ID cho ứng dụng [", "Standardize App ID structure for [", "规范化应用的 App ID 结构 ["),
        ("]: Các ứng dụng này có chứa phần mở rộng nhưng được cài từ bản cũ (đăng ký tách nhiều ID riêng), dễ gây lỗi hoặc kẹt hạn mức 10 ID khi Làm mới trên phiên bản mới. Bạn hãy quay lại màn hình Ứng dụng, nhấn giữ lâu vào ứng dụng [", "]: These apps contain extensions but were installed using a legacy multi-ID layout, which can cause errors or hit the 10-App-ID limit during refresh. Please return to My Apps, long-press [", "]：这些应用包含扩展组件，但采用了旧版拆分多 ID 方式安装，刷新时容易出错或占满 10 个 ID 配额。请返回“我的应用”，长按 ["),
        ("] và chọn Ký lại (hoặc tải file .ipa cài đè lên) để chuyển sang chuẩn 1 ID chính mới nhất mà không mất dữ liệu nhé!", "] and select Resign (or reinstall the .ipa file over it) to migrate to the latest single Main ID standard without losing data!", "] 并选择“重新签名”（或覆盖安装 .ipa），即可无损数据迁移至最新的单主 ID 标准！"),

        ("Bạn có chắc chắn muốn xoá tất cả ", "Are you sure you want to delete all ", "您确定要删除应用刷新历史中的所有 "),
        (" mục trong lịch sử làm mới ứng dụng không? Thao tác này không thể hoàn tác.", " items in the app refresh history? This action cannot be undone.", " 条记录吗？此操作无法撤销。"),
        ("Sẵn sàng (", "Ready (", "就绪 ("),
        ("Lỗi: ", "Error: ", "错误："),
        (" bài viết", " articles", " 篇文章"),
        (" mục", " steps", " 项"),
        (" ảnh", " photos", " 张图片"),
        (" video", " videos", " 个视频"),
        (" tệp", " files", " 个文件"),
        ("CHỦ ĐỀ #", "TOPIC #", "主题 #"),

        ("Cài đặt: ", "Install: ", "安装："),
        ("Ứng dụng bạn đang cài đặt có Bundle ID (", "The app you are installing has a Bundle ID (", "您正在安装的应用其 Bundle ID ("),
        (") không khớp với ứng dụng đang hoạt động (", ") that does not match the active app (", ") 与当前运行的应用 ("),
        ("). Bạn có muốn tiếp tục không?", "). Do you want to continue?", ") 不匹配。是否继续？"),
        ("\n\nBạn có muốn tải xuống phiên bản cuối cùng tương thích với thiết bị này không?", "\n\nWould you like to download the last compatible version for this device?", "\n\n您想下载兼容此设备的最后一个历史版本吗？"),
        ("Tải ", "Download ", "下载 "),
        ("Nhóm ứng dụng '", "App Group '", "应用组 '"),
        ("' không khớp kiểu chữ hoa/thường với Bundle ID. Bạn có muốn tự động sửa thành '", "' does not match the Bundle ID casing. Would you like to automatically fix it to '", "' 与 Bundle ID 大小写不一致。是否自动修复为 '"),
        ("' không?", "'?", "'？"),
        ("Bạn muốn chọn ảnh biểu tượng (Icon) mới cho '", "Would you like to choose a new custom icon for '", "您想为 '"),
        ("' hay giữ nguyên biểu tượng gốc?", "' or keep the original icon?", "' 选择新的自定义图标，还是保留原始图标？"),
        ("Chọn hồ sơ cấu hình (Provisioning Profile) cho '", "Select a provisioning profile for '", "为 '"),
        (") hoặc dùng hồ sơ tự động mặc định.", ") or use the default automatic profile.", ") 选择配置描述文件，或使用默认的自动描述文件。"),
        (", HSD: ", ", Exp: ", "，有效期至："),
        (" (✓ Sẵn sàng, HSD: ", " (✓ Ready, Exp: ", " (✓ 就绪，有效期至："),
        (" (Hết hạn, HSD: ", " (Expired, Exp: ", " (已过期，有效期至："),
        (" (Thiếu khóa, HSD: ", " (Missing Key, Exp: ", " (缺少私钥，有效期至："),
        (" (Thử nghiệm)", " (Beta)", " (测试版)"),
        ("Bản cập nhật ", "Update ", "更新 "),
        (". Phát hành vào ", ". Released ", "。发布于 "),
        ("Cập nhật ", "Update ", "更新 "),
        ("Làm mới ", "Refresh ", "刷新 "),
        ("Kích hoạt ", "Activate ", "激活 "),
        ("Còn lại ", "Remaining: ", "剩余："),
        (" App ID khả dụng", " App IDs Available", " 个可用 App ID"),
        ("Không thể làm mới ", "Failed to refresh ", "无法刷新 "),
        (" ứng dụng.", " apps.", " 个应用。"),
        ("Có ", "Available: ", "有 "),
        (" bản cập nhật không tương thích", " Incompatible Updates", " 个不兼容的更新"),
        ("Các bản cập nhật dưới đây không hỗ trợ phiên bản iOS ", "The following updates are not compatible with iOS ", "以下更新不支持 iOS "),
        (". Vui lòng cập nhật thiết bị lên phiên bản iOS phù hợp để cài đặt chúng.", ". Please update your device to a compatible iOS version to install them.", "。请将设备升级至兼容的 iOS 版本后再进行安装。"),
        ("Yêu cầu iOS ", "Requires iOS ", "需要 iOS "),
        (" trở lên", " or later", " 或更高版本"),
        (" trở xuống", " or earlier", " 或更早版本"),
        ("Tài khoản ID Apple miễn phí chỉ cho phép tối đa 3 ứng dụng và tiện ích mở rộng hoạt động, trong khi \"", "Free Apple Developer accounts are limited to 3 active apps and app extensions, while \"", "免费 Apple ID 账户最多只允许同时激活 3 个应用和扩展组件，而 \""),
        ("\" bao gồm thêm ", "\" includes ", "\" 额外包含 "),
        (" tiện ích mở rộng. Vui lòng chọn ứng dụng để tạm ngưng kích hoạt.", " app extensions. Please choose an app to deactivate.", " 个扩展组件。请选择要停用的应用。"),
        ("Xóa ứng dụng “", "Delete “", "删除应用“"),
        ("Thao tác này sẽ gỡ “", "This will remove “", "此操作将从 SideStore 移除“"),
        ("” khỏi SideStore và xóa toàn bộ dữ liệu sao lưu của ứng dụng này.", "” from SideStore and delete all of its backed-up data.", "”并删除该应用的所有备份数据。"),
        ("Gỡ “", "Remove “", "从 SideStore 移除“"),
        ("” khỏi SideStore?", "” from SideStore?", "”？"),
        ("Sao lưu ", "Back Up ", "备份 "),
        ("Đã nhập bản sao lưu cho ", "Imported backup for ", "已导入备份："),
        ("Thao tác này sẽ thay thế toàn bộ dữ liệu hiện tại trong ứng dụng ", "This will replace all current data in ", "此操作将替换以下应用中的所有当前数据："),
        ("Xóa bản sao lưu của “", "Delete backup for “", "删除备份：“"),

        ("DANH SÁCH APP & GAME (", "APPS & GAMES LIST (", "应用与游戏列表 ("),
        ("Đang đồng bộ ngầm ", "Syncing ", "正在后台同步 "),
        (" nguồn • Đã hiện ", " sources • Showing ", " 个源 • 已显示 "),
        ("Đang gộp ", "Merged ", "已合并 "),
        (" nguồn lớn • ", " sources • ", " 个大型源 • "),
        ("Đang cập nhật: ", "Updating: ", "正在更新："),
        ("Nguồn: ", "Source: ", "软件源："),
        (" (Chạm để đổi)", " (Tap to switch)", "（点击切换）"),
        ("Máy chủ phản hồi lỗi HTTP ", "Server returned HTTP error ", "服务器返回 HTTP 错误 "),
        (" ứng dụng • ", " apps • ", " 个应用 • "),
        ("Đã nạp nguồn “", "Loaded source “", "已加载软件源“"),
        ("Ứng dụng từ nguồn ", "App from source ", "来自软件源的应用："),
        ("Ứng dụng được cung cấp bởi nguồn ", "App provided by source ", "该应用由以下软件源提供："),
        ("👤 Tác giả: ", "👤 Developer: ", "👤 开发者："),
        ("💾 Dung lượng: ", "💾 Size: ", "💾 大小："),
        ("📦 Nguồn: ", "📦 Source: ", "📦 软件源："),
        ("Dung lượng: ", "Size: ", "大小："),
        ("ĐÃ LƯU ", "SAVED ", "已保存 "),
        (" FILE IPA • TỔNG DUNG LƯỢNG: ", " IPA FILES • TOTAL SIZE: ", " 个 IPA 文件 • 总大小："),
        ("Đang tải ", "Downloading ", "正在下载 "),
        ("Kho App & Game (dvntm0)", "Apps & Games Repo (dvntm0)", "应用与游戏源 (dvntm0)"),
        ("Kho Giả Lập & Công Cụ (SideStore)", "Emulators & Tools Repo (SideStore)", "模拟器与工具源 (SideStore)"),
        ("Kho App Tổng Hợp (WuXu++)", "All-in-One App Repo (WuXu++)", "综合应用源 (WuXu++)"),
        ("Kho IPA AppTesters", "AppTesters IPA Repo", "AppTesters IPA 软件源"),
        ("Kho App & Game Lớn (CyPwn IPA)", "Large Apps & Games Repo (CyPwn IPA)", "大型应用与游戏源 (CyPwn IPA)"),
        ("Kho TrollStore IPAs (SwaggyP36000)", "TrollStore IPAs Repo (SwaggyP36000)", "TrollStore IPA 源 (SwaggyP36000)"),
        ("Kho Ứng Dụng Feather Repo", "Feather App Repository", "Feather 应用软件源"),
        ("Kho TrollStore IPAs (Neoncat-OG)", "TrollStore IPAs Repo (Neoncat-OG)", "TrollStore IPA 源 (Neoncat-OG)"),
        ("Kho App FastSign Lite", "FastSign Lite App Repo", "FastSign Lite 应用源"),
        ("Kho App & Game (AltStoreRus)", "Apps & Games Repo (AltStoreRus)", "应用与游戏源 (AltStoreRus)"),
        ("Kho IPA DriftyWinds", "DriftyWinds IPA Repo", "DriftyWinds IPA 软件源"),
        ("Kho Game & Tweaked (Quantum++)", "Games & Tweaked Apps (Quantum++)", "游戏与增强应用源 (Quantum++)"),
        ("Kho Ứng Dụng Mở Rộng (WuXu Complete)", "Extended Apps Repo (WuXu Complete)", "扩展应用大全源 (WuXu Complete)"),
        ("Kho App Tweaked & Mod (Burrito)", "Tweaked & Modded Apps (Burrito)", "增强与修改版应用源 (Burrito)"),

        ("Máy chủ: Đang hoạt động", "Server: Active", "服务器：运行中"),
        ("Máy chủ: ", "Server: ", "服务器："),
        ("Vui lòng nhập mật khẩu để giải mã tệp chứng chỉ.\n\nTệp: ", "Please enter the password to decrypt the certificate file.\n\nFile: ", "请输入密码以解密证书文件。\n\n文件："),
        ("Thao tác này sẽ xóa khóa riêng tư (Private Key) đang lưu trên máy của chứng chỉ này.\n\nTên: ", "This will remove the locally stored Private Key for this certificate.\n\nName: ", "此操作将删除本机保存的该证书私钥 (Private Key)。\n\n名称："),
        ("\nSố Sê-ri: ", "\nSerial Number: ", "\n序列号："),
        ("Không thể đọc tệp khóa riêng tư: ", "Unable to read private key file: ", "无法读取私钥文件："),
        ("Không thể đọc khóa riêng tư: ", "Unable to read private key: ", "无法读取私钥："),
        ("Không thể chọn tệp chứng chỉ: ", "Unable to select certificate file: ", "无法选择证书文件："),
        ("Không thể chọn khóa riêng tư: ", "Unable to select private key: ", "无法选择私钥："),
        ("Không thể chọn ", "Unable to select ", "无法选择 "),
        ("Số Sê-ri: ", "Serial: ", "序列号："),
        ("Hết hạn: ", "Expires: ", "过期时间："),
        ("Đã nhập thành công ", "Successfully imported ", "已成功导入 "),
        ("Lỗi cài đặt IPA ", "Failed to Sideload ", "侧载安装 IPA 失败："),
        ("Lỗi cài đặt ", "Failed to Install ", "安装失败："),
        ("Lỗi ký lại ", "Failed to Resign ", "重签名失败："),
        ("Lỗi cập nhật ", "Failed to Update ", "更新失败："),
        ("Lỗi làm mới ", "Failed to Refresh ", "刷新失败："),
        ("Lỗi kích hoạt ", "Failed to Activate ", "激活失败："),
        ("Lỗi tắt kích hoạt ", "Failed to Deactivate ", "停用失败："),
        ("Lỗi sao lưu ", "Failed to Backup ", "备份失败："),
        ("Lỗi khôi phục ", "Failed to Restore ", "恢复失败："),
        ("Lỗi gỡ cài đặt ", "Failed to Remove ", "卸载失败："),
        ("Lỗi bật JIT cho ", "Failed to Enable JIT for ", "开启 JIT 失败："),
        ("Không thể cài đặt ", "Could not install ", "无法安装 "),
        ("Thao tác không thể hoàn tất.", "The operation couldn’t be completed.", "未能完成操作。"),
        ("Không thể kết nối tới máy chủ.", "Could not connect to server.", "无法连接到服务器。"),
        ("Kết nối mạng có vẻ đang bị ngắt.", "The Internet connection appears to be offline.", "似乎已断开与互联网的连接。"),
        ("Không tìm thấy máy chủ với tên miền được chỉ định.", "A server with the specified hostname could not be found.", "找不到使用指定主机名的服务器。"),
        ("Yêu cầu kết nối đã quá thời gian chờ (Timeout).", "The request timed out.", "请求连接超时 (Timeout)。"),
        ("Hãy đảm bảo bạn đang bật Wi-Fi và đã kết nối VPN (StosVPN / WireGuard / LocalDevVPN).", "Make sure you are connected to Wi-Fi and your VPN/StosVPN/LocalDevVPN is enabled.", "请确保已连接 Wi-Fi 且已开启 VPN（StosVPN / WireGuard / LocalDevVPN）。"),
        ("Không thể kết nối với thiết bị. Hãy kiểm tra lại VPN hoặc tệp Pairing.", "Unable to connect to device.", "无法连接到设备，请检查 VPN 或配对文件。"),
        ("Tệp ghép đôi (Pairing file) không hợp lệ hoặc đã hết hạn", "Invalid pairing file", "配对文件 (Pairing file) 无效或已过期"),
        ("Không tìm thấy tệp ghép đôi (Pairing file)", "No pairing file found", "未找到配对文件 (Pairing file)"),
        ("Phiên đăng nhập ID Apple đã hết hạn. Vui lòng đăng nhập lại.", "Your session has expired. Please sign in again.", "Apple ID 登录会话已过期，请重新登录。"),
        ("Đã đạt giới hạn tối đa 10 App ID của tài khoản Apple miễn phí", "Maximum number of App IDs reached", "已达到免费 Apple 账户最多 10 个 App ID 的配额上限"),
        ("Tài khoản miễn phí không thể kích hoạt quá 3 ứng dụng cùng lúc", "You cannot activate more than 3 apps", "免费账户无法同时激活超过 3 个应用"),
        ("Tệp ứng dụng (.ipa) không hợp lệ hoặc bị hỏng.", "The app is invalid.", "应用安装包 (.ipa) 无效或已损坏。"),
        ("Xác thực chữ ký số (Code Signature) thất bại", "Failed to verify code signature", "数字代码签名 (Code Signature) 验证失败"),
        ("Chứng chỉ phát triển đã bị thu hồi (Revoked)", "Certificate has been revoked", "开发者证书已被吊销 (Revoked)"),
        ("Lỗi máy chủ xác thực Anisette", "Anisette error", "Anisette 验证服务器错误"),
        ("Không thể lấy dữ liệu xác thực Anisette", "Failed to fetch Anisette data", "无法获取 Anisette 验证数据"),
        ("ID Ứng dụng còn lại: ", "App IDs Remaining: ", "剩余可用 App ID：")
    ]

    static let sourceAliasToVietnamese: [String: String] = [
        "News": "Tin tức",
        "Sources": "Nguồn",
        "My Apps": "Ứng dụng của tôi",
        "Browse": "Khám phá",
        "Settings": "Cài đặt",
        "Overview": "Tổng quan",
        "Troubleshoot": "Sửa lỗi",
        "Sign in with Apple ID": "Đăng nhập bằng ID Apple",
        "Sign In with Apple ID": "Đăng nhập bằng ID Apple",
        "Sign In": "Đăng nhập",
        "Name": "Họ tên",
        "Type": "Loại tài khoản",
        "Account Type": "Loại tài khoản",
        "Free Developer Account": "Nhà phát triển Miễn phí",
        "Tài khoản Nhà phát triển Miễn phí": "Nhà phát triển Miễn phí",
        "Regular Account": "Tài khoản Miễn phí",
        "Developer Account": "Nhà phát triển",
        "Paid Developer Account": "Nhà phát triển Trả phí",
        "Tài khoản Nhà phát triển Trả phí": "Nhà phát triển Trả phí",
        "Individual": "Cá nhân",
        "Organization": "Tổ chức",
        "Unknown": "Không xác định",
        "Error Log": "Nhật ký lỗi hệ thống",
        "View Error Log": "Xem nhật ký lỗi hệ thống",
        "Clear Cache": "Xóa bộ nhớ đệm (Cache)",
        "Anisette Servers": "Máy chủ Anisette",
        "Anisette Server": "Máy chủ Anisette",
        "Pairing File Management": "Pairing & Thiết bị ghép nối",
        "Manage Pairing File": "Pairing & Thiết bị ghép nối",
        "Reset Pairing File": "Pairing & Thiết bị ghép nối",
        "Pairing File": "Pairing & Thiết bị ghép nối",
        "View Refresh Attempts": "Lịch sử làm mới ứng dụng",
        "Refresh Attempts": "Lịch sử làm mới ứng dụng",
        "Refresh SideJITServer": "Cấu hình máy chủ SideJITServer",
        "Certificate Management": "Quản lý chứng chỉ (Certificate)",
        "Certificates Management": "Quản lý chứng chỉ (Certificate)",
        "User Customizations": "Tùy chỉnh giao diện & người dùng"
    ]

    private static let allTriples: [Triple] = {
        var result = [Triple]()
        result.reserveCapacity(
            part1_commonAndSettings.count +
            part2_pairingAndGeneral.count +
            part3_systemDoctorAndCustomizations.count +
            part4_refreshSideJITNewsAndPipeline.count +
            part5_installedAppsAndBrowse.count +
            part6_anisetteCertsAndErrorLogs.count +
            rawFragments.count
        )
        result.append(contentsOf: part1_commonAndSettings)
        result.append(contentsOf: part2_pairingAndGeneral)
        result.append(contentsOf: part3_systemDoctorAndCustomizations)
        result.append(contentsOf: part4_refreshSideJITNewsAndPipeline)
        result.append(contentsOf: part5_installedAppsAndBrowse)
        result.append(contentsOf: part6_anisetteCertsAndErrorLogs)
        result.append(contentsOf: rawFragments)
        return result
    }()

    static let viToEnExact: [String: String] = {
        var dict = [String: String](minimumCapacity: allTriples.count)
        for (vi, en, _) in allTriples where !vi.isEmpty && !en.isEmpty {
            dict[vi] = en
        }
        return dict
    }()

    static let viToZhExact: [String: String] = {
        var dict = [String: String](minimumCapacity: allTriples.count)
        for (vi, _, zh) in allTriples where !vi.isEmpty && !zh.isEmpty {
            dict[vi] = zh
        }
        return dict
    }()

    static let enToViExact: [String: String] = {
        var map = sourceAliasToVietnamese
        map.reserveCapacity(viToEnExact.count + 40)
        for (vi, en, _) in allTriples where !vi.isEmpty && !en.isEmpty && map[en] == nil {
            map[en] = vi
        }
        return map
    }()

    static let zhToViExact: [String: String] = {
        var map = [String: String](minimumCapacity: allTriples.count)
        for (vi, _, zh) in allTriples where !vi.isEmpty && !zh.isEmpty && map[zh] == nil {
            map[zh] = vi
        }
        return map
    }()

    static let upperToViExact: [String: String] = {
        var map = [String: String](minimumCapacity: allTriples.count * 2)
        let viLocale = Locale(identifier: "vi_VN")
        let enLocale = Locale(identifier: "en_US")
        let zhLocale = Locale(identifier: "zh_CN")
        for (vi, en, zh) in allTriples where vi.count <= 80 {
            let upVi = vi.uppercased(with: viLocale)
            let upEn = en.uppercased(with: enLocale)
            let upZh = zh.uppercased(with: zhLocale)
            if map[upVi] == nil { map[upVi] = vi }
            if map[upEn] == nil { map[upEn] = vi }
            if map[upZh] == nil { map[upZh] = vi }
        }
        for (enAlias, viTarget) in sourceAliasToVietnamese where enAlias.count <= 80 {
            let upAlias = enAlias.uppercased(with: enLocale)
            if map[upAlias] == nil { map[upAlias] = viTarget }
        }
        return map
    }()

    static let sortedViFragments: [Triple] = {
        rawFragments
            .filter { !$0.vi.isEmpty && !$0.en.isEmpty && !$0.zh.isEmpty }
            .sorted { $0.vi.count > $1.vi.count }
    }()

    static let sortedEnFragments: [Triple] = {
        var seen = Set<String>()
        var list = [Triple]()
        for item in rawFragments where !item.vi.isEmpty && !item.en.isEmpty && !item.zh.isEmpty {
            if seen.insert(item.en).inserted {
                list.append(item)
            }
        }
        return list.sorted { $0.en.count > $1.en.count }
    }()

    static let sortedZhFragments: [Triple] = {
        var seen = Set<String>()
        var list = [Triple]()
        for item in rawFragments where !item.vi.isEmpty && !item.en.isEmpty && !item.zh.isEmpty {
            if seen.insert(item.zh).inserted {
                list.append(item)
            }
        }
        return list.sorted { $0.zh.count > $1.zh.count }
    }()

    static let numericUnitFragments: Set<String> = [
        " ngày", " giờ", " phút", " giây", " giây...",
        " days", " hours", " minutes", " seconds", " seconds...",
        " 天", " 小时", " 分钟", " 秒", " 秒..."
    ]
}

public final class LocalizationManager: ObservableObject, @unchecked Sendable {
    public static let shared = LocalizationManager()
    public static let languageDidChangeNotification = Notification.Name("com.sidestore.appLanguageDidChange")

    private static let storageKey = "com.sidestore.selectedAppLanguage"
    private let lock = NSLock()
    private var backingLanguage: AppLanguage

    @Published public private(set) var currentLanguage: AppLanguage

    private init() {
        let savedRaw = UserDefaults.standard.string(forKey: Self.storageKey)
        let resolved = savedRaw.flatMap { AppLanguage(rawValue: $0) } ?? .vi
        self.backingLanguage = resolved
        self.currentLanguage = resolved

        BundleHookManager.shared.activateOnce()

        if Thread.isMainThread {
            AppAutoLocalizer.shared.activateIfNeeded()
        } else {
            DispatchQueue.main.async {
                AppAutoLocalizer.shared.activateIfNeeded()
            }
        }
    }

    public var activeLanguage: AppLanguage {
        lock.lock()
        defer { lock.unlock() }
        return backingLanguage
    }

    public func setLanguage(_ language: AppLanguage) {
        lock.lock()
        let changed = (backingLanguage != language)
        backingLanguage = language
        lock.unlock()

        UserDefaults.standard.set(language.rawValue, forKey: Self.storageKey)

        let applyOnMain = { [weak self] in
            guard let self = self else { return }
            self.objectWillChange.send()
            if self.currentLanguage != language {
                self.currentLanguage = language
            }
            AppAutoLocalizer.shared.activateIfNeeded()
            AppAutoLocalizer.shared.refreshAllOpenWindows(forceReloadDataLists: true)
            if changed {
                NotificationCenter.default.post(name: Self.languageDidChangeNotification, object: language)
            }
            DispatchQueue.main.async {
                AppAutoLocalizer.shared.refreshAllOpenWindows(forceReloadDataLists: false)
            }
        }

        if Thread.isMainThread {
            applyOnMain()
        } else {
            DispatchQueue.main.async(execute: applyOnMain)
        }
    }

    public func translate(_ input: String, to targetLanguage: AppLanguage? = nil) -> String {
        guard !input.isEmpty else { return input }
        let lang = targetLanguage ?? activeLanguage

        if let directExact = resolveExactOrUpper(input, to: lang) {
            return directExact
        }

        let leadingWS = input.prefix(while: { $0 == " " || $0 == "\n" || $0 == "\t" })
        let afterLeading = input.dropFirst(leadingWS.count)
        let trailingWSCount = afterLeading.reversed().prefix(while: { $0 == " " || $0 == "\n" || $0 == "\t" }).count
        let trimmedSub = afterLeading.dropLast(trailingWSCount)

        if !trimmedSub.isEmpty {
            let trimmedStr = String(trimmedSub)
            let trailStr = trailingWSCount > 0 ? String(afterLeading.suffix(trailingWSCount)) : ""

            if trimmedStr.count < input.count, let exactTrimmed = resolveExactOrUpper(trimmedStr, to: lang) {
                return String(leadingWS) + exactTrimmed + trailStr
            }

            for prefix in LocalizationCatalog.preservedPrefixes where trimmedStr.hasPrefix(prefix) {
                let body = String(trimmedStr.dropFirst(prefix.count))
                if let exactBody = resolveExactOrUpper(body, to: lang) {
                    return String(leadingWS) + prefix + exactBody + trailStr
                }
                let fragBody = resolveFragments(body, to: lang)
                if fragBody != body {
                    return String(leadingWS) + prefix + fragBody + trailStr
                }
            }
        }

        return resolveFragments(input, to: lang)
    }

    fileprivate func translateIfRecognized(_ input: String) -> String? {
        guard !input.isEmpty else { return nil }
        let result = translate(input)
        return (result != input) ? result : nil
    }

    private func targetString(fromViKey viKey: String, to lang: AppLanguage) -> String {
        switch lang {
        case .vi: return viKey
        case .en: return LocalizationCatalog.viToEnExact[viKey] ?? viKey
        case .zh: return LocalizationCatalog.viToZhExact[viKey] ?? viKey
        }
    }

    private func resolveExactOrUpper(_ text: String, to lang: AppLanguage) -> String? {
        if LocalizationCatalog.viToEnExact[text] != nil || LocalizationCatalog.viToZhExact[text] != nil {
            return targetString(fromViKey: text, to: lang)
        }
        if let viKey = LocalizationCatalog.enToViExact[text] {
            return targetString(fromViKey: viKey, to: lang)
        }
        if let viKey = LocalizationCatalog.zhToViExact[text] {
            return targetString(fromViKey: viKey, to: lang)
        }
        if text.count >= 2 && text.count <= 80, let baseVi = LocalizationCatalog.upperToViExact[text] {
            let translated = targetString(fromViKey: baseVi, to: lang)
            return lang == .zh ? translated : translated.uppercased(with: lang.locale)
        }
        return nil
    }

    private func resolveFragments(_ text: String, to lang: AppLanguage) -> String {
        var working = text
        switch lang {
        case .en:
            for item in LocalizationCatalog.sortedViFragments where working.contains(item.vi) {
                working = applyFragmentReplacement(in: working, target: item.vi, replacement: item.en)
            }
            for item in LocalizationCatalog.sortedZhFragments where working.contains(item.zh) {
                working = applyFragmentReplacement(in: working, target: item.zh, replacement: item.en)
            }
            for (plural, singular) in [("1 days", "1 day"), ("1 hours", "1 hour"), ("1 minutes", "1 minute"), ("1 seconds", "1 second")] {
                if working.contains(plural) {
                    working = working.replacingOccurrences(of: plural, with: singular)
                }
            }

        case .vi:
            for item in LocalizationCatalog.sortedEnFragments where working.contains(item.en) {
                working = applyFragmentReplacement(in: working, target: item.en, replacement: item.vi)
            }
            for item in LocalizationCatalog.sortedZhFragments where working.contains(item.zh) {
                working = applyFragmentReplacement(in: working, target: item.zh, replacement: item.vi)
            }
            for (enSing, viSing, enPlur) in [
                ("1 day", "1 ngày", "1 days"),
                ("1 hour", "1 giờ", "1 hours"),
                ("1 minute", "1 phút", "1 minutes"),
                ("1 second", "1 giây", "1 seconds")
            ] {
                if working.contains(enSing) && !working.contains(enPlur) {
                    working = working.replacingOccurrences(of: enSing, with: viSing)
                }
            }

        case .zh:
            for item in LocalizationCatalog.sortedViFragments where working.contains(item.vi) {
                working = applyFragmentReplacement(in: working, target: item.vi, replacement: item.zh)
            }
            for item in LocalizationCatalog.sortedEnFragments where working.contains(item.en) {
                working = applyFragmentReplacement(in: working, target: item.en, replacement: item.zh)
            }
            for (enSing, zhSing, enPlur) in [
                ("1 day", "1 天", "1 days"),
                ("1 hour", "1 小时", "1 hours"),
                ("1 minute", "1 分钟", "1 minutes"),
                ("1 second", "1 秒", "1 seconds")
            ] {
                if working.contains(enSing) && !working.contains(enPlur) {
                    working = working.replacingOccurrences(of: enSing, with: zhSing)
                }
            }
        }
        return working
    }

    private func applyFragmentReplacement(in source: String, target: String, replacement: String) -> String {
        if LocalizationCatalog.numericUnitFragments.contains(target) {
            return replaceNumericUnitFragment(in: source, target: target, replacement: replacement)
        }
        return source.replacingOccurrences(of: target, with: replacement)
    }

    private func replaceNumericUnitFragment(in source: String, target: String, replacement: String) -> String {
        var result = ""
        var searchStart = source.startIndex

        while let range = source.range(of: target, range: searchStart..<source.endIndex) {
            result.append(contentsOf: source[searchStart..<range.lowerBound])
            if range.lowerBound > source.startIndex, source[source.index(before: range.lowerBound)].isNumber {
                result.append(contentsOf: replacement)
            } else {
                result.append(contentsOf: target)
            }
            searchStart = range.upperBound
        }

        result.append(contentsOf: source[searchStart..<source.endIndex])
        return result
    }
}

private final class BundleHookManager: @unchecked Sendable {
    static let shared = BundleHookManager()

    private let lock = NSLock()
    private var isHooked = false
    private var tlsKey: pthread_key_t = 0
    private let appBundlePathPrefix: String

    private init() {
        pthread_key_create(&tlsKey, nil)
        self.appBundlePathPrefix = Bundle.main.bundlePath
    }

    func activateOnce() {
        lock.lock()
        defer { lock.unlock() }
        guard !isHooked else { return }
        isHooked = true
        Bundle.sidestore_swizzleLocalizedStringOnce()
    }

    var isReentering: Bool {
        get { pthread_getspecific(tlsKey) != nil }
        set { pthread_setspecific(tlsKey, newValue ? UnsafeMutableRawPointer(bitPattern: 1) : nil) }
    }

    func shouldInterceptBundle(_ bundle: Bundle) -> Bool {
        bundle === Bundle.main || bundle.bundlePath.hasPrefix(appBundlePathPrefix)
    }
}

private extension Bundle {
    static func sidestore_swizzleLocalizedStringOnce() {
        guard let originalMethod = class_getInstanceMethod(Bundle.self, #selector(Bundle.localizedString(forKey:value:table:))),
              let swizzledMethod = class_getInstanceMethod(Bundle.self, #selector(Bundle.sidestore_localizedString(forKey:value:table:))) else {
            return
        }
        method_exchangeImplementations(originalMethod, swizzledMethod)
    }

    @objc func sidestore_localizedString(forKey key: String, value: String?, table tableName: String?) -> String {
        guard !BundleHookManager.shared.isReentering,
              BundleHookManager.shared.shouldInterceptBundle(self) else {
            return self.sidestore_localizedString(forKey: key, value: value, table: tableName)
        }

        BundleHookManager.shared.isReentering = true
        let systemResult = self.sidestore_localizedString(forKey: key, value: value, table: tableName)
        BundleHookManager.shared.isReentering = false

        let translatedFromKey = LocalizationManager.shared.translate(key)
        if translatedFromKey != key {
            return translatedFromKey
        }
        if let val = value, !val.isEmpty, val != "com.sidestore.SystemLocalizedStringNotFound" {
            let translatedFromVal = LocalizationManager.shared.translate(val)
            if translatedFromVal != val {
                return translatedFromVal
            }
        }
        if systemResult != "com.sidestore.SystemLocalizedStringNotFound" {
            return LocalizationManager.shared.translate(systemResult)
        }
        return systemResult
    }
}

private enum SwiftUILocalizedKeyExtractor {
    static func extractString(from key: LocalizedStringKey) -> String {
        let mirror = Mirror(reflecting: key)
        var rawKey = ""
        var arguments: [Any] = []

        for child in mirror.children {
            if child.label == "key", let str = child.value as? String {
                rawKey = str
            } else if child.label == "arguments" {
                for argChild in Mirror(reflecting: child.value).children {
                    var extractedArg: Any?
                    for prop in Mirror(reflecting: argChild.value).children {
                        if prop.label == "storage" {
                            for storageChild in Mirror(reflecting: prop.value).children where storageChild.label == "value" {
                                extractedArg = Mirror(reflecting: storageChild.value).children.first?.value
                            }
                        } else if prop.label == "value" {
                            extractedArg = prop.value
                        }
                    }
                    if let arg = extractedArg {
                        arguments.append(arg)
                    }
                }
            }
        }

        guard !rawKey.isEmpty else { return "" }

        if !arguments.isEmpty {
            var reconstructed = rawKey
            let specifiers = ["%@", "%lld", "%ld", "%d", "%u", "%llu", "%lu", "%f", "%lf"]
            for arg in arguments {
                let argString = LocalizationManager.shared.translate(String(describing: arg))
                var earliestRange: Range<String.Index>?
                for spec in specifiers {
                    if let r = reconstructed.range(of: spec),
                       earliestRange == nil || r.lowerBound < earliestRange!.lowerBound {
                        earliestRange = r
                    }
                }
                if let rangeToReplace = earliestRange {
                    reconstructed.replaceSubrange(rangeToReplace, with: argString)
                }
            }
            return reconstructed
        }

        return rawKey
    }

    static func translateKey(_ key: LocalizedStringKey) -> String {
        let extracted = extractString(from: key)
        return extracted.isEmpty ? "" : LocalizationManager.shared.translate(extracted)
    }

    static func createTranslatedMarkdownOrVerbatimText(_ rawString: String) -> Text {
        let translated = LocalizationManager.shared.translate(rawString)
        if #available(iOS 15.0, tvOS 15.0, *), translated.contains("**") {
            let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
            if let attributed = try? AttributedString(markdown: translated, options: options) {
                return Text(attributed)
            }
        }
        return Text(verbatim: translated)
    }
}

public struct ReactiveLocalizedTextView: SwiftUI.View {
    private let rawSource: String
    @ObservedObject private var manager = LocalizationManager.shared

    public init(_ rawSource: String) {
        self.rawSource = rawSource
    }

    public var body: some SwiftUI.View {
        let _ = manager.currentLanguage
        return SwiftUILocalizedKeyExtractor.createTranslatedMarkdownOrVerbatimText(rawSource)
    }
}

private struct SwiftUILanguageObserverModifier: SwiftUI.ViewModifier {
    let recreateSubtree: Bool
    @ObservedObject private var manager = LocalizationManager.shared

    @SwiftUI.ViewBuilder
    func body(content: Content) -> some SwiftUI.View {
        if recreateSubtree {
            content
                .environment(\.locale, manager.currentLanguage.locale)
                .id(manager.currentLanguage.rawValue)
        } else {
            content
                .environment(\.locale, manager.currentLanguage.locale)
        }
    }
}

public extension SwiftUI.View {
    func observeAppLanguage(recreateSubtree: Bool = false) -> some SwiftUI.View {
        self.modifier(SwiftUILanguageObserverModifier(recreateSubtree: recreateSubtree))
    }
}

public extension Text {
    init(
        _ key: LocalizedStringKey,
        tableName: String? = nil,
        bundle: Bundle? = nil,
        comment: StaticString? = nil
    ) {
        let extracted = SwiftUILocalizedKeyExtractor.extractString(from: key)
        self = extracted.isEmpty
            ? Text(verbatim: "")
            : SwiftUILocalizedKeyExtractor.createTranslatedMarkdownOrVerbatimText(extracted)
    }

    init<S>(_ content: S) where S: StringProtocol {
        self = SwiftUILocalizedKeyExtractor.createTranslatedMarkdownOrVerbatimText(String(content))
    }
}

public extension SwiftUI.Button where Label == Text {
    init(_ titleKey: LocalizedStringKey, action: @escaping () -> Void) {
        self.init(action: action) { Text(verbatim: SwiftUILocalizedKeyExtractor.translateKey(titleKey)) }
    }

    init<S>(_ title: S, action: @escaping () -> Void) where S: StringProtocol {
        self.init(action: action) { Text(verbatim: LocalizationManager.shared.translate(String(title))) }
    }

    @available(iOS 15.0, tvOS 15.0, *)
    init(_ titleKey: LocalizedStringKey, role: ButtonRole?, action: @escaping () -> Void) {
        self.init(role: role, action: action) { Text(verbatim: SwiftUILocalizedKeyExtractor.translateKey(titleKey)) }
    }

    @available(iOS 15.0, tvOS 15.0, *)
    init<S>(_ title: S, role: ButtonRole?, action: @escaping () -> Void) where S: StringProtocol {
        self.init(role: role, action: action) { Text(verbatim: LocalizationManager.shared.translate(String(title))) }
    }
}

public extension Label where Title == Text, Icon == Image {
    init(_ titleKey: LocalizedStringKey, systemImage name: String) {
        let translated = SwiftUILocalizedKeyExtractor.translateKey(titleKey)
        self.init { Text(verbatim: translated) } icon: { Image(systemName: name) }
    }

    init<S>(_ title: S, systemImage name: String) where S: StringProtocol {
        let translated = LocalizationManager.shared.translate(String(title))
        self.init { Text(verbatim: translated) } icon: { Image(systemName: name) }
    }
}

public extension Toggle where Label == Text {
    init(_ titleKey: LocalizedStringKey, isOn: Binding<Bool>) {
        let translated = SwiftUILocalizedKeyExtractor.translateKey(titleKey)
        self.init(isOn: isOn) { Text(verbatim: translated) }
    }

    init<S>(_ title: S, isOn: Binding<Bool>) where S: StringProtocol {
        let translated = LocalizationManager.shared.translate(String(title))
        self.init(isOn: isOn) { Text(verbatim: translated) }
    }
}

public extension TextField where Label == Text {
    init(_ titleKey: LocalizedStringKey, text: Binding<String>) {
        let translated = SwiftUILocalizedKeyExtractor.translateKey(titleKey)
        self.init(text: text) { Text(verbatim: translated) }
    }

    init<S>(_ title: S, text: Binding<String>) where S: StringProtocol {
        let translated = LocalizationManager.shared.translate(String(title))
        self.init(text: text) { Text(verbatim: translated) }
    }
}

public extension SecureField where Label == Text {
    init(_ titleKey: LocalizedStringKey, text: Binding<String>) {
        let translated = SwiftUILocalizedKeyExtractor.translateKey(titleKey)
        self.init(text: text) { Text(verbatim: translated) }
    }

    init<S>(_ title: S, text: Binding<String>) where S: StringProtocol {
        let translated = LocalizationManager.shared.translate(String(title))
        self.init(text: text) { Text(verbatim: translated) }
    }
}

final class AppAutoLocalizer: @unchecked Sendable {
    static let shared = AppAutoLocalizer()

    private var isActivated = false
    fileprivate var isPerformingInternalSetter = false

    fileprivate static var originalTextKey: UInt8 = 0
    fileprivate static var originalAttrTextKey: UInt8 = 0
    fileprivate static var originalPlaceholderKey: UInt8 = 0
    fileprivate static var originalNavTitleKey: UInt8 = 0
    fileprivate static var originalButtonTitlesKey: UInt8 = 0
    fileprivate static var originalButtonAttrTitlesKey: UInt8 = 0
    fileprivate static var originalButtonConfigTitleKey: UInt8 = 0
    fileprivate static var originalButtonConfigSubtitleKey: UInt8 = 0
    fileprivate static var originalSegmentTitlesKey: UInt8 = 0
    fileprivate static var originalAlertTitleKey: UInt8 = 0
    fileprivate static var originalAlertMessageKey: UInt8 = 0

    private init() {}

    func activateIfNeeded() {
        guard Thread.isMainThread else {
            DispatchQueue.main.async { [weak self] in self?.activateIfNeeded() }
            return
        }
        guard !isActivated else { return }
        isActivated = true

        BundleHookManager.shared.activateOnce()
        UIKitSwizzleEngine.installAllHooksOnce()

        NotificationCenter.default.addObserver(
            forName: UIApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.refreshAllOpenWindows(forceReloadDataLists: false)
        }

        refreshAllOpenWindows(forceReloadDataLists: false)
    }

    private func isSettingsViewController(_ responder: UIResponder?) -> Bool {
        guard let responder = responder else { return false }
        let clsName = NSStringFromClass(type(of: responder))
        return clsName == "SettingsViewController" || clsName.hasSuffix(".SettingsViewController")
    }

    fileprivate func isLocalizableLeafView(_ view: UIView) -> Bool {
        view is UILabel ||
        view is UIButton ||
        view is UITextField ||
        view is UITextView ||
        view is UISearchBar ||
        view is UISegmentedControl ||
        view is UINavigationBar ||
        view is UITabBar
    }

    fileprivate func shouldIgnoreView(_ view: UIView) -> Bool {
        if let window = view.window {
            let winClass = NSStringFromClass(type(of: window))
            if winClass.contains("Keyboard") || winClass.contains("TextEffects") {
                return true
            }
        }

        let selfClass = NSStringFromClass(type(of: view))
        if selfClass.hasPrefix("_UIStatusBar") || selfClass.hasPrefix("UIKeyboard") || selfClass.hasPrefix("TUICandidate") {
            return true
        }

        if view is UILabel {
            var parent = view.superview
            while let current = parent {
                if current is UITextField {
                    return !selfClass.contains("Placeholder")
                }
                parent = current.superview
            }
        }

        return false
    }

    func refreshAllOpenWindows(forceReloadDataLists: Bool = false) {
        guard Thread.isMainThread else { return }

        let windows: [UIWindow]
        if #available(iOS 15.0, tvOS 15.0, *) {
            windows = UIApplication.shared.connectedScenes
                .compactMap { $0 as? UIWindowScene }
                .flatMap { $0.windows }
        } else {
            windows = UIApplication.shared.windows
        }

        var visitedVCs = Set<ObjectIdentifier>()

        for window in windows {
            let winClass = NSStringFromClass(type(of: window))
            if winClass.contains("Keyboard") || winClass.contains("TextEffects") {
                continue
            }
            if let rootVC = window.rootViewController {
                localizeViewControllerHierarchy(
                    rootVC,
                    visited: &visitedVCs,
                    forceReloadDataLists: forceReloadDataLists
                )
            }
            localizeViewHierarchy(
                window,
                skipSettingsCustomTable: true,
                forceReloadDataLists: forceReloadDataLists
            )
        }
    }

    func localizeViewController(_ vc: UIViewController, forceReloadDataLists: Bool = false) {
        guard Thread.isMainThread else { return }

        if let tabBarItem = vc.tabBarItem {
            localizeBarItem(tabBarItem)
        }
        if let items = vc.tabBarController?.tabBar.items {
            items.forEach { localizeBarItem($0) }
        }
        if let asTabBar = vc as? UITabBarController, let items = asTabBar.tabBar.items {
            items.forEach { localizeBarItem($0) }
        }

        localizeNavigationItem(vc.navigationItem)

        if let alert = vc as? UIAlertController {
            localizeAlertController(alert)
        }

        if isSettingsViewController(vc) {
            return
        }

        if vc.isViewLoaded {
            localizeViewHierarchy(
                vc.view,
                skipSettingsCustomTable: true,
                forceReloadDataLists: forceReloadDataLists
            )
            vc.view.setNeedsLayout()
            if vc.view.window != nil {
                vc.view.layoutIfNeeded()
            }
        }
    }

    private func localizeViewControllerHierarchy(
        _ vc: UIViewController,
        visited: inout Set<ObjectIdentifier>,
        forceReloadDataLists: Bool
    ) {
        guard visited.insert(ObjectIdentifier(vc)).inserted else { return }

        localizeViewController(vc, forceReloadDataLists: forceReloadDataLists)

        for child in vc.children {
            localizeViewControllerHierarchy(child, visited: &visited, forceReloadDataLists: forceReloadDataLists)
        }
        if let tabBarController = vc as? UITabBarController, let allTabVCs = tabBarController.viewControllers {
            for tabVC in allTabVCs {
                localizeViewControllerHierarchy(tabVC, visited: &visited, forceReloadDataLists: forceReloadDataLists)
            }
        }
        if let navController = vc as? UINavigationController {
            localizeViewHierarchy(navController.navigationBar, skipSettingsCustomTable: true, forceReloadDataLists: false)
            for stackedVC in navController.viewControllers {
                localizeViewControllerHierarchy(stackedVC, visited: &visited, forceReloadDataLists: forceReloadDataLists)
            }
        }
        if let splitVC = vc as? UISplitViewController {
            for subVC in splitVC.viewControllers {
                localizeViewControllerHierarchy(subVC, visited: &visited, forceReloadDataLists: forceReloadDataLists)
            }
        }
        if let presented = vc.presentedViewController {
            localizeViewControllerHierarchy(presented, visited: &visited, forceReloadDataLists: forceReloadDataLists)
        }
    }

    fileprivate func localizeAlertController(_ alert: UIAlertController) {
        if let title = alert.title, !title.isEmpty {
            let base = captureOrResolveBaseText(for: alert, key: &Self.originalAlertTitleKey, incoming: title)
            let translated = LocalizationManager.shared.translate(base)
            if alert.title != translated {
                performInternal { alert.title = translated }
            }
        }
        if let message = alert.message, !message.isEmpty {
            let base = captureOrResolveBaseText(for: alert, key: &Self.originalAlertMessageKey, incoming: message)
            let translated = LocalizationManager.shared.translate(base)
            if alert.message != translated {
                performInternal { alert.message = translated }
            }
        }
        if alert.isViewLoaded {
            localizeViewHierarchy(alert.view, skipSettingsCustomTable: false, forceReloadDataLists: false)
        }
    }

    fileprivate func localizeBarItem(_ item: UIBarItem) {
        guard let currentTitle = item.title, !currentTitle.isEmpty else { return }
        let base = captureOrResolveBaseText(for: item, key: &Self.originalTextKey, incoming: currentTitle)
        let translated = LocalizationManager.shared.translate(base)
        if item.title != translated {
            performInternal { item.title = translated }
        }
    }

    fileprivate func localizeNavigationItem(_ navItem: UINavigationItem) {
        if let title = navItem.title, !title.isEmpty {
            let base = captureOrResolveBaseText(for: navItem, key: &Self.originalNavTitleKey, incoming: title)
            let translated = LocalizationManager.shared.translate(base)
            if navItem.title != translated {
                performInternal { navItem.title = translated }
            }
        }
        if let titleView = navItem.titleView {
            localizeViewHierarchy(titleView, skipSettingsCustomTable: false, forceReloadDataLists: false)
        }
        navItem.backBarButtonItem.map { localizeBarItem($0) }
        navItem.leftBarButtonItems?.forEach {
            localizeBarItem($0)
            if let customView = $0.customView {
                localizeViewHierarchy(customView, skipSettingsCustomTable: false, forceReloadDataLists: false)
            }
        }
        navItem.rightBarButtonItems?.forEach {
            localizeBarItem($0)
            if let customView = $0.customView {
                localizeViewHierarchy(customView, skipSettingsCustomTable: false, forceReloadDataLists: false)
            }
        }
        if let searchController = navItem.searchController {
            localizeSearchBar(searchController.searchBar)
        }
    }

    fileprivate func localizeSearchBar(_ searchBar: UISearchBar) {
        if let placeholder = searchBar.placeholder, !placeholder.isEmpty {
            let base = captureOrResolveBaseText(for: searchBar, key: &Self.originalPlaceholderKey, incoming: placeholder)
            let translated = LocalizationManager.shared.translate(base)
            if searchBar.placeholder != translated {
                performInternal { searchBar.placeholder = translated }
            }
        }
        if let prompt = searchBar.prompt, !prompt.isEmpty {
            let translated = LocalizationManager.shared.translate(prompt)
            if searchBar.prompt != translated {
                performInternal { searchBar.prompt = translated }
            }
        }
    }

    fileprivate func localizeSingleView(_ view: UIView) {
        guard isLocalizableLeafView(view), !shouldIgnoreView(view) else { return }

        if let label = view as? UILabel {
            localizeLabelSafely(label)
        } else if let button = view as? UIButton {
            localizeButtonSafely(button)
        } else if let textField = view as? UITextField {
            localizeTextFieldPlaceholder(textField)
        } else if let textView = view as? UITextView {
            localizeReadOnlyTextViewSafely(textView)
        } else if let searchBar = view as? UISearchBar {
            localizeSearchBar(searchBar)
        } else if let segmented = view as? UISegmentedControl {
            localizeSegmentedControl(segmented)
        } else if let navBar = view as? UINavigationBar {
            navBar.items?.forEach { localizeNavigationItem($0) }
        } else if let tabBar = view as? UITabBar {
            tabBar.items?.forEach { localizeBarItem($0) }
        }
    }

    private func canSafelyReloadDataSource(_ dataSource: AnyObject?) -> Bool {
        guard let ds = dataSource else { return false }
        let className = NSStringFromClass(type(of: ds))
        return !className.contains("DiffableDataSource")
    }

    private func localizeViewHierarchy(
        _ view: UIView,
        skipSettingsCustomTable: Bool,
        forceReloadDataLists: Bool
    ) {
        if skipSettingsCustomTable, isSettingsViewController(view.next) {
            return
        }
        if shouldIgnoreView(view) {
            return
        }

        localizeSingleView(view)

        if let tableView = view as? UITableView {
            if let header = tableView.tableHeaderView {
                localizeViewHierarchy(header, skipSettingsCustomTable: skipSettingsCustomTable, forceReloadDataLists: false)
            }
            if let footer = tableView.tableFooterView {
                localizeViewHierarchy(footer, skipSettingsCustomTable: skipSettingsCustomTable, forceReloadDataLists: false)
            }
            if forceReloadDataLists && !belongsToSettingsViewController(tableView) && canSafelyReloadDataSource(tableView.dataSource) {
                tableView.reloadData()
            }
            for cell in tableView.visibleCells {
                localizeViewHierarchy(cell, skipSettingsCustomTable: skipSettingsCustomTable, forceReloadDataLists: false)
            }
            tableView.setNeedsLayout()
        } else if let collectionView = view as? UICollectionView {
            if forceReloadDataLists && !collectionView.isHidden && !belongsToSettingsViewController(collectionView) && canSafelyReloadDataSource(collectionView.dataSource) {
                collectionView.reloadData()
            }
            for cell in collectionView.visibleCells {
                localizeViewHierarchy(cell, skipSettingsCustomTable: skipSettingsCustomTable, forceReloadDataLists: false)
            }
            collectionView.setNeedsLayout()
        }

        for subview in view.subviews {
            localizeViewHierarchy(
                subview,
                skipSettingsCustomTable: skipSettingsCustomTable,
                forceReloadDataLists: forceReloadDataLists
            )
        }
    }

    private func belongsToSettingsViewController(_ view: UIView) -> Bool {
        var responder: UIResponder? = view.next
        while let current = responder {
            if isSettingsViewController(current) { return true }
            responder = current.next
        }
        return false
    }

    fileprivate func localizeLabelSafely(_ label: UILabel) {
        guard !shouldIgnoreView(label) else { return }

        if let attr = label.attributedText, attr.length > 0, attr.string.contains("\u{FFFC}") {
            let baseAttr = captureOrResolveBaseAttributedText(for: label, incoming: attr)
            let updatedAttr = translateAttributedStringPreservingAttachments(baseAttr)
            if updatedAttr.string != attr.string {
                performInternal { label.attributedText = updatedAttr }
            }
            return
        }

        guard let current = label.text, !current.isEmpty else { return }
        let base = captureOrResolveBaseText(for: label, key: &Self.originalTextKey, incoming: current)
        let translated = LocalizationManager.shared.translate(base)
        guard translated != current else { return }

        performInternal {
            if let currentAttr = label.attributedText, currentAttr.length > 0 {
                label.attributedText = translateAttributedStringPreservingStyle(currentAttr, forcedBaseString: base)
            } else {
                label.text = translated
            }
        }
    }

    fileprivate func localizeReadOnlyTextViewSafely(_ textView: UITextView) {
        guard !textView.isEditable, !shouldIgnoreView(textView),
              let current = textView.text, !current.isEmpty else { return }

        let base = captureOrResolveBaseText(for: textView, key: &Self.originalTextKey, incoming: current)
        let translated = LocalizationManager.shared.translate(base)
        guard translated != current else { return }

        performInternal {
            if let attr = textView.attributedText, attr.length > 0 {
                textView.attributedText = translateAttributedStringPreservingStyle(attr, forcedBaseString: base)
            } else {
                textView.text = translated
            }
        }
    }

    fileprivate func localizeButtonSafely(_ button: UIButton) {
        guard !shouldIgnoreView(button) else { return }

        if #available(iOS 15.0, tvOS 15.0, *), var config = button.configuration {
            var didModifyConfig = false
            if let title = config.title, !title.isEmpty {
                let baseTitle = captureOrResolveBaseText(for: button, key: &Self.originalButtonConfigTitleKey, incoming: title)
                let translated = LocalizationManager.shared.translate(baseTitle)
                if translated != title {
                    config.title = translated
                    didModifyConfig = true
                }
            }
            if let subtitle = config.subtitle, !subtitle.isEmpty {
                let baseSub = captureOrResolveBaseText(for: button, key: &Self.originalButtonConfigSubtitleKey, incoming: subtitle)
                let translatedSub = LocalizationManager.shared.translate(baseSub)
                if translatedSub != subtitle {
                    config.subtitle = translatedSub
                    didModifyConfig = true
                }
            }
            if didModifyConfig {
                performInternal {
                    UIView.performWithoutAnimation {
                        button.configuration = config
                        button.layoutIfNeeded()
                    }
                }
            }
        }

        for state: UIControl.State in [.normal, .highlighted, .selected, .disabled] {
            if let attrTitle = button.attributedTitle(for: state), attrTitle.length > 0 {
                let baseAttr = captureOrResolveButtonAttributedTitle(for: button, state: state, incoming: attrTitle)
                let translatedAttr = baseAttr.string.contains("\u{FFFC}")
                    ? translateAttributedStringPreservingAttachments(baseAttr)
                    : translateAttributedStringPreservingStyle(baseAttr, forcedBaseString: baseAttr.string)
                if translatedAttr.string != attrTitle.string {
                    performInternal {
                        UIView.performWithoutAnimation {
                            button.setAttributedTitle(translatedAttr, for: state)
                            button.layoutIfNeeded()
                        }
                    }
                }
            }

            if let current = button.title(for: state), !current.isEmpty {
                let base = captureOrResolveButtonTitle(for: button, state: state, incoming: current)
                let translated = LocalizationManager.shared.translate(base)
                if translated != current {
                    performInternal {
                        UIView.performWithoutAnimation {
                            button.setTitle(translated, for: state)
                            button.layoutIfNeeded()
                        }
                    }
                }
            }
        }

        if let titleLabel = button.titleLabel {
            localizeLabelSafely(titleLabel)
        }
    }

    fileprivate func localizeTextFieldPlaceholder(_ textField: UITextField) {
        guard let placeholder = textField.placeholder, !placeholder.isEmpty else { return }
        let base = captureOrResolveBaseText(for: textField, key: &Self.originalPlaceholderKey, incoming: placeholder)
        let translated = LocalizationManager.shared.translate(base)
        if translated != placeholder {
            performInternal { textField.placeholder = translated }
        }
    }

    private func localizeSegmentedControl(_ segmented: UISegmentedControl) {
        var dict = (objc_getAssociatedObject(segmented, &Self.originalSegmentTitlesKey) as? [Int: String]) ?? [:]
        var didUpdateDict = false

        for idx in 0..<segmented.numberOfSegments {
            guard let segTitle = segmented.titleForSegment(at: idx), !segTitle.isEmpty else { continue }
            let base: String
            if let saved = dict[idx], matchesSavedString(incoming: segTitle, saved: saved) {
                base = saved
            } else {
                base = segTitle
                dict[idx] = segTitle
                didUpdateDict = true
            }

            let translated = LocalizationManager.shared.translate(base)
            if translated != segTitle {
                performInternal { segmented.setTitle(translated, forSegmentAt: idx) }
            }
        }

        if didUpdateDict {
            objc_setAssociatedObject(segmented, &Self.originalSegmentTitlesKey, dict, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        }
    }

    fileprivate func translateAttributedStringPreservingAttachments(
        _ attr: NSAttributedString,
        to targetLanguage: AppLanguage? = nil
    ) -> NSAttributedString {
        guard attr.length > 0 else { return attr }
        let mutable = NSMutableAttributedString()
        attr.enumerateAttributes(in: NSRange(location: 0, length: attr.length), options: []) { attrs, range, _ in
            if attrs[.attachment] != nil {
                mutable.append(attr.attributedSubstring(from: range))
            } else {
                let rawSub = (attr.string as NSString).substring(with: range)
                if rawSub.contains("\u{FFFC}") {
                    let joined = rawSub
                        .components(separatedBy: "\u{FFFC}")
                        .map { LocalizationManager.shared.translate($0, to: targetLanguage) }
                        .joined(separator: "\u{FFFC}")
                    mutable.append(NSAttributedString(string: joined, attributes: attrs))
                } else {
                    mutable.append(NSAttributedString(
                        string: LocalizationManager.shared.translate(rawSub, to: targetLanguage),
                        attributes: attrs
                    ))
                }
            }
        }
        return mutable
    }

    fileprivate func translateAttributedStringPreservingStyle(
        _ attr: NSAttributedString,
        forcedBaseString: String? = nil,
        to targetLanguage: AppLanguage? = nil
    ) -> NSAttributedString {
        guard attr.length > 0 else { return attr }
        if attr.string.contains("\u{FFFC}") {
            return translateAttributedStringPreservingAttachments(attr, to: targetLanguage)
        }

        let fullRaw = forcedBaseString ?? attr.string
        let fullTranslated = LocalizationManager.shared.translate(fullRaw, to: targetLanguage)

        var rangeCheck = NSRange(location: 0, length: 0)
        _ = attr.attributes(at: 0, effectiveRange: &rangeCheck)
        if rangeCheck.length == attr.length {
            guard fullTranslated != attr.string else { return attr }
            return NSAttributedString(string: fullTranslated, attributes: attr.attributes(at: 0, effectiveRange: nil))
        }

        let mutable = NSMutableAttributedString()
        var didChangeAnyRun = false
        attr.enumerateAttributes(in: NSRange(location: 0, length: attr.length), options: []) { attrs, range, _ in
            let subRaw = (attr.string as NSString).substring(with: range)
            let subTranslated = LocalizationManager.shared.translate(subRaw, to: targetLanguage)
            if subTranslated != subRaw { didChangeAnyRun = true }
            mutable.append(NSAttributedString(string: subTranslated, attributes: attrs))
        }

        if didChangeAnyRun { return mutable }
        if fullTranslated != attr.string {
            return NSAttributedString(string: fullTranslated, attributes: attr.attributes(at: 0, effectiveRange: nil))
        }
        return attr
    }

    private func matchesSavedString(incoming: String, saved: String) -> Bool {
        if incoming == saved { return true }
        for lang in AppLanguage.allCases {
            if incoming == LocalizationManager.shared.translate(saved, to: lang) {
                return true
            }
        }
        return false
    }

    private func matchesSavedAttributedString(incoming: String, saved: NSAttributedString) -> Bool {
        if incoming == saved.string { return true }
        let hasAttachment = saved.string.contains("\u{FFFC}")
        for lang in AppLanguage.allCases {
            let candidate = hasAttachment
                ? translateAttributedStringPreservingAttachments(saved, to: lang).string
                : LocalizationManager.shared.translate(saved.string, to: lang)
            if incoming == candidate {
                return true
            }
        }
        return false
    }

    fileprivate func captureOrResolveBaseText(for object: AnyObject, key: UnsafeRawPointer, incoming: String) -> String {
        if let saved = objc_getAssociatedObject(object, key) as? String,
           matchesSavedString(incoming: incoming, saved: saved) {
            return saved
        }
        objc_setAssociatedObject(object, key, incoming, .OBJC_ASSOCIATION_COPY_NONATOMIC)
        return incoming
    }

    fileprivate func captureOrResolveBaseAttributedText(for object: AnyObject, incoming: NSAttributedString) -> NSAttributedString {
        if let saved = objc_getAssociatedObject(object, &Self.originalAttrTextKey) as? NSAttributedString,
           matchesSavedAttributedString(incoming: incoming.string, saved: saved) {
            return saved
        }
        let copy = NSAttributedString(attributedString: incoming)
        objc_setAssociatedObject(object, &Self.originalAttrTextKey, copy, .OBJC_ASSOCIATION_COPY_NONATOMIC)
        return copy
    }

    fileprivate func captureOrResolveButtonTitle(for button: UIButton, state: UIControl.State, incoming: String) -> String {
        var dict = (objc_getAssociatedObject(button, &Self.originalButtonTitlesKey) as? [UInt: String]) ?? [:]
        if let saved = dict[state.rawValue],
           matchesSavedString(incoming: incoming, saved: saved) {
            return saved
        }
        dict[state.rawValue] = incoming
        objc_setAssociatedObject(button, &Self.originalButtonTitlesKey, dict, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        return incoming
    }

    fileprivate func captureOrResolveButtonAttributedTitle(
        for button: UIButton,
        state: UIControl.State,
        incoming: NSAttributedString
    ) -> NSAttributedString {
        var dict = (objc_getAssociatedObject(button, &Self.originalButtonAttrTitlesKey) as? [UInt: NSAttributedString]) ?? [:]
        if let saved = dict[state.rawValue],
           matchesSavedAttributedString(incoming: incoming.string, saved: saved) {
            return saved
        }
        let copy = NSAttributedString(attributedString: incoming)
        dict[state.rawValue] = copy
        objc_setAssociatedObject(button, &Self.originalButtonAttrTitlesKey, dict, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        return copy
    }

    fileprivate func performInternal(_ block: () -> Void) {
        let previous = isPerformingInternalSetter
        isPerformingInternalSetter = true
        block()
        isPerformingInternalSetter = previous
    }
}

private enum UIKitSwizzleEngine {
    private static var didInstall = false

    static func installAllHooksOnce() {
        guard !didInstall else { return }
        didInstall = true

        swizzleInstance(UILabel.self, #selector(setter: UILabel.text), #selector(UILabel.sidestore_setText(_:)))
        swizzleInstance(UILabel.self, #selector(setter: UILabel.attributedText), #selector(UILabel.sidestore_setAttributedText(_:)))
        swizzleInstance(UIButton.self, #selector(UIButton.setTitle(_:for:)), #selector(UIButton.sidestore_setTitle(_:for:)))
        swizzleInstance(UIButton.self, #selector(UIButton.setAttributedTitle(_:for:)), #selector(UIButton.sidestore_setAttributedTitle(_:for:)))
        swizzleInstance(UIView.self, #selector(UIView.didMoveToWindow), #selector(UIView.sidestore_loc_didMoveToWindow))
        swizzleInstance(UIBarItem.self, #selector(setter: UIBarItem.title), #selector(UIBarItem.sidestore_setBarTitle(_:)))
        swizzleInstance(UINavigationItem.self, #selector(setter: UINavigationItem.title), #selector(UINavigationItem.sidestore_setNavTitle(_:)))
        swizzleInstance(UITextField.self, #selector(setter: UITextField.placeholder), #selector(UITextField.sidestore_setPlaceholder(_:)))
        swizzleInstance(UISearchBar.self, #selector(setter: UISearchBar.placeholder), #selector(UISearchBar.sidestore_setSearchPlaceholder(_:)))
        swizzleInstance(UIViewController.self, #selector(UIViewController.viewWillAppear(_:)), #selector(UIViewController.sidestore_loc_viewWillAppear(_:)))
        swizzleInstance(UIViewController.self, #selector(UIViewController.viewDidLoad), #selector(UIViewController.sidestore_loc_viewDidLoad))
        swizzleClass(UIAlertAction.self, #selector(UIAlertAction.init(title:style:handler:)), #selector(UIAlertAction.sidestore_action(title:style:handler:)))
    }

    private static func swizzleInstance(_ cls: AnyClass, _ original: Selector, _ replacement: Selector) {
        guard let origMethod = class_getInstanceMethod(cls, original),
              let replMethod = class_getInstanceMethod(cls, replacement) else { return }
        if class_addMethod(cls, original, method_getImplementation(replMethod), method_getTypeEncoding(replMethod)) {
            class_replaceMethod(cls, replacement, method_getImplementation(origMethod), method_getTypeEncoding(origMethod))
        } else {
            method_exchangeImplementations(origMethod, replMethod)
        }
    }

    private static func swizzleClass(_ cls: AnyClass, _ original: Selector, _ replacement: Selector) {
        guard let metaCls = object_getClass(cls),
              let origMethod = class_getClassMethod(cls, original),
              let replMethod = class_getClassMethod(cls, replacement) else { return }
        if class_addMethod(metaCls, original, method_getImplementation(replMethod), method_getTypeEncoding(replMethod)) {
            class_replaceMethod(metaCls, replacement, method_getImplementation(origMethod), method_getTypeEncoding(origMethod))
        } else {
            method_exchangeImplementations(origMethod, replMethod)
        }
    }
}

private extension UIAlertAction {
    @objc class func sidestore_action(
        title: String?,
        style: UIAlertAction.Style,
        handler: ((UIAlertAction) -> Void)?
    ) -> UIAlertAction {
        let localizedTitle = title.map { LocalizationManager.shared.translate($0) }
        return self.sidestore_action(title: localizedTitle, style: style, handler: handler)
    }
}

private extension UIView {
    @objc func sidestore_loc_didMoveToWindow() {
        self.sidestore_loc_didMoveToWindow()
        guard Thread.isMainThread,
              self.window != nil,
              !AppAutoLocalizer.shared.isPerformingInternalSetter,
              AppAutoLocalizer.shared.isLocalizableLeafView(self) else {
            return
        }
        AppAutoLocalizer.shared.localizeSingleView(self)
    }
}

private extension UILabel {
    @objc func sidestore_setText(_ newText: String?) {
        guard Thread.isMainThread,
              !AppAutoLocalizer.shared.isPerformingInternalSetter,
              let raw = newText, !raw.isEmpty,
              !AppAutoLocalizer.shared.shouldIgnoreView(self) else {
            self.sidestore_setText(newText)
            return
        }
        let base = AppAutoLocalizer.shared.captureOrResolveBaseText(for: self, key: &AppAutoLocalizer.originalTextKey, incoming: raw)
        self.sidestore_setText(LocalizationManager.shared.translate(base))
    }

    @objc func sidestore_setAttributedText(_ newAttr: NSAttributedString?) {
        guard Thread.isMainThread,
              !AppAutoLocalizer.shared.isPerformingInternalSetter,
              let attr = newAttr, attr.length > 0,
              !AppAutoLocalizer.shared.shouldIgnoreView(self) else {
            self.sidestore_setAttributedText(newAttr)
            return
        }
        if attr.string.contains("\u{FFFC}") {
            let baseAttr = AppAutoLocalizer.shared.captureOrResolveBaseAttributedText(for: self, incoming: attr)
            self.sidestore_setAttributedText(AppAutoLocalizer.shared.translateAttributedStringPreservingAttachments(baseAttr))
            return
        }
        let base = AppAutoLocalizer.shared.captureOrResolveBaseText(for: self, key: &AppAutoLocalizer.originalTextKey, incoming: attr.string)
        self.sidestore_setAttributedText(AppAutoLocalizer.shared.translateAttributedStringPreservingStyle(attr, forcedBaseString: base))
    }
}

private extension UIButton {
    @objc func sidestore_setTitle(_ title: String?, for state: UIControl.State) {
        guard Thread.isMainThread,
              !AppAutoLocalizer.shared.isPerformingInternalSetter,
              let raw = title, !raw.isEmpty,
              !AppAutoLocalizer.shared.shouldIgnoreView(self) else {
            self.sidestore_setTitle(title, for: state)
            return
        }
        let base = AppAutoLocalizer.shared.captureOrResolveButtonTitle(for: self, state: state, incoming: raw)
        self.sidestore_setTitle(LocalizationManager.shared.translate(base), for: state)
    }

    @objc func sidestore_setAttributedTitle(_ title: NSAttributedString?, for state: UIControl.State) {
        guard Thread.isMainThread,
              !AppAutoLocalizer.shared.isPerformingInternalSetter,
              let attr = title, attr.length > 0,
              !AppAutoLocalizer.shared.shouldIgnoreView(self) else {
            self.sidestore_setAttributedTitle(title, for: state)
            return
        }
        let baseAttr = AppAutoLocalizer.shared.captureOrResolveButtonAttributedTitle(for: self, state: state, incoming: attr)
        let translatedAttr = baseAttr.string.contains("\u{FFFC}")
            ? AppAutoLocalizer.shared.translateAttributedStringPreservingAttachments(baseAttr)
            : AppAutoLocalizer.shared.translateAttributedStringPreservingStyle(baseAttr, forcedBaseString: baseAttr.string)
        self.sidestore_setAttributedTitle(translatedAttr, for: state)
    }
}

private extension UIBarItem {
    @objc func sidestore_setBarTitle(_ title: String?) {
        guard Thread.isMainThread,
              !AppAutoLocalizer.shared.isPerformingInternalSetter,
              let raw = title, !raw.isEmpty else {
            self.sidestore_setBarTitle(title)
            return
        }
        let base = AppAutoLocalizer.shared.captureOrResolveBaseText(for: self, key: &AppAutoLocalizer.originalTextKey, incoming: raw)
        self.sidestore_setBarTitle(LocalizationManager.shared.translate(base))
    }
}

private extension UINavigationItem {
    @objc func sidestore_setNavTitle(_ title: String?) {
        guard Thread.isMainThread,
              !AppAutoLocalizer.shared.isPerformingInternalSetter,
              let raw = title, !raw.isEmpty else {
            self.sidestore_setNavTitle(title)
            return
        }
        let base = AppAutoLocalizer.shared.captureOrResolveBaseText(for: self, key: &AppAutoLocalizer.originalNavTitleKey, incoming: raw)
        self.sidestore_setNavTitle(LocalizationManager.shared.translate(base))
    }
}

private extension UITextField {
    @objc func sidestore_setPlaceholder(_ placeholder: String?) {
        guard Thread.isMainThread,
              !AppAutoLocalizer.shared.isPerformingInternalSetter,
              let raw = placeholder, !raw.isEmpty else {
            self.sidestore_setPlaceholder(placeholder)
            return
        }
        let base = AppAutoLocalizer.shared.captureOrResolveBaseText(for: self, key: &AppAutoLocalizer.originalPlaceholderKey, incoming: raw)
        self.sidestore_setPlaceholder(LocalizationManager.shared.translate(base))
    }
}

private extension UISearchBar {
    @objc func sidestore_setSearchPlaceholder(_ placeholder: String?) {
        guard Thread.isMainThread,
              !AppAutoLocalizer.shared.isPerformingInternalSetter,
              let raw = placeholder, !raw.isEmpty else {
            self.sidestore_setSearchPlaceholder(placeholder)
            return
        }
        let base = AppAutoLocalizer.shared.captureOrResolveBaseText(for: self, key: &AppAutoLocalizer.originalPlaceholderKey, incoming: raw)
        self.sidestore_setSearchPlaceholder(LocalizationManager.shared.translate(base))
    }
}

private extension UIViewController {
    @objc func sidestore_loc_viewDidLoad() {
        self.sidestore_loc_viewDidLoad()
        guard Thread.isMainThread else { return }
        AppAutoLocalizer.shared.localizeViewController(self, forceReloadDataLists: false)
    }

    @objc func sidestore_loc_viewWillAppear(_ animated: Bool) {
        self.sidestore_loc_viewWillAppear(animated)
        guard Thread.isMainThread else { return }
        AppAutoLocalizer.shared.localizeViewController(self, forceReloadDataLists: false)
    }
}

public extension String {
    var loc: String {
        LocalizationManager.shared.translate(self)
    }

    init(formatted: String, comment: String? = nil, _ args: String...) {
        _ = LocalizationManager.shared
        let baseTemplate = NSLocalizedString(formatted, comment: comment ?? "")
        let localizedTemplate = LocalizationManager.shared.translate(baseTemplate)
        let finalString = String(format: localizedTemplate, arguments: args)
        self = LocalizationManager.shared.translate(finalString)
    }
}

public func systemLocalizedString(_ string: String) -> String {
    _ = LocalizationManager.shared

    if let appTranslated = LocalizationManager.shared.translateIfRecognized(string) {
        return appTranslated
    }

    let bundle = Bundle(for: UIApplication.self)
    let localizedString = bundle.localizedString(forKey: string, value: "com.sidestore.SystemLocalizedStringNotFound", table: nil)
    if localizedString == "com.sidestore.SystemLocalizedStringNotFound" {
        return LocalizationManager.shared.translate(NSLocalizedString(string, comment: ""))
    }
    return LocalizationManager.shared.translate(localizedString)
}
