//
//  String+Localization.swift
//  AltStore
//

import Foundation

public enum AppLanguage: String {
    case vietnamese = "vi"
    case chinese = "zh"
    case english = "en"

    public static var current: AppLanguage {
        for preferred in Locale.preferredLanguages {
            let lower = preferred.lowercased()
            if lower.hasPrefix("vi") { return .vietnamese }
            if lower.hasPrefix("zh") { return .chinese }
            if lower.hasPrefix("en") { return .english }
        }
        let code = (Locale.current.languageCode ?? "en").lowercased()
        if code.hasPrefix("vi") { return .vietnamese }
        if code.hasPrefix("zh") { return .chinese }
        return .english
    }
}

// MARK: - 🚀 CÁC MÃ TRỰC TIẾP k1 -> k80 (GỌI THẲNG KHÔNG CẦN DẤU NGOẶC KÉP HAY .loc)
public var k1: String { tr("k1") }
public func k2(_ p1: CVarArg) -> String { String(format: tr("k2"), p1) }
public var k3: String { tr("k3") }
public var k4: String { tr("k4") }
public var k5: String { tr("k5") }
public var k6: String { tr("k6") }
public var k7: String { tr("k7") }
public var k8: String { tr("k8") }
public var k9: String { tr("k9") }
public var k10: String { tr("k10") }
public var k11: String { tr("k11") }
public var k12: String { tr("k12") }
public var k13: String { tr("k13") }
public var k14: String { tr("k14") }
public var k15: String { tr("k15") }
public var k16: String { tr("k16") }
public var k17: String { tr("k17") }
public var k18: String { tr("k18") }
public var k19: String { tr("k19") }
public var k20: String { tr("k20") }
public var k21: String { tr("k21") }
public var k22: String { tr("k22") }
public var k23: String { tr("k23") }
public var k24: String { tr("k24") }
public var k25: String { tr("k25") }
public var k26: String { tr("k26") }
public var k27: String { tr("k27") }
public var k28: String { tr("k28") }
public var k29: String { tr("k29") }
public var k30: String { tr("k30") }
public var k31: String { tr("k31") }
public var k32: String { tr("k32") }
public var k33: String { tr("k33") }
public var k34: String { tr("k34") }
public var k35: String { tr("k35") }
public var k36: String { tr("k36") }
public var k37: String { tr("k37") }
public var k38: String { tr("k38") }
public var k39: String { tr("k39") }
public var k40: String { tr("k40") }
public var k41: String { tr("k41") }
public var k42: String { tr("k42") }
public var k43: String { tr("k43") }
public var k44: String { tr("k44") }
public var k45: String { tr("k45") }
public var k46: String { tr("k46") }
public var k47: String { tr("k47") }
public var k48: String { tr("k48") }
public var k49: String { tr("k49") }
public var k50: String { tr("k50") }
public var k51: String { tr("k51") }
public var k52: String { tr("k52") }
public var k53: String { tr("k53") }
public var k54: String { tr("k54") }
public var k55: String { tr("k55") }
public var k56: String { tr("k56") }
public var k57: String { tr("k57") }
public var k58: String { tr("k58") }
public var k59: String { tr("k59") }
public var k60: String { tr("k60") }
public func k61(_ p1: CVarArg, _ p2: CVarArg) -> String { String(format: tr("k61"), p1, p2) }
public var k62: String { tr("k62") }
public var k63: String { tr("k63") }
public var k64: String { tr("k64") }
public var k65: String { tr("k65") }
public var k66: String { tr("k66") }
public var k67: String { tr("k67") }
public var k68: String { tr("k68") }
public var k69: String { tr("k69") }
public var k70: String { tr("k70") }
public var k71: String { tr("k71") }
public var k72: String { tr("k72") }
public var k73: String { tr("k73") }
public var k74: String { tr("k74") }
public func k75(_ p1: CVarArg) -> String { String(format: tr("k75"), p1) }
public func k76(_ p1: CVarArg) -> String { String(format: tr("k76"), p1) }
public var k77: String { tr("k77") }
public var k78: String { tr("k78") }
public var k79: String { tr("k79") }
public var k80: String { tr("k80") }

/// Hàm dịch nhanh chuỗi bất kỳ (dùng cho cả mã k1..k80 lẫn chuỗi Storyboard)
public func tr(_ text: String) -> String {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return text }

    if let entry = LocalizationDict.table[trimmed] {
        return entry.value(for: AppLanguage.current)
    }
    if let ciKey = LocalizationDict.caseInsensitiveMap[trimmed.lowercased()],
       let entry = LocalizationDict.table[ciKey] {
        return entry.value(for: AppLanguage.current)
    }
    return NSLocalizedString(text, comment: "")
}

// MARK: - 📚 BẢNG TỪ ĐIỂN ĐA NGÔN NGỮ (VIỆT - ANH - TRUNG)
private enum LocalizationDict {
    struct Entry {
        let vi: String
        let en: String
        let zh: String

        func value(for language: AppLanguage) -> String {
            switch language {
            case .vietnamese: return vi
            case .english: return en
            case .chinese: return zh
            }
        }
    }

    static let caseInsensitiveMap: [String: String] = {
        var map: [String: String] = [:]
        for key in table.keys {
            map[key.lowercased()] = key
        }
        return map
    }()

    static let table: [String: Entry] = [
        "k1": Entry(
            vi: "Chưa tối ưu: Đang bật Anisette trên thiết bị (Nên tắt)",
            en: "Not optimal: On-Device Anisette is ON (Should turn OFF)",
            zh: "未优化：已开启设备端 Anisette（建议关闭）"
        ),
        "k2": Entry(
            vi: "Chuẩn: Tắt Anisette trên thiết bị • Máy chủ: %@",
            en: "Optimal: On-Device Anisette OFF • Server: %@",
            zh: "最佳：已关闭设备端 Anisette • 服务器：%@"
        ),
        "k3": Entry(
            vi: "Máy chủ tùy chỉnh",
            en: "Custom Server",
            zh: "自定义服务器"
        ),
        "k4": Entry(
            vi: "Trạng thái Anisette: Đã chuẩn (OK)",
            en: "Anisette Status: Optimal (OK)",
            zh: "Anisette 状态：最佳 (OK)"
        ),
        "k5": Entry(
            vi: "Trạng thái Anisette: Chưa tối ưu",
            en: "Anisette Status: Not Optimal",
            zh: "Anisette 状态：未优化"
        ),
        "k6": Entry(
            vi: "Cấu hình Anisette",
            en: "Anisette Configuration",
            zh: "Anisette 配置"
        ),
        "k7": Entry(
            vi: "Sử dụng Anisette trên thiết bị",
            en: "Use On-Device Anisette",
            zh: "使用设备端 Anisette"
        ),
        "k8": Entry(
            vi: "Đang BẬT — Khuyên bạn nên TẮT mục này để ổn định hơn",
            en: "Currently ON — Recommended to turn OFF for better stability",
            zh: "当前已开启 — 建议关闭以提高稳定性"
        ),
        "k9": Entry(
            vi: "Đang TẮT (Đúng khuyến nghị)",
            en: "Currently OFF (Recommended)",
            zh: "当前已关闭（符合推荐）"
        ),
        "k10": Entry(
            vi: "Tự động chuyển đổi máy chủ Anisette",
            en: "Auto-Rotate Anisette Servers",
            zh: "自动轮换 Anisette 服务器"
        ),
        "k11": Entry(
            vi: "Đang BẬT — Tự động đổi sang máy chủ khác nếu máy chủ hiện tại gặp sự cố",
            en: "ON — Automatically switches to another server if the current one fails",
            zh: "已开启 — 当前服务器故障时自动切换到其他可用服务器"
        ),
        "k12": Entry(
            vi: "Đang TẮT — Chỉ sử dụng cố định máy chủ đã chọn",
            en: "OFF — Only uses the selected server",
            zh: "已关闭 — 仅固定使用所选服务器"
        ),
        "k13": Entry(
            vi: "Tắt ngay Anisette trên thiết bị (Khuyên dùng)",
            en: "Turn Off On-Device Anisette Now (Recommended)",
            zh: "立即关闭设备端 Anisette（推荐）"
        ),
        "k14": Entry(
            vi: "Chọn Máy Chủ Anisette",
            en: "Select Anisette Server",
            zh: "选择 Anisette 服务器"
        ),
        "k15": Entry(
            vi: "KHUYÊN DÙNG",
            en: "RECOMMENDED",
            zh: "推荐使用"
        ),
        "k16": Entry(
            vi: "Đang dùng",
            en: "Active",
            zh: "正在使用"
        ),
        "k17": Entry(
            vi: "Hoặc nhập URL máy chủ tùy chỉnh:",
            en: "Or enter a custom server URL:",
            zh: "或输入自定义服务器 URL："
        ),
        "k18": Entry(
            vi: "Lưu",
            en: "Save",
            zh: "保存"
        ),
        "k19": Entry(
            vi: "Máy chủ Anisette",
            en: "Anisette Servers",
            zh: "Anisette 服务器"
        ),
        "k20": Entry(
            vi: "Đóng",
            en: "Done",
            zh: "完成"
        ),
        "k21": Entry(
            vi: "Tệp Pairing & Thiết bị ghép nối",
            en: "Pairing File & Paired Devices",
            zh: "配对文件与已配对设备"
        ),
        "k22": Entry(
            vi: "Xác nhận xóa tệp ghép đôi",
            en: "Confirm Delete Pairing File",
            zh: "确认删除配对文件"
        ),
        "k23": Entry(
            vi: "Xóa ngay",
            en: "Delete Now",
            zh: "立即删除"
        ),
        "k24": Entry(
            vi: "Đã xóa sạch tệp ghép đôi cũ.",
            en: "Removed old pairing files.",
            zh: "已清除旧配对文件。"
        ),
        "k25": Entry(
            vi: "Hủy",
            en: "Cancel",
            zh: "取消"
        ),
        "k26": Entry(
            vi: "Bạn có chắc chắn muốn xóa toàn bộ tệp ghép đôi hiện tại không? Sau khi xóa, bạn sẽ cần ghép đôi lại hoặc nhập tệp mới để cài đặt và làm mới ứng dụng.",
            en: "Are you sure you want to delete all current pairing files? After deleting, you will need to pair again or import a new file to install and refresh apps.",
            zh: "您确定要删除当前所有配对文件吗？删除后，您需要重新配对或导入新文件才能安装和刷新应用。"
        ),
        "k27": Entry(
            vi: "Đã nhập tệp ghép đôi thành công!",
            en: "Pairing file imported successfully!",
            zh: "配对文件导入成功！"
        ),
        "k28": Entry(
            vi: "Ghép đôi trực tiếp thành công!",
            en: "Direct wireless pairing succeeded!",
            zh: "无线直接配对成功！"
        ),
        "k29": Entry(
            vi: "Tạo Pairing Trực Tiếp (Không Cần PC)",
            en: "Direct Wireless Pairing (No PC Needed)",
            zh: "直接无线配对（无需电脑）"
        ),
        "k30": Entry(
            vi: "✨ Tạo tệp Pairing trực tiếp ngay trên điện thoại",
            en: "✨ Generate a Pairing file directly on your device",
            zh: "✨ 直接在手机上生成配对文件"
        ),
        "k31": Entry(
            vi: "Bắt đầu ghép đôi",
            en: "Start Pairing",
            zh: "开始配对"
        ),
        "k32": Entry(
            vi: "Nhấn nút **Bắt đầu cài đặt Pairing** bên dưới để kích hoạt thông báo ghép đôi.",
            en: "Tap the **Start Pairing Setup** button below to trigger the pairing notification.",
            zh: "点击下方的 **开始配对设置** 按钮以触发配对通知。"
        ),
        "k33": Entry(
            vi: "Mở Cài đặt thiết bị",
            en: "Open Device Settings",
            zh: "打开设备设置"
        ),
        "k34": Entry(
            vi: "Mở ứng dụng **Cài đặt** của máy và truy cập vào mục **Quyền riêng tư & Bảo mật**.",
            en: "Open the system **Settings** app and navigate to **Privacy & Security**.",
            zh: "打开系统 **设置** 应用，然后进入 **隐私与安全性**。"
        ),
        "k35": Entry(
            vi: "Bật Chế độ nhà phát triển",
            en: "Enable Developer Mode",
            zh: "启用开发者模式"
        ),
        "k36": Entry(
            vi: "Kéo xuống dưới tìm chọn mục **Chế độ nhà phát triển** (hoặc tìm kiếm từ khóa *Nhà phát triển* trên thanh tìm kiếm của Cài đặt).",
            en: "Scroll down to **Developer Mode** (or search for *Developer* in the Settings search bar).",
            zh: "向下滚动找到 **开发者模式**（或在设置搜索栏中搜索 *开发者*）。"
        ),
        "k37": Entry(
            vi: "Nhập mã ghép đôi",
            en: "Enter Pairing Code",
            zh: "输入配对码"
        ),
        "k38": Entry(
            vi: "Nhấn vào mục **Ghép đôi thiết bị** và nhập mã kết nối từ thông báo hiển thị trên màn hình để hoàn tất.",
            en: "Tap **Pair Device** and enter the pairing code shown in the notification banner to finish.",
            zh: "点击 **配对设备** 并输入屏幕通知横幅中显示的配对码以完成连接。"
        ),
        "k39": Entry(
            vi: "Mã PIN ghép đôi hiện tại:",
            en: "Current Pairing PIN:",
            zh: "当前配对 PIN 码："
        ),
        "k40": Entry(
            vi: "Dừng cài đặt Pairing",
            en: "Stop Pairing Setup",
            zh: "停止配对设置"
        ),
        "k41": Entry(
            vi: "Bắt đầu cài đặt Pairing",
            en: "Start Pairing Setup",
            zh: "开始配对设置"
        ),
        "k42": Entry(
            vi: "Chưa có tệp Pairing mới được tạo. Hãy hoàn tất ghép đôi trước khi xuất tệp.",
            en: "No newly generated Pairing file found yet. Please finish pairing before exporting.",
            zh: "尚未生成新的配对文件。请先完成配对再导出文件。"
        ),
        "k43": Entry(
            vi: "Xuất tệp Pairing lưu trữ",
            en: "Export Pairing File for Backup",
            zh: "导出配对文件备份"
        ),
        "k44": Entry(
            vi: "Nhập tệp Pairing có sẵn",
            en: "Import Existing Pairing File",
            zh: "导入现有配对文件"
        ),
        "k45": Entry(
            vi: "Xóa tệp ghép đôi hiện tại",
            en: "Delete Current Pairing File",
            zh: "删除当前配对文件"
        ),
        "k46": Entry(
            vi: "Hướng Dẫn Tạo Pairing Bằng Máy Tính",
            en: "PC Pairing File Guide",
            zh: "电脑生成配对文件指南"
        ),
        "k47": Entry(
            vi: "💻 Hướng dẫn tạo file Pairing trên Máy tính (Windows / macOS)",
            en: "💻 How to generate a Pairing file on PC (Windows / macOS)",
            zh: "💻 如何在电脑 (Windows / macOS) 上生成配对文件"
        ),
        "k48": Entry(
            vi: "Tệp ghép đôi (**Pairing File**) giúp SideStore kết nối bảo mật với thiết bị của bạn thông qua VPN để cài đặt và gia hạn ứng dụng mà không cần cắm cáp vào máy tính mỗi lần.",
            en: "A **Pairing File** allows SideStore to securely communicate with your device over VPN to install and refresh apps without needing a computer every time.",
            zh: "**配对文件 (Pairing File)** 可让 SideStore 通过 VPN 与您的设备建立安全连接，无需每次连接电脑即可安装和刷新应用。"
        ),
        "k49": Entry(
            vi: "Tải công cụ tạo tệp trên PC",
            en: "Download Pairing Tool on PC",
            zh: "在电脑上下载配对工具"
        ),
        "k50": Entry(
            vi: "Trên máy tính (Windows / macOS / Linux), tải phần mềm **jitterbugpair** (hoặc **idevice_pair**) từ trang chủ của SideStore.",
            en: "On your computer (Windows / macOS / Linux), download **jitterbugpair** (or **idevice_pair**) from the official SideStore website.",
            zh: "在电脑（Windows / macOS / Linux）上，从 SideStore 官方网站下载 **jitterbugpair**（或 **idevice_pair**）。"
        ),
        "k51": Entry(
            vi: "Cắm cáp & Tin cậy máy tính",
            en: "Connect Cable & Trust Computer",
            zh: "连接数据线并信任电脑"
        ),
        "k52": Entry(
            vi: "Kết nối iPhone/iPad với máy tính bằng cáp, mở khóa màn hình và nhấn **Tin cậy (Trust)** khi có thông báo trên điện thoại, sau đó chạy công cụ trên PC để xuất ra tệp `.mobiledevicepairing` (hoặc `.plist`).",
            en: "Connect your iPhone/iPad to the computer via USB cable, unlock the screen, tap **Trust** when prompted, and run the tool on your PC to generate a `.mobiledevicepairing` (or `.plist`) file.",
            zh: "使用数据线将 iPhone/iPad 连接到电脑，解锁屏幕并在提示时点击 **信任 (Trust)**，然后在电脑上运行工具生成 `.mobiledevicepairing`（或 `.plist`）文件。"
        ),
        "k53": Entry(
            vi: "Chuyển tệp sang điện thoại & Nhập vào",
            en: "Transfer File to Device & Import",
            zh: "将文件传输到手机并导入"
        ),
        "k54": Entry(
            vi: "Gửi tệp vừa tạo sang điện thoại (qua iCloud Drive, Zalo, Telegram, AirDrop...) và lưu vào ứng dụng **Tệp (Files)**, sau đó nhấn nút **Nhập tệp Pairing** bên dưới.",
            en: "Send the generated file to your device (via AirDrop, iCloud Drive, Telegram, etc.) and save it to the **Files** app, then tap **Import Pairing File** below.",
            zh: "将生成的文件发送到手机（通过隔空投送、iCloud 云盘、微信、Telegram 等）并保存到 **文件 (Files)** 应用中，然后点击下方的 **导入配对文件** 按钮。"
        ),
        "k55": Entry(
            vi: "Nhập tệp Pairing từ máy",
            en: "Import Pairing File from Device",
            zh: "从设备导入配对文件"
        ),
        "k56": Entry(
            vi: "SideStore",
            en: "SideStore",
            zh: "SideStore"
        ),
        "k57": Entry(
            vi: "Quản lý tài khoản Apple ID, chứng chỉ & cấu hình hệ thống",
            en: "Manage Apple ID account, certificates & system configuration",
            zh: "管理 Apple ID 账户、证书与系统配置"
        ),
        "k58": Entry(
            vi: "❤️ LỜI CẢM ƠN ĐỘI NGŨ PHÁT TRIỂN",
            en: "❤️ SPECIAL THANKS TO THE DEVELOPMENT TEAM",
            zh: "❤️ 特别鸣谢开发团队"
        ),
        "k59": Entry(
            vi: "Xin chân thành cảm ơn đội ngũ SideStore (@sidestoreio), nhà thiết kế LitRitt (@lit_ritt) cùng toàn thể cộng đồng mã nguồn mở đã cống hiến và xây dựng nên ứng dụng tuyệt vời này.",
            en: "Sincere thanks to the SideStore team (@sidestoreio), designer LitRitt (@lit_ritt), and the open-source community for building and maintaining this amazing project.",
            zh: "衷心感谢 SideStore 团队 (@sidestoreio)、设计师 LitRitt (@lit_ritt) 以及全体开源社区成员为构建和维护这一优秀应用所做的贡献。"
        ),
        "k60": Entry(
            vi: "Phiên bản ",
            en: "Version ",
            zh: "版本 "
        ),
        "k61": Entry(
            vi: "📱 Hệ điều hành iOS %@ (%@)",
            en: "📱 iOS %@ (%@)",
            zh: "📱 iOS 系统 %@ (%@)"
        ),
        "k62": Entry(
            vi: "Đã sao chép vào bảng nhớ tạm! ",
            en: "Copied to clipboard! ",
            zh: "已复制到剪贴板！ "
        ),
        "k63": Entry(
            vi: "ĐĂNG NHẬP",
            en: "SIGN IN",
            zh: "登录"
        ),
        "k64": Entry(
            vi: "Đăng nhập bằng Apple ID của bạn để tải xuống và cài đặt ứng dụng thông qua SideStore.",
            en: "Sign in with your Apple ID to download and install apps through SideStore.",
            zh: "使用您的 Apple ID 登录以通过 SideStore 下载和安装应用。"
        ),
        "k65": Entry(
            vi: "TÀI KHOẢN APPLE ID",
            en: "APPLE ID ACCOUNT",
            zh: "APPLE ID 账户"
        ),
        "k66": Entry(
            vi: " Ẩn thông tin ",
            en: " Hide Info ",
            zh: " 隐藏信息 "
        ),
        "k67": Entry(
            vi: " Hiện thông tin ",
            en: " Show Info ",
            zh: " 显示信息 "
        ),
        "k68": Entry(
            vi: "  ĐĂNG XUẤT  ",
            en: "  SIGN OUT  ",
            zh: "  退出登录  "
        ),
        "k69": Entry(
            vi: "CÀI ĐẶT & HỆ THỐNG",
            en: "SETTINGS & SYSTEM",
            zh: "设置与系统"
        ),
        "k70": Entry(
            vi: "Quản lý máy chủ Anisette, tệp Pairing, chứng chỉ ký ứng dụng, nhật ký lỗi và bộ nhớ đệm hệ thống.",
            en: "Manage Anisette servers, Pairing files, signing certificates, error logs, and system cache.",
            zh: "管理 Anisette 服务器、配对文件、签名证书、错误日志和系统缓存。"
        ),
        "k71": Entry(
            vi: "Bạn có chắc chắn muốn đăng xuất không?",
            en: "Are you sure you want to sign out?",
            zh: "您确定要退出登录吗？"
        ),
        "k72": Entry(
            vi: "Sau khi đăng xuất, bạn sẽ không thể cài đặt hoặc làm mới các ứng dụng cho đến khi đăng nhập lại vào tài khoản Apple ID.",
            en: "After signing out, you won't be able to install or refresh apps until you sign back into your Apple ID account.",
            zh: "退出登录后，在重新登录 Apple ID 之前，您将无法安装或刷新应用。"
        ),
        "k73": Entry(
            vi: "Đăng xuất",
            en: "Sign Out",
            zh: "退出登录"
        ),
        "k74": Entry(
            vi: "SideStore sẽ đóng sau:",
            en: "SideStore will close in:",
            zh: "SideStore 将在以下时间后关闭："
        ),
        "k75": Entry(
            vi: "%d giây",
            en: "%d seconds",
            zh: "%d 秒"
        ),
        "k76": Entry(
            vi: "Bộ nhớ đệm: %@",
            en: "Cache Size: %@",
            zh: "缓存大小：%@"
        ),
        "k77": Entry(
            vi: "Đang tính toán...",
            en: "Calculating...",
            zh: "正在计算..."
        ),
        "k78": Entry(
            vi: "Bạn có chắc chắn muốn xóa toàn bộ bộ nhớ đệm ứng dụng không?",
            en: "Are you sure you want to clear the entire app cache?",
            zh: "您确定要清除所有应用缓存吗？"
        ),
        "k79": Entry(
            vi: "Xóa bộ nhớ đệm",
            en: "Clear Cache",
            zh: "清除缓存"
        ),
        "k80": Entry(
            vi: "Không thể xóa bộ nhớ đệm",
            en: "Unable to Clear Cache",
            zh: "无法清除缓存"
        ),

        // Nhãn tự động từ Storyboard
        "Sign in with Apple ID": Entry(
            vi: "Đăng nhập bằng Apple ID",
            en: "Sign in with Apple ID",
            zh: "使用 Apple ID 登录"
        ),
        "Sign In with Apple ID": Entry(
            vi: "Đăng nhập bằng Apple ID",
            en: "Sign in with Apple ID",
            zh: "使用 Apple ID 登录"
        ),
        "Name": Entry(
            vi: "Họ và tên",
            en: "Name",
            zh: "姓名"
        ),
        "Email": Entry(
            vi: "Địa chỉ Email",
            en: "Email",
            zh: "电子邮箱"
        ),
        "Account Type": Entry(
            vi: "Loại tài khoản",
            en: "Account Type",
            zh: "账户类型"
        ),
        "Free Developer Account": Entry(
            vi: "Tài khoản Nhà phát triển Miễn phí",
            en: "Free Developer Account",
            zh: "免费开发者账户"
        ),
        "Free": Entry(
            vi: "Miễn phí",
            en: "Free",
            zh: "免费"
        ),
        "Individual": Entry(
            vi: "Cá nhân",
            en: "Individual",
            zh: "个人"
        ),
        "Organization": Entry(
            vi: "Tổ chức",
            en: "Organization",
            zh: "组织"
        ),
        "Unknown": Entry(
            vi: "Không xác định",
            en: "Unknown",
            zh: "未知"
        ),
        "Anisette Servers": Entry(
            vi: "Máy chủ Anisette",
            en: "Anisette Servers",
            zh: "Anisette 服务器"
        ),
        "Pairing File Management": Entry(
            vi: "Tệp Pairing & Thiết bị ghép nối",
            en: "Pairing File & Paired Devices",
            zh: "配对文件与已配对设备"
        ),
        "Reset Pairing File": Entry(
            vi: "Tệp Pairing & Thiết bị ghép nối",
            en: "Pairing File & Paired Devices",
            zh: "配对文件与已配对设备"
        ),
        "Refresh Attempts": Entry(
            vi: "Lịch sử thử làm mới",
            en: "Refresh Attempts",
            zh: "刷新尝试记录"
        ),
        "Refresh SideJITServer": Entry(
            vi: "Làm mới SideJITServer",
            en: "Refresh SideJITServer",
            zh: "刷新 SideJITServer"
        ),
        "SideJITServer": Entry(
            vi: "Cấu hình SideJITServer",
            en: "SideJITServer Configuration",
            zh: "SideJITServer 配置"
        ),
        "Certificate Management": Entry(
            vi: "Quản lý chứng chỉ",
            en: "Certificate Management",
            zh: "证书管理"
        ),
        "Certificates": Entry(
            vi: "Quản lý chứng chỉ",
            en: "Certificate Management",
            zh: "证书管理"
        ),
        "User Customizations": Entry(
            vi: "Tùy chỉnh giao diện người dùng",
            en: "User Customizations",
            zh: "用户界面自定义"
        ),
        "Error Log": Entry(
            vi: "Nhật ký lỗi",
            en: "Error Log",
            zh: "错误日志"
        ),
        "Clear Cache": Entry(
            vi: "Xóa bộ nhớ đệm",
            en: "Clear Cache",
            zh: "清除缓存"
        )
    ]
}
