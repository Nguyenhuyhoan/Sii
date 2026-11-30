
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

// MARK: - 🌐 ĐỊNH NGHĨA NGÔN NGỮ ỨNG DỤNG (VIỆT - ANH)
public enum AppLanguage: String, CaseIterable, Sendable {
    case vi = "vi"
    case en = "en"

    public var displayName: String {
        switch self {
        case .vi: return "Tiếng Việt"
        case .en: return "English"
        }
    }

    public var flagDisplayName: String {
        switch self {
        case .vi: return "🇻🇳 Tiếng Việt"
        case .en: return "🇬🇧 English"
        }
    }

    public var locale: Locale {
        switch self {
        case .vi: return Locale(identifier: "vi_VN")
        case .en: return Locale(identifier: "en_US")
        }
    }
}

// MARK: - 📚 KHO TỪ ĐIỂN SONG NGỮ TRUNG TÂM TOÀN APP
// Đã chia thành các nhóm con phẳng (String, String) giúp trình biên dịch Swift
// kiểm tra kiểu (type-check) tức thì trong < 0.05s, tuyệt đối không bao giờ bị lỗi timeout.
private enum LocalizationCatalog {

    typealias Pair = (vi: String, en: String)

    // =========================================================================
    // 1. BỘ TỪ ĐIỂN KHỚP CHÍNH XÁC (CHIA NHỎ THEO TỪNG PHẦN ĐỂ TRÁNH LỖI COMPILER)
    // =========================================================================

    private static let part1_commonAndSettings: [Pair] = [
        // --- Thanh TabBar & Điều hướng chung ---
        ("Tin tức", "News"),
        ("Nguồn", "Sources"),
        ("Ứng dụng", "My Apps"),
        ("Ứng dụng của tôi", "My Apps"),
        ("Khám phá", "Browse"),
        ("Duyệt", "Browse"),
        ("Tổng quan", "Overview"),
        ("Sửa lỗi", "Troubleshoot"),
        ("Kho App", "Browse"),
        ("Kho App Game", "App & Game Hub"),
        ("Cài đặt", "Settings"),
        ("Tìm kiếm", "Search"),
        ("Tìm kiếm...", "Search..."),
        ("Tìm kiếm…", "Search…"),
        ("Xong", "Done"),
        ("Lưu", "Save"),
        ("Hủy", "Cancel"),
        ("Huỷ", "Cancel"),
        ("Xoá", "Delete"),
        ("Xóa", "Delete"),
        ("Đóng", "Close"),
        ("Tiếp tục", "Continue"),
        ("Thử lại", "Retry"),
        ("Làm mới", "Refresh"),
        ("Làm mới tất cả", "Refresh All"),
        ("  Làm mới tất cả  ", "  Refresh All  "),
        ("Cập nhật", "Update"),
        ("CẬP NHẬT", "UPDATE"),
        ("Cập nhật tất cả", "Update All"),
        ("Mở", "Open"),
        ("MỞ", "OPEN"),
        ("Nhận", "Get"),
        ("MIỄN PHÍ", "FREE"),
        ("Miễn phí", "Free"),
        ("Cài đặt ứng dụng", "Install App"),
        ("Gỡ cài đặt", "Uninstall"),
        ("Xóa ứng dụng", "Delete App"),
        ("Sao chép", "Copy"),
        ("Chia sẻ", "Share"),
        ("Chi tiết", "Details"),
        ("Thêm", "Add"),
        ("THÊM", "MORE"),
        ("Thêm nguồn", "Add Source"),
        ("Thêm Nguồn", "Add Source"),
        ("Xóa nguồn", "Remove Source"),
        ("Sửa", "Edit"),
        ("Quay lại", "Back"),
        ("  Quay lại  ", "  Back  "),
        ("Bật JIT", "Enable JIT"),
        ("Đồng ý", "OK"),
        ("OK", "OK"),
        ("Xác nhận", "Confirm"),

        // --- Màn hình Cài đặt: Hero Banner, Section Header & Footer ---
        ("Ngôn ngữ", "Language"),
        ("Chọn ngôn ngữ", "Select Language"),
        ("Ngôn ngữ hiển thị sẽ được đồng bộ ngay lập tức trên toàn bộ ứng dụng.", "The display language will be synced immediately across the entire app."),
        ("✨ Tùy chỉnh & quản lý trải nghiệm cài đặt ứng dụng của bạn", "✨ Customize & manage your app installation experience"),
        ("TÀI KHOẢN APPLE ID", "APPLE ID ACCOUNT"),
        ("Đăng nhập bằng ID Apple của bạn để tải xuống và làm mới ứng dụng từ SideStore.", "Sign in with your Apple ID to download and refresh apps with SideStore."),
        ("TÀI KHOẢN", "ACCOUNT"),
        ("Ẩn ▲", "Hide ▲"),
        ("Hiện ▼", "Show ▼"),
        ("ĐĂNG XUẤT", "SIGN OUT"),
        ("TRUNG TÂM CÀI ĐẶT & HỆ THỐNG", "SETTINGS & SYSTEM CENTER"),
        ("Quản lý máy chủ Anisette, tệp Pairing & thiết bị ghép nối, cấu hình chứng chỉ, tùy chỉnh giao diện và dọn dẹp bộ nhớ đệm để tối ưu hóa hiệu suất hoạt động của SideStore.", "Manage Anisette servers, Pairing files & paired devices, certificates, UI customizations, and clear cache to optimize SideStore performance."),

        // --- Chân trang Tri ân & Phiên bản ---
        ("❤️ LỜI CẢMƠN & TRI ÂN", "❤️ SPECIAL THANKS & CREDITS"),
        ("❤️ LỜI CẢM ƠN & TRI ÂN", "❤️ SPECIAL THANKS & CREDITS"),
        (
            """
            Tri ân đội ngũ phát triển & cộng đồng mã nguồn mở:
            SideStore Team (@sidestoreio) • Giao diện: @lit_ritt
            Nền tảng AltStore: Riley Testut & Cộng đồng
            """,
            """
            Special thanks to the developers & open-source community:
            SideStore Team (@sidestoreio) • UI Design: @lit_ritt
            AltStore Platform: Riley Testut & Community
            """
        ),
        ("Đã sao chép phiên bản! ", "Version copied! "),

        // --- Tài khoản & Đăng nhập ---
        ("Đăng nhập bằng ID Apple", "Sign in with Apple ID"),
        ("Đăng nhập", "Sign In"),
        ("ID Apple", "Apple ID"),
        ("Mật khẩu", "Password"),
        ("Họ tên", "Name"),
        ("Email", "Email"),
        ("Loại tài khoản", "Account Type"),
        ("Nhà phát triển Miễn phí", "Free Developer Account"),
        ("Tài khoản Miễn phí", "Regular Account"),
        ("Nhà phát triển", "Developer Account"),
        ("Nhà phát triển Trả phí", "Paid Developer Account"),
        ("Cá nhân", "Individual"),
        ("Tổ chức", "Organization"),
        ("Không xác định", "Unknown"),

        // --- Danh mục Trung tâm Cài đặt ---
        ("Máy chủ Anisette", "Anisette Servers"),
        ("Pairing & Thiết bị ghép nối", "Pairing & Paired Devices"),
        ("Lịch sử làm mới ứng dụng", "Refresh Attempts"),
        ("Cấu hình máy chủ SideJITServer", "Configure SideJITServer"),
        ("Quản lý chứng chỉ (Certificate)", "Certificate Management"),
        ("Tùy chỉnh giao diện & người dùng", "User Customizations"),
        ("Nhật ký lỗi hệ thống", "System Error Log"),
        ("Xem nhật ký lỗi hệ thống", "View System Error Log"),
        ("Xóa bộ nhớ đệm (Cache)", "Clear Cache"),

        // --- Hộp thoại Đăng xuất, Xóa Cache & Cơ sở dữ liệu ---
        ("Đăng xuất tài khoản", "Sign Out"),
        ("Bạn có chắc chắn muốn đăng xuất không? Bạn sẽ không thể cài đặt hoặc làm mới ứng dụng sau khi đăng xuất.", "Are you sure you want to sign out? You will not be able to install or refresh apps after signing out."),
        ("Đăng xuất", "Sign Out"),
        ("Giữ chứng chỉ đăng ký (Signing Certificate)", "Keep Signing Certificate"),
        ("Giữ dữ liệu Anisette", "Keep Anisette Data"),
        ("Giữ tiêu đề Anisette (Anisette Headers)", "Keep Anisette Headers"),
        ("Giữ cấu hình tiêu đề Anisette", "Keep Anisette Header Configuration"),
        ("Giữ tiêu đề SideSign (SideSign Headers)", "Keep SideSign Headers"),
        ("Đã lên lịch xóa Cơ sở dữ liệu ở lần mở tới", "Database reset scheduled for next launch"),
        ("Đang tính toán…", "Calculating…"),
        ("Thao tác này sẽ xóa toàn bộ tệp tạm thời cũng như bản sao lưu của các ứng dụng đã gỡ cài đặt.", "This will remove all temporary files as well as backups of uninstalled apps."),
        ("Xóa bộ nhớ đệm", "Clear Cache"),
        ("Không thể xóa bộ nhớ đệm", "Unable to Clear Cache"),

        // --- Sheet 1: Máy chủ Anisette ---
        ("Máy Chủ Anisette", "Anisette Servers"),
        ("Máy chủ tùy chỉnh", "Custom Server"),
        ("Không ổn định • Hãy tắt Use On-Device Anisette", "Unstable • Turn off Use On-Device Anisette"),
        ("Máy Chủ Anisette Ổn Định", "Anisette Server Stable"),
        ("Đang Bật On-Device Anisette", "On-Device Anisette Enabled"),
        ("CHẾ ĐỘ XÁC THỰC ANISETTE", "ANISETTE AUTHENTICATION MODE"),
        ("Use On-Device Anisette", "Use On-Device Anisette"),
        ("Đang BẬT (Khuyên tắt để ổn định hơn)", "ON (Recommended OFF for stability)"),
        ("(Nên Tắt Để Dễ Đăng Nhập)", "(Recommended OFF for easier sign-in)"),
        ("Enable Auto Rotation", "Enable Auto Rotation"),
        ("(Tự Động Đổi Máy Chủ Khi Lỗi)", "(Auto-switch server on error)"),
        ("Đang Tắt “Nên chọn SideStore (New)”", "OFF “Recommended: SideStore (New)”"),
        ("Tắt ngay Use On-Device Anisette", "Turn Off Use On-Device Anisette Now"),
        ("CHỌN MÁY CHỦ ANISETTE", "SELECT ANISETTE SERVER"),
        ("★ Khuyên dùng", "★ Recommended"),
        ("Đang dùng", "Active"),
        ("Hoặc nhập URL máy chủ tùy chỉnh:", "Or enter a custom server URL:")
    ]

    private static let part2_pairingAndGeneral: [Pair] = [
        // --- Sheet 2: Pairing & Thiết bị ghép nối ---
        ("Pairing & Thiết Bị Ghép Nối", "Pairing & Paired Devices"),
        ("Xoá tệp Pairing?", "Delete Pairing File?"),
        ("Tệp Pairing hiện tại sẽ bị xoá hoàn toàn khỏi ứng dụng. Bạn sẽ cần ghép nối lại hoặc nhập tệp mới để cài đặt và gia hạn ứng dụng.", "The current Pairing file will be completely removed from the app. You will need to re-pair or import a new file to install and refresh apps."),
        ("Đã xoá toàn bộ tệp Pairing khỏi ứng dụng.", "Removed all Pairing files from the app."),
        ("Đã nạp và kích hoạt tệp Pairing thành công!", "Pairing file imported and activated successfully!"),
        ("Đã ghép nối và kích hoạt tệp Pairing thành công!", "Device paired and Pairing file activated successfully!"),
        ("Vui lòng hoàn tất Bước 2 & Bước 3 (nhập mã 6 chữ số trong Cài đặt ➔ Chế độ nhà phát triển) trước khi xuất tệp dự phòng.", "Please complete Step 2 & Step 3 (enter the 6-digit code in Settings ➔ Developer Mode) before exporting a backup file."),

        // Phần 1 Pairing (Trực tiếp iOS 27)
        ("PHẦN 1: GHÉP NỐI TRỰC TIẾP TRÊN IOS 27", "PART 1: DIRECT PAIRING ON IOS 27"),
        ("Tự tạo & kích hoạt Pairing trực tiếp không cần máy tính", "Generate & activate Pairing directly without a computer"),
        ("Bắt đầu phát tín hiệu ghép nối", "Start broadcasting pairing signal"),
        ("Nhấn vào nút **\"Bắt đầu ghép nối trên iPhone\"** ở bên dưới để ứng dụng phát tín hiệu.", "Tap the **\"Start Pairing on iPhone\"** button below so the app broadcasts the pairing signal."),
        ("Mở Chế độ nhà phát triển trong Cài đặt", "Open Developer Mode in Settings"),
        ("Thoát ra màn hình chính (không vuốt tắt ứng dụng), mở **Cài đặt (Settings)** ➔ **Quyền riêng tư & Bảo mật** ➔ kéo xuống cuối chọn **Chế độ nhà phát triển (Developer Mode)**.", "Return to the Home Screen (do not force-close the app), open **Settings** ➔ **Privacy & Security** ➔ scroll to the bottom and tap **Developer Mode**."),
        ("Nhập mã PIN 6 chữ số (Tự động nạp & kích hoạt)", "Enter 6-digit PIN (Auto-import & activate)"),
        ("Trong Chế độ nhà phát triển, xoá thiết bị ghép đôi cũ (nếu có), sau đó chạm vào **Pair with SideStore** và nhập mật khẩu màn hình. Xem **mã 6 chữ số** hiện từ ứng dụng này, nhập vào Cài đặt và nhấn **Ghép đôi**. Ứng dụng sẽ **tự động nạp và kích hoạt Pairing ngay lập tức**!", "In Developer Mode, remove any old paired devices (if present), then tap **Pair with SideStore** and enter your device passcode. Check the **6-digit PIN** shown by this app, enter it in Settings, and tap **Pair**. The app will **automatically import and activate Pairing immediately**!"),
        ("Xuất tệp Pairing lưu dự phòng (Khuyên dùng)", "Export Pairing file as backup (Recommended)"),
        ("Sau khi ghép nối xong, hãy nhấn nút **“Xuất tệp Pairing (Lưu dự phòng)”** (màu xanh lá) ➔ chọn **Lưu vào Tệp (Save to Files)** để cất giữ dự phòng khi cài lại ứng dụng.", "Once paired, tap the green **“Export Pairing File (Backup)”** button ➔ choose **Save to Files** to keep a safe backup when reinstalling the app."),
        ("MÃ PIN GHÉP NỐI 6 CHỮ SỐ", "6-DIGIT PAIRING PIN CODE"),
        ("Dừng ghép nối", "Stop Pairing"),
        ("Bắt đầu ghép nối trên iPhone", "Start Pairing on iPhone"),
        ("Xuất tệp Pairing (Lưu dự phòng)", "Export Pairing File (Backup)"),
        ("Nhập tệp Pairing có sẵn (Từ Tệp)", "Import Existing Pairing File (From Files)"),
        ("Xoá tệp Pairing hiện tại", "Delete Current Pairing File"),

        // Phần 2 Pairing (Qua máy tính dưới iOS 27)
        ("PHẦN 2: GHÉP NỐI QUA MÁY TÍNH DỚI IOS 27", "PART 2: COMPUTER PAIRING BELOW IOS 27"),
        ("PHẦN 2: GHÉP NỐI QUA MÁY TÍNH DƯỚI IOS 27", "PART 2: COMPUTER PAIRING BELOW IOS 27"),
        ("Tạo hoặc nạp tệp Pairing chuẩn từ Windows / macOS / Linux", "Generate or install a standard Pairing file from Windows / macOS / Linux"),
        ("**Chuẩn bị bắt buộc:**\n• **Trên Windows:** Cài đặt **iTunes** & **iCloud** bản tải trực tiếp từ trang chủ Apple (**không** dùng bản Microsoft Store).\n• **Kết nối cáp:** Cắm cáp iPhone vào máy tính, **luôn mở khóa màn hình iPhone**, nhấn **Tin cậy (Trust)** và nhập mật khẩu màn hình khi được hỏi.\n• **Lưu ý quan trọng:** Mỗi khi đổi mật khẩu màn hình hoặc đặt lại cài đặt, tệp Pairing cũ sẽ hết hạn và cần tạo lại.", "**Required Preparation:**\n• **On Windows:** Install **iTunes** & **iCloud** downloaded directly from Apple's website (**do not** use Microsoft Store versions).\n• **USB Connection:** Connect your iPhone to the computer via cable, **keep the iPhone screen unlocked**, tap **Trust**, and enter your passcode when prompted.\n• **Important Note:** Changing your device passcode or resetting settings invalidates old Pairing files and requires generating a new one."),
        ("Cách 1: Dùng idevice_pair (Khuyên dùng chính thức)", "Method 1: Using idevice_pair (Officially Recommended)"),
        ("• Tải và mở ứng dụng **idevice_pair** (Windows / macOS / Linux), chọn iPhone của bạn ở menu trên cùng.\n• Giữ màn hình iPhone mở khóa ở Màn hình chính ➔ nhấn nút **Generate** để tạo tệp.\n• **Nạp tự động:** Ở mục **App Management** bên dưới, nhấn nút **Install** cạnh **SideStore** (hoặc **LiveContainer**) để chép thẳng tệp Pairing vào ứng dụng.\n• **Lưu tệp dự phòng:** Nhấn **Export** để lưu tệp `.mobiledevicepairing` ra máy tính, gửi sang iPhone (qua AirDrop / Zalo / iCloud Drive) ➔ **Lưu vào Tệp** ➔ nhấn nút **“Nhập tệp Pairing”** bên dưới.", "• Download and open **idevice_pair** (Windows / macOS / Linux) and select your iPhone from the top menu.\n• Keep your iPhone unlocked on the Home Screen ➔ click **Generate** to create the file.\n• **Auto-Install:** Under **App Management**, click **Install** next to **SideStore** (or **LiveContainer**) to copy the Pairing file directly into the app.\n• **Backup File:** Click **Export** to save the `.mobiledevicepairing` file, send it to your iPhone (via AirDrop / iCloud Drive) ➔ **Save to Files** ➔ tap **“Import Pairing File”** below."),
        ("Cách 2: Dùng iloader (Tự động cài đặt & nạp Pairing)", "Method 2: Using iloader (Auto-install & import Pairing)"),
        ("• Tải và mở công cụ **iloader** trên máy tính, kết nối cáp với iPhone đã nhấn **Tin cậy (Trust)**.\n• Chọn mục **Manage / Install Pairing File** trong giao diện **iloader**, công cụ sẽ tự động tạo và chép thẳng tệp Pairing vào thư mục của **SideStore / LiveContainer** mà không cần thao tác thủ công.", "• Download and open **iloader** on your computer and connect your **Trusted** iPhone via USB.\n• Select **Manage / Install Pairing File** inside **iloader**; the tool will automatically generate and place the Pairing file directly into **SideStore / LiveContainer** with no manual steps required."),
        ("Cách 3: Dùng jitterbugpair (Công cụ dòng lệnh CLI)", "Method 3: Using jitterbugpair (Command-Line Tool)"),
        ("• Tải và giải nén **jitterbugpair** (Windows / macOS / Linux).\n• Mở khóa màn hình iPhone ➔ chạy **`jitterbugpair.exe`** (Windows) hoặc mở Terminal chạy **`./jitterbugpair`** (macOS/Linux).\n• Công cụ sẽ xuất ra tệp **`<UDID>.mobiledevicepairing`** nằm cùng thư mục. Hãy gửi tệp đó sang iPhone ➔ chọn **Lưu vào Tệp (Save to Files)** ➔ nhấn nút **“Nhập tệp Pairing”** bên dưới.", "• Download and extract **jitterbugpair** (Windows / macOS / Linux).\n• Unlock your iPhone screen ➔ run **`jitterbugpair.exe`** (Windows) or run **`./jitterbugpair`** in Terminal (macOS/Linux).\n• It will output **`<UDID>.mobiledevicepairing`** in the same folder. Send that file to your iPhone ➔ **Save to Files** ➔ tap **“Import Pairing File”** below."),
        ("Nhập tệp Pairing (Từ ứng dụng Tệp)", "Import Pairing File (From Files App)"),

        // --- Các màn hình con trong Cài đặt & Toàn bộ các Tab khác ---
        ("Đang hoạt động", "Active"),
        ("Không hoạt động", "Inactive"),
        ("Đã hết hạn", "Expired"),
        ("ĐÃ HẾT HẠN", "EXPIRED"),
        ("Hết hạn", "Expired"),
        ("Sắp hết hạn", "Expiring Soon"),
        ("ID Ứng dụng", "App IDs"),
        ("Không có bản cập nhật", "No Updates Available"),
        ("Bản cập nhật khả dụng", "Updates Available"),
        ("Ứng dụng đã cài đặt", "Installed Apps"),
        ("Ứng dụng nổi bật", "Featured Apps"),
        ("Tất cả ứng dụng", "All Apps"),
        ("Nguồn được đề xuất", "Recommended Sources"),
        ("Nguồn đã thêm", "Added Sources"),
        ("Có gì mới", "What's New"),
        ("Lịch sử phiên bản", "Version History"),
        ("Xem thêm", "More"),
        ("Thu gọn", "Less"),
        ("THU GỌN", "LESS"),
        ("Xem tất cả", "See All"),
        ("Quyền riêng tư", "Privacy"),
        ("Quyền ứng dụng", "App Permissions"),
        ("Thông tin", "Information"),
        ("Kích thước", "Size"),
        ("Danh mục", "Category"),
        ("Tương thích", "Compatibility"),
        ("Ảnh chụp màn hình", "Screenshots"),
        ("Sao lưu", "Backup"),
        ("Khôi phục", "Restore"),
        ("Sao lưu dữ liệu", "Back Up"),
        ("Khôi phục bản sao lưu", "Restore Backup"),
        ("Hủy kích hoạt", "Deactivate"),
        ("Kích hoạt", "Activate"),
        ("KÍCH HOẠT", "ACTIVATE"),
        ("Chứng chỉ", "Certificates"),
        ("Thu hồi", "Revoke"),
        ("Thu hồi chứng chỉ", "Revoke Certificate"),
        ("Sắp xếp theo", "Sort By"),
        ("Mặc định", "Default"),
        ("Tên", "Title"),
        ("Gần đây", "Recent"),
        ("Thành công", "Success"),
        ("Lỗi", "Error"),
        ("Cảnh báo", "Warning"),
        ("Đang tải...", "Loading..."),
        ("Đang tải…", "Loading…"),
        ("Đang cài đặt...", "Installing..."),
        ("Đang làm mới...", "Refreshing..."),
        ("Không có dữ liệu", "No Data"),
        ("Không tìm thấy kết quả", "No Results Found")
    ]

    private static let part3_systemDoctorAndCustomizations: [Pair] = [
        // --- SystemDiagnosticViewController (Bác Sĩ Hệ Thống) ---
        ("Bác Sĩ Hệ Thống", "System Doctor"),
        ("✨ Khám bệnh toàn diện VPN, đường truyền 127.0.0.1, File Pairing, Anisette, Chứng chỉ & Chuẩn ID", "✨ Comprehensive diagnostics for VPN, 127.0.0.1 tunnel, Pairing File, Anisette, Certificates & App IDs"),
        ("🛜 Mạng hiện tại: Wi-Fi (Kiểm tra trực tiếp không cần tắt 4G)", "🛜 Current Network: Wi-Fi (Direct check without disabling Cellular)"),
        ("  🩺 NHẤP VÀO ĐÂY ĐỂ KHÁM BỆNH  ", "  🩺 TAP HERE TO RUN DIAGNOSTICS  "),
        ("🩺 NHẤP VÀO ĐÂY ĐỂ KHÁM BỆNH", "🩺 TAP HERE TO RUN DIAGNOSTICS"),
        ("  ⏳ BÁC SĨ ĐANG KHÁM HỆ THỐNG...  ", "  ⏳ RUNNING SYSTEM DIAGNOSTICS...  "),
        ("⏳ BÁC SĨ ĐANG KHÁM HỆ THỐNG...", "⏳ RUNNING SYSTEM DIAGNOSTICS..."),

        ("KẾT QUẢ CHẨN ĐOÁN 6 HẠNG MỤC", "6-POINT DIAGNOSTIC RESULTS"),
        ("1. Kết nối LocalDevVPN", "1. LocalDevVPN Connection"),
        ("2. Đường truyền ngầm & File Pairing", "2. Local Tunnel & Pairing File"),
        ("3. Máy chủ Anisette (Đăng nhập / Làm mới)", "3. Anisette Server (Login / Refresh)"),
        ("4. Chứng chỉ gốc (Certificate)", "4. Root Signing Certificate"),
        ("5. Đồng bộ Chứng chỉ các App đang cài", "5. Installed Apps Certificate Sync"),
        ("6. Chuẩn Gộp ID Mở rộng (Tối ưu Làm mới)", "6. Unified Main Profile Standard (Refresh Optimization)"),
        ("PHÁC ĐỒ KHẮC PHỤC LỖI PHÁT HIỆN", "DETECTED ISSUES REMEDIATION PLAN"),

        ("Chờ khám", "Pending"),
        ("Chưa kiểm tra", "Not checked"),
        ("Bấm nút Khám bệnh phía trên để bắt đầu kiểm tra...", "Tap the Run Diagnostics button above to start checking..."),
        ("Đang khám...", "Checking..."),
        ("Tốt • Ổn định", "Good • Stable"),
        ("Cần chú ý", "Attention"),
        ("Phát hiện lỗi", "Issue Detected"),

        ("Đang quét giao diện mạng tun/utun của LocalDevVPN...", "Scanning LocalDevVPN tun/utun network interfaces..."),
        ("❌ Chưa bật LocalDevVPN! Đã dừng kiểm tra.", "❌ LocalDevVPN is not enabled! Diagnostics stopped."),
        ("Chưa bật LocalDevVPN! Đã dừng kiểm tra.", "LocalDevVPN is not enabled! Diagnostics stopped."),
        ("✅ Đã bật LocalDevVPN (Đang dùng Wi-Fi)", "✅ LocalDevVPN Enabled (Using Wi-Fi)"),
        ("Đã bật LocalDevVPN (Đang dùng Wi-Fi)", "LocalDevVPN Enabled (Using Wi-Fi)"),
        ("✅ Đã bật LocalDevVPN (Đang dùng 4G)", "✅ LocalDevVPN Enabled (Using Cellular)"),
        ("Đã bật LocalDevVPN (Đang dùng 4G)", "LocalDevVPN Enabled (Using Cellular)"),
        ("Chưa bật LocalDevVPN: Bạn hãy mở ứng dụng LocalDevVPN (hoặc StosVPN) lên và gạt nút Bật kết nối VPN, sau đó quay lại đây bấm Khám bệnh lại nhé!", "LocalDevVPN Not Enabled: Please open LocalDevVPN (or StosVPN) and turn on the VPN connection, then return here and run diagnostics again!"),
        ("💊 Chưa bật LocalDevVPN: Bạn hãy mở ứng dụng LocalDevVPN (hoặc StosVPN) lên và gạt nút Bật kết nối VPN, sau đó quay lại đây bấm Khám bệnh lại nhé!", "💊 LocalDevVPN Not Enabled: Please open LocalDevVPN (or StosVPN) and turn on the VPN connection, then return here and run diagnostics again!"),

        ("Tầng 1: Đang kiểm tra cấu trúc File Pairing...", "Layer 1: Checking Pairing File structure..."),
        ("❌ Thiếu File Pairing hoặc cấu trúc file bị hỏng (Cần cắm máy tính tạo lại)!", "❌ Missing Pairing File or corrupted file structure (Regenerate via computer)!"),
        ("Thiếu File Pairing hoặc cấu trúc file bị hỏng (Cần cắm máy tính tạo lại)!", "Missing Pairing File or corrupted file structure (Regenerate via computer)!"),
        ("Thiếu File Pairing: Hãy cắm iPhone/iPad vào máy tính, dùng idevicepair (hoặc jitterbugpair) để tạo lại file ghép nối rồi nạp lại vào ứng dụng.", "Missing Pairing File: Connect your iPhone/iPad to a computer, use idevicepair (or jitterbugpair) to generate a new pairing file, and import it into the app."),
        ("💊 Thiếu File Pairing: Hãy cắm iPhone/iPad vào máy tính, dùng idevicepair (hoặc jitterbugpair) để tạo lại file ghép nối rồi nạp lại vào ứng dụng.", "💊 Missing Pairing File: Connect your iPhone/iPad to a computer, use idevicepair (or jitterbugpair) to generate a new pairing file, and import it into the app."),
        ("Không có Wi-Fi: Đang gọi Phím tắt TẮT 4G để kiểm tra đường truyền 127.0.0.1...", "No Wi-Fi: Running Turn Off Cellular shortcut to test 127.0.0.1 tunnel..."),
        ("Tầng 2: Đang ping đường truyền ngầm lockdownd (Minimuxer)...", "Layer 2: Pinging lockdownd local tunnel (Minimuxer)..."),
        ("✅ Ghép nối & Đường truyền ngầm: Hoạt động hoàn hảo!", "✅ Pairing & Local Tunnel: Working perfectly!"),
        ("Ghép nối & Đường truyền ngầm: Hoạt động hoàn hảo!", "Pairing & Local Tunnel: Working perfectly!"),
        ("❌ Lỗi File Pairing hoặc Thiết bị đã ghép nối trên iPhone có vấn đề hoặc Kẹt đường truyền ngầm của iOS!", "❌ Pairing File error, trusted device issue on iPhone, or stuck iOS local tunnel!"),
        ("Lỗi File Pairing hoặc Thiết bị đã ghép nối trên iPhone có vấn đề hoặc Kẹt đường truyền ngầm của iOS!", "Pairing File error, trusted device issue on iPhone, or stuck iOS local tunnel!"),
        ("Kẹt đường truyền ngầm / Lỗi ghép nối: Hãy Khởi động lại (Restart) iPhone/iPad rồi thử lại. Nếu vẫn báo lỗi này, hãy cắm máy tính để thiết lập lại Thiết bị đã ghép nối (Trust) và tạo lại Pairing File mới!", "Stuck Tunnel / Pairing Issue: Please restart your iPhone/iPad and try again. If the error persists, connect to a computer to re-trust the device and generate a new Pairing File!"),
        ("💊 Kẹt đường truyền ngầm / Lỗi ghép nối: Hãy Khởi động lại (Restart) iPhone/iPad rồi thử lại. Nếu vẫn báo lỗi này, hãy cắm máy tính để thiết lập lại Thiết bị đã ghép nối (Trust) và tạo lại Pairing File mới!", "💊 Stuck Tunnel / Pairing Issue: Please restart your iPhone/iPad and try again. If the error persists, connect to a computer to re-trust the device and generate a new Pairing File!"),

        ("Đang gọi Phím tắt BẬT LẠI 4G để kiểm tra Máy chủ Anisette...", "Running Turn On Cellular shortcut to test Anisette Server..."),
        ("Đang kiểm tra gói dữ liệu bảo mật từ Máy chủ Anisette...", "Checking security headers from Anisette Server..."),
        ("❌ Máy chủ Anisette đang lỗi dữ liệu (Không trả về định dạng JSON hợp lệ).", "❌ Anisette Server data error (Invalid JSON response)."),
        ("Máy chủ Anisette đang lỗi dữ liệu (Không trả về định dạng JSON hợp lệ).", "Anisette Server data error (Invalid JSON response)."),
        ("❌ Máy chủ Anisette đang lỗi dữ liệu (Dù máy chủ vẫn mở nhưng thiếu mã X-Apple-I-MD / X-Apple-I-MD-M, không thể dùng để Refresh). Vui lòng vào Cài đặt -> Máy chủ Anisette đổi máy chủ khác!", "❌ Anisette Server data error (Server is online but missing X-Apple-I-MD / X-Apple-I-MD-M headers required for Refresh). Please go to Settings -> Anisette Server to switch servers!"),
        ("Máy chủ Anisette đang lỗi dữ liệu (Dù máy chủ vẫn mở nhưng thiếu mã X-Apple-I-MD / X-Apple-I-MD-M, không thể dùng để Refresh). Vui lòng vào Cài đặt -> Máy chủ Anisette đổi máy chủ khác!", "Anisette Server data error (Server is online but missing X-Apple-I-MD / X-Apple-I-MD-M headers required for Refresh). Please go to Settings -> Anisette Server to switch servers!"),
        ("Lỗi Máy chủ Anisette: Máy chủ hiện tại không trả về đủ mã bảo mật (X-Apple-I-MD / machineID) để Làm mới App. Vui lòng vào tab Cài đặt -> Máy chủ Anisette để đổi sang máy chủ khác!", "Anisette Server Error: The current server did not return required security headers (X-Apple-I-MD / machineID) for App Refresh. Please go to Settings -> Anisette Server and choose another server!"),
        ("💊 Lỗi Máy chủ Anisette: Máy chủ hiện tại không trả về đủ mã bảo mật (X-Apple-I-MD / machineID) để Làm mới App. Vui lòng vào tab Cài đặt -> Máy chủ Anisette để đổi sang máy chủ khác!", "💊 Anisette Server Error: The current server did not return required security headers (X-Apple-I-MD / machineID) for App Refresh. Please go to Settings -> Anisette Server and choose another server!"),

        ("Đang kiểm tra Chứng chỉ phát triển và Tài khoản Apple ID...", "Checking Developer Certificate and Apple ID Account..."),
        ("❌ Chứng chỉ lỗi hoặc chưa đăng nhập tài khoản Apple ID!", "❌ Certificate error or Apple ID account not signed in!"),
        ("Chứng chỉ lỗi hoặc chưa đăng nhập tài khoản Apple ID!", "Certificate error or Apple ID account not signed in!"),
        ("Lỗi Chứng chỉ gốc: Chưa có chứng chỉ hợp lệ hoặc bạn chưa đăng nhập Apple ID. Hãy vào tab Cài đặt -> Tài khoản để đăng nhập lại và làm mới ứng dụng.", "Root Certificate Error: No valid certificate found or you are not signed in to an Apple ID. Go to Settings -> Account to sign in again and refresh your apps."),
        ("💊 Lỗi Chứng chỉ gốc: Chưa có chứng chỉ hợp lệ hoặc bạn chưa đăng nhập Apple ID. Hãy vào tab Cài đặt -> Tài khoản để đăng nhập lại và làm mới ứng dụng.", "💊 Root Certificate Error: No valid certificate found or you are not signed in to an Apple ID. Go to Settings -> Account to sign in again and refresh your apps."),
        ("Đang quét và đối chiếu chứng chỉ của toàn bộ ứng dụng đã cài...", "Scanning and verifying certificates of all installed apps..."),
        ("⚠️ Không thể đối chiếu do chưa có Chứng chỉ gốc ở Bước 4.", "⚠️ Cannot verify because no Root Certificate was found in Step 4."),
        ("Không thể đối chiếu do chưa có Chứng chỉ gốc ở Bước 4.", "Cannot verify because no Root Certificate was found in Step 4."),

        ("Đang kiểm tra cấu trúc ID và Phần mở rộng (App Extensions) của các ứng dụng...", "Checking App ID structure and App Extensions of installed apps..."),
        ("✅ Hệ thống đang dùng chuẩn gộp 1 ID chính mới nhất (Tối ưu làm mới & Tiết kiệm App ID).", "✅ System is using the latest unified 1-Main-ID standard (Optimized refresh & App ID saving)."),
        ("Hệ thống đang dùng chuẩn gộp 1 ID chính mới nhất (Tối ưu làm mới & Tiết kiệm App ID).", "System is using the latest unified 1-Main-ID standard (Optimized refresh & App ID saving)."),
        ("✅ Chuẩn ID mới: Tất cả ứng dụng đều dùng 1 ID chính duy nhất (Giữ mở rộng ăn theo, làm mới siêu ổn định).", "✅ New ID Standard: All apps use a single Main ID (Extensions attached to main profile, ultra-stable refresh)."),
        ("Chuẩn ID mới: Tất cả ứng dụng đều dùng 1 ID chính duy nhất (Giữ mở rộng ăn theo, làm mới siêu ổn định).", "New ID Standard: All apps use a single Main ID (Extensions attached to main profile, ultra-stable refresh)."),

        // --- UserCustomizationsView.swift (Tùy Chỉnh Người Dùng) ---
        ("Tùy Chỉnh Người Dùng", "User Customizations"),
        ("Thiết lập chuyên sâu quy trình cài đặt, xác minh và làm mới ứng dụng", "Advanced configuration for app installation, verification, and refresh workflows"),
        ("DỮ LIỆU ĐỊNH DANH ANISETTE", "ANISETTE IDENTITY DATA"),
        ("Anisette trực tiếp trên thiết bị", "On-Device Anisette"),
        ("Chạy trình giả lập định danh ngay trên máy thay vì dùng máy chủ từ xa", "Run identity provisioning directly on-device instead of using a remote server"),
        ("Cấu hình máy khách Anisette", "Anisette Client Configuration"),
        ("Xem và quản lý thông tin định danh thiết bị cùng dữ liệu cấp phép Anisette", "View and manage device identity info and Anisette provisioning data"),
        ("Đặt lại dữ liệu adi.pb", "Reset adi.pb Data"),
        ("Xoá dữ liệu cấp phép Anisette cục bộ khỏi Chuỗi khóa bảo mật", "Remove local Anisette provisioning data from Keychain"),

        ("CÀI ĐẶT CHUNG", "GENERAL SETTINGS"),
        ("Tùy chỉnh tệp cấu hình Info.plist", "Customize Info.plist"),
        ("Tùy chỉnh Mã định danh ứng dụng (ID)", "Customize App Bundle ID"),
        ("Tùy chỉnh Tiện ích mở rộng", "Customize App Extensions"),
        ("Chế độ nhập tệp mặc định", "Default App Import Mode"),
        ("Xác nhận trước khi cài đặt ứng dụng", "Confirm Before Installing Apps"),
        ("Hiển thị hộp thoại xác nhận trước khi cài đặt hoặc nhập tệp ứng dụng", "Show a confirmation dialog before installing or importing app files"),
        ("Xoá tùy chỉnh khi gỡ cài đặt", "Clear Customizations on Uninstall"),
        ("Đặt lại hồ sơ cấp phép, chứng chỉ tùy chỉnh và dữ liệu phụ khi xoá ứng dụng", "Reset provisioning profiles, custom certificates, and auxiliary data when uninstalling apps"),
        ("Tự động mở ứng dụng sau khi cài xong", "Auto-Launch App After Install"),
        ("Tự động khởi chạy ứng dụng ngay sau khi quá trình cài đặt hoàn tất", "Automatically launch the app as soon as installation completes"),
        ("Tự động sửa định danh Nhóm ứng dụng", "Auto-Fix App Group IDs"),
        ("Bắt buộc đối với tài khoản nhà phát triển miễn phí", "Required for free developer accounts"),
        ("Tự động sửa lỗi lệch chữ hoa/thường trong Nhóm ứng dụng", "Automatically fix case sensitivity mismatches in App Group IDs"),
        ("Tùy chỉnh Biểu tượng ứng dụng", "Customize App Icon"),
        ("Hỏi chọn biểu tượng thay thế trước khi cài đặt", "Prompt to choose an alternate icon before installation"),

        ("XÁC MINH ỨNG DỤNG", "APP VERIFICATION"),
        ("Tắt tất cả bước xác minh", "Disable All Verifications"),
        ("Kiểm tra Mã định danh gói (ID ứng dụng)", "Verify Bundle Identifier (App ID)"),
        ("Kiểm tra phiên bản hệ điều hành iOS", "Verify iOS Version Compatibility"),
        ("Kiểm tra phiên bản ứng dụng", "Verify App Version"),
        ("Kiểm tra quyền truy cập ứng dụng", "Verify App Permissions"),

        ("LÀM MỚI QUA MẠNG DI ĐỘNG (4G/5G)", "CELLULAR REFRESH (4G/5G)"),
        ("Làm mới qua mạng di động (4G/5G)", "Refresh Over Cellular (4G/5G)"),
        ("Tự động bật/tắt dữ liệu di động qua ứng dụng Phím tắt trong quá trình gia hạn", "Automatically toggle cellular data via Shortcuts during app refresh"),
        ("2 phím tắt cần thiết để làm mới ứng dụng qua 4G:", "2 shortcuts required for refreshing apps over Cellular:"),
        ("Bật 4G", "Turn On Cellular"),
        ("Tắt 4G", "Turn Off Cellular"),
        ("Tên phím tắt Bật mạng di động", "Turn On Cellular Shortcut Name"),
        ("Nhập tên chính xác của phím tắt Bật 4G trong ứng dụng Phím tắt (mặc định: TurnOnData)", "Enter the exact name of the Turn On Cellular shortcut in the Shortcuts app (default: TurnOnData)"),
        ("Tên phím tắt Tắt mạng di động", "Turn Off Cellular Shortcut Name"),
        ("Nhập tên chính xác của phím tắt Tắt 4G trong ứng dụng Phím tắt (mặc định: TurnOffData)", "Enter the exact name of the Turn Off Cellular shortcut in the Shortcuts app (default: TurnOffData)"),

        ("NHÂN KẾT NỐI MINIMUXER", "MINIMUXER GATEWAY BACKEND"),
        ("Cổ điển (Legacy)", "Legacy"),
        ("Hiện đại (Modern)", "Modern"),
        ("Tiêu chuẩn", "Standard"),
        ("Nguyên bản (Native)", "Native"),
        ("Nhân Rust", "Rust Backend"),
        ("Nhân C", "C Backend"),
        ("Nhân Swift", "Swift Backend"),
        ("Giao thức idevice", "idevice Protocol"),
        ("Giao thức usbmuxd", "usbmuxd Protocol"),

        ("Hỏi người dùng", "Prompt User"),
        ("Dùng hồ sơ chính", "Use Main Profile"),
        ("Luôn hỏi", "Always Ask"),
        ("Giữ nguyên", "Keep"),
        ("Giữ tất cả", "Keep All"),
        ("Giữ tiện ích", "Keep Extensions"),
        ("Xoá bỏ", "Remove"),
        ("Xoá tất cả", "Clear All"),
        ("Xoá tiện ích", "Remove Extensions"),
        ("Đăng ký hồ sơ mới", "Register New"),
        ("Tạo hồ sơ riêng", "Create Separate Profiles"),
        ("Tự động", "Automatic"),
        ("Không dùng", "None"),
        ("Tắt", "Off"),
        ("Đã tắt", "Disabled"),
        ("Đã bật", "Enabled"),
        ("Tệp (Files)", "Files"),
        ("Tệp tin", "File"),
        ("Ứng dụng Tệp", "Files App"),
        ("Liên kết URL", "URL"),
        ("Liên kết mạng", "Web URL"),
        ("Liên kết", "Link"),

        ("Cần Khởi Động Lại", "Restart Required"),
        ("Khởi động lại ngay", "Restart Now"),
        ("Việc thay đổi cấu hình Anisette sẽ làm mất hiệu lực dữ liệu Anisette hiện tại và tài khoản của bạn sẽ được đăng xuất.\n\nThao tác này yêu cầu khởi động lại ứng dụng, bạn có muốn tiếp tục không?", "Changing the Anisette configuration will invalidate your current Anisette data and sign out your account.\n\nThis action requires restarting the app. Do you want to continue?"),
        ("Thay đổi nhân kết nối Minimuxer yêu cầu khởi động lại SideStore. Nếu nhấn Huỷ, thay đổi sẽ không được lưu.", "Changing the Minimuxer backend requires restarting SideStore. If you tap Cancel, the change will not be saved."),
        ("Thao tác này sẽ đăng xuất ID Apple của bạn khỏi SideStore và xoá dữ liệu adi.pb đã cấp phép khỏi Chuỗi khóa bảo mật. Chứng chỉ ký hiện tại của bạn vẫn sẽ được giữ nguyên.", "This will sign out your Apple ID from SideStore and remove provisioned adi.pb data from Keychain. Your current signing certificate will be preserved."),
        ("Đặt lại & Đăng xuất", "Reset & Sign Out"),
        ("Đã đăng xuất ID Apple. Bây giờ bạn có thể đăng nhập lại với dữ liệu cấp phép mới.", "Signed out of Apple ID. You can now sign in again with new provisioning data."),
        ("Đã đăng xuất ID Apple. Đã đặt lại adi.pb và cấu hình tiêu đề về mặc định.", "Signed out of Apple ID. Reset adi.pb and restored header configuration to default."),
        ("Đã xoá dữ liệu adi.pb!", "Cleared adi.pb data!")
    ]

    private static let part4_refreshSideJITNewsAndPipeline: [Pair] = [
        // --- RefreshAttemptsView (Lịch Sử Làm Mới) ---
        ("Lịch Sử Làm Mới", "Refresh History"),
        ("Theo dõi chi tiết các lần tự động gia hạn & làm mới ứng dụng", "Track detailed auto-renewal & app refresh history"),
        ("✓ Chưa Có Lịch Sử Làm Mới", "✓ No Refresh History Yet"),
        ("Lịch sử làm mới hiện đang trống.\nKhi bạn sử dụng SideStore, hệ thống sẽ tự động ghi lại chi tiết các lần gia hạn ứng dụng tại đây.", "Refresh history is currently empty.\nAs you use SideStore, the system will automatically record app renewal details here."),
        ("Xoá toàn bộ lịch sử?", "Clear All History?"),
        ("Đã xoá toàn bộ lịch sử làm mới", "Cleared all refresh history"),
        ("  ✓ Thành công  ", "  ✓ Success  "),
        ("✓ Thành công", "✓ Success"),
        ("Tất cả ứng dụng đã được gia hạn thành công.", "All apps were refreshed successfully."),
        ("  ✕ Thất bại  ", "  ✕ Failed  "),
        ("✕ Thất bại", "✕ Failed"),
        ("Đã xảy ra lỗi không xác định trong quá trình làm mới.", "An unknown error occurred during the refresh process."),

        // --- SideJITServerConfigView.swift (Cấu hình SideJITServer) ---
        ("Đang dò tìm Bonjour…", "Discovering Bonjour…"),
        ("Đang kiểm tra kết nối…", "Checking connection…"),
        ("Không thể kết nối", "Unable to Connect"),
        ("SideJITServer", "SideJITServer"),
        ("Kích hoạt biên dịch JIT tốc độ cao cho ứng dụng trên iOS 17+", "Enable high-speed JIT compilation for apps on iOS 17+"),
        ("KÍCH HOẠT DỊCH VỤ", "SERVICE ACTIVATION"),
        ("Bật máy chủ SideJITServer", "Enable SideJITServer"),
        ("Bắt buộc để kích hoạt JIT trên iOS 17 trở lên", "Required to enable JIT on iOS 17 and later"),
        ("TRẠNG THÁI KẾT NỐI", "CONNECTION STATUS"),
        ("Trạng thái", "Status"),
        ("Địa chỉ phân giải", "Resolved Address"),
        ("Đang phân giải…", "Resolving…"),
        ("Sao chép địa chỉ", "Copy Address"),
        ("Chế độ phân giải", "Resolution Mode"),
        ("Tự động (Bonjour mDNS)", "Automatic (Bonjour mDNS)"),
        ("Thủ công (Tùy chỉnh)", "Manual (Custom)"),
        ("ĐỊA CHỈ MÁY CHỦ", "SERVER ADDRESS"),
        ("Để trống ô này nếu bạn muốn tự động tìm kiếm máy chủ SideJITServer trong mạng nội bộ thông qua giao thức Bonjour.", "Leave this field blank to automatically discover SideJITServer on your local network via Bonjour."),
        ("CHẨN ĐÁN & CÔNG CỤ", "DIAGNOSTICS & TOOLS"),
        ("CHẨN ĐOÁN & CÔNG CỤ", "DIAGNOSTICS & TOOLS"),
        ("Kiểm tra kết nối (Ping)", "Test Connection (Ping)"),
        ("Làm mới bộ nhớ đệm thiết bị (/re/)", "Refresh Device Cache (/re/)"),
        ("Kiểm tra thông tin phiên bản (/ver/)", "Check Version Info (/ver/)"),
        ("PHẢN HỒI MỚI NHẤT TỪ MÁY CHỦ", "LATEST SERVER RESPONSE"),
        ("LỖI", "ERROR"),
        ("Sao chép phản hồi", "Copy Response"),
        ("Đã sao chép vào bộ nhớ tạm!", "Copied to clipboard!"),
        ("URL không hợp lệ", "Invalid URL"),
        ("<dữ liệu nhị phân>", "<binary data>"),
        ("THÔNG TIN GIỚI THIỆU", "ABOUT"),
        ("Cơ chế hoạt động của SideJITServer", "How SideJITServer Works"),
        ("SideJITServer giúp gắn dịch vụ debugserver của Apple từ máy tính vào các ứng dụng đang chạy trên iOS 17+ thông qua mạng Wi-Fi nội bộ hoặc cáp USB.", "SideJITServer attaches Apple's debugserver from your computer to running apps on iOS 17+ over local Wi-Fi or USB."),
        ("Khi SideStore yêu cầu bật JIT, SideJITServer sẽ gửi tín hiệu gỡ lỗi và kích hoạt thực thi Just-In-Time (JIT) ngay lập tức.", "When SideStore requests JIT, SideJITServer sends a debug signal and enables Just-In-Time (JIT) execution immediately."),

        // --- SourcesViewController.swift (Tin tức, Hướng dẫn & Sửa lỗi) ---
        ("Chạm để phát video hướng dẫn", "Tap to play video guide"),
        ("HƯỚNG DẪN VIDEO", "VIDEO GUIDE"),
        ("Xem video hướng dẫn chi tiết bên dưới để thực hiện từng bước trực quan và chính xác nhất.", "Watch the detailed video guide below to follow each step visually and accurately."),
        ("Tin tức & Sửa lỗi", "News & Troubleshooting"),
        ("Cẩm nang khắc phục sự cố do cộng đồng mạng chia sẻ", "Community-shared troubleshooting handbook & guides"),
        ("TỔNG HỢP CÁC DANH MỤC", "ALL CATEGORIES"),
        ("  Mới nhất ▲  ", "  Newest ▲  "),
        ("Mới nhất ▲", "Newest ▲"),
        ("• Nhấn để xem chi tiết hướng dẫn đầy đủ và hình ảnh minh họa...", "• Tap to view full step-by-step instructions and illustrations..."),
        ("  ★ MỚI NHẤT  ", "  ★ NEWEST  "),
        ("★ MỚI NHẤT", "★ NEWEST"),
        ("  • Chi tiết  ", "  • Details  "),
        ("• Chi tiết", "• Details"),
        ("Không thể tải hình ảnh minh họa", "Unable to load illustration image"),
        ("  Thử tải lại ảnh  ", "  Retry Loading Image  "),
        ("Thử tải lại ảnh", "Retry Loading Image"),
        ("Chờ tải xong bạn chọn Lưu Vào Tệp để lưu file", "Wait for download to finish, then select Save to Files to save"),
        ("Lưu Vào Tệp", "Save to Files"),
        ("Nhấn Vào Đây Để Tải Về", "Tap Here to Download"),
        ("Đang Tải Về", "Downloading..."),
        ("Mọi cách khắc phục không đảm bảo thành công 100%, bạn cần kiên nhẫn và thực hiện lại nhiều lần.", "Troubleshooting methods are not 100% guaranteed; please be patient and try multiple times if needed."),
        ("HƯỚNG DẪN & KHẮC PHỤC SỰ CỐ", "TROUBLESHOOTING & GUIDE"),
        ("Nội dung hướng dẫn đang được cập nhật.", "Guide content is currently being updated."),
        ("Dữ liệu hướng dẫn được đồng bộ trực tiếp từ hệ thống máy chủ\nKéo xuống để cập nhật các hướng dẫn mới nhất", "Guide data is synced directly from the server\nPull down to refresh the latest guides"),
        ("  Tải Lại Hướng Dẫn  ", "  Reload Guides  "),
        ("Tải Lại Hướng Dẫn", "Reload Guides"),
        ("Đang tải danh sách hướng dẫn...", "Loading guides list..."),
        ("Vui lòng chờ trong giây lát khi hệ thống đồng bộ nội dung mới nhất.", "Please wait a moment while the system syncs the latest content."),
        ("Đường dẫn cấu hình hướng dẫn không hợp lệ.", "Invalid guide configuration URL."),
        ("Hiện chưa có bài viết hướng dẫn nào trong tệp cấu hình.", "There are currently no guide articles in the configuration file."),
        ("Không thể kết nối tới máy chủ GitHub. Vui lòng kiểm tra kết nối mạng và thử lại.", "Unable to connect to GitHub server. Please check your network connection and try again."),
        ("Chưa tải được dữ liệu", "Failed to Load Data"),

        // --- NewsViewController (Tổng quan & Tính năng 4G) ---
        ("Tổng quan & Tính năng", "Overview & Features"),
        ("Tự động làm mới ứng dụng qua 4G/5G & Hướng dẫn Phím tắt", "Auto-refresh apps over 4G/5G & Shortcuts Guide"),
        ("PHÍM TẮT & LÀM MỚI 4G", "SHORTCUTS & 4G REFRESH"),
        ("Bật 'Cellular Refresh' và thêm các phím tắt để tự động gia hạn ứng dụng trực tiếp qua mạng 4G/5G.", "Enable 'Cellular Refresh' and add shortcuts to automatically refresh apps directly over 4G/5G."),
        ("Cellular Refresh (Refresh Qua 4G)", "Cellular Refresh (Refresh over 4G)"),
        ("Đã bật mặc định", "Enabled by default"),
        ("Chưa bật", "Disabled"),
        ("Phím tắt Tắt 4G", "Turn Off 4G Shortcut"),
        ("Phím tắt Bật 4G", "Turn On 4G Shortcut"),
        ("Tự động làm mới App (6:00 sáng)", "Auto Refresh Apps (6:00 AM)"),
        ("Tự động làm mới App (15:00 chiều)", "Auto Refresh Apps (3:00 PM)"),
        ("HƯỚNG DẪN TỰ ĐỘNG HÓA", "AUTOMATION GUIDE"),
        ("BƯỚC 1", "STEP 1"),
        ("Mở Phím Tắt mục Auto Refresh 4G (Auto Refresh 4G 2) và nhấn vào dấu xổ xuống:", "Open the Shortcuts app, find Auto Refresh 4G (Auto Refresh 4G 2), and tap the dropdown arrow:"),
        ("BƯỚC 2", "STEP 2"),
        ("Bật nút Tự động hóa:", "Turn on the Automation toggle:"),
        ("Đang tải ảnh...", "Loading image..."),
        ("Không tải được ảnh. Vui lòng kiểm tra mạng.", "Failed to load image. Please check your network connection."),
        ("HƯỚNG DẪN VIDEO PHÍM TẮT", "SHORTCUT VIDEO GUIDE"),
        ("Nếu phím tắt tải về không tương thích với phiên bản iOS trên máy của bạn, bạn có thể xem video bên dưới để tự tạo phím tắt.", "If the downloaded shortcut is incompatible with your iOS version, watch the video below to create it yourself."),

        // --- PipelineHandler.swift (Chọn App ID, Tiện ích & Cài đặt) ---
        ("Chọn Định Danh (App ID)", "Select App ID"),
        ("Tự động gộp mọi tiện ích mở rộng vào 1 ID chính duy nhất", "Automatically merge all app extensions into a single main App ID"),
        ("Dùng ID gốc của IPA", "Use Original IPA Bundle ID"),
        ("Dùng lại ID cũ", "Reuse Existing App ID"),
        ("Hiện không có ID cũ nào rảnh rỗi ngoài các ứng dụng đang hoạt động.", "No unused App IDs are currently available outside of active apps."),
        ("0 ID", "0 ID"),
        ("Cài đè lên App", "Overwrite Existing App"),
        ("Chưa có ứng dụng nào trên máy có thể cài đè.", "No installed apps available to overwrite."),
        ("Cài đè", "Overwrite"),
        ("Tự nhập Bundle ID tùy chỉnh khác", "Enter Custom Bundle ID"),
        ("com.example.app", "com.example.app"),
        ("Bắt đầu Cài Đặt", "Start Installation"),
        ("Hủy cài đặt", "Cancel Installation"),
        ("Tiện Ích Mở Rộng (Extensions)", "App Extensions"),
        ("Chọn phương thức xử lý App ID cho các tiện ích đi kèm", "Choose how to handle App IDs for bundled app extensions"),
        ("Giữ tất cả 1 cách thông minh", "Smart Keep All"),
        ("Giữ nguyên tất cả tiện ích chỉ dùng 1 App ID", "Keep all extensions using only 1 main App ID"),
        ("Giữ tất cả và tạo App ID riêng", "Keep All with Separate App IDs"),
        ("Đăng ký từng App ID riêng cho mỗi tiện ích (Tốn nhiều ID)", "Register a separate App ID for each extension (Uses more IDs)"),
        ("Tùy chọn từng tiện ích...", "Choose Extensions Manually..."),
        ("Chọn các tiện ích muốn giữ hoặc gỡ bỏ", "Select which extensions to keep or remove"),
        ("Gỡ bỏ tất cả tiện ích", "Remove All Extensions"),
        ("Chỉ cài ứng dụng chính, chỉ dùng 1 App ID", "Install main app only, using 1 App ID"),
        ("Không Khớp Bundle ID", "Bundle ID Mismatch"),
        ("PipelineHandler: Không thể kiểm tra quyền vì màn hình hiển thị không khả dụng", "PipelineHandler: Cannot review permissions because presenter is unavailable"),
        ("Không thể mở danh sách tiện ích mở rộng.", "Could not open the app extensions list."),
        ("Phiên Bản iOS Không Hỗ Trợ", "Unsupported iOS Version"),
        ("Bạn có muốn tải xuống phiên bản cuối cùng tương thích với thiết bị này không?", "Would you like to download the last compatible version for this device?"),
        ("Hoàn Tất Làm Mới", "Finish Refreshing"),
        ("Để hoàn tất quá trình làm mới, SideStore cần được chuyển xuống chạy nền. Bạn có thể tự thoát ra Màn hình chính hoặc bấm \"Tiếp tục\" bên dưới, sau đó mở lại SideStore.", "To complete the refresh process, SideStore needs to enter the background. You can swipe to the Home Screen yourself or tap \"Continue\" below, then reopen SideStore."),
        ("Mã định danh nhóm nhà phát triển (Team ID) đang trống.", "Developer Team ID is empty."),
        ("Sai Lệch App Group", "App Group Mismatch"),
        ("Sửa & Tiếp tục", "Fix & Continue"),
        ("Giữ nguyên gốc", "Keep Original"),
        ("Tùy Chỉnh Biểu Tượng", "Customize App Icon"),
        ("Chọn từ Thư viện ảnh", "Choose from Photos"),
        ("Tải lên Biểu tượng Tùy chỉnh", "Upload Custom Icon"),
        ("Giữ biểu tượng gốc", "Keep Original Icon"),
        ("Chọn Hồ Sơ Cấu Hình", "Select Provisioning Profile"),
        ("Mặc định (Hồ sơ nhóm tự động)", "Default (Automatic Team Profile)"),
        ("✓ Sẵn sàng", "✓ Ready"),
        ("Thiếu khóa", "Missing Key")
    ]

    private static let part5_installedAppsAndBrowse: [Pair] = [
        // --- InstalledAppsViewController (Tab Ứng dụng) ---
        ("Quản lý, cài đặt tệp .ipa & gia hạn ứng dụng dễ dàng", "Easily manage, install .ipa files & refresh your apps"),
        (" IPA", " IPA"),
        ("Chuyển qua LiveContainer", "Switch to LiveContainer"),
        ("  Bác Sĩ Hệ Thống • Khám lỗi VPN, Pairing & Chứng chỉ  ", "  System Doctor • Diagnose VPN, Pairing & Certificates  "),
        ("Không tìm thấy LiveContainer", "LiveContainer Not Found"),
        ("Bản cài đặt này chưa được gộp hoặc chưa cài đặt LiveContainer.", "This installation is not merged with LiveContainer or LiveContainer is not installed."),
        ("Hết hạn sau", "Expires in"),
        ("Đã thu hồi", "Revoked"),
        ("ĐÃ THU HỒI", "REVOKED"),
        ("Xem danh sách App ID", "View App IDs"),
        ("ĐÃ CÀI ĐẶT", "INSTALLED"),
        ("ĐANG HOẠT ĐỘNG", "ACTIVE"),
        ("KHÔNG HOẠT ĐỘNG", "INACTIVE"),
        ("  🩺 Bác Sĩ  ", "  🩺 Doctor  "),
        ("🩺 Bác Sĩ", "🩺 Doctor"),
        ("Đang làm mới", "Refreshing"),
        ("Không có mô tả chi tiết cho bản cập nhật này.", "No detailed description available for this update."),
        ("Không thể làm mới 1 ứng dụng.", "Failed to refresh 1 app."),
        ("Không thể kiểm tra cập nhật", "Could Not Check for Updates"),
        ("Cài đặt tệp IPA", "Install IPA File"),
        ("Xuất bản sao lưu ứng dụng", "Export App Backup"),
        ("Tải lên biểu tượng ứng dụng tùy chỉnh", "Upload Custom App Icon"),
        ("Ứng dụng không hoạt động là gì?", "What Are Inactive Apps?"),
        ("Tài khoản ID Apple miễn phí chỉ được phép kích hoạt tối đa 3 ứng dụng và tiện ích mở rộng (App Extensions) cùng lúc. Các ứng dụng không hoạt động sẽ không tính vào giới hạn này, nhưng bạn cần kích hoạt lại chúng khi muốn mở.", "Free Apple Developer accounts are limited to 3 active apps and app extensions at a time. Inactive apps don't count towards this limit, but you must reactivate them before opening."),
        ("Tài khoản ID Apple miễn phí chỉ được phép kích hoạt tối đa 3 ứng dụng cùng lúc. Các ứng dụng không hoạt động sẽ được tự động sao lưu dữ liệu và tạm gỡ khỏi màn hình chính để nhường chỗ, và sẽ được cài đặt lại nguyên vẹn dữ liệu khi bạn kích hoạt lại.", "Free Apple Developer accounts are limited to 3 active apps at a time. Inactive apps have their data automatically backed up and are temporarily removed from the Home Screen to free up slots, and will be restored with all data intact when reactivated."),
        ("Nếu bạn đang bật tính năng mở khóa giới hạn 3 ứng dụng (MacDirtyCow / SparseRestore), bạn có thể kích hoạt tối đa lên đến 10 ứng dụng và tiện ích mở rộng.", "If you have the 3-app limit bypass enabled (MacDirtyCow / SparseRestore), you can activate up to 10 apps and app extensions simultaneously."),
        ("Tài khoản ID Apple miễn phí chỉ được phép kích hoạt tối đa 3 ứng dụng cùng lúc. Các ứng dụng không hoạt động sẽ được tự động sao lưu dữ liệu và tạm gỡ khỏi màn hình chính để nhường chỗ, và sẽ được cài đặt lại nguyên vẹn dữ liệu khi bạn kích hoạt lại.\n\nNếu bạn đang bật tính năng mở khóa giới hạn 3 ứng dụng (MacDirtyCow / SparseRestore), bạn có thể kích hoạt tối đa lên đến 10 ứng dụng và tiện ích mở rộng.", "Free Apple Developer accounts are limited to 3 active apps at a time. Inactive apps have their data automatically backed up and are temporarily removed from the Home Screen to free up slots, and will be restored with all data intact when reactivated.\n\nIf you have the 3-app limit bypass enabled (MacDirtyCow / SparseRestore), you can activate up to 10 apps and app extensions simultaneously."),
        ("Không thể kích hoạt quá 3 ứng dụng", "Cannot Activate More Than 3 Apps"),
        ("Tài khoản ID Apple miễn phí bị giới hạn tối đa 3 ứng dụng và tiện ích mở rộng hoạt động cùng lúc. Vui lòng chọn một ứng dụng bên dưới để tạm ngưng kích hoạt.", "Free Apple Developer accounts are limited to 3 active apps and app extensions at a time. Please choose an app below to deactivate."),
        ("Vượt quá giới hạn 3 ứng dụng & tiện ích", "3-App & Extension Limit Exceeded"),
        ("Tài khoản ID Apple miễn phí bị giới hạn tối đa 3 ứng dụng hoạt động cùng lúc. Vui lòng chọn một ứng dụng bên dưới để tạm ngưng kích hoạt.", "Free Apple Developer accounts are limited to 3 active apps at a time. Please choose an app below to deactivate."),
        ("Có 1 bản cập nhật không tương thích", "1 Incompatible Update Available"),
        ("Xóa hoàn toàn", "Delete Completely"),
        ("Gỡ khỏi danh sách", "Remove from List"),
        ("Gỡ bỏ", "Remove"),
        ("Bạn cũng cần xóa biểu tượng ứng dụng trên Màn hình chính để gỡ cài đặt hoàn toàn.", "You must also delete the app icon from the Home Screen to completely uninstall it."),
        ("Thao tác này cũng sẽ xóa toàn bộ dữ liệu sao lưu của ứng dụng này.", "This will also delete all backed-up data for this app."),
        ("Bắt đầu sao lưu?", "Start Backup?"),
        ("Thao tác này sẽ ghi đè lên bản sao lưu trước đó. Vui lòng giữ SideStore luôn mở cho đến khi quá trình sao lưu hoàn tất.", "This will overwrite the previous backup. Please keep SideStore open until the backup process is complete."),
        ("Sử dụng tùy chọn 'Khôi phục bản sao lưu' để nạp dữ liệu vừa nhập vào ứng dụng.", "Use the 'Restore Backup' option to load the imported data into the app."),
        ("Bạn có chắc chắn muốn khôi phục bản sao lưu này không?", "Are you sure you want to restore this backup?"),
        ("Bạn có chắc chắn muốn xóa bản sao lưu của ứng dụng này không? Hành động này không thể hoàn tác.", "Are you sure you want to delete this app's backup? This action cannot be undone."),
        ("Xóa bản sao lưu", "Delete Backup"),
        ("Mở ứng dụng", "Open App"),
        ("Làm mới (Gia hạn)", "Refresh"),
        ("Ký lại chứng chỉ", "Re-sign"),
        ("Từ bộ nhớ đệm (Cache)", "From Cache"),
        ("Tải lại từ Nguồn", "Download from Source"),
        ("Cài đặt lại", "Reinstall"),
        ("Bật tăng tốc JIT", "Enable JIT"),
        ("Tạo bản sao lưu", "Back Up"),
        ("Xuất thư mục gốc (Raw)", "Export Raw Directory"),
        ("Xuất tệp nén (ZIP)", "Export ZIP Archive"),
        ("Xuất bản sao lưu", "Export Backup"),
        ("Nhập thư mục gốc (Raw)", "Import Raw Directory"),
        ("Nhập tệp nén (ZIP)", "Import ZIP Archive"),
        ("Nhập bản sao lưu", "Import Backup"),
        ("Khôi phục bản sao lưu liền trước", "Restore Previous Backup"),
        ("Khôi phục biểu tượng gốc", "Restore Original Icon"),
        ("Thông tin chi tiết", "App Info"),
        ("Đổi biểu tượng (Icon)", "Change Icon"),
        ("Sao lưu & Khôi phục", "Backup & Restore"),
        ("Đổi hồ sơ cấu hình (Profile)", "Change Provisioning Profile"),
        ("Đặt lại hồ sơ mặc định", "Reset to Default Profile"),
        ("Hồ sơ cấu hình (Profile)", "Provisioning Profile"),

        // --- BrowseViewController (Kho App Game) ---
        ("File IPA Đã Tải", "Downloaded IPAs"),
        ("Quản Lý Nguồn App", "Manage App Sources"),
        ("📥 Đã tải", "📥 Downloads"),
        ("➕ Nguồn", "➕ Sources"),
        ("🌐 Tất cả nguồn • Chạm để lọc nguồn", "🌐 All Sources • Tap to Filter"),
        ("Tìm tên App, Game, tác giả, Bundle ID...", "Search apps, games, developers, Bundle ID..."),
        ("DANH SÁCH APP & GAME", "APPS & GAMES LIST"),
        ("🗂️ Chọn nguồn", "🗂️ Select Source"),
        ("✍️ KÝ APP", "✍️ SIGN APP"),
        ("⬇️ TẢI VỀ", "⬇️ DOWNLOAD"),
        ("✍️ KÝ APP NGAY", "✍️ SIGN APP NOW"),
        ("⬇️ TẢI VỀ IPA", "⬇️ DOWNLOAD IPA"),
        ("Chưa có file IPA nào được tải về.\nHãy bấm “⬇️ TẢI VỀ” ở ngoài để lưu IPA vào đây!", "No IPA files downloaded yet.\nTap “⬇️ DOWNLOAD” on any app to save its IPA here!"),
        ("Xóa hết", "Clear All"),
        ("Xóa tất cả file IPA?", "Delete All IPA Files?"),
        ("Toàn bộ các file .ipa đã tải trong bộ nhớ sẽ bị xóa để giải phóng dung lượng.", "All downloaded .ipa files in local storage will be permanently deleted to free up space."),
        ("Xóa tất cả", "Delete All"),
        ("📤 Chia sẻ / Lưu vào Tệp (Files)", "📤 Share / Save to Files"),
        ("🗑️ Xóa file IPA này", "🗑️ Delete This IPA File"),
        ("Nguồn Mới", "New Source"),
        ("CHẠM ĐỂ XEM RIÊNG • BẬT CÔNG TẮC ĐỂ GỘP CHUNG", "TAP TO VIEW ONLY • TOGGLE SWITCH TO MERGE IN ALL"),
        ("➕ Thêm Nguồn JSON Mới", "➕ Add New JSON Source"),
        ("Nhập hoặc dán đường dẫn nguồn .json bạn muốn thêm:", "Enter or paste the .json source URL you want to add:"),
        ("⏳ Đang kiểm tra nguồn...", "⏳ Verifying source..."),
        ("✅ Đã thêm nguồn thành công!", "✅ Source Added Successfully!"),
        ("Xem ngay", "View Now"),
        ("Không thể thêm nguồn", "Unable to Add Source"),
        ("Địa chỉ URL không hợp lệ. Hãy nhập link bắt đầu bằng https://", "Invalid URL address. Please enter a link starting with https://"),
        ("Không tìm thấy ứng dụng hợp lệ trong đường dẫn JSON này.", "No valid apps found in this JSON URL."),
        ("🗂️ Chế Độ Hiển Thị Nguồn App", "🗂️ Source Display Mode"),
        ("Chọn xem gộp tất cả các nguồn hoặc lọc riêng từng kho ứng dụng:", "Choose to merge all enabled sources or filter by a specific repository:"),
        ("🌐 Tất cả nguồn đang bật (Gộp chung)", "🌐 All Enabled Sources (Merged)"),
        ("➕ Quản lý / Thêm nguồn JSON mới...", "➕ Manage / Add New JSON Source..."),
        ("Lỗi tải file IPA", "Failed to Download IPA"),
        ("Bạn có muốn hủy tải file IPA này không?", "Do you want to cancel downloading this IPA file?"),
        ("Tiếp tục tải", "Continue Download"),
        ("Hủy tải", "Cancel Download"),
        ("Không tìm thấy file IPA", "IPA File Not Found"),
        ("File IPA đã bị xóa. Vui lòng tải lại.", "The IPA file has been removed. Please download it again."),
        ("Kho App & Game (dvntm0)", "Apps & Games Repo (dvntm0)"),
        ("Kho Giả Lập & Công Cụ (SideStore)", "Emulators & Tools Repo (SideStore)"),
        ("Kho App Tổng Hợp (WuXu++)", "All-in-One App Repo (WuXu++)"),
        ("Kho IPA AppTesters", "AppTesters IPA Repo"),
        ("Kho App & Game Lớn (CyPwn IPA)", "Large Apps & Games Repo (CyPwn IPA)"),
        ("Kho TrollStore IPAs (SwaggyP36000)", "TrollStore IPAs Repo (SwaggyP36000)"),
        ("Kho Ứng Dụng Feather Repo", "Feather App Repository"),
        ("Kho TrollStore IPAs (Neoncat-OG)", "TrollStore IPAs Repo (Neoncat-OG)"),
        ("Kho App FastSign Lite", "FastSign Lite App Repo"),
        ("Kho App & Game (AltStoreRus)", "Apps & Games Repo (AltStoreRus)"),
        ("Kho IPA DriftyWinds", "DriftyWinds IPA Repo"),
        ("Kho Game & Tweaked (Quantum++)", "Games & Tweaked Apps (Quantum++)"),
        ("Kho Ứng Dụng Mở Rộng (WuXu Complete)", "Extended Apps Repo (WuXu Complete)"),
        ("Kho App Tweaked & Mod (Burrito)", "Tweaked & Modded Apps (Burrito)"),
        ("Giả lập GBA, NDS, N64, SNES, NES trên iOS", "GBA, NDS, N64, SNES, NES emulator for iOS"),
        ("Trình giả lập hệ máy Nintendo đa năng (GBA, GBC, NES, SNES, N64, NDS) hỗ trợ tay cầm và Cheat Codes.", "All-in-one Nintendo console emulator (GBA, GBC, NES, SNES, N64, NDS) with controller and cheat code support."),
        ("Giả lập PlayStation Portable (PSP) mượt mà", "Smooth PlayStation Portable (PSP) emulator"),
        ("Chơi mọi tựa game PSP tốc độ cao với độ phân giải Full HD/4K ngay trên iPhone & iPad.", "Play PSP games at high speed with Full HD/4K resolution right on your iPhone & iPad."),
        ("Máy ảo chạy Windows & Linux không cần JIT", "Run Windows & Linux virtual machines without JIT"),
        ("Giả lập hệ điều hành máy tính (Windows XP/7/10, Linux) trực tiếp trên iOS thông qua kiến trúc QEMU.", "Emulate desktop operating systems (Windows XP/7/10, Linux) directly on iOS powered by QEMU."),
        ("Quản lý kho Repo & xử lý gói IPA tốc độ cao", "High-speed repo manager & IPA package tool"),
        ("Công cụ quản lý gói IPA, chỉnh sửa thông tin Bundle ID và kho nguồn AltStore/ESign chuyên nghiệp.", "Professional IPA package manager, Bundle ID editor, and AltStore/ESign repository tool."),
        ("Tải ảnh, Reels, Story chất lượng gốc & ẩn đã xem", "Download original quality photos, Reels, Stories & hide seen status"),
        ("Bản mở rộng hỗ trợ tải video Reels, Story, ảnh chất lượng cao và xem tin nhắn ẩn danh.", "Enhanced edition supporting high-quality Reels, Story, photo downloads and anonymous message viewing."),
        ("Chặn quảng cáo, phát nhạc tắt màn hình, SponsorBlock", "Block ads, background playback & SponsorBlock"),
        ("Trải nghiệm YouTube không quảng cáo, phát trong nền (PiP), tự động bỏ qua đoạn giới thiệu SponsorBlock và tải video.", "Experience ad-free YouTube, background playback (PiP), automatic SponsorBlock skipping, and video downloads.")
    ]

    private static let part6_anisetteCertsAndErrorLogs: [Pair] = [
        // --- AnisetteDataView.swift (Cấu Hình Anisette) ---
        ("Cấu Hình Anisette", "Anisette Configuration"),
        ("Tùy chỉnh định danh thiết bị & đồng bộ thông số xác thực ID Apple", "Customize device identifiers & sync Apple ID authentication parameters"),
        ("Giao diện Tương tác", "Interactive UI"),
        ("Mã JSON Thô", "Raw JSON"),
        ("THÔNG TIN TRÌNH KHÁCH CHÍNH", "PRIMARY CLIENT INFORMATION"),
        ("THIẾT BỊ & ĐỊNH DANH", "DEVICE & IDENTIFIERS"),
        ("MÔI TRƯỜNG & VÙNG ĐỊA LÝ", "ENVIRONMENT & REGION"),
        ("MÃ BẢO MẬT ĐỘNG (TỰ ĐỘNG TÍNH TOÁN)", "DYNAMIC SECURITY TOKENS (AUTO-COMPUTED)"),
        ("DỮ LIỆU CẤU HÌNH JSON THÔ", "RAW JSON CONFIGURATION DATA"),
        ("ĐỒNG BỘ TỪ MÁY CHỦ ANISETTE", "SYNC FROM ANISETTE SERVER"),
        ("QUẢN LÝ & KHÔI PHỤC CẤU HÌNH", "MANAGE & RESTORE CONFIGURATION"),
        ("Thông tin Trình khách (Client Info)", "Client Info"),
        ("Định danh Ứng dụng (User Agent)", "User Agent"),
        ("Mã định danh Thiết bị (Device UUID)", "Device UUID"),
        ("UUID thiết bị do hệ thống tự tạo", "System-generated Device UUID"),
        ("ID Người dùng Cục bộ (Local User ID)", "Local User ID"),
        ("Số Sê-ri Thiết bị (Serial Number)", "Device Serial Number"),
        ("Thông tin Định tuyến (Routing Info)", "Routing Info"),
        ("Ngôn ngữ & Khu vực (Locale)", "Language & Region (Locale)"),
        ("Múi giờ Hệ thống (Time Zone)", "System Time Zone"),
        ("VD: UTC, Asia/Ho_Chi_Minh", "e.g. UTC, Asia/Ho_Chi_Minh"),
        ("Mật khẩu Một lần (OTP)", "One-Time Password (OTP)"),
        ("Mã băm HMAC được bộ máy ADI tự động tính toán riêng cho mỗi yêu cầu", "HMAC hash automatically computed by the ADI engine for each request"),
        ("Mã định danh Máy (Machine ID)", "Machine ID"),
        ("Định danh phần cứng được trích xuất từ tệp adi.pb và thông tin thiết bị", "Hardware identifier extracted from adi.pb and device information"),
        ("Thời gian Trình khách (Client Time)", "Client Time"),
        ("Mốc thời gian chuẩn ISO8601 UTC khớp với thời điểm khởi tạo mã OTP", "Standard ISO8601 UTC timestamp matching OTP generation time"),
        ("Lưu Cấu Hình Tùy Chỉnh", "Save Custom Configuration"),
        ("Lưu Mã JSON", "Save JSON Code"),
        ("Đã chép", "Copied"),
        ("Áp Dụng Vào Cấu Hình Hiện Tại", "Apply to Current Configuration"),
        ("Đồng bộ cấu hình máy chủ", "Sync Server Configuration"),
        ("Tải về", "Fetch"),
        ("Nhập tệp JSON Cấu hình Anisette", "Import Anisette Config JSON File"),
        ("Nhập cấu hình từ tệp JSON", "Import Configuration from JSON File"),
        ("Xuất cấu hình ra tệp JSON", "Export Configuration to JSON File"),
        ("Khôi phục về Mặc định", "Restore to Defaults"),
        ("Khôi phục về Mặc định?", "Restore to Defaults?"),
        ("Thao tác này sẽ đặt lại toàn bộ thông số cấu hình Anisette Client về giá trị khuyến nghị ban đầu.", "This will reset all Anisette Client configuration parameters back to their recommended default values."),
        ("Đang xử lý...", "Processing..."),
        ("Đã lưu cấu hình thành công!", "Configuration saved successfully!"),
        ("Lỗi mã hóa dữ liệu", "Data Encoding Error"),
        ("Không thể mã hóa chuỗi JSON sang định dạng UTF-8.", "Unable to encode JSON string to UTF-8 format."),
        ("Đã lưu cấu hình JSON thành công!", "JSON configuration saved successfully!"),
        ("Cấu trúc JSON không hợp lệ", "Invalid JSON Structure"),
        ("Đã khôi phục về cấu hình mặc định.", "Restored to default configuration."),
        ("Nhập cấu hình thành công!", "Configuration imported successfully!"),
        ("Nhập cấu hình thất bại", "Failed to Import Configuration"),
        ("Xuất cấu hình thất bại", "Failed to Export Configuration"),
        ("Chưa cấu hình địa chỉ máy chủ Anisette đang hoạt động.", "No active Anisette server URL configured."),
        ("Phản hồi từ máy chủ không phải là định dạng JSON hợp lệ.", "Server response is not valid JSON."),
        ("Đã tải cấu hình từ máy chủ!", "Fetched configuration from server!"),
        ("Không thể tải từ máy chủ", "Unable to Fetch from Server"),
        ("Chưa có dữ liệu từ máy chủ", "No Server Data Available"),
        ("Vui lòng bấm Tải về từ máy chủ trước.", "Please tap Fetch from server first."),
        ("Đã áp dụng dữ liệu máy chủ vào cấu hình!", "Applied server data to configuration!"),
        ("Không thể chọn tệp", "Unable to Select File"),

        // --- CertificatesView.swift & Subviews (Quản lý Chứng chỉ) ---
        ("Quản Lý Chứng Chỉ", "Certificate Management"),
        ("Tạo mới, nhập tệp .p12 và quản lý chứng chỉ ký ứng dụng của bạn", "Create new, import .p12 files, and manage your app signing certificates"),
        ("Tạo mới", "Create New"),
        ("Nhập tệp", "Import File"),
        ("Đang ẩn", "Hidden"),
        ("Hiển thị", "Visible"),
        ("Ẩn/Hiện thông tin nhạy cảm", "Show/Hide Sensitive Information"),
        ("Tạo chứng chỉ", "Create Certificate"),
        ("Nhập chứng chỉ", "Import Certificate"),
        ("Nhập khóa riêng tư (.der/.pem)", "Import Private Key (.der/.pem)"),
        ("tệp chứng chỉ", "certificate file"),
        ("khóa riêng tư", "private key"),
        ("Đã xảy ra lỗi", "An Error Occurred"),
        ("Đã xảy ra lỗi không xác định.", "An unknown error occurred."),
        ("Hủy kích hoạt chứng chỉ", "Deactivate Certificate"),
        ("Bạn có chắc chắn muốn hủy kích hoạt chứng chỉ ký ứng dụng đang dùng trên thiết bị này không?", "Are you sure you want to deactivate the active signing certificate on this device?"),
        ("Xóa chứng chỉ", "Delete Certificate"),
        ("Bạn có chắc chắn muốn xóa chứng chỉ này khỏi bộ nhớ cục bộ của thiết bị không?", "Are you sure you want to delete this certificate from local storage?"),
        ("Mật khẩu giải mã chứng chỉ", "Certificate Decryption Password"),
        ("Nhập mật khẩu...", "Enter password..."),
        ("Nhập", "Submit"),
        ("Kết quả nhập chứng chỉ", "Certificate Import Summary"),
        ("Xem chi tiết lỗi", "View Error Details"),
        ("Danh sách lỗi khi nhập", "Import Errors List"),
        ("Đặt mật khẩu xuất chứng chỉ", "Set Certificate Export Password"),
        ("Nhập mật khẩu bảo vệ...", "Enter protection password..."),
        ("Xuất (.p12)", "Export (.p12)"),
        ("Thiết lập mật khẩu để mã hóa và bảo vệ tệp chứng chỉ .p12 khi xuất ra ngoài.", "Set a password to encrypt and protect the exported .p12 certificate file."),
        ("Xóa khóa riêng tư (Private Key)", "Clear Private Key"),
        ("Xóa khóa", "Clear Key"),
        ("Bạn có chắc chắn muốn thu hồi chứng chỉ này không? Thao tác này sẽ xóa vĩnh viễn chứng chỉ trên máy chủ của Apple.", "Are you sure you want to revoke this certificate? This will permanently revoke it on Apple's servers."),
        ("Khởi Tạo Chứng Chỉ Mới", "Create New Certificate"),
        ("Đăng ký chứng chỉ trực tiếp với máy chủ Apple và lưu khóa riêng tư trên máy", "Register a certificate directly with Apple servers and store the private key locally"),
        ("THÔNG TIN CHỨNG CHỈ", "CERTIFICATE INFORMATION"),
        ("Loại chứng chỉ", "Certificate Type"),
        ("Tên thiết bị", "Machine Name"),
        ("Nhập tên thiết bị...", "Enter machine name..."),
        ("⚠️ Loại chứng chỉ này yêu cầu Tài khoản Nhà phát triển Apple trả phí (Paid Developer Account).", "⚠️ This certificate type requires a Paid Apple Developer Account."),
        ("Chạm vào tên loại chứng chỉ màu tím để đổi loại khác và đặt tên thiết bị dễ nhớ để quản lý.", "Tap the purple certificate type to switch types and enter a recognizable machine name."),
        ("Tạo chứng chỉ mới", "New Certificate"),
        ("Tạo ngay", "Create Now"),
        ("Phát triển Apple (Apple Development)", "Apple Development"),
        ("Phân phối Apple (Apple Distribution)", "Apple Distribution"),
        ("Phát triển ứng dụng iOS (iOS Development)", "iOS App Development"),
        ("Phát triển ứng dụng iOS", "iOS App Development"),
        ("Phân phối iOS (App Store & Ad Hoc)", "iOS Distribution (App Store & Ad Hoc)"),
        ("Phát triển ứng dụng Mac (Mac Development)", "Mac Development"),
        ("Phát triển ứng dụng Mac", "Mac Development"),
        ("Phân phối ứng dụng Mac (Mac App Distribution)", "Mac App Distribution"),
        ("Phân phối ứng dụng Mac", "Mac App Distribution"),
        ("Bộ cài đặt Mac (Mac Installer Distribution)", "Mac Installer Distribution"),
        ("Phân phối bộ cài đặt Mac", "Mac Installer Distribution"),
        ("Ứng dụng Developer ID (Developer ID App)", "Developer ID Application"),
        ("Ứng dụng Developer ID", "Developer ID Application"),
        ("Bộ cài đặt Developer ID", "Developer ID Installer"),

        ("CHỨNG CHỈ KÝ ĐANG DÙNG", "ACTIVE SIGNING CERTIFICATE"),
        ("Chứng chỉ ký đang dùng", "Active Signing Certificate"),
        ("Chưa có chứng chỉ nào đang kích hoạt", "No Active Signing Certificate"),
        ("Hãy chọn một chứng chỉ có sẵn khóa riêng tư ở danh sách bên dưới để kích hoạt ký ứng dụng.", "Select a certificate with a private key from the list below to activate app signing."),
        ("DANH SÁCH CHỨNG CHỈ", "CERTIFICATES LIST"),
        ("Danh sách chứng chỉ", "Certificates List"),
        ("TẤT CẢ CHỨNG CHỈ", "ALL CERTIFICATES"),
        ("Chưa có chứng chỉ nào", "No Certificates Found"),
        ("Nhấn nút + để tạo chứng chỉ mới hoặc nhập tệp chứng chỉ .p12 có sẵn.", "Tap + to create a new certificate or import an existing .p12 certificate file."),
        ("Dùng để ký", "Use for Signing"),
        ("Kích hoạt ký", "Activate for Signing"),
        ("Đang dùng để ký", "Active for Signing"),
        ("Có khóa riêng tư", "Private Key Available"),
        ("Có khóa", "Has Key"),
        ("Không có khóa riêng tư", "Missing Private Key"),
        ("Thêm khóa riêng tư (Từ tệp)", "Add Private Key (From File)"),
        ("Thêm khóa riêng tư (Dán văn bản)", "Add Private Key (Paste Text)"),
        ("Nhập khóa từ tệp", "Import Key from File"),
        ("Dán mã khóa PEM", "Paste PEM Key"),
        ("Nhập Khóa Riêng Tư (PEM)", "Import Private Key (PEM)"),
        ("Dán nội dung khóa riêng tư định dạng PEM (-----BEGIN PRIVATE KEY-----) vào khung bên dưới:", "Paste the PEM-formatted private key (-----BEGIN PRIVATE KEY-----) below:"),
        ("Lưu khóa", "Save Key"),
        ("Giữ bản sao trên thiết bị", "Keep Local Copy"),
        ("Giữ lại chứng chỉ trên máy sau khi thu hồi", "Keep local certificate after revoking"),
        ("Chi Tiết Chứng Chỉ", "Certificate Details"),
        ("Chi tiết chứng chỉ", "Certificate Details"),
        ("Số Sê-ri", "Serial Number"),
        ("Số Sê-ri (Hex)", "Serial Number (Hex)"),
        ("Số Sê-ri (Thập phân)", "Serial Number (Decimal)"),
        ("Ngày hết hạn", "Expiration Date"),
        ("Ngày yêu cầu", "Requested Date"),
        ("Nền tảng", "Platform"),
        ("Mã định danh", "Identifier"),
        ("Mã thiết bị", "Machine Identifier"),
        ("Người yêu cầu", "Requester"),
        ("Email người yêu cầu", "Requester Email"),
        ("Chủ sở hữu", "Owner"),
        ("Xuất chứng chỉ (.cer)", "Export Certificate (.cer)"),
        ("Xuất chứng chỉ (.pem)", "Export Certificate (.pem)"),
        ("Xuất chứng chỉ & khóa (.p12)", "Export Certificate & Key (.p12)"),
        ("Xuất khóa riêng tư (.pem)", "Export Private Key (.pem)"),

        // --- ErrorLogViewController.swift (Nhật ký lỗi hệ thống) ---
        ("Nhật Ký Lỗi Hệ Thống", "System Error Log"),
        ("Theo dõi và chẩn đoán chi tiết các sự cố phát sinh khi cài đặt IPA hoặc làm mới ứng dụng", "Track and diagnose issues that occur when installing IPAs or refreshing apps"),
        ("✓ Hệ Thống Hoạt Động Ổn Định", "✓ System Running Smoothly"),
        ("Nhật ký hiện đang trống.\nMọi sự cố phát sinh khi cài đặt IPA hoặc làm mới (Refresh) ứng dụng sẽ được ghi lại tại đây.", "The error log is currently empty.\nAny issues encountered while installing IPAs or refreshing apps will be recorded here."),
        ("Xóa toàn bộ nhật ký lỗi?", "Clear All Error Logs?"),
        ("Thao tác này sẽ xóa vĩnh viễn tất cả lịch sử báo lỗi cài đặt IPA và làm mới ứng dụng.", "This will permanently delete all recorded IPA installation and app refresh error logs."),
        ("Bạn có chắc chắn muốn xóa toàn bộ nhật ký lỗi?", "Are you sure you want to clear all error logs?"),
        ("Xóa tất cả nhật ký", "Clear All Logs"),
        ("Không thể xóa nhật ký lỗi", "Unable to Clear Error Log"),
        ("Tùy chọn lỗi", "Error Options"),
        ("Sao chép nội dung lỗi", "Copy Error Message"),
        ("Sao chép mã lỗi (Code)", "Copy Error Code"),
        ("Tra cứu hướng dẫn sửa lỗi (FAQ)", "Search Error FAQ"),
        ("Xem chi tiết kỹ thuật", "View Technical Details"),
        ("Hôm nay", "Today"),
        ("HÔM NAY", "TODAY"),
        ("Hôm qua", "Yesterday"),
        ("HÔM QUA", "YESTERDAY"),
        ("Thao tác thất bại", "Operation Failed"),
        ("Không thể làm mới ứng dụng", "Failed to Refresh App"),
        ("Không thể làm mới các ứng dụng", "Failed to Refresh Apps"),
        ("Không thể cài đặt ứng dụng (IPA)", "Failed to Install App"),
        ("Không thể cài đặt ứng dụng (Sideload)", "Failed to Sideload App"),
        ("Không thể cập nhật ứng dụng", "Failed to Update App"),
        ("Không thể kích hoạt ứng dụng", "Failed to Activate App"),
        ("Không thể hủy kích hoạt ứng dụng", "Failed to Deactivate App"),
        ("Không thể sao lưu ứng dụng", "Failed to Backup App"),
        ("Không thể khôi phục ứng dụng", "Failed to Restore App"),
        ("Không thể kích hoạt JIT", "Failed to Enable JIT"),
        ("Không thể gỡ bỏ ứng dụng", "Failed to Remove App"),
        ("Không thể ký chứng chỉ ứng dụng", "Failed to Sign App"),
        ("Không thể xác minh gói IPA", "Failed to Verify App"),
        ("Không thể tải dữ liệu nguồn (Source)", "Failed to Fetch Source"),
        ("Đăng nhập tài khoản thất bại", "Failed to Log In"),
        ("Đăng nhập ID Apple thất bại", "Failed to Sign In"),
        ("Thao tác không thể hoàn tất.", "The operation couldn’t be completed."),
        ("Không thể kết nối tới máy chủ.", "Could not connect to server."),
        ("Kết nối mạng có vẻ đang bị ngắt.", "The Internet connection appears to be offline."),
        ("Không tìm thấy máy chủ với tên miền được chỉ định.", "A server with the specified hostname could not be found."),
        ("Yêu cầu kết nối đã quá thời gian chờ (Timeout).", "The request timed out."),
        ("Hãy đảm bảo bạn đang bật Wi-Fi và đã kết nối VPN (StosVPN / WireGuard / LocalDevVPN).", "Make sure you are connected to Wi-Fi and your VPN/StosVPN/LocalDevVPN is enabled."),
        ("Không thể kết nối với thiết bị. Hãy kiểm tra lại VPN hoặc tệp Pairing.", "Unable to connect to device."),
        ("Tệp ghép đôi (Pairing file) không hợp lệ hoặc đã hết hạn", "Invalid pairing file"),
        ("Không tìm thấy tệp ghép đôi (Pairing file)", "No pairing file found"),
        ("Phiên đăng nhập ID Apple đã hết hạn. Vui lòng đăng nhập lại.", "Your session has expired. Please sign in again."),
        ("Đã đạt giới hạn tối đa 10 App ID của tài khoản Apple miễn phí", "Maximum number of App IDs reached"),
        ("Tài khoản miễn phí không thể kích hoạt quá 3 ứng dụng cùng lúc", "You cannot activate more than 3 apps"),
        ("Tệp ứng dụng (.ipa) không hợp lệ hoặc bị hỏng.", "The app is invalid."),
        ("Xác thực chữ ký số (Code Signature) thất bại", "Failed to verify code signature"),
        ("Chứng chỉ phát triển đã bị thu hồi (Revoked)", "Certificate has been revoked"),
        ("Lỗi máy chủ xác thực Anisette", "Anisette error"),
        ("Không thể lấy dữ liệu xác thực Anisette", "Failed to fetch Anisette data")
    ]

    static let exactDictionary: [String: [AppLanguage: String]] = {
        let allGroups: [[Pair]] = [
            part1_commonAndSettings,
            part2_pairingAndGeneral,
            part3_systemDoctorAndCustomizations,
            part4_refreshSideJITNewsAndPipeline,
            part5_installedAppsAndBrowse,
            part6_anisetteCertsAndErrorLogs
        ]
        var dict = [String: [AppLanguage: String]]()
        dict.reserveCapacity(650)
        for group in allGroups {
            for item in group {
                dict[item.vi] = [.en: item.en]
            }
        }
        return dict
    }()

    // =========================================================================
    // 2. BỘ TỪ ĐIỂN CỤM TỪ ĐỘNG (FRAGMENT MATCH - DÀNH CHO CHUỖI CÓ BIẾN SỐ)
    // =========================================================================
    private static let rawFragmentsPart1: [Pair] = [
        ("Còn ", "Expires in "),
        ("Hết hạn sau ", "Expires in "),
        (" Hết hạn sau ", " Expires in "),
        ("1 ngày", "1 day"),
        (" NGÀY", " DAYS"),
        (" ngày", " days"),
        ("1 giờ", "1 hour"),
        (" GIỜ", " HRS"),
        (" giờ", " hours"),
        ("1 phút", "1 minute"),
        (" PHÚT", " MINS"),
        (" phút", " minutes"),
        (" giây...", " seconds..."),
        (" giây", " seconds"),
        ("Ổn định • Máy chủ: ", "Stable • Server: "),
        ("Máy chủ tùy chỉnh (", "Custom Server ("),
        ("Dung lượng đệm: ", "Cache Size: "),
        ("Ứng dụng sẽ đóng sau ", "App will close in "),
        ("Phiên bản v", "Version v"),
        ("Phiên bản ", "Version "),
        ("(Bản dựng ", "(Build "),
        ("Cập nhật lên ", "Update to "),
        ("Đã cập nhật ", "Updated "),

        // --- Cụm từ động trong UserCustomizationsView.swift ---
        ("Đã đặt lại adi.pb (giữ tiêu đề Anisette: ", "Reset adi.pb (keep Anisette headers: "),
        (") và đăng xuất", ") and signed out"),

        // --- Bước 3: Kết quả kiểm tra Máy chủ Anisette động ---
        ("Cảnh báo Anisette: ", "Anisette Warning: "),
        ("❌ Địa chỉ Máy chủ Anisette không hợp lệ: ", "❌ Invalid Anisette Server URL: "),
        ("Địa chỉ Máy chủ Anisette không hợp lệ: ", "Invalid Anisette Server URL: "),
        ("❌ Máy chủ Anisette phản hồi lỗi HTTP ", "❌ Anisette Server returned HTTP error "),
        ("Máy chủ Anisette phản hồi lỗi HTTP ", "Anisette Server returned HTTP error "),
        ("). Vui lòng đổi máy chủ khác!", "). Please switch to another server!"),
        (" [Đang bật Anisette Nội bộ + Server ", " [On-Device Anisette + Server "),
        ("Đủ MD/MD-M/machineID", "Full MD/MD-M/machineID"),
        ("Đủ MD/MD-M", "Full MD/MD-M"),
        ("✅ Rất tốt (", "✅ Excellent ("),
        ("Rất tốt (", "Excellent ("),
        ("⚠️ Không kết nối được máy chủ phụ (", "⚠️ Could not reach secondary server ("),
        ("Không kết nối được máy chủ phụ (", "Could not reach secondary server ("),
        ("), nhưng máy đang bật chế độ Anisette Nội bộ (On-Device).", "), but On-Device Anisette is enabled."),
        ("❌ Không thể kết nối tới Máy chủ Anisette (", "❌ Unable to connect to Anisette Server ("),
        ("Không thể kết nối tới Máy chủ Anisette (", "Unable to connect to Anisette Server ("),
        ("). Vui lòng kiểm tra mạng hoặc đổi máy chủ khác!", "). Please check your network or switch to another server!"),

        // --- Bước 4: Kết quả kiểm tra Chứng chỉ gốc động ---
        ("Đã đăng nhập Apple ID", "Apple ID Signed In"),
        ("Chứng chỉ lưu sẵn", "Cached Certificate"),
        ("✅ Hợp lệ (", "✅ Valid ("),
        ("Hợp lệ (", "Valid ("),
        (" • Serial: ", " • Serial: "),

        // --- Bước 5: Kết quả đối chiếu Chứng chỉ từng App đang cài ---
        ("5. App đang cài (", "5. Installed Apps ("),
        (" ứng dụng)", " apps)"),
        ("✅ Đồng bộ ứng dụng: Tất cả ", "✅ App Sync: All "),
        ("Đồng bộ ứng dụng: Tất cả ", "App Sync: All "),
        (" app đều dùng đúng chứng chỉ hiện tại.", " apps are using the current active certificate."),
        ("⚠️ Phát hiện lệch chứng chỉ ở ứng dụng: [", "⚠️ Certificate mismatch detected in apps: ["),
        ("Phát hiện lệch chứng chỉ ở ứng dụng: [", "Certificate mismatch detected in apps: ["),
        ("Ứng dụng [", "App(s) ["),
        ("] đang dùng chứng chỉ cũ (khác với chứng chỉ gốc hiện tại): Bạn hãy quay lại màn hình Ứng dụng, nhấn giữ lâu vào ứng dụng [", "] are using an old certificate (different from the current root certificate): Please return to My Apps, long-press ["),
        ("] và chọn Ký lại / Làm mới để nạp lại chứng chỉ mới nhé!", "] and select Resign / Refresh to apply the new certificate!"),

        // --- Bước 6: Kết quả kiểm tra Chuẩn Gộp ID Mở rộng ---
        ("⚠️ Phát hiện ứng dụng cài theo cấu trúc tách nhiều ID cũ: [", "⚠️ Detected apps installed with legacy multi-ID structure: ["),
        ("Phát hiện ứng dụng cài theo cấu trúc tách nhiều ID cũ: [", "Detected apps installed with legacy multi-ID structure: ["),
        ("Chuẩn hóa cấu trúc ID cho ứng dụng [", "Standardize App ID structure for ["),
        ("]: Các ứng dụng này có chứa phần mở rộng nhưng được cài từ bản cũ (đăng ký tách nhiều ID riêng), dễ gây lỗi hoặc kẹt hạn mức 10 ID khi Làm mới trên phiên bản mới. Bạn hãy quay lại màn hình Ứng dụng, nhấn giữ lâu vào ứng dụng [", "]: These apps contain extensions but were installed using a legacy multi-ID layout, which can cause errors or hit the 10-App-ID limit during refresh. Please return to My Apps, long-press ["),
        ("] và chọn Ký lại (hoặc tải file .ipa cài đè lên) để chuyển sang chuẩn 1 ID chính mới nhất mà không mất dữ liệu nhé!", "] and select Resign (or reinstall the .ipa file over it) to migrate to the latest single Main ID standard without losing data!"),

        // --- Hộp thoại xác nhận xoá tất cả lịch sử ---
        ("Bạn có chắc chắn muốn xoá tất cả ", "Are you sure you want to delete all "),
        (" mục trong lịch sử làm mới ứng dụng không? Thao tác này không thể hoàn tác.", " items in the app refresh history? This action cannot be undone."),

        // --- Cụm từ động trong SideJITServerConfigView.swift ---
        ("Sẵn sàng (", "Ready ("),
        (" ms)", " ms)"),
        (" ms", " ms"),
        ("HTTP ", "HTTP "),
        ("Lỗi: ", "Error: "),

        // --- Cụm từ động trong SourcesViewController.swift ---
        (" bài viết  ", " articles  "),
        (" bài viết", " articles"),
        ("  • ", "  • "),
        (" mục  ", " steps  "),
        (" mục", " steps"),
        (" ảnh", " photos"),
        (" video", " videos"),
        (" tệp", " files"),
        ("  ✦ CHỦ ĐỀ #", "  ✦ TOPIC #"),
        ("✦ CHỦ ĐỀ #", "✦ TOPIC #")
    ]

    private static let rawFragmentsPart2: [Pair] = [
        // --- Cụm từ động trong PipelineHandler.swift ---
        ("Cài đặt: ", "Install: "),
        ("Ứng dụng bạn đang cài đặt có Bundle ID (", "The app you are installing has a Bundle ID ("),
        (") không khớp với ứng dụng đang hoạt động (", ") that does not match the active app ("),
        ("). Bạn có muốn tiếp tục không?", "). Do you want to continue?"),
        ("\n\nBạn có muốn tải xuống phiên bản cuối cùng tương thích với thiết bị này không?", "\n\nWould you like to download the last compatible version for this device?"),
        ("Tải ", "Download "),
        ("Nhóm ứng dụng '", "App Group '"),
        ("' không khớp kiểu chữ hoa/thường với Bundle ID. Bạn có muốn tự động sửa thành '", "' does not match the Bundle ID casing. Would you like to automatically fix it to '"),
        ("' không?", "'?"),
        ("Bạn muốn chọn ảnh biểu tượng (Icon) mới cho '", "Would you like to choose a new custom icon for '"),
        ("' hay giữ nguyên biểu tượng gốc?", "' or keep the original icon?"),
        ("Chọn hồ sơ cấu hình (Provisioning Profile) cho '", "Select a provisioning profile for '"),
        ("' (", "' ("),
        (") hoặc dùng hồ sơ tự động mặc định.", ") or use the default automatic profile."),
        (", HSD: ", ", Exp: "),
        (" (✓ Sẵn sàng, HSD: ", " (✓ Ready, Exp: "),
        (" (Hết hạn, HSD: ", " (Expired, Exp: "),
        (" (Thiếu khóa, HSD: ", " (Missing Key, Exp: "),

        // --- Cụm từ động trong InstalledAppsViewController ---
        (" (Thử nghiệm)", " (Beta)"),
        ("Bản cập nhật ", "Update "),
        (". Phát hành vào ", ". Released "),
        ("Cập nhật ", "Update "),
        ("Làm mới ", "Refresh "),
        ("Kích hoạt ", "Activate "),
        ("Còn lại ", "Remaining: "),
        (" App ID khả dụng", " App IDs Available"),
        ("Không thể làm mới ", "Failed to refresh "),
        (" ứng dụng.", " apps."),
        ("Có ", "Available: "),
        (" bản cập nhật không tương thích", " Incompatible Updates"),
        ("Các bản cập nhật dưới đây không hỗ trợ phiên bản iOS ", "The following updates are not compatible with iOS "),
        (". Vui lòng cập nhật thiết bị lên phiên bản iOS phù hợp để cài đặt chúng.", ". Please update your device to a compatible iOS version to install them."),
        ("Yêu cầu iOS ", "Requires iOS "),
        (" trở lên", " or later"),
        (" trở xuống", " or earlier"),
        ("Tài khoản ID Apple miễn phí chỉ cho phép tối đa 3 ứng dụng và tiện ích mở rộng hoạt động, trong khi \"", "Free Apple Developer accounts are limited to 3 active apps and app extensions, while \""),
        ("\" bao gồm thêm ", "\" includes "),
        (" tiện ích mở rộng. Vui lòng chọn ứng dụng để tạm ngưng kích hoạt.", " app extensions. Please choose an app to deactivate."),
        ("Xóa ứng dụng “", "Delete “"),
        ("Thao tác này sẽ gỡ “", "This will remove “"),
        ("” khỏi SideStore và xóa toàn bộ dữ liệu sao lưu của ứng dụng này.", "” from SideStore and delete all of its backed-up data."),
        ("Gỡ “", "Remove “"),
        ("” khỏi SideStore?", "” from SideStore?"),
        ("Sao lưu ", "Back Up "),
        ("Đã nhập bản sao lưu cho ", "Imported backup for "),
        ("Thao tác này sẽ thay thế toàn bộ dữ liệu hiện tại trong ứng dụng ", "This will replace all current data in "),
        ("Xóa bản sao lưu của “", "Delete backup for “"),
        ("”?", "”?"),

        // --- Cụm từ động trong BrowseViewController ---
        ("DANH SÁCH APP & GAME (", "APPS & GAMES LIST ("),
        ("🔄 Đang đồng bộ ngầm ", "🔄 Syncing "),
        (" nguồn • Đã hiện ", " sources • Showing "),
        ("🌐 Đang gộp ", "🌐 Merged "),
        (" nguồn lớn • ", " sources • "),
        ("🔄 Đang cập nhật: ", "🔄 Updating: "),
        ("📌 Nguồn: ", "📌 Source: "),
        (" (Chạm để đổi)", " (Tap to switch)"),
        ("Máy chủ phản hồi lỗi HTTP ", "Server returned HTTP error "),
        (" ứng dụng • ", " apps • "),
        ("Đã nạp nguồn “", "Loaded source “"),
        ("Ứng dụng từ nguồn ", "App from source "),
        ("Ứng dụng được cung cấp bởi nguồn ", "App provided by source "),
        ("👤 Tác giả: ", "👤 Developer: "),
        ("🆔 Bundle ID: ", "🆔 Bundle ID: "),
        ("💾 Dung lượng: ", "💾 Size: "),
        ("📦 Nguồn: ", "📦 Source: "),
        ("Dung lượng: ", "Size: "),
        ("ĐÃ LƯU ", "SAVED "),
        (" FILE IPA • TỔNG DUNG LƯỢNG: ", " IPA FILES • TOTAL SIZE: "),
        ("Đang tải ", "Downloading "),
        ("Kho App & Game (dvntm0)", "Apps & Games Repo (dvntm0)"),
        ("Kho Giả Lập & Công Cụ (SideStore)", "Emulators & Tools Repo (SideStore)"),
        ("Kho App Tổng Hợp (WuXu++)", "All-in-One App Repo (WuXu++)"),
        ("Kho IPA AppTesters", "AppTesters IPA Repo"),
        ("Kho App & Game Lớn (CyPwn IPA)", "Large Apps & Games Repo (CyPwn IPA)"),
        ("Kho TrollStore IPAs (SwaggyP36000)", "TrollStore IPAs Repo (SwaggyP36000)"),
        ("Kho Ứng Dụng Feather Repo", "Feather App Repository"),
        ("Kho TrollStore IPAs (Neoncat-OG)", "TrollStore IPAs Repo (Neoncat-OG)"),
        ("Kho App FastSign Lite", "FastSign Lite App Repo"),
        ("Kho App & Game (AltStoreRus)", "Apps & Games Repo (AltStoreRus)"),
        ("Kho IPA DriftyWinds", "DriftyWinds IPA Repo"),
        ("Kho Game & Tweaked (Quantum++)", "Games & Tweaked Apps (Quantum++)"),
        ("Kho Ứng Dụng Mở Rộng (WuXu Complete)", "Extended Apps Repo (WuXu Complete)"),
        ("Kho App Tweaked & Mod (Burrito)", "Tweaked & Modded Apps (Burrito)"),

        // --- Cụm từ động trong CertificatesView & AnisetteDataView ---
        ("Máy chủ: Đang hoạt động", "Server: Active"),
        ("Máy chủ: ", "Server: "),
        ("Vui lòng nhập mật khẩu để giải mã tệp chứng chỉ.\n\nTệp: ", "Please enter the password to decrypt the certificate file.\n\nFile: "),
        ("Thao tác này sẽ xóa khóa riêng tư (Private Key) đang lưu trên máy của chứng chỉ này.\n\nTên: ", "This will remove the locally stored Private Key for this certificate.\n\nName: "),
        ("\nSố Sê-ri: ", "\nSerial Number: "),
        ("Không thể đọc tệp khóa riêng tư: ", "Unable to read private key file: "),
        ("Không thể đọc khóa riêng tư: ", "Unable to read private key: "),
        ("Không thể chọn tệp chứng chỉ: ", "Unable to select certificate file: "),
        ("Không thể chọn khóa riêng tư: ", "Unable to select private key: "),
        ("Không thể chọn ", "Unable to select "),
        ("Số Sê-ri: ", "Serial: "),
        ("Hết hạn: ", "Expires: "),
        ("Đã nhập thành công ", "Successfully imported "),

        // --- Cụm từ động trong ErrorLogViewController.swift ---
        ("Lỗi cài đặt IPA ", "Failed to Sideload "),
        ("Lỗi cài đặt ", "Failed to Install "),
        ("Lỗi ký lại ", "Failed to Resign "),
        ("Lỗi cập nhật ", "Failed to Update "),
        ("Lỗi làm mới ", "Failed to Refresh "),
        ("Lỗi kích hoạt ", "Failed to Activate "),
        ("Lỗi tắt kích hoạt ", "Failed to Deactivate "),
        ("Lỗi sao lưu ", "Failed to Backup "),
        ("Lỗi khôi phục ", "Failed to Restore "),
        ("Lỗi gỡ cài đặt ", "Failed to Remove "),
        ("Lỗi bật JIT cho ", "Failed to Enable JIT for "),
        ("Không thể cài đặt ", "Could not install "),
        ("Thao tác không thể hoàn tất.", "The operation couldn’t be completed."),
        ("Không thể kết nối tới máy chủ.", "Could not connect to server."),
        ("Kết nối mạng có vẻ đang bị ngắt.", "The Internet connection appears to be offline."),
        ("Không tìm thấy máy chủ với tên miền được chỉ định.", "A server with the specified hostname could not be found."),
        ("Yêu cầu kết nối đã quá thời gian chờ (Timeout).", "The request timed out."),
        ("Hãy đảm bảo bạn đang bật Wi-Fi và đã kết nối VPN (StosVPN / WireGuard / LocalDevVPN).", "Make sure you are connected to Wi-Fi and your VPN/StosVPN/LocalDevVPN is enabled."),
        ("Không thể kết nối với thiết bị. Hãy kiểm tra lại VPN hoặc tệp Pairing.", "Unable to connect to device."),
        ("Tệp ghép đôi (Pairing file) không hợp lệ hoặc đã hết hạn", "Invalid pairing file"),
        ("Không tìm thấy tệp ghép đôi (Pairing file)", "No pairing file found"),
        ("Phiên đăng nhập ID Apple đã hết hạn. Vui lòng đăng nhập lại.", "Your session has expired. Please sign in again."),
        ("Đã đạt giới hạn tối đa 10 App ID của tài khoản Apple miễn phí", "Maximum number of App IDs reached"),
        ("Tài khoản miễn phí không thể kích hoạt quá 3 ứng dụng cùng lúc", "You cannot activate more than 3 apps"),
        ("Tệp ứng dụng (.ipa) không hợp lệ hoặc bị hỏng.", "The app is invalid."),
        ("Xác thực chữ ký số (Code Signature) thất bại", "Failed to verify code signature"),
        ("Chứng chỉ phát triển đã bị thu hồi (Revoked)", "Certificate has been revoked"),
        ("Lỗi máy chủ xác thực Anisette", "Anisette error"),
        ("Không thể lấy dữ liệu xác thực Anisette", "Failed to fetch Anisette data"),
        ("ID Ứng dụng còn lại: ", "App IDs Remaining: ")
    ]

    static let fragmentDictionary: [(String, [AppLanguage: String])] = {
        let combined = rawFragmentsPart1 + rawFragmentsPart2
        return combined.map { ($0.vi, [.en: $0.en]) }
    }()

    // =========================================================================
    // 3. BẢNG ÁNH XẠ ĐỒNG NGHĨA TỪ STORYBOARD / MÃ GỐC TIẾNG ANH SANG KHÓA CHUẨN
    // =========================================================================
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
        "Email": "Email",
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
        "SideJITServer": "Cấu hình máy chủ SideJITServer",
        "Certificate Management": "Quản lý chứng chỉ (Certificate)",
        "Certificates Management": "Quản lý chứng chỉ (Certificate)",
        "User Customizations": "Tùy chỉnh giao diện & người dùng",

        // Hộp thoại Đăng xuất & Các Tab toàn ứng dụng
        "Keep Signing Certificate": "Giữ chứng chỉ đăng ký (Signing Certificate)",
        "Keep Anisette Data": "Giữ dữ liệu Anisette",
        "Keep Anisette Headers": "Giữ tiêu đề Anisette (Anisette Headers)",
        "Keep SideSign Headers": "Giữ tiêu đề SideSign (SideSign Headers)",
        "Active": "Đang hoạt động",
        "Inactive": "Không hoạt động",
        "Expired": "Đã hết hạn",
        "Expiring Soon": "Sắp hết hạn",
        "App IDs": "ID Ứng dụng",
        "No Updates Available": "Không có bản cập nhật",
        "Updates Available": "Bản cập nhật khả dụng",
        "Installed Apps": "Ứng dụng đã cài đặt",
        "Featured Apps": "Ứng dụng nổi bật",
        "All Apps": "Tất cả ứng dụng"
    ]

    // Tự động sinh bảng tra ngược Anh -> Việt O(1) từ exactDictionary
    static let englishToVietnameseExact: [String: String] = {
        var map: [String: String] = sourceAliasToVietnamese
        for (viKey, langMap) in exactDictionary {
            if let enVal = langMap[.en], !enVal.isEmpty, map[enVal] == nil {
                map[enVal] = viKey
            }
        }
        return map
    }()

    // Sắp xếp cụm từ dài trước cụm từ ngắn để tránh thay thế chồng chéo
    static let sortedViFragments: [(vi: String, en: String)] = {
        let all = rawFragmentsPart1 + rawFragmentsPart2
        return all
            .filter { !$0.vi.isEmpty && !$0.en.isEmpty }
            .sorted { $0.vi.count > $1.vi.count }
    }()

    static let sortedEnFragments: [(en: String, vi: String)] = {
        let all = rawFragmentsPart1 + rawFragmentsPart2
        return all
            .filter { !$0.vi.isEmpty && !$0.en.isEmpty }
            .map { (en: $0.en, vi: $0.vi) }
            .sorted { $0.en.count > $1.en.count }
    }()

    // Các hậu tố đơn vị thời gian cần đứng ngay sau chữ số (ví dụ "7 ngày" <-> "7 days") để không bao giờ dịch nhầm từ ghép thường
    static let numericUnitFragments: Set<String> = [
        " ngày", " giờ", " phút", " giây", " giây...",
        " days", " hours", " minutes", " seconds", " seconds..."
    ]
}

// MARK: - ⚙️ BỘ QUẢN LÝ NGÔN NGỮ & ĐỒNG BỘ TOÀN HỆ THỐNG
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

        // Kích hoạt chốt chặn tầng Bundle ngay lập tức (an toàn đa luồng)
        BundleHookManager.shared.activateOnce()

        // Kích hoạt chốt chặn toàn bộ UIKit ngay lập tức nếu đang ở Main Thread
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
            // Quét bồi lần 2 ở chu kỳ RunLoop kế tiếp để bắt mọi cell / subview vừa được reloadData() hoặc SwiftUI vừa re-render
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

    /// Dịch chuỗi bất kỳ (dù đầu vào đang là Tiếng Việt hay Tiếng Anh) sang ngôn ngữ đang chọn ở Tab Cài đặt
    public func translate(_ input: String, to targetLanguage: AppLanguage? = nil) -> String {
        guard !input.isEmpty else { return input }
        let lang = targetLanguage ?? activeLanguage

        // 1. Khớp chính xác trực tiếp O(1)
        if let directExact = resolveExact(input, to: lang) {
            return directExact
        }

        // 2. Bảo toàn khoảng trắng/xuống dòng ở đầu/cuối chuỗi (ví dụ "  ĐĂNG XUẤT  ", "Đã sao chép phiên bản! ")
        let leadingCount = input.prefix(while: { $0 == " " || $0 == "\n" || $0 == "\t" }).count
        let trailingCount = input.reversed().prefix(while: { $0 == " " || $0 == "\n" || $0 == "\t" }).count
        if leadingCount > 0 || trailingCount > 0, leadingCount + trailingCount < input.count {
            let startIdx = input.index(input.startIndex, offsetBy: leadingCount)
            let endIdx = input.index(input.endIndex, offsetBy: -trailingCount)
            let core = String(input[startIdx..<endIdx])

            if let exactCore = resolveExact(core, to: lang) {
                let lead = String(input.prefix(leadingCount))
                let trail = String(input.suffix(trailingCount))
                return lead + exactCore + trail
            }
        }

        // 3. Không khớp chính xác -> Chạy qua Bộ từ điển cụm từ động (Fragment Match)
        return resolveFragments(input, to: lang)
    }

    fileprivate func translateIfRecognized(_ input: String) -> String? {
        guard !input.isEmpty else { return nil }
        let result = translate(input)
        return (result != input) ? result : nil
    }

    private func resolveExact(_ text: String, to lang: AppLanguage) -> String? {
        if let langMap = LocalizationCatalog.exactDictionary[text] {
            switch lang {
            case .vi: return text
            case .en: return langMap[.en] ?? text
            }
        }

        if let viKey = LocalizationCatalog.englishToVietnameseExact[text] {
            switch lang {
            case .vi: return viKey
            case .en: return LocalizationCatalog.exactDictionary[viKey]?[.en] ?? text
            }
        }

        return nil
    }

    private func resolveFragments(_ text: String, to lang: AppLanguage) -> String {
        var working = text
        switch lang {
        case .en:
            for (viFrag, enFrag) in LocalizationCatalog.sortedViFragments {
                guard working.contains(viFrag) else { continue }
                if LocalizationCatalog.numericUnitFragments.contains(viFrag) {
                    working = replaceNumericUnitFragment(in: working, target: viFrag, replacement: enFrag)
                } else {
                    working = working.replacingOccurrences(of: viFrag, with: enFrag)
                }
            }
            if working.contains("1 days") {
                working = working.replacingOccurrences(of: "1 days", with: "1 day")
            }
            if working.contains("1 hours") {
                working = working.replacingOccurrences(of: "1 hours", with: "1 hour")
            }
            if working.contains("1 minutes") {
                working = working.replacingOccurrences(of: "1 minutes", with: "1 minute")
            }
            if working.contains("1 seconds") {
                working = working.replacingOccurrences(of: "1 seconds", with: "1 second")
            }

        case .vi:
            for (enFrag, viFrag) in LocalizationCatalog.sortedEnFragments {
                guard working.contains(enFrag) else { continue }
                if LocalizationCatalog.numericUnitFragments.contains(enFrag) {
                    working = replaceNumericUnitFragment(in: working, target: enFrag, replacement: viFrag)
                } else {
                    working = working.replacingOccurrences(of: enFrag, with: viFrag)
                }
            }
            if working.contains("Expires in ") {
                working = working.replacingOccurrences(of: "Expires in ", with: "Còn ")
            }
            if working.contains("1 day") && !working.contains("1 days") {
                working = working.replacingOccurrences(of: "1 day", with: "1 ngày")
            }
            if working.contains("1 hour") && !working.contains("1 hours") {
                working = working.replacingOccurrences(of: "1 hour", with: "1 giờ")
            }
            if working.contains("1 minute") && !working.contains("1 minutes") {
                working = working.replacingOccurrences(of: "1 minute", with: "1 phút")
            }
            if working.contains("1 second") && !working.contains("1 seconds") {
                working = working.replacingOccurrences(of: "1 second", with: "1 giây")
            }
        }
        return working
    }

    /// Chỉ thay thế đơn vị thời gian (" ngày", " days"...) khi đứng ngay sau chữ số để đảm bảo câu văn tự nhiên 100%
    private func replaceNumericUnitFragment(in source: String, target: String, replacement: String) -> String {
        var result = ""
        var searchStart = source.startIndex

        while let range = source.range(of: target, range: searchStart..<source.endIndex) {
            result.append(contentsOf: source[searchStart..<range.lowerBound])
            if range.lowerBound > source.startIndex {
                let prevChar = source[source.index(before: range.lowerBound)]
                if prevChar.isNumber {
                    result.append(contentsOf: replacement)
                } else {
                    result.append(contentsOf: target)
                }
            } else {
                result.append(contentsOf: target)
            }
            searchStart = range.upperBound
        }

        result.append(contentsOf: source[searchStart..<source.endIndex])
        return result
    }
}

// MARK: - 🛡️ CHỐT CHẶN TẦNG BUNDLE (BẮT TỰ ĐỘNG 100% NSLOCALIZEDSTRING & BUNDLE)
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
        set {
            if newValue {
                pthread_setspecific(tlsKey, UnsafeMutableRawPointer(bitPattern: 1))
            } else {
                pthread_setspecific(tlsKey, nil)
            }
        }
    }

    func shouldInterceptBundle(_ bundle: Bundle) -> Bool {
        if bundle === Bundle.main {
            return true
        }
        // Chỉ dịch cho các Bundle nằm trong gói ứng dụng, tuyệt đối không can thiệp Framework nội bộ của Apple (/System/Library/...)
        return bundle.bundlePath.hasPrefix(appBundlePathPrefix)
    }
}

private extension Bundle {
    static func sidestore_swizzleLocalizedStringOnce() {
        let originalSelector = #selector(Bundle.localizedString(forKey:value:table:))
        let swizzledSelector = #selector(Bundle.sidestore_localizedString(forKey:value:table:))

        guard let originalMethod = class_getInstanceMethod(Bundle.self, originalSelector),
              let swizzledMethod = class_getInstanceMethod(Bundle.self, swizzledSelector) else {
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

        // Ưu tiên dịch từ key gốc trước, nếu không có mới dịch kết quả từ bảng .strings của bundle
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

// MARK: - 🧩 BỘ GIẢI MÃ LOCALIZEDSTRINGKEY & CHỐT CHẶN TRỰC TIẾP 100% SWIFTUI
private enum SwiftUILocalizedKeyExtractor {
    /// Trích xuất chuỗi gốc từ `LocalizedStringKey` (hỗ trợ cả chuỗi tĩnh lẫn chuỗi nội suy `\(...)`)
    static func extractString(from key: LocalizedStringKey) -> String {
        let mirror = Mirror(reflecting: key)
        var rawKey = ""
        var arguments: [Any] = []

        for child in mirror.children {
            if child.label == "key" {
                if let str = child.value as? String {
                    rawKey = str
                }
            } else if child.label == "arguments" {
                let argsMirror = Mirror(reflecting: child.value)
                for argChild in argsMirror.children {
                    let elementMirror = Mirror(reflecting: argChild.value)
                    var extractedArg: Any?
                    for prop in elementMirror.children {
                        if prop.label == "storage" {
                            let storageMirror = Mirror(reflecting: prop.value)
                            for storageChild in storageMirror.children {
                                if storageChild.label == "value" {
                                    let valTupleMirror = Mirror(reflecting: storageChild.value)
                                    if let firstVal = valTupleMirror.children.first?.value {
                                        extractedArg = firstVal
                                    }
                                }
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

        // Nếu có biến nội suy \(...) bên trong LocalizedStringKey (nơi SwiftUI thay bằng %@, %lld, %f...)
        if !arguments.isEmpty {
            var reconstructed = rawKey
            let specifiers = ["%@", "%lld", "%ld", "%d", "%u", "%llu", "%lu", "%f", "%lf"]
            for arg in arguments {
                let argString = LocalizationManager.shared.translate(String(describing: arg))
                var earliestRange: Range<String.Index>?
                for spec in specifiers {
                    if let r = reconstructed.range(of: spec) {
                        if let currentEarliest = earliestRange {
                            if r.lowerBound < currentEarliest.lowerBound {
                                earliestRange = r
                            }
                        } else {
                            earliestRange = r
                        }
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
        _ = LocalizationManager.shared
        let extracted = extractString(from: key)
        guard !extracted.isEmpty else { return "" }
        return LocalizationManager.shared.translate(extracted)
    }

    static func createTranslatedMarkdownOrVerbatimText(_ rawString: String) -> Text {
        let translated = LocalizationManager.shared.translate(rawString)
        // Bảo toàn định dạng in đậm Markdown (**...**) nếu có trong chuỗi hướng dẫn
        if translated.contains("**") {
            let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
            if let attributed = try? AttributedString(markdown: translated, options: options) {
                return Text(attributed)
            }
        }
        return Text(verbatim: translated)
    }
}

public extension Text {
    /// Bắt 100% `Text("Chuỗi tĩnh")` hoặc `Text("Chuỗi có \(biến)")` trong mọi View SwiftUI
    init(
        _ key: LocalizedStringKey,
        tableName: String? = nil,
        bundle: Bundle? = nil,
        comment: StaticString? = nil
    ) {
        _ = LocalizationManager.shared
        let extracted = SwiftUILocalizedKeyExtractor.extractString(from: key)
        if !extracted.isEmpty {
            self = SwiftUILocalizedKeyExtractor.createTranslatedMarkdownOrVerbatimText(extracted)
        } else {
            self.init(verbatim: "")
        }
    }

    /// Bắt 100% `Text(biến_String)` trong mọi View SwiftUI
    init<S>(_ content: S) where S: StringProtocol {
        _ = LocalizationManager.shared
        let raw = String(content)
        self = SwiftUILocalizedKeyExtractor.createTranslatedMarkdownOrVerbatimText(raw)
    }
}

public extension SwiftUI.Button where Label == Text {
    /// Bắt `Button("Tiêu đề") { ... }`
    init(_ titleKey: LocalizedStringKey, action: @escaping () -> Void) {
        let translated = SwiftUILocalizedKeyExtractor.translateKey(titleKey)
        self.init(action: action) {
            Text(verbatim: translated)
        }
    }

    /// Bắt `Button(biến_String) { ... }`
    init<S>(_ title: S, action: @escaping () -> Void) where S: StringProtocol {
        let translated = LocalizationManager.shared.translate(String(title))
        self.init(action: action) {
            Text(verbatim: translated)
        }
    }

    /// Bắt `Button("Tiêu đề", role: .destructive / .cancel) { ... }`
    @available(iOS 15.0, tvOS 15.0, *)
    init(_ titleKey: LocalizedStringKey, role: ButtonRole?, action: @escaping () -> Void) {
        let translated = SwiftUILocalizedKeyExtractor.translateKey(titleKey)
        self.init(role: role, action: action) {
            Text(verbatim: translated)
        }
    }

    /// Bắt `Button(biến_String, role: .destructive / .cancel) { ... }`
    @available(iOS 15.0, tvOS 15.0, *)
    init<S>(_ title: S, role: ButtonRole?, action: @escaping () -> Void) where S: StringProtocol {
        let translated = LocalizationManager.shared.translate(String(title))
        self.init(role: role, action: action) {
            Text(verbatim: translated)
        }
    }
}

public extension Label where Title == Text, Icon == Image {
    /// Bắt `Label("Tiêu đề", systemImage: "...")`
    init(_ titleKey: LocalizedStringKey, systemImage name: String) {
        let translated = SwiftUILocalizedKeyExtractor.translateKey(titleKey)
        self.init {
            Text(verbatim: translated)
        } icon: {
            Image(systemName: name)
        }
    }

    /// Bắt `Label(biến_String, systemImage: "...")`
    init<S>(_ title: S, systemImage name: String) where S: StringProtocol {
        let translated = LocalizationManager.shared.translate(String(title))
        self.init {
            Text(verbatim: translated)
        } icon: {
            Image(systemName: name)
        }
    }
}

public extension Toggle where Label == Text {
    /// Bắt `Toggle("Tiêu đề", isOn: $binding)`
    init(_ titleKey: LocalizedStringKey, isOn: Binding<Bool>) {
        let translated = SwiftUILocalizedKeyExtractor.translateKey(titleKey)
        self.init(isOn: isOn) {
            Text(verbatim: translated)
        }
    }

    /// Bắt `Toggle(biến_String, isOn: $binding)`
    init<S>(_ title: S, isOn: Binding<Bool>) where S: StringProtocol {
        let translated = LocalizationManager.shared.translate(String(title))
        self.init(isOn: isOn) {
            Text(verbatim: translated)
        }
    }
}

public extension TextField where Label == Text {
    /// Bắt `TextField("Placeholder", text: $binding)`
    init(_ titleKey: LocalizedStringKey, text: Binding<String>) {
        let translated = SwiftUILocalizedKeyExtractor.translateKey(titleKey)
        self.init(text: text) {
            Text(verbatim: translated)
        }
    }

    /// Bắt `TextField(biến_String, text: $binding)`
    init<S>(_ title: S, text: Binding<String>) where S: StringProtocol {
        let translated = LocalizationManager.shared.translate(String(title))
        self.init(text: text) {
            Text(verbatim: translated)
        }
    }
}

public extension SecureField where Label == Text {
    /// Bắt `SecureField("Placeholder", text: $binding)`
    init(_ titleKey: LocalizedStringKey, text: Binding<String>) {
        let translated = SwiftUILocalizedKeyExtractor.translateKey(titleKey)
        self.init(text: text) {
            Text(verbatim: translated)
        }
    }

    /// Bắt `SecureField(biến_String, text: $binding)`
    init<S>(_ title: S, text: Binding<String>) where S: StringProtocol {
        let translated = LocalizationManager.shared.translate(String(title))
        self.init(text: text) {
            Text(verbatim: translated)
        }
    }
}

public extension Picker where Label == Text {
    /// Bắt `Picker("Tiêu đề", selection: $binding) { ... }`
    init(_ titleKey: LocalizedStringKey, selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content) {
        let translated = SwiftUILocalizedKeyExtractor.translateKey(titleKey)
        self.init(selection: selection, content: content) {
            Text(verbatim: translated)
        }
    }

    /// Bắt `Picker(biến_String, selection: $binding) { ... }`
    init<S>(_ title: S, selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content) where S: StringProtocol {
        let translated = LocalizationManager.shared.translate(String(title))
        self.init(selection: selection, content: content) {
            Text(verbatim: translated)
        }
    }
}

// MARK: - 🔄 ĐỘNG CƠ TỰ ĐỘNG ĐỒNG BỘ TOÀN BỘ UIKIT (100% ZERO-TOUCH, BAO GỒM CẢ CÁC TAB ẨN)
private final class NotificationTokenBox {
    let token: NSObjectProtocol
    init(_ token: NSObjectProtocol) {
        self.token = token
    }
    deinit {
        NotificationCenter.default.removeObserver(token)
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
    fileprivate static var originalAlertActionTitleKey: UInt8 = 0

    private init() {}

    func activateIfNeeded() {
        guard Thread.isMainThread else {
            DispatchQueue.main.async { [weak self] in
                self?.activateIfNeeded()
            }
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

    /// Kiểm tra an toàn: Bỏ qua bàn phím hệ thống và vùng văn bản người dùng đang nhập trong TextField/TextView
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

        // Nếu là UILabel con nằm bên trong UITextField -> chỉ cho phép dịch Placeholder, tuyệt đối không dịch nội dung người dùng gõ
        if view is UILabel {
            var parent = view.superview
            while let current = parent {
                if current is UITextField {
                    if selfClass.contains("Placeholder") {
                        return false
                    }
                    return true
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

        // Dịch TabBarItem của chính VC đó và toàn bộ TabBarItems trong UITabBarController
        if let tabBarItem = vc.tabBarItem {
            localizeBarItem(tabBarItem)
        }
        if let tabBarController = vc.tabBarController, let items = tabBarController.tabBar.items {
            for item in items {
                localizeBarItem(item)
            }
        }
        if let asTabBar = vc as? UITabBarController, let items = asTabBar.tabBar.items {
            for item in items {
                localizeBarItem(item)
            }
        }

        localizeNavigationItem(vc.navigationItem)

        // Hộp thoại UIAlertController trên toàn ứng dụng
        if let alert = vc as? UIAlertController {
            localizeAlertController(alert)
        }

        // SettingsViewController tự quản lý riêng các Cell CSS Theme & Icon 28x28
        if vc is SettingsViewController {
            return
        }

        if vc.isViewLoaded {
            localizeViewHierarchy(
                vc.view,
                skipSettingsCustomTable: true,
                forceReloadDataLists: forceReloadDataLists
            )
            // Hỗ trợ làm mới layout cho các UIHostingController (SwiftUI) hoặc NewsViewController / SourcesViewController đang mở
            vc.view.setNeedsLayout()
            if vc.view.window != nil {
                vc.view.layoutIfNeeded()
            }
        }
    }

    /// Quét đệ quy TẤT CẢ các ViewController trong bộ nhớ, bao gồm cả các Tab chưa đang mở (`tabBar.viewControllers`)
    /// và toàn bộ stack của `UINavigationController` (`nav.viewControllers`), giúp tab "Tổng quan & Tính năng" đổi ngôn ngữ tức thì!
    private func localizeViewControllerHierarchy(
        _ vc: UIViewController,
        visited: inout Set<ObjectIdentifier>,
        forceReloadDataLists: Bool
    ) {
        let id = ObjectIdentifier(vc)
        guard !visited.contains(id) else { return }
        visited.insert(id)

        localizeViewController(vc, forceReloadDataLists: forceReloadDataLists)

        // 1. Duyệt qua toàn bộ children trực tiếp
        for child in vc.children {
            localizeViewControllerHierarchy(
                child,
                visited: &visited,
                forceReloadDataLists: forceReloadDataLists
            )
        }

        // 2. QUAN TRỌNG: Duyệt qua TẤT CẢ các tab trong UITabBarController (kể cả tab đang không chọn như Tổng quan & Tính năng)
        if let tabBarController = vc as? UITabBarController,
           let allTabVCs = tabBarController.viewControllers {
            for tabVC in allTabVCs {
                localizeViewControllerHierarchy(
                    tabVC,
                    visited: &visited,
                    forceReloadDataLists: forceReloadDataLists
                )
            }
        }

        // 3. QUAN TRỌNG: Duyệt qua TẤT CẢ các màn hình trong UINavigationController stack
        if let navController = vc as? UINavigationController {
            localizeViewHierarchy(
                navController.navigationBar,
                skipSettingsCustomTable: true,
                forceReloadDataLists: false
            )
            for stackedVC in navController.viewControllers {
                localizeViewControllerHierarchy(
                    stackedVC,
                    visited: &visited,
                    forceReloadDataLists: forceReloadDataLists
                )
            }
        }

        // 4. Duyệt qua UISplitViewController / UIPageViewController nếu có
        if let splitVC = vc as? UISplitViewController {
            for subVC in splitVC.viewControllers {
                localizeViewControllerHierarchy(
                    subVC,
                    visited: &visited,
                    forceReloadDataLists: forceReloadDataLists
                )
            }
        }

        // 5. Duyệt qua các modal/sheet đang được present
        if let presented = vc.presentedViewController {
            localizeViewControllerHierarchy(
                presented,
                visited: &visited,
                forceReloadDataLists: forceReloadDataLists
            )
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
        for action in alert.actions {
            if let actionTitle = action.title, !actionTitle.isEmpty {
                let base = captureOrResolveBaseText(for: action, key: &Self.originalAlertActionTitleKey, incoming: actionTitle)
                let translated = LocalizationManager.shared.translate(base)
                if actionTitle != translated {
                    action.setValue(translated, forKey: "title")
                }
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
        guard !shouldIgnoreView(view) else { return }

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

    private func localizeViewHierarchy(
        _ view: UIView,
        skipSettingsCustomTable: Bool,
        forceReloadDataLists: Bool
    ) {
        if skipSettingsCustomTable,
           let nextResponder = view.next,
           nextResponder is SettingsViewController {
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
            if forceReloadDataLists && !belongsToSettingsViewController(tableView) {
                tableView.reloadData()
            }
            for cell in tableView.visibleCells {
                localizeViewHierarchy(cell, skipSettingsCustomTable: skipSettingsCustomTable, forceReloadDataLists: false)
            }
            tableView.setNeedsLayout()
        } else if let collectionView = view as? UICollectionView {
            if forceReloadDataLists && !belongsToSettingsViewController(collectionView) {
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
            if current is SettingsViewController {
                return true
            }
            responder = current.next
        }
        return false
    }

    fileprivate func localizeLabelSafely(_ label: UILabel) {
        guard !shouldIgnoreView(label) else { return }

        // Trường hợp Label dùng NSAttributedString có đính kèm NSTextAttachment (\u{FFFC})
        // -> Dịch từng run văn bản bên cạnh icon, giữ nguyên icon đính kèm 100%!
        if let attr = label.attributedText, attr.length > 0, attr.string.contains("\u{FFFC}") {
            let baseAttr = captureOrResolveBaseAttributedText(for: label, incoming: attr)
            let updatedAttr = translateAttributedStringPreservingAttachments(baseAttr)
            if updatedAttr.string != attr.string {
                performInternal {
                    label.attributedText = updatedAttr
                }
            }
            return
        }

        guard let current = label.text, !current.isEmpty else { return }
        let base = captureOrResolveBaseText(for: label, key: &Self.originalTextKey, incoming: current)
        let translated = LocalizationManager.shared.translate(base)
        guard translated != current else { return }

        performInternal {
            if let currentAttr = label.attributedText, currentAttr.length > 0 {
                let updatedAttr = translateAttributedStringPreservingStyle(currentAttr, forcedBaseString: base)
                label.attributedText = updatedAttr
            } else {
                label.text = translated
            }
        }
    }

    fileprivate func localizeReadOnlyTextViewSafely(_ textView: UITextView) {
        // Chỉ dịch UITextView tĩnh (không cho người dùng sửa, ví dụ khung mô tả / hướng dẫn trong Tổng quan & Tính năng)
        guard !textView.isEditable, !shouldIgnoreView(textView) else { return }
        guard let current = textView.text, !current.isEmpty else { return }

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

        let states: [UIControl.State] = [.normal, .highlighted, .selected, .disabled]
        for state in states {
            if let attrTitle = button.attributedTitle(for: state), attrTitle.length > 0 {
                let baseAttr = captureOrResolveButtonAttributedTitle(for: button, state: state, incoming: attrTitle)
                let translatedAttr: NSAttributedString
                if baseAttr.string.contains("\u{FFFC}") {
                    translatedAttr = translateAttributedStringPreservingAttachments(baseAttr)
                } else {
                    translatedAttr = translateAttributedStringPreservingStyle(baseAttr, forcedBaseString: baseAttr.string)
                }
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

        // Dịch cả các UILabel tùy chỉnh được addSubview trực tiếp vào trong UIButton (rất phổ biến ở các nút Card trong Tổng quan & Tính năng)
        if let titleLabel = button.titleLabel {
            localizeLabelSafely(titleLabel)
        }
    }

    fileprivate func localizeTextFieldPlaceholder(_ textField: UITextField) {
        guard let placeholder = textField.placeholder, !placeholder.isEmpty else { return }
        let base = captureOrResolveBaseText(for: textField, key: &Self.originalPlaceholderKey, incoming: placeholder)
        let translated = LocalizationManager.shared.translate(base)
        if translated != placeholder {
            performInternal {
                textField.placeholder = translated
            }
        }
    }

    private func localizeSegmentedControl(_ segmented: UISegmentedControl) {
        var dict = (objc_getAssociatedObject(segmented, &Self.originalSegmentTitlesKey) as? [Int: String]) ?? [:]
        var didUpdateDict = false

        for idx in 0..<segmented.numberOfSegments {
            guard let segTitle = segmented.titleForSegment(at: idx), !segTitle.isEmpty else { continue }
            let base: String
            if let saved = dict[idx] {
                let savedVi = LocalizationManager.shared.translate(saved, to: .vi)
                let savedEn = LocalizationManager.shared.translate(saved, to: .en)
                if segTitle == saved || segTitle == savedVi || segTitle == savedEn {
                    base = saved
                } else {
                    base = segTitle
                    dict[idx] = segTitle
                    didUpdateDict = true
                }
            } else {
                base = segTitle
                dict[idx] = segTitle
                didUpdateDict = true
            }

            let translated = LocalizationManager.shared.translate(base)
            if translated != segTitle {
                performInternal {
                    segmented.setTitle(translated, forSegmentAt: idx)
                }
            }
        }

        if didUpdateDict {
            objc_setAssociatedObject(segmented, &Self.originalSegmentTitlesKey, dict, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        }
    }

    /// Dịch NSAttributedString có chứa icon NSTextAttachment (\u{FFFC}) mà không làm mất icon
    fileprivate func translateAttributedStringPreservingAttachments(_ attr: NSAttributedString) -> NSAttributedString {
        guard attr.length > 0 else { return attr }
        let mutable = NSMutableAttributedString()
        attr.enumerateAttributes(in: NSRange(location: 0, length: attr.length), options: []) { attrs, range, _ in
            if attrs[.attachment] != nil {
                mutable.append(attr.attributedSubstring(from: range))
            } else {
                let rawSub = (attr.string as NSString).substring(with: range)
                if rawSub.contains("\u{FFFC}") {
                    let parts = rawSub.components(separatedBy: "\u{FFFC}")
                    let translatedParts = parts.map { LocalizationManager.shared.translate($0) }
                    let joined = translatedParts.joined(separator: "\u{FFFC}")
                    mutable.append(NSAttributedString(string: joined, attributes: attrs))
                } else {
                    let translatedSub = LocalizationManager.shared.translate(rawSub)
                    mutable.append(NSAttributedString(string: translatedSub, attributes: attrs))
                }
            }
        }
        return mutable
    }

    fileprivate func translateAttributedStringPreservingStyle(_ attr: NSAttributedString, forcedBaseString: String? = nil) -> NSAttributedString {
        guard attr.length > 0 else {
            return attr
        }

        if attr.string.contains("\u{FFFC}") {
            return translateAttributedStringPreservingAttachments(attr)
        }

        // Nếu toàn bộ chuỗi có cùng 1 định dạng hoặc khớp nguyên câu, giữ trọn bộ attributes ở ký tự đầu
        let fullRaw = forcedBaseString ?? attr.string
        let fullTranslated = LocalizationManager.shared.translate(fullRaw)

        var rangeCheck = NSRange(location: 0, length: 0)
        _ = attr.attributes(at: 0, effectiveRange: &rangeCheck)
        if rangeCheck.length == attr.length {
            guard fullTranslated != attr.string else { return attr }
            let baseAttrs = attr.attributes(at: 0, effectiveRange: nil)
            return NSAttributedString(string: fullTranslated, attributes: baseAttrs)
        }

        // Nếu nhiều đoạn style khác nhau trong 1 NSAttributedString -> dịch từng đoạn style riêng lẻ
        let mutable = NSMutableAttributedString()
        var didChangeAnyRun = false
        attr.enumerateAttributes(in: NSRange(location: 0, length: attr.length), options: []) { attrs, range, _ in
            let subRaw = (attr.string as NSString).substring(with: range)
            let subTranslated = LocalizationManager.shared.translate(subRaw)
            if subTranslated != subRaw {
                didChangeAnyRun = true
            }
            mutable.append(NSAttributedString(string: subTranslated, attributes: attrs))
        }

        if didChangeAnyRun {
            return mutable
        }

        // Nếu ghép nhiều run mà cả câu khớp từ điển (ví dụ in đậm 1 từ giữa câu)
        if fullTranslated != attr.string {
            let baseAttrs = attr.attributes(at: 0, effectiveRange: nil)
            return NSAttributedString(string: fullTranslated, attributes: baseAttrs)
        }

        return attr
    }

    fileprivate func captureOrResolveBaseText(for object: AnyObject, key: UnsafeRawPointer, incoming: String) -> String {
        if let saved = objc_getAssociatedObject(object, key) as? String {
            let savedVi = LocalizationManager.shared.translate(saved, to: .vi)
            let savedEn = LocalizationManager.shared.translate(saved, to: .en)
            if incoming == saved || incoming == savedVi || incoming == savedEn {
                return saved
            }
        }
        objc_setAssociatedObject(object, key, incoming, .OBJC_ASSOCIATION_COPY_NONATOMIC)
        return incoming
    }

    fileprivate func captureOrResolveBaseAttributedText(for object: AnyObject, incoming: NSAttributedString) -> NSAttributedString {
        if let saved = objc_getAssociatedObject(object, &Self.originalAttrTextKey) as? NSAttributedString {
            let savedVi = translateAttributedStringPreservingAttachments(saved).string
            if incoming.string == saved.string || incoming.string == savedVi {
                return saved
            }
        }
        let copy = NSAttributedString(attributedString: incoming)
        objc_setAssociatedObject(object, &Self.originalAttrTextKey, copy, .OBJC_ASSOCIATION_COPY_NONATOMIC)
        return copy
    }

    fileprivate func captureOrResolveButtonTitle(for button: UIButton, state: UIControl.State, incoming: String) -> String {
        var dict = (objc_getAssociatedObject(button, &Self.originalButtonTitlesKey) as? [UInt: String]) ?? [:]
        if let saved = dict[state.rawValue] {
            let savedVi = LocalizationManager.shared.translate(saved, to: .vi)
            let savedEn = LocalizationManager.shared.translate(saved, to: .en)
            if incoming == saved || incoming == savedVi || incoming == savedEn {
                return saved
            }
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
        if let saved = dict[state.rawValue] {
            let savedVi = LocalizationManager.shared.translate(saved.string, to: .vi)
            let savedEn = LocalizationManager.shared.translate(saved.string, to: .en)
            if incoming.string == saved.string || incoming.string == savedVi || incoming.string == savedEn {
                return saved
            }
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

// MARK: - 🔌 HỆ THỐNG INTERCEPTOR CHO MỌI THÀNH PHẦN UIKIT (DYNAMIC CELLS, ALERTS, BARS)
private enum UIKitSwizzleEngine {
    private static var didInstall = false

    static func installAllHooksOnce() {
        guard !didInstall else { return }
        didInstall = true

        swizzle(UILabel.self, #selector(setter: UILabel.text), #selector(UILabel.sidestore_setText(_:)))
        swizzle(UILabel.self, #selector(setter: UILabel.attributedText), #selector(UILabel.sidestore_setAttributedText(_:)))
        swizzle(UIButton.self, #selector(UIButton.setTitle(_:for:)), #selector(UIButton.sidestore_setTitle(_:for:)))
        swizzle(UIButton.self, #selector(UIButton.setAttributedTitle(_:for:)), #selector(UIButton.sidestore_setAttributedTitle(_:for:)))
        if #available(iOS 15.0, tvOS 15.0, *) {
            swizzle(UIButton.self, #selector(setter: UIButton.configuration), #selector(UIButton.sidestore_setConfiguration(_:)))
        }
        swizzle(UIView.self, #selector(UIView.didMoveToWindow), #selector(UIView.sidestore_loc_didMoveToWindow))
        swizzle(UIBarItem.self, #selector(setter: UIBarItem.title), #selector(UIBarItem.sidestore_setBarTitle(_:)))
        swizzle(UINavigationItem.self, #selector(setter: UINavigationItem.title), #selector(UINavigationItem.sidestore_setNavTitle(_:)))
        swizzle(UITextField.self, #selector(setter: UITextField.placeholder), #selector(UITextField.sidestore_setPlaceholder(_:)))
        swizzle(UISearchBar.self, #selector(setter: UISearchBar.placeholder), #selector(UISearchBar.sidestore_setSearchPlaceholder(_:)))
        swizzle(UIViewController.self, #selector(UIViewController.viewWillAppear(_:)), #selector(UIViewController.sidestore_loc_viewWillAppear(_:)))
        swizzle(UIViewController.self, #selector(UIViewController.viewDidLoad), #selector(UIViewController.sidestore_loc_viewDidLoad))
    }

    private static func swizzle(_ cls: AnyClass, _ original: Selector, _ replacement: Selector) {
        guard let origMethod = class_getInstanceMethod(cls, original),
              let replMethod = class_getInstanceMethod(cls, replacement) else {
            return
        }
        let didAdd = class_addMethod(
            cls,
            original,
            method_getImplementation(replMethod),
            method_getTypeEncoding(replMethod)
        )
        if didAdd {
            class_replaceMethod(
                cls,
                replacement,
                method_getImplementation(origMethod),
                method_getTypeEncoding(origMethod)
            )
        } else {
            method_exchangeImplementations(origMethod, replMethod)
        }
    }
}

private extension UIView {
    @objc func sidestore_loc_didMoveToWindow() {
        self.sidestore_loc_didMoveToWindow()
        guard Thread.isMainThread,
              self.window != nil,
              !AppAutoLocalizer.shared.isPerformingInternalSetter else {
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

        let base = AppAutoLocalizer.shared.captureOrResolveBaseText(
            for: self,
            key: &AppAutoLocalizer.originalTextKey,
            incoming: raw
        )
        let translated = LocalizationManager.shared.translate(base)
        AppAutoLocalizer.shared.performInternal {
            self.sidestore_setText(translated)
        }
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
            let translatedAttr = AppAutoLocalizer.shared.translateAttributedStringPreservingAttachments(baseAttr)
            AppAutoLocalizer.shared.performInternal {
                self.sidestore_setAttributedText(translatedAttr)
            }
            return
        }

        let base = AppAutoLocalizer.shared.captureOrResolveBaseText(
            for: self,
            key: &AppAutoLocalizer.originalTextKey,
            incoming: attr.string
        )
        let translatedAttr = AppAutoLocalizer.shared.translateAttributedStringPreservingStyle(attr, forcedBaseString: base)
        AppAutoLocalizer.shared.performInternal {
            self.sidestore_setAttributedText(translatedAttr)
        }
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
        let translated = LocalizationManager.shared.translate(base)
        AppAutoLocalizer.shared.performInternal {
            self.sidestore_setTitle(translated, for: state)
        }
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
        let translatedAttr: NSAttributedString
        if baseAttr.string.contains("\u{FFFC}") {
            translatedAttr = AppAutoLocalizer.shared.translateAttributedStringPreservingAttachments(baseAttr)
        } else {
            translatedAttr = AppAutoLocalizer.shared.translateAttributedStringPreservingStyle(baseAttr, forcedBaseString: baseAttr.string)
        }
        AppAutoLocalizer.shared.performInternal {
            self.sidestore_setAttributedTitle(translatedAttr, for: state)
        }
    }

    @available(iOS 15.0, tvOS 15.0, *)
    @objc func sidestore_setConfiguration(_ newConfig: UIButton.Configuration?) {
        guard Thread.isMainThread,
              !AppAutoLocalizer.shared.isPerformingInternalSetter,
              var config = newConfig,
              !AppAutoLocalizer.shared.shouldIgnoreView(self) else {
            self.sidestore_setConfiguration(newConfig)
            return
        }

        if let title = config.title, !title.isEmpty {
            let baseTitle = AppAutoLocalizer.shared.captureOrResolveBaseText(
                for: self,
                key: &AppAutoLocalizer.originalButtonConfigTitleKey,
                incoming: title
            )
            config.title = LocalizationManager.shared.translate(baseTitle)
        }
        if let subtitle = config.subtitle, !subtitle.isEmpty {
            let baseSub = AppAutoLocalizer.shared.captureOrResolveBaseText(
                for: self,
                key: &AppAutoLocalizer.originalButtonConfigSubtitleKey,
                incoming: subtitle
            )
            config.subtitle = LocalizationManager.shared.translate(baseSub)
        }

        AppAutoLocalizer.shared.performInternal {
            self.sidestore_setConfiguration(config)
        }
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

        let base = AppAutoLocalizer.shared.captureOrResolveBaseText(
            for: self,
            key: &AppAutoLocalizer.originalTextKey,
            incoming: raw
        )
        let translated = LocalizationManager.shared.translate(base)
        AppAutoLocalizer.shared.performInternal {
            self.sidestore_setBarTitle(translated)
        }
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

        let base = AppAutoLocalizer.shared.captureOrResolveBaseText(
            for: self,
            key: &AppAutoLocalizer.originalNavTitleKey,
            incoming: raw
        )
        let translated = LocalizationManager.shared.translate(base)
        AppAutoLocalizer.shared.performInternal {
            self.sidestore_setNavTitle(translated)
        }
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

        let base = AppAutoLocalizer.shared.captureOrResolveBaseText(
            for: self,
            key: &AppAutoLocalizer.originalPlaceholderKey,
            incoming: raw
        )
        let translated = LocalizationManager.shared.translate(base)
        AppAutoLocalizer.shared.performInternal {
            self.sidestore_setPlaceholder(translated)
        }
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

        let base = AppAutoLocalizer.shared.captureOrResolveBaseText(
            for: self,
            key: &AppAutoLocalizer.originalPlaceholderKey,
            incoming: raw
        )
        let translated = LocalizationManager.shared.translate(base)
        AppAutoLocalizer.shared.performInternal {
            self.sidestore_setSearchPlaceholder(translated)
        }
    }
}

private extension UIViewController {
    private static var languageObserverKey: UInt8 = 0

    @objc func sidestore_loc_viewDidLoad() {
        self.sidestore_loc_viewDidLoad()
        guard Thread.isMainThread else { return }

        // Tự động đăng ký lắng nghe sự kiện đổi ngôn ngữ cho MỌI UIViewController (bao gồm cả NewsViewController - Tổng quan & Tính năng)
        if objc_getAssociatedObject(self, &Self.languageObserverKey) == nil {
            let token = NotificationCenter.default.addObserver(
                forName: LocalizationManager.languageDidChangeNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                guard let self = self else { return }
                AppAutoLocalizer.shared.localizeViewController(self, forceReloadDataLists: true)
            }
            let box = NotificationTokenBox(token)
            objc_setAssociatedObject(self, &Self.languageObserverKey, box, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        }

        AppAutoLocalizer.shared.localizeViewController(self, forceReloadDataLists: false)
    }

    @objc func sidestore_loc_viewWillAppear(_ animated: Bool) {
        self.sidestore_loc_viewWillAppear(animated)
        guard Thread.isMainThread else { return }
        AppAutoLocalizer.shared.localizeViewController(self, forceReloadDataLists: false)
    }
}

// MARK: - 🧩 STRING EXTENSIONS & SYSTEM LOCALIZATION HOOKS
public extension String {
    /// Trả về chuỗi đã đồng bộ theo ngôn ngữ đang chọn trong Tab Cài đặt (.vi / .en)
    var loc: String {
        return LocalizationManager.shared.translate(self)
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
    // Tự động kích hoạt toàn bộ hệ thống đồng bộ ngay lần đầu ứng dụng khởi chạy
    _ = LocalizationManager.shared

    if let appTranslated = LocalizationManager.shared.translateIfRecognized(string) {
        return appTranslated
    }

    let bundle = Bundle(for: UIApplication.self)
    let localizedString = bundle.localizedString(forKey: string, value: "com.sidestore.SystemLocalizedStringNotFound", table: nil)
    if localizedString == "com.sidestore.SystemLocalizedStringNotFound" {
        let nsTranslated = NSLocalizedString(string, comment: "")
        return LocalizationManager.shared.translate(nsTranslated)
    }
    return LocalizationManager.shared.translate(localizedString)
}
