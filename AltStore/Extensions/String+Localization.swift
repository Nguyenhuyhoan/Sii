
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
}

// MARK: - 📚 KHO TỪ ĐIỂN SONG NGỮ TRUNG TÂM TOÀN APP
// Bạn chỉ cần thêm từ vựng của bất kỳ màn hình nào vào 1 trong 2 bộ dưới đây,
// hệ thống sẽ tự động tra cứu cả 2 chiều (Việt <-> Anh) trên toàn bộ ứng dụng.
private enum LocalizationCatalog {

    // =========================================================================
    // 1. BỘ TỪ ĐIỂN KHỚP CHÍNH XÁC (EXACT MATCH)
    // =========================================================================
    static let exactDictionary: [String: [AppLanguage: String]] = [
        // --- Thanh TabBar & Điều hướng chung ---
        "Tin tức": [.en: "News"],
        "Nguồn": [.en: "Sources"],
        "Ứng dụng": [.en: "My Apps"],
        "Ứng dụng của tôi": [.en: "My Apps"],
        "Khám phá": [.en: "Browse"],
        "Duyệt": [.en: "Browse"],
        "Cài đặt": [.en: "Settings"],
        "Tìm kiếm": [.en: "Search"],
        "Tìm kiếm...": [.en: "Search..."],
        "Tìm kiếm…": [.en: "Search…"],
        "Xong": [.en: "Done"],
        "Lưu": [.en: "Save"],
        "Hủy": [.en: "Cancel"],
        "Huỷ": [.en: "Cancel"],
        "Xoá": [.en: "Delete"],
        "Xóa": [.en: "Delete"],
        "Đóng": [.en: "Close"],
        "Tiếp tục": [.en: "Continue"],
        "Thử lại": [.en: "Retry"],
        "Làm mới": [.en: "Refresh"],
        "Làm mới tất cả": [.en: "Refresh All"],
        "Cập nhật": [.en: "Update"],
        "Cập nhật tất cả": [.en: "Update All"],
        "Mở": [.en: "Open"],
        "Nhận": [.en: "Get"],
        "MIỄN PHÍ": [.en: "FREE"],
        "Miễn phí": [.en: "Free"],
        "Cài đặt ứng dụng": [.en: "Install App"],
        "Gỡ cài đặt": [.en: "Uninstall"],
        "Xóa ứng dụng": [.en: "Remove App"],
        "Sao chép": [.en: "Copy"],
        "Chia sẻ": [.en: "Share"],
        "Chi tiết": [.en: "Details"],
        "Thêm": [.en: "Add"],
        "Thêm nguồn": [.en: "Add Source"],
        "Xóa nguồn": [.en: "Remove Source"],
        "Sửa": [.en: "Edit"],
        "Quay lại": [.en: "Back"],
        "Bật JIT": [.en: "Enable JIT"],
        "Đồng ý": [.en: "OK"],
        "Xác nhận": [.en: "Confirm"],

        // --- Màn hình Cài đặt: Hero Banner, Section Header & Footer ---
        "Ngôn ngữ": [.en: "Language"],
        "Chọn ngôn ngữ": [.en: "Select Language"],
        "Ngôn ngữ hiển thị sẽ được đồng bộ ngay lập tức trên toàn bộ ứng dụng.": [.en: "The display language will be synced immediately across the entire app."],
        "✨ Tùy chỉnh & quản lý trải nghiệm cài đặt ứng dụng của bạn": [.en: "✨ Customize & manage your app installation experience"],
        "TÀI KHOẢN APPLE ID": [.en: "APPLE ID ACCOUNT"],
        "Đăng nhập bằng ID Apple của bạn để tải xuống và làm mới ứng dụng từ SideStore.": [.en: "Sign in with your Apple ID to download and refresh apps with SideStore."],
        "TÀI KHOẢN": [.en: "ACCOUNT"],
        "Ẩn ▲": [.en: "Hide ▲"],
        "Hiện ▼": [.en: "Show ▼"],
        "ĐĂNG XUẤT": [.en: "SIGN OUT"],
        "TRUNG TÂM CÀI ĐẶT & HỆ THỐNG": [.en: "SETTINGS & SYSTEM CENTER"],
        "Quản lý máy chủ Anisette, tệp Pairing & thiết bị ghép nối, cấu hình chứng chỉ, tùy chỉnh giao diện và dọn dẹp bộ nhớ đệm để tối ưu hóa hiệu suất hoạt động của SideStore.": [.en: "Manage Anisette servers, Pairing files & paired devices, certificates, UI customizations, and clear cache to optimize SideStore performance."],

        // --- Chân trang Tri ân & Phiên bản ---
        "❤️ LỜI CẢM ƠN & TRI ÂN": [.en: "❤️ SPECIAL THANKS & CREDITS"],
        """
        Tri ân đội ngũ phát triển & cộng đồng mã nguồn mở:
        SideStore Team (@sidestoreio) • Giao diện: @lit_ritt
        Nền tảng AltStore: Riley Testut & Cộng đồng
        """: [.en: """
        Special thanks to the developers & open-source community:
        SideStore Team (@sidestoreio) • UI Design: @lit_ritt
        AltStore Platform: Riley Testut & Community
        """],
        "Đã sao chép phiên bản! ": [.en: "Version copied! "],

        // --- Tài khoản & Đăng nhập ---
        "Đăng nhập bằng ID Apple": [.en: "Sign in with Apple ID"],
        "Đăng nhập": [.en: "Sign In"],
        "ID Apple": [.en: "Apple ID"],
        "Mật khẩu": [.en: "Password"],
        "Họ tên": [.en: "Name"],
        "Email": [.en: "Email"],
        "Loại tài khoản": [.en: "Account Type"],
        "Nhà phát triển Miễn phí": [.en: "Free Developer Account"],
        "Tài khoản Miễn phí": [.en: "Regular Account"],
        "Nhà phát triển": [.en: "Developer Account"],
        "Nhà phát triển Trả phí": [.en: "Paid Developer Account"],
        "Cá nhân": [.en: "Individual"],
        "Tổ chức": [.en: "Organization"],
        "Không xác định": [.en: "Unknown"],

        // --- Danh mục Trung tâm Cài đặt ---
        "Máy chủ Anisette": [.en: "Anisette Servers"],
        "Pairing & Thiết bị ghép nối": [.en: "Pairing & Paired Devices"],
        "Lịch sử làm mới ứng dụng": [.en: "Refresh Attempts"],
        "Cấu hình máy chủ SideJITServer": [.en: "Configure SideJITServer"],
        "Quản lý chứng chỉ (Certificate)": [.en: "Certificate Management"],
        "Tùy chỉnh giao diện & người dùng": [.en: "User Customizations"],
        "Nhật ký lỗi hệ thống": [.en: "System Error Log"],
        "Xem nhật ký lỗi hệ thống": [.en: "View System Error Log"],
        "Xóa bộ nhớ đệm (Cache)": [.en: "Clear Cache"],

        // --- Hộp thoại Đăng xuất, Xóa Cache & Cơ sở dữ liệu ---
        "Đăng xuất tài khoản": [.en: "Sign Out"],
        "Bạn có chắc chắn muốn đăng xuất không? Bạn sẽ không thể cài đặt hoặc làm mới ứng dụng sau khi đăng xuất.": [.en: "Are you sure you want to sign out? You will not be able to install or refresh apps after signing out."],
        "Đăng xuất": [.en: "Sign Out"],
        "Giữ chứng chỉ đăng ký (Signing Certificate)": [.en: "Keep Signing Certificate"],
        "Giữ dữ liệu Anisette": [.en: "Keep Anisette Data"],
        "Giữ tiêu đề Anisette (Anisette Headers)": [.en: "Keep Anisette Headers"],
        "Giữ tiêu đề SideSign (SideSign Headers)": [.en: "Keep SideSign Headers"],
        "Đã lên lịch xóa Cơ sở dữ liệu ở lần mở tới": [.en: "Database reset scheduled for next launch"],
        "Đang tính toán…": [.en: "Calculating…"],
        "Thao tác này sẽ xóa toàn bộ tệp tạm thời cũng như bản sao lưu của các ứng dụng đã gỡ cài đặt.": [.en: "This will remove all temporary files as well as backups of uninstalled apps."],
        "Xóa bộ nhớ đệm": [.en: "Clear Cache"],
        "Không thể xóa bộ nhớ đệm": [.en: "Unable to Clear Cache"],

        // --- Sheet 1: Máy chủ Anisette ---
        "Máy Chủ Anisette": [.en: "Anisette Servers"],
        "Máy chủ tùy chỉnh": [.en: "Custom Server"],
        "Không ổn định • Hãy tắt Use On-Device Anisette": [.en: "Unstable • Turn off Use On-Device Anisette"],
        "Máy Chủ Anisette Ổn Định": [.en: "Anisette Server Stable"],
        "Đang Bật On-Device Anisette": [.en: "On-Device Anisette Enabled"],
        "CHẾ ĐỘ XÁC THỰC ANISETTE": [.en: "ANISETTE AUTHENTICATION MODE"],
        "Use On-Device Anisette": [.en: "Use On-Device Anisette"],
        "Đang BẬT (Khuyên tắt để ổn định hơn)": [.en: "ON (Recommended OFF for stability)"],
        "(Nên Tắt Để Dễ Đăng Nhập)": [.en: "(Recommended OFF for easier sign-in)"],
        "Enable Auto Rotation": [.en: "Enable Auto Rotation"],
        "(Tự Động Đổi Máy Chủ Khi Lỗi)": [.en: "(Auto-switch server on error)"],
        "Đang Tắt “Nên chọn SideStore (New)”": [.en: "OFF “Recommended: SideStore (New)”"],
        "Tắt ngay Use On-Device Anisette": [.en: "Turn Off Use On-Device Anisette Now"],
        "CHỌN MÁY CHỦ ANISETTE": [.en: "SELECT ANISETTE SERVER"],
        "★ Khuyên dùng": [.en: "★ Recommended"],
        "Đang dùng": [.en: "Active"],
        "Hoặc nhập URL máy chủ tùy chỉnh:": [.en: "Or enter a custom server URL:"],

        // --- Sheet 2: Pairing & Thiết bị ghép nối ---
        "Pairing & Thiết Bị Ghép Nối": [.en: "Pairing & Paired Devices"],
        "Xoá tệp Pairing?": [.en: "Delete Pairing File?"],
        "Tệp Pairing hiện tại sẽ bị xoá hoàn toàn khỏi ứng dụng. Bạn sẽ cần ghép nối lại hoặc nhập tệp mới để cài đặt và gia hạn ứng dụng.": [.en: "The current Pairing file will be completely removed from the app. You will need to re-pair or import a new file to install and refresh apps."],
        "Đã xoá toàn bộ tệp Pairing khỏi ứng dụng.": [.en: "Removed all Pairing files from the app."],
        "Đã nạp và kích hoạt tệp Pairing thành công!": [.en: "Pairing file imported and activated successfully!"],
        "Đã ghép nối và kích hoạt tệp Pairing thành công!": [.en: "Device paired and Pairing file activated successfully!"],
        "Vui lòng hoàn tất Bước 2 & Bước 3 (nhập mã 6 chữ số trong Cài đặt ➔ Chế độ nhà phát triển) trước khi xuất tệp dự phòng.": [.en: "Please complete Step 2 & Step 3 (enter the 6-digit code in Settings ➔ Developer Mode) before exporting a backup file."],

        // Phần 1 Pairing (Trực tiếp iOS 27)
        "PHẦN 1: GHÉP NỐI TRỰC TIẾP TRÊN IOS 27": [.en: "PART 1: DIRECT PAIRING ON IOS 27"],
        "Tự tạo & kích hoạt Pairing trực tiếp không cần máy tính": [.en: "Generate & activate Pairing directly without a computer"],
        "Bắt đầu phát tín hiệu ghép nối": [.en: "Start broadcasting pairing signal"],
        "Nhấn vào nút **\"Bắt đầu ghép nối trên iPhone\"** ở bên dưới để ứng dụng phát tín hiệu.": [.en: "Tap the **\"Start Pairing on iPhone\"** button below so the app broadcasts the pairing signal."],
        "Mở Chế độ nhà phát triển trong Cài đặt": [.en: "Open Developer Mode in Settings"],
        "Thoát ra màn hình chính (không vuốt tắt ứng dụng), mở **Cài đặt (Settings)** ➔ **Quyền riêng tư & Bảo mật** ➔ kéo xuống cuối chọn **Chế độ nhà phát triển (Developer Mode)**.": [.en: "Return to the Home Screen (do not force-close the app), open **Settings** ➔ **Privacy & Security** ➔ scroll to the bottom and tap **Developer Mode**."],
        "Nhập mã PIN 6 chữ số (Tự động nạp & kích hoạt)": [.en: "Enter 6-digit PIN (Auto-import & activate)"],
        "Trong Chế độ nhà phát triển, xoá thiết bị ghép đôi cũ (nếu có), sau đó chạm vào **Pair with SideStore** và nhập mật khẩu màn hình. Xem **mã 6 chữ số** hiện từ ứng dụng này, nhập vào Cài đặt và nhấn **Ghép đôi**. Ứng dụng sẽ **tự động nạp và kích hoạt Pairing ngay lập tức**!": [.en: "In Developer Mode, remove any old paired devices (if present), then tap **Pair with SideStore** and enter your device passcode. Check the **6-digit PIN** shown by this app, enter it in Settings, and tap **Pair**. The app will **automatically import and activate Pairing immediately**!"],
        "Xuất tệp Pairing lưu dự phòng (Khuyên dùng)": [.en: "Export Pairing file as backup (Recommended)"],
        "Sau khi ghép nối xong, hãy nhấn nút **“Xuất tệp Pairing (Lưu dự phòng)”** (màu xanh lá) ➔ chọn **Lưu vào Tệp (Save to Files)** để cất giữ dự phòng khi cài lại ứng dụng.": [.en: "Once paired, tap the green **“Export Pairing File (Backup)”** button ➔ choose **Save to Files** to keep a safe backup when reinstalling the app."],
        "MÃ PIN GHÉP NỐI 6 CHỮ SỐ": [.en: "6-DIGIT PAIRING PIN CODE"],
        "Dừng ghép nối": [.en: "Stop Pairing"],
        "Bắt đầu ghép nối trên iPhone": [.en: "Start Pairing on iPhone"],
        "Xuất tệp Pairing (Lưu dự phòng)": [.en: "Export Pairing File (Backup)"],
        "Nhập tệp Pairing có sẵn (Từ Tệp)": [.en: "Import Existing Pairing File (From Files)"],
        "Xoá tệp Pairing hiện tại": [.en: "Delete Current Pairing File"],

        // Phần 2 Pairing (Qua máy tính dưới iOS 27)
        "PHẦN 2: GHÉP NỐI QUA MÁY TÍNH DƯỚI IOS 27": [.en: "PART 2: COMPUTER PAIRING BELOW IOS 27"],
        "Tạo hoặc nạp tệp Pairing chuẩn từ Windows / macOS / Linux": [.en: "Generate or install a standard Pairing file from Windows / macOS / Linux"],
        "**Chuẩn bị bắt buộc:**\n• **Trên Windows:** Cài đặt **iTunes** & **iCloud** bản tải trực tiếp từ trang chủ Apple (**không** dùng bản Microsoft Store).\n• **Kết nối cáp:** Cắm cáp iPhone vào máy tính, **luôn mở khóa màn hình iPhone**, nhấn **Tin cậy (Trust)** và nhập mật khẩu màn hình khi được hỏi.\n• **Lưu ý quan trọng:** Mỗi khi đổi mật khẩu màn hình hoặc đặt lại cài đặt, tệp Pairing cũ sẽ hết hạn và cần tạo lại.": [.en: "**Required Preparation:**\n• **On Windows:** Install **iTunes** & **iCloud** downloaded directly from Apple's website (**do not** use Microsoft Store versions).\n• **USB Connection:** Connect your iPhone to the computer via cable, **keep the iPhone screen unlocked**, tap **Trust**, and enter your passcode when prompted.\n• **Important Note:** Changing your device passcode or resetting settings invalidates old Pairing files and requires generating a new one."],
        "Cách 1: Dùng idevice_pair (Khuyên dùng chính thức)": [.en: "Method 1: Using idevice_pair (Officially Recommended)"],
        "• Tải và mở ứng dụng **idevice_pair** (Windows / macOS / Linux), chọn iPhone của bạn ở menu trên cùng.\n• Giữ màn hình iPhone mở khóa ở Màn hình chính ➔ nhấn nút **Generate** để tạo tệp.\n• **Nạp tự động:** Ở mục **App Management** bên dưới, nhấn nút **Install** cạnh **SideStore** (hoặc **LiveContainer**) để chép thẳng tệp Pairing vào ứng dụng.\n• **Lưu tệp dự phòng:** Nhấn **Export** để lưu tệp `.mobiledevicepairing` ra máy tính, gửi sang iPhone (qua AirDrop / Zalo / iCloud Drive) ➔ **Lưu vào Tệp** ➔ nhấn nút **“Nhập tệp Pairing”** bên dưới.": [.en: "• Download and open **idevice_pair** (Windows / macOS / Linux) and select your iPhone from the top menu.\n• Keep your iPhone unlocked on the Home Screen ➔ click **Generate** to create the file.\n• **Auto-Install:** Under **App Management**, click **Install** next to **SideStore** (or **LiveContainer**) to copy the Pairing file directly into the app.\n• **Backup File:** Click **Export** to save the `.mobiledevicepairing` file, send it to your iPhone (via AirDrop / iCloud Drive) ➔ **Save to Files** ➔ tap **“Import Pairing File”** below."],
        "Cách 2: Dùng iloader (Tự động cài đặt & nạp Pairing)": [.en: "Method 2: Using iloader (Auto-install & import Pairing)"],
        "• Tải và mở công cụ **iloader** trên máy tính, kết nối cáp với iPhone đã nhấn **Tin cậy (Trust)**.\n• Chọn mục **Manage / Install Pairing File** trong giao diện **iloader**, công cụ sẽ tự động tạo và chép thẳng tệp Pairing vào thư mục của **SideStore / LiveContainer** mà không cần thao tác thủ công.": [.en: "• Download and open **iloader** on your computer and connect your **Trusted** iPhone via USB.\n• Select **Manage / Install Pairing File** inside **iloader**; the tool will automatically generate and place the Pairing file directly into **SideStore / LiveContainer** with no manual steps required."],
        "Cách 3: Dùng jitterbugpair (Công cụ dòng lệnh CLI)": [.en: "Method 3: Using jitterbugpair (Command-Line Tool)"],
        "• Tải và giải nén **jitterbugpair** (Windows / macOS / Linux).\n• Mở khóa màn hình iPhone ➔ chạy **`jitterbugpair.exe`** (Windows) hoặc mở Terminal chạy **`./jitterbugpair`** (macOS/Linux).\n• Công cụ sẽ xuất ra tệp **`<UDID>.mobiledevicepairing`** nằm cùng thư mục. Hãy gửi tệp đó sang iPhone ➔ chọn **Lưu vào Tệp (Save to Files)** ➔ nhấn nút **“Nhập tệp Pairing”** bên dưới.": [.en: "• Download and extract **jitterbugpair** (Windows / macOS / Linux).\n• Unlock your iPhone screen ➔ run **`jitterbugpair.exe`** (Windows) or run **`./jitterbugpair`** in Terminal (macOS/Linux).\n• It will output **`<UDID>.mobiledevicepairing`** in the same folder. Send that file to your iPhone ➔ **Save to Files** ➔ tap **“Import Pairing File”** below."],
        "Nhập tệp Pairing (Từ ứng dụng Tệp)": [.en: "Import Pairing File (From Files App)"],

        // --- Các màn hình con trong Cài đặt & Toàn bộ các Tab khác (My Apps, Sources, Browse, News) ---
        "Đang hoạt động": [.en: "Active"],
        "Không hoạt động": [.en: "Inactive"],
        "Đã hết hạn": [.en: "Expired"],
        "Sắp hết hạn": [.en: "Expiring Soon"],
        "ID Ứng dụng": [.en: "App IDs"],
        "Không có bản cập nhật": [.en: "No Updates Available"],
        "Bản cập nhật khả dụng": [.en: "Updates Available"],
        "Ứng dụng đã cài đặt": [.en: "Installed Apps"],
        "Ứng dụng nổi bật": [.en: "Featured Apps"],
        "Tất cả ứng dụng": [.en: "All Apps"],
        "Nguồn được đề xuất": [.en: "Recommended Sources"],
        "Nguồn đã thêm": [.en: "Added Sources"],
        "Có gì mới": [.en: "What's New"],
        "Lịch sử phiên bản": [.en: "Version History"],
        "Xem thêm": [.en: "More"],
        "Thu gọn": [.en: "Less"],
        "Xem tất cả": [.en: "See All"],
        "Quyền riêng tư": [.en: "Privacy"],
        "Quyền ứng dụng": [.en: "App Permissions"],
        "Thông tin": [.en: "Information"],
        "Kích thước": [.en: "Size"],
        "Danh mục": [.en: "Category"],
        "Tương thích": [.en: "Compatibility"],
        "Ảnh chụp màn hình": [.en: "Screenshots"],
        "Sao lưu": [.en: "Backup"],
        "Khôi phục": [.en: "Restore"],
        "Sao lưu dữ liệu": [.en: "Back Up"],
        "Khôi phục bản sao lưu": [.en: "Restore Backup"],
        "Hủy kích hoạt": [.en: "Deactivate"],
        "Kích hoạt": [.en: "Activate"],
        "Chứng chỉ": [.en: "Certificates"],
        "Thu hồi": [.en: "Revoke"],
        "Thu hồi chứng chỉ": [.en: "Revoke Certificate"],
        "Sắp xếp theo": [.en: "Sort By"],
        "Mặc định": [.en: "Default"],
        "Tên": [.en: "Title"],
        "Gần đây": [.en: "Recent"],
        "Thành công": [.en: "Success"],
        "Lỗi": [.en: "Error"],
        "Cảnh báo": [.en: "Warning"],
        "Đang tải...": [.en: "Loading..."],
        "Đang tải…": [.en: "Loading…"],
        "Đang cài đặt...": [.en: "Installing..."],
        "Đang làm mới...": [.en: "Refreshing..."],
        "Không có dữ liệu": [.en: "No Data"],
        "Không tìm thấy kết quả": [.en: "No Results Found"]
    ]

    // =========================================================================
    // 2. BỘ TỪ ĐIỂN CỤM TỪ ĐỘNG (FRAGMENT MATCH - DÀNH CHO CHUỖI CÓ BIẾN SỐ)
    // =========================================================================
    static let fragmentDictionary: [(String, [AppLanguage: String])] = [
        ("Còn ", [.en: "Expires in "]),
        ("Hết hạn sau ", [.en: "Expires in "]),
        (" Hết hạn sau ", [.en: " Expires in "]),
        ("1 ngày", [.en: "1 day"]),
        (" ngày", [.en: " days"]),
        ("1 giờ", [.en: "1 hour"]),
        (" giờ", [.en: " hours"]),
        ("1 phút", [.en: "1 minute"]),
        (" phút", [.en: " minutes"]),
        (" giây...", [.en: " seconds..."]),
        (" giây", [.en: " seconds"]),
        ("Ổn định • Máy chủ: ", [.en: "Stable • Server: "]),
        ("Máy chủ tùy chỉnh (", [.en: "Custom Server ("]),
        ("Dung lượng đệm: ", [.en: "Cache Size: "]),
        ("Ứng dụng sẽ đóng sau ", [.en: "App will close in "]),
        ("Phiên bản ", [.en: "Version "]),
        ("(Bản dựng ", [.en: "(Build "]),
        ("Cập nhật lên ", [.en: "Update to "]),
        ("Đã cập nhật ", [.en: "Updated "]),
        ("ID Ứng dụng còn lại: ", [.en: "App IDs Remaining: "])
    ]

    // =========================================================================
    // 3. BẢNG ÁNH XẠ ĐỒNG NGHĨA TỪ STORYBOARD / MÃ GỐC TIẾNG ANH SANG KHÓA CHUẨN
    // =========================================================================
    static let sourceAliasToVietnamese: [String: String] = [
        "News": "Tin tức",
        "Sources": "Nguồn",
        "My Apps": "Ứng dụng của tôi",
        "Browse": "Khám phá",
        "Settings": "Cài đặt",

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
            if let enVal = langMap[.en], map[enVal] == nil {
                map[enVal] = viKey
            }
        }
        return map
    }()

    // Sắp xếp cụm từ dài trước cụm từ ngắn để tránh thay thế chồng chéo
    static let sortedViFragments: [(vi: String, en: String)] = {
        fragmentDictionary
            .compactMap { item -> (String, String)? in
                guard let en = item.1[.en] else { return nil }
                return (item.0, en)
            }
            .sorted { $0.0.count > $1.0.count }
    }()

    static let sortedEnFragments: [(en: String, vi: String)] = {
        fragmentDictionary
            .compactMap { item -> (String, String)? in
                guard let en = item.1[.en] else { return nil }
                return (en, item.0)
            }
            .sorted { $0.0.count > $1.0.count }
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
            if self.currentLanguage != language {
                self.currentLanguage = language
            }
            AppAutoLocalizer.shared.activateIfNeeded()
            AppAutoLocalizer.shared.refreshAllOpenWindows()
            if changed {
                NotificationCenter.default.post(name: Self.languageDidChangeNotification, object: language)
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

        // 2. Bảo toàn khoảng trắng ở đầu/cuối chuỗi (ví dụ "  ĐĂNG XUẤT  ", "Đã sao chép phiên bản! ")
        let leadingCount = input.prefix(while: { $0 == " " }).count
        let trailingCount = input.reversed().prefix(while: { $0 == " " }).count
        if leadingCount > 0 || trailingCount > 0, leadingCount + trailingCount < input.count {
            let startIdx = input.index(input.startIndex, offsetBy: leadingCount)
            let endIdx = input.index(input.endIndex, offsetBy: -trailingCount)
            let core = String(input[startIdx..<endIdx])

            if let exactCore = resolveExact(core, to: lang) {
                let lead = String(repeating: " ", count: leadingCount)
                let trail = String(repeating: " ", count: trailingCount)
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

// MARK: - 🛡️ CHỐT CHẶN TẦNG BUNDLE (BẮT TỰ ĐỘNG 100% SWIFTUI & NSLOCALIZEDSTRING)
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

        if systemResult != "com.sidestore.SystemLocalizedStringNotFound" {
            return LocalizationManager.shared.translate(systemResult)
        }

        return systemResult
    }
}

// MARK: - 🔄 ĐỘNG CƠ TỰ ĐỘNG ĐỒNG BỘ TOÀN BỘ UIKIT (100% ZERO-TOUCH, GIỮ NGUYÊN LAYOUT)
final class AppAutoLocalizer: @unchecked Sendable {
    static let shared = AppAutoLocalizer()

    private var isActivated = false
    fileprivate var isPerformingInternalSetter = false

    fileprivate static var originalTextKey: UInt8 = 0
    fileprivate static var originalPlaceholderKey: UInt8 = 0
    fileprivate static var originalNavTitleKey: UInt8 = 0
    fileprivate static var originalButtonTitlesKey: UInt8 = 0
    fileprivate static var originalAlertTitleKey: UInt8 = 0
    fileprivate static var originalAlertMessageKey: UInt8 = 0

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
            self?.refreshAllOpenWindows()
        }

        refreshAllOpenWindows()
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

        // Nếu là UILabel con nằm bên trong UITextField hoặc UITextView -> chỉ cho phép dịch Placeholder, tuyệt đối không dịch nội dung người dùng gõ
        if view is UILabel {
            var parent = view.superview
            while let current = parent {
                if current is UITextView {
                    return true
                }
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

    func refreshAllOpenWindows() {
        guard Thread.isMainThread else { return }

        let windows: [UIWindow]
        if #available(iOS 15.0, tvOS 15.0, *) {
            windows = UIApplication.shared.connectedScenes
                .compactMap { $0 as? UIWindowScene }
                .flatMap { $0.windows }
        } else {
            windows = UIApplication.shared.windows
        }

        for window in windows {
            let winClass = NSStringFromClass(type(of: window))
            if winClass.contains("Keyboard") || winClass.contains("TextEffects") {
                continue
            }
            if let rootVC = window.rootViewController {
                localizeViewControllerHierarchy(rootVC)
            }
            localizeViewHierarchy(window, skipSettingsCustomTable: true)
        }
    }

    func localizeViewController(_ vc: UIViewController) {
        guard Thread.isMainThread else { return }

        if let tabBarItem = vc.tabBarItem {
            localizeBarItem(tabBarItem)
        }
        if let tabBarController = vc.tabBarController, let items = tabBarController.tabBar.items {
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
            localizeViewHierarchy(vc.view, skipSettingsCustomTable: true)
            // Hỗ trợ làm mới layout cho các UIHostingController (SwiftUI) đang mở
            if NSStringFromClass(type(of: vc)).contains("UIHostingController") {
                vc.view.setNeedsLayout()
                vc.view.layoutIfNeeded()
            }
        }
    }

    private func localizeViewControllerHierarchy(_ vc: UIViewController) {
        localizeViewController(vc)
        for child in vc.children {
            localizeViewControllerHierarchy(child)
        }
        if let presented = vc.presentedViewController {
            localizeViewControllerHierarchy(presented)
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
            localizeViewHierarchy(alert.view, skipSettingsCustomTable: false)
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
        navItem.backBarButtonItem.map { localizeBarItem($0) }
        navItem.leftBarButtonItems?.forEach { localizeBarItem($0) }
        navItem.rightBarButtonItems?.forEach { localizeBarItem($0) }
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

    private func localizeViewHierarchy(_ view: UIView, skipSettingsCustomTable: Bool) {
        if skipSettingsCustomTable,
           let nextResponder = view.next,
           nextResponder is SettingsViewController {
            return
        }

        if shouldIgnoreView(view) {
            return
        }

        if let label = view as? UILabel {
            localizeLabelSafely(label)
        } else if let button = view as? UIButton {
            localizeButtonSafely(button)
        } else if let textField = view as? UITextField {
            localizeTextFieldPlaceholder(textField)
        } else if let searchBar = view as? UISearchBar {
            localizeSearchBar(searchBar)
        } else if let segmented = view as? UISegmentedControl {
            localizeSegmentedControl(segmented)
        } else if let navBar = view as? UINavigationBar {
            navBar.items?.forEach { localizeNavigationItem($0) }
        } else if let tabBar = view as? UITabBar {
            tabBar.items?.forEach { localizeBarItem($0) }
        } else if let tableView = view as? UITableView {
            tableView.setNeedsLayout()
        } else if let collectionView = view as? UICollectionView {
            collectionView.setNeedsLayout()
        }

        for subview in view.subviews {
            localizeViewHierarchy(subview, skipSettingsCustomTable: skipSettingsCustomTable)
        }
    }

    fileprivate func localizeLabelSafely(_ label: UILabel) {
        guard !shouldIgnoreView(label) else { return }

        // Bảo vệ tuyệt đối các Label có gắn NSTextAttachment (icon inline \u{FFFC})
        if let attr = label.attributedText, attr.string.contains("\u{FFFC}") {
            return
        }

        guard let current = label.text, !current.isEmpty else { return }
        let base = captureOrResolveBaseText(for: label, key: &Self.originalTextKey, incoming: current)
        let translated = LocalizationManager.shared.translate(base)
        guard translated != current else { return }

        performInternal {
            label.text = translated
        }
    }

    fileprivate func localizeButtonSafely(_ button: UIButton) {
        guard !shouldIgnoreView(button) else { return }

        if #available(iOS 15.0, tvOS 15.0, *), var config = button.configuration {
            var didModifyConfig = false
            if let title = config.title, !title.isEmpty {
                let translated = LocalizationManager.shared.translate(title)
                if translated != title {
                    config.title = translated
                    didModifyConfig = true
                }
            }
            if let subtitle = config.subtitle, !subtitle.isEmpty {
                let translatedSub = LocalizationManager.shared.translate(subtitle)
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
            guard let current = button.title(for: state), !current.isEmpty else { continue }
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
        for idx in 0..<segmented.numberOfSegments {
            if let segTitle = segmented.titleForSegment(at: idx), !segTitle.isEmpty {
                let translated = LocalizationManager.shared.translate(segTitle)
                if translated != segTitle {
                    performInternal {
                        segmented.setTitle(translated, forSegmentAt: idx)
                    }
                }
            }
        }
    }

    fileprivate func translateAttributedStringPreservingStyle(_ attr: NSAttributedString) -> NSAttributedString {
        guard attr.length > 0, !attr.string.contains("\u{FFFC}") else {
            return attr
        }

        // Nếu toàn bộ chuỗi có cùng 1 định dạng hoặc khớp nguyên câu, giữ trọn bộ attributes ở ký tự đầu
        let fullRaw = attr.string
        let fullTranslated = LocalizationManager.shared.translate(fullRaw)

        var rangeCheck = NSRange(location: 0, length: 0)
        _ = attr.attributes(at: 0, effectiveRange: &rangeCheck)
        if rangeCheck.length == attr.length {
            guard fullTranslated != fullRaw else { return attr }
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

        return didChangeAnyRun ? mutable : attr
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
        swizzle(UIBarItem.self, #selector(setter: UIBarItem.title), #selector(UIBarItem.sidestore_setBarTitle(_:)))
        swizzle(UINavigationItem.self, #selector(setter: UINavigationItem.title), #selector(UINavigationItem.sidestore_setNavTitle(_:)))
        swizzle(UITextField.self, #selector(setter: UITextField.placeholder), #selector(UITextField.sidestore_setPlaceholder(_:)))
        swizzle(UISearchBar.self, #selector(setter: UISearchBar.placeholder), #selector(UISearchBar.sidestore_setSearchPlaceholder(_:)))
        swizzle(UIViewController.self, #selector(UIViewController.viewWillAppear(_:)), #selector(UIViewController.sidestore_loc_viewWillAppear(_:)))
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
        self.sidestore_setText(translated)
    }

    @objc func sidestore_setAttributedText(_ newAttr: NSAttributedString?) {
        guard Thread.isMainThread,
              !AppAutoLocalizer.shared.isPerformingInternalSetter,
              let attr = newAttr, attr.length > 0,
              !attr.string.contains("\u{FFFC}"),
              !AppAutoLocalizer.shared.shouldIgnoreView(self) else {
            self.sidestore_setAttributedText(newAttr)
            return
        }

        let translatedAttr = AppAutoLocalizer.shared.translateAttributedStringPreservingStyle(attr)
        self.sidestore_setAttributedText(translatedAttr)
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
        self.sidestore_setTitle(translated, for: state)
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
        self.sidestore_setBarTitle(translated)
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
        self.sidestore_setNavTitle(translated)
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
        self.sidestore_setPlaceholder(translated)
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
        self.sidestore_setSearchPlaceholder(translated)
    }
}

private extension UIViewController {
    @objc func sidestore_loc_viewWillAppear(_ animated: Bool) {
        self.sidestore_loc_viewWillAppear(animated)
        guard Thread.isMainThread else { return }
        AppAutoLocalizer.shared.localizeViewController(self)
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
