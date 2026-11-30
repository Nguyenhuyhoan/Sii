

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
// Bạn chỉ cần thêm từ vựng của bất kỳ màn hình nào vào 1 trong 2 bộ dưới đây,
// hệ thống sẽ tự động tra cứu cả 2 chiều (Việt <-> Anh) trên toàn bộ ứng dụng (UIKit & SwiftUI).
private enum LocalizationCatalog {

    // =========================================================================
    // 1. BỘ TỪ ĐIỂN KHỚP CHÍNH XÁC (EXACT MATCH - ĐÃ KHỬ TRÙNG LẶP 100%)
    // =========================================================================
    static let exactDictionary: [String: [AppLanguage: String]] = [
        // --- Thanh TabBar & Điều hướng chung ---
        "Tin tức": [.en: "News"],
        "Nguồn": [.en: "Sources"],
        "Ứng dụng": [.en: "My Apps"],
        "Ứng dụng của tôi": [.en: "My Apps"],
        "Khám phá": [.en: "Browse"],
        "Duyệt": [.en: "Browse"],
        "Tổng quan": [.en: "Overview"],
        "Sửa lỗi": [.en: "Troubleshoot"],
        "Kho App": [.en: "Browse"],
        "Kho App Game": [.en: "App & Game Hub"],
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
        "  Làm mới tất cả  ": [.en: "  Refresh All  "],
        "Cập nhật": [.en: "Update"],
        "CẬP NHẬT": [.en: "UPDATE"],
        "Cập nhật tất cả": [.en: "Update All"],
        "Mở": [.en: "Open"],
        "MỞ": [.en: "OPEN"],
        "Nhận": [.en: "Get"],
        "MIỄN PHÍ": [.en: "FREE"],
        "Miễn phí": [.en: "Free"],
        "Cài đặt ứng dụng": [.en: "Install App"],
        "Gỡ cài đặt": [.en: "Uninstall"],
        "Xóa ứng dụng": [.en: "Delete App"],
        "Sao chép": [.en: "Copy"],
        "Chia sẻ": [.en: "Share"],
        "Chi tiết": [.en: "Details"],
        "Thêm": [.en: "Add"],
        "THÊM": [.en: "MORE"],
        "Thêm nguồn": [.en: "Add Source"],
        "Thêm Nguồn": [.en: "Add Source"],
        "Xóa nguồn": [.en: "Remove Source"],
        "Sửa": [.en: "Edit"],
        "Quay lại": [.en: "Back"],
        "  Quay lại  ": [.en: "  Back  "],
        "Bật JIT": [.en: "Enable JIT"],
        "Đồng ý": [.en: "OK"],
        "OK": [.en: "OK"],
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
        "Giữ cấu hình tiêu đề Anisette": [.en: "Keep Anisette Header Configuration"],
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
        "PHẦN 2: GHÉP NỐI QUA MÁY TÍNH DỚI IOS 27": [.en: "PART 2: COMPUTER PAIRING BELOW IOS 27"],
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

        // --- Các màn hình con trong Cài đặt & Toàn bộ các Tab khác ---
        "Đang hoạt động": [.en: "Active"],
        "Không hoạt động": [.en: "Inactive"],
        "Đã hết hạn": [.en: "Expired"],
        "ĐÃ HẾT HẠN": [.en: "EXPIRED"],
        "Hết hạn": [.en: "Expired"],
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
        "THU GỌN": [.en: "LESS"],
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
        "KÍCH HOẠT": [.en: "ACTIVATE"],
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
        "Không tìm thấy kết quả": [.en: "No Results Found"],

        // =====================================================================
        // MARK: - SystemDiagnosticViewController (Bác Sĩ Hệ Thống)
        // =====================================================================
        "Bác Sĩ Hệ Thống": [.en: "System Doctor"],
        "✨ Khám bệnh toàn diện VPN, đường truyền 127.0.0.1, File Pairing, Anisette, Chứng chỉ & Chuẩn ID": [.en: "✨ Comprehensive diagnostics for VPN, 127.0.0.1 tunnel, Pairing File, Anisette, Certificates & App IDs"],
        "🛜 Mạng hiện tại: Wi-Fi (Kiểm tra trực tiếp không cần tắt 4G)": [.en: "🛜 Current Network: Wi-Fi (Direct check without disabling Cellular)"],
        "  🩺 NHẤP VÀO ĐÂY ĐỂ KHÁM BỆNH  ": [.en: "  🩺 TAP HERE TO RUN DIAGNOSTICS  "],
        "🩺 NHẤP VÀO ĐÂY ĐỂ KHÁM BỆNH": [.en: "🩺 TAP HERE TO RUN DIAGNOSTICS"],
        "  ⏳ BÁC SĨ ĐANG KHÁM HỆ THỐNG...  ": [.en: "  ⏳ RUNNING SYSTEM DIAGNOSTICS...  "],
        "⏳ BÁC SĨ ĐANG KHÁM HỆ THỐNG...": [.en: "⏳ RUNNING SYSTEM DIAGNOSTICS..."],

        // --- Tiêu đề Section & 6 Hạng mục khám ---
        "KẾT QUẢ CHẨN ĐOÁN 6 HẠNG MỤC": [.en: "6-POINT DIAGNOSTIC RESULTS"],
        "1. Kết nối LocalDevVPN": [.en: "1. LocalDevVPN Connection"],
        "2. Đường truyền ngầm & File Pairing": [.en: "2. Local Tunnel & Pairing File"],
        "3. Máy chủ Anisette (Đăng nhập / Làm mới)": [.en: "3. Anisette Server (Login / Refresh)"],
        "4. Chứng chỉ gốc (Certificate)": [.en: "4. Root Signing Certificate"],
        "5. Đồng bộ Chứng chỉ các App đang cài": [.en: "5. Installed Apps Certificate Sync"],
        "6. Chuẩn Gộp ID Mở rộng (Tối ưu Làm mới)": [.en: "6. Unified Main Profile Standard (Refresh Optimization)"],
        "PHÁC ĐỒ KHẮC PHỤC LỖI PHÁT HIỆN": [.en: "DETECTED ISSUES REMEDIATION PLAN"],

        // --- Nhãn trạng thái (Pill Badge & Mặc định) ---
        "Chờ khám": [.en: "Pending"],
        "Chưa kiểm tra": [.en: "Not checked"],
        "Bấm nút Khám bệnh phía trên để bắt đầu kiểm tra...": [.en: "Tap the Run Diagnostics button above to start checking..."],
        "Đang khám...": [.en: "Checking..."],
        "Tốt • Ổn định": [.en: "Good • Stable"],
        "Cần chú ý": [.en: "Attention"],
        "Phát hiện lỗi": [.en: "Issue Detected"],

        // --- Bước 1: Kiểm tra LocalDevVPN ---
        "Đang quét giao diện mạng tun/utun của LocalDevVPN...": [.en: "Scanning LocalDevVPN tun/utun network interfaces..."],
        "❌ Chưa bật LocalDevVPN! Đã dừng kiểm tra.": [.en: "❌ LocalDevVPN is not enabled! Diagnostics stopped."],
        "Chưa bật LocalDevVPN! Đã dừng kiểm tra.": [.en: "LocalDevVPN is not enabled! Diagnostics stopped."],
        "✅ Đã bật LocalDevVPN (Đang dùng Wi-Fi)": [.en: "✅ LocalDevVPN Enabled (Using Wi-Fi)"],
        "Đã bật LocalDevVPN (Đang dùng Wi-Fi)": [.en: "LocalDevVPN Enabled (Using Wi-Fi)"],
        "✅ Đã bật LocalDevVPN (Đang dùng 4G)": [.en: "✅ LocalDevVPN Enabled (Using Cellular)"],
        "Đã bật LocalDevVPN (Đang dùng 4G)": [.en: "LocalDevVPN Enabled (Using Cellular)"],
        "Chưa bật LocalDevVPN: Bạn hãy mở ứng dụng LocalDevVPN (hoặc StosVPN) lên và gạt nút Bật kết nối VPN, sau đó quay lại đây bấm Khám bệnh lại nhé!": [.en: "LocalDevVPN Not Enabled: Please open LocalDevVPN (or StosVPN) and turn on the VPN connection, then return here and run diagnostics again!"],
        "💊 Chưa bật LocalDevVPN: Bạn hãy mở ứng dụng LocalDevVPN (hoặc StosVPN) lên và gạt nút Bật kết nối VPN, sau đó quay lại đây bấm Khám bệnh lại nhé!": [.en: "💊 LocalDevVPN Not Enabled: Please open LocalDevVPN (or StosVPN) and turn on the VPN connection, then return here and run diagnostics again!"],

        // --- Bước 2: Kiểm tra File Pairing & Đường truyền ngầm ---
        "Tầng 1: Đang kiểm tra cấu trúc File Pairing...": [.en: "Layer 1: Checking Pairing File structure..."],
        "❌ Thiếu File Pairing hoặc cấu trúc file bị hỏng (Cần cắm máy tính tạo lại)!": [.en: "❌ Missing Pairing File or corrupted file structure (Regenerate via computer)!"],
        "Thiếu File Pairing hoặc cấu trúc file bị hỏng (Cần cắm máy tính tạo lại)!": [.en: "Missing Pairing File or corrupted file structure (Regenerate via computer)!"],
        "Thiếu File Pairing: Hãy cắm iPhone/iPad vào máy tính, dùng idevicepair (hoặc jitterbugpair) để tạo lại file ghép nối rồi nạp lại vào ứng dụng.": [.en: "Missing Pairing File: Connect your iPhone/iPad to a computer, use idevicepair (or jitterbugpair) to generate a new pairing file, and import it into the app."],
        "💊 Thiếu File Pairing: Hãy cắm iPhone/iPad vào máy tính, dùng idevicepair (hoặc jitterbugpair) để tạo lại file ghép nối rồi nạp lại vào ứng dụng.": [.en: "💊 Missing Pairing File: Connect your iPhone/iPad to a computer, use idevicepair (or jitterbugpair) to generate a new pairing file, and import it into the app."],
        "Không có Wi-Fi: Đang gọi Phím tắt TẮT 4G để kiểm tra đường truyền 127.0.0.1...": [.en: "No Wi-Fi: Running Turn Off Cellular shortcut to test 127.0.0.1 tunnel..."],
        "Tầng 2: Đang ping đường truyền ngầm lockdownd (Minimuxer)...": [.en: "Layer 2: Pinging lockdownd local tunnel (Minimuxer)..."],
        "✅ Ghép nối & Đường truyền ngầm: Hoạt động hoàn hảo!": [.en: "✅ Pairing & Local Tunnel: Working perfectly!"],
        "Ghép nối & Đường truyền ngầm: Hoạt động hoàn hảo!": [.en: "Pairing & Local Tunnel: Working perfectly!"],
        "❌ Lỗi File Pairing hoặc Thiết bị đã ghép nối trên iPhone có vấn đề hoặc Kẹt đường truyền ngầm của iOS!": [.en: "❌ Pairing File error, trusted device issue on iPhone, or stuck iOS local tunnel!"],
        "Lỗi File Pairing hoặc Thiết bị đã ghép nối trên iPhone có vấn đề hoặc Kẹt đường truyền ngầm của iOS!": [.en: "Pairing File error, trusted device issue on iPhone, or stuck iOS local tunnel!"],
        "Kẹt đường truyền ngầm / Lỗi ghép nối: Hãy Khởi động lại (Restart) iPhone/iPad rồi thử lại. Nếu vẫn báo lỗi này, hãy cắm máy tính để thiết lập lại Thiết bị đã ghép nối (Trust) và tạo lại Pairing File mới!": [.en: "Stuck Tunnel / Pairing Issue: Please restart your iPhone/iPad and try again. If the error persists, connect to a computer to re-trust the device and generate a new Pairing File!"],
        "💊 Kẹt đường truyền ngầm / Lỗi ghép nối: Hãy Khởi động lại (Restart) iPhone/iPad rồi thử lại. Nếu vẫn báo lỗi này, hãy cắm máy tính để thiết lập lại Thiết bị đã ghép nối (Trust) và tạo lại Pairing File mới!": [.en: "💊 Stuck Tunnel / Pairing Issue: Please restart your iPhone/iPad and try again. If the error persists, connect to a computer to re-trust the device and generate a new Pairing File!"],

        // --- Bước 3: Kiểm tra Máy chủ Anisette ---
        "Đang gọi Phím tắt BẬT LẠI 4G để kiểm tra Máy chủ Anisette...": [.en: "Running Turn On Cellular shortcut to test Anisette Server..."],
        "Đang kiểm tra gói dữ liệu bảo mật từ Máy chủ Anisette...": [.en: "Checking security headers from Anisette Server..."],
        "❌ Máy chủ Anisette đang lỗi dữ liệu (Không trả về định dạng JSON hợp lệ).": [.en: "❌ Anisette Server data error (Invalid JSON response)."],
        "Máy chủ Anisette đang lỗi dữ liệu (Không trả về định dạng JSON hợp lệ).": [.en: "Anisette Server data error (Invalid JSON response)."],
        "❌ Máy chủ Anisette đang lỗi dữ liệu (Dù máy chủ vẫn mở nhưng thiếu mã X-Apple-I-MD / X-Apple-I-MD-M, không thể dùng để Refresh). Vui lòng vào Cài đặt -> Máy chủ Anisette đổi máy chủ khác!": [.en: "❌ Anisette Server data error (Server is online but missing X-Apple-I-MD / X-Apple-I-MD-M headers required for Refresh). Please go to Settings -> Anisette Server to switch servers!"],
        "Máy chủ Anisette đang lỗi dữ liệu (Dù máy chủ vẫn mở nhưng thiếu mã X-Apple-I-MD / X-Apple-I-MD-M, không thể dùng để Refresh). Vui lòng vào Cài đặt -> Máy chủ Anisette đổi máy chủ khác!": [.en: "Anisette Server data error (Server is online but missing X-Apple-I-MD / X-Apple-I-MD-M headers required for Refresh). Please go to Settings -> Anisette Server to switch servers!"],
        "Lỗi Máy chủ Anisette: Máy chủ hiện tại không trả về đủ mã bảo mật (X-Apple-I-MD / machineID) để Làm mới App. Vui lòng vào tab Cài đặt -> Máy chủ Anisette để đổi sang máy chủ khác!": [.en: "Anisette Server Error: The current server did not return required security headers (X-Apple-I-MD / machineID) for App Refresh. Please go to Settings -> Anisette Server and choose another server!"],
        "💊 Lỗi Máy chủ Anisette: Máy chủ hiện tại không trả về đủ mã bảo mật (X-Apple-I-MD / machineID) để Làm mới App. Vui lòng vào tab Cài đặt -> Máy chủ Anisette để đổi sang máy chủ khác!": [.en: "💊 Anisette Server Error: The current server did not return required security headers (X-Apple-I-MD / machineID) for App Refresh. Please go to Settings -> Anisette Server and choose another server!"],

        // --- Bước 4 & 5: Kiểm tra Chứng chỉ gốc & Đồng bộ App ---
        "Đang kiểm tra Chứng chỉ phát triển và Tài khoản Apple ID...": [.en: "Checking Developer Certificate and Apple ID Account..."],
        "❌ Chứng chỉ lỗi hoặc chưa đăng nhập tài khoản Apple ID!": [.en: "❌ Certificate error or Apple ID account not signed in!"],
        "Chứng chỉ lỗi hoặc chưa đăng nhập tài khoản Apple ID!": [.en: "Certificate error or Apple ID account not signed in!"],
        "Lỗi Chứng chỉ gốc: Chưa có chứng chỉ hợp lệ hoặc bạn chưa đăng nhập Apple ID. Hãy vào tab Cài đặt -> Tài khoản để đăng nhập lại và làm mới ứng dụng.": [.en: "Root Certificate Error: No valid certificate found or you are not signed in to an Apple ID. Go to Settings -> Account to sign in again and refresh your apps."],
        "💊 Lỗi Chứng chỉ gốc: Chưa có chứng chỉ hợp lệ hoặc bạn chưa đăng nhập Apple ID. Hãy vào tab Cài đặt -> Tài khoản để đăng nhập lại và làm mới ứng dụng.": [.en: "💊 Root Certificate Error: No valid certificate found or you are not signed in to an Apple ID. Go to Settings -> Account to sign in again and refresh your apps."],
        "Đang quét và đối chiếu chứng chỉ của toàn bộ ứng dụng đã cài...": [.en: "Scanning and verifying certificates of all installed apps..."],
        "⚠️ Không thể đối chiếu do chưa có Chứng chỉ gốc ở Bước 4.": [.en: "⚠️ Cannot verify because no Root Certificate was found in Step 4."],
        "Không thể đối chiếu do chưa có Chứng chỉ gốc ở Bước 4.": [.en: "Cannot verify because no Root Certificate was found in Step 4."],

        // --- Bước 6: Kiểm tra Chuẩn Gộp ID Mở rộng ---
        "Đang kiểm tra cấu trúc ID và Phần mở rộng (App Extensions) của các ứng dụng...": [.en: "Checking App ID structure and App Extensions of installed apps..."],
        "✅ Hệ thống đang dùng chuẩn gộp 1 ID chính mới nhất (Tối ưu làm mới & Tiết kiệm App ID).": [.en: "✅ System is using the latest unified 1-Main-ID standard (Optimized refresh & App ID saving)."],
        "Hệ thống đang dùng chuẩn gộp 1 ID chính mới nhất (Tối ưu làm mới & Tiết kiệm App ID).": [.en: "System is using the latest unified 1-Main-ID standard (Optimized refresh & App ID saving)."],
        "✅ Chuẩn ID mới: Tất cả ứng dụng đều dùng 1 ID chính duy nhất (Giữ mở rộng ăn theo, làm mới siêu ổn định).": [.en: "✅ New ID Standard: All apps use a single Main ID (Extensions attached to main profile, ultra-stable refresh)."],
        "Chuẩn ID mới: Tất cả ứng dụng đều dùng 1 ID chính duy nhất (Giữ mở rộng ăn theo, làm mới siêu ổn định).": [.en: "New ID Standard: All apps use a single Main ID (Extensions attached to main profile, ultra-stable refresh)."],

        // =====================================================================
        // MARK: - UserCustomizationsView.swift (Tùy Chỉnh Người Dùng)
        // =====================================================================
        "Tùy Chỉnh Người Dùng": [.en: "User Customizations"],
        "Thiết lập chuyên sâu quy trình cài đặt, xác minh và làm mới ứng dụng": [.en: "Advanced configuration for app installation, verification, and refresh workflows"],

        // --- Section 1: Dữ liệu định danh Anisette ---
        "DỮ LIỆU ĐỊNH DANH ANISETTE": [.en: "ANISETTE IDENTITY DATA"],
        "Anisette trực tiếp trên thiết bị": [.en: "On-Device Anisette"],
        "Chạy trình giả lập định danh ngay trên máy thay vì dùng máy chủ từ xa": [.en: "Run identity provisioning directly on-device instead of using a remote server"],
        "Cấu hình máy khách Anisette": [.en: "Anisette Client Configuration"],
        "Xem và quản lý thông tin định danh thiết bị cùng dữ liệu cấp phép Anisette": [.en: "View and manage device identity info and Anisette provisioning data"],
        "Đặt lại dữ liệu adi.pb": [.en: "Reset adi.pb Data"],
        "Xoá dữ liệu cấp phép Anisette cục bộ khỏi Chuỗi khóa bảo mật": [.en: "Remove local Anisette provisioning data from Keychain"],

        // --- Section 2: Cài đặt chung ---
        "CÀI ĐẶT CHUNG": [.en: "GENERAL SETTINGS"],
        "Tùy chỉnh tệp cấu hình Info.plist": [.en: "Customize Info.plist"],
        "Tùy chỉnh Mã định danh ứng dụng (ID)": [.en: "Customize App Bundle ID"],
        "Tùy chỉnh Tiện ích mở rộng": [.en: "Customize App Extensions"],
        "Chế độ nhập tệp mặc định": [.en: "Default App Import Mode"],
        "Xác nhận trước khi cài đặt ứng dụng": [.en: "Confirm Before Installing Apps"],
        "Hiển thị hộp thoại xác nhận trước khi cài đặt hoặc nhập tệp ứng dụng": [.en: "Show a confirmation dialog before installing or importing app files"],
        "Xoá tùy chỉnh khi gỡ cài đặt": [.en: "Clear Customizations on Uninstall"],
        "Đặt lại hồ sơ cấp phép, chứng chỉ tùy chỉnh và dữ liệu phụ khi xoá ứng dụng": [.en: "Reset provisioning profiles, custom certificates, and auxiliary data when uninstalling apps"],
        "Tự động mở ứng dụng sau khi cài xong": [.en: "Auto-Launch App After Install"],
        "Tự động khởi chạy ứng dụng ngay sau khi quá trình cài đặt hoàn tất": [.en: "Automatically launch the app as soon as installation completes"],
        "Tự động sửa định danh Nhóm ứng dụng": [.en: "Auto-Fix App Group IDs"],
        "Bắt buộc đối với tài khoản nhà phát triển miễn phí": [.en: "Required for free developer accounts"],
        "Tự động sửa lỗi lệch chữ hoa/thường trong Nhóm ứng dụng": [.en: "Automatically fix case sensitivity mismatches in App Group IDs"],
        "Tùy chỉnh Biểu tượng ứng dụng": [.en: "Customize App Icon"],
        "Hỏi chọn biểu tượng thay thế trước khi cài đặt": [.en: "Prompt to choose an alternate icon before installation"],

        // --- Section 3: Xác minh ứng dụng ---
        "XÁC MINH ỨNG DỤNG": [.en: "APP VERIFICATION"],
        "Tắt tất cả bước xác minh": [.en: "Disable All Verifications"],
        "Kiểm tra Mã định danh gói (ID ứng dụng)": [.en: "Verify Bundle Identifier (App ID)"],
        "Kiểm tra phiên bản hệ điều hành iOS": [.en: "Verify iOS Version Compatibility"],
        "Kiểm tra phiên bản ứng dụng": [.en: "Verify App Version"],
        "Kiểm tra quyền truy cập ứng dụng": [.en: "Verify App Permissions"],

        // --- Section 4: Làm mới qua mạng di động (4G/5G) ---
        "LÀM MỚI QUA MẠNG DI ĐỘNG (4G/5G)": [.en: "CELLULAR REFRESH (4G/5G)"],
        "Làm mới qua mạng di động (4G/5G)": [.en: "Refresh Over Cellular (4G/5G)"],
        "Tự động bật/tắt dữ liệu di động qua ứng dụng Phím tắt trong quá trình gia hạn": [.en: "Automatically toggle cellular data via Shortcuts during app refresh"],
        "2 phím tắt cần thiết để làm mới ứng dụng qua 4G:": [.en: "2 shortcuts required for refreshing apps over Cellular:"],
        "Bật 4G": [.en: "Turn On Cellular"],
        "Tắt 4G": [.en: "Turn Off Cellular"],
        "Tên phím tắt Bật mạng di động": [.en: "Turn On Cellular Shortcut Name"],
        "Nhập tên chính xác của phím tắt Bật 4G trong ứng dụng Phím tắt (mặc định: TurnOnData)": [.en: "Enter the exact name of the Turn On Cellular shortcut in the Shortcuts app (default: TurnOnData)"],
        "Tên phím tắt Tắt mạng di động": [.en: "Turn Off Cellular Shortcut Name"],
        "Nhập tên chính xác của phím tắt Tắt 4G trong ứng dụng Phím tắt (mặc định: TurnOffData)": [.en: "Enter the exact name of the Turn Off Cellular shortcut in the Shortcuts app (default: TurnOffData)"],

        // --- Section 5: Nhân kết nối Minimuxer ---
        "NHÂN KẾT NỐI MINIMUXER": [.en: "MINIMUXER GATEWAY BACKEND"],
        "Cổ điển (Legacy)": [.en: "Legacy"],
        "Hiện đại (Modern)": [.en: "Modern"],
        "Tiêu chuẩn": [.en: "Standard"],
        "Nguyên bản (Native)": [.en: "Native"],
        "Nhân Rust": [.en: "Rust Backend"],
        "Nhân C": [.en: "C Backend"],
        "Nhân Swift": [.en: "Swift Backend"],
        "Giao thức idevice": [.en: "idevice Protocol"],
        "Giao thức usbmuxd": [.en: "usbmuxd Protocol"],

        // --- Các tùy chọn Menu (localizedOptionTitle) ---
        "Hỏi người dùng": [.en: "Prompt User"],
        "Dùng hồ sơ chính": [.en: "Use Main Profile"],
        "Luôn hỏi": [.en: "Always Ask"],
        "Giữ nguyên": [.en: "Keep"],
        "Giữ tất cả": [.en: "Keep All"],
        "Giữ tiện ích": [.en: "Keep Extensions"],
        "Xoá bỏ": [.en: "Remove"],
        "Xoá tất cả": [.en: "Clear All"],
        "Xoá tiện ích": [.en: "Remove Extensions"],
        "Đăng ký hồ sơ mới": [.en: "Register New"],
        "Tạo hồ sơ riêng": [.en: "Create Separate Profiles"],
        "Tự động": [.en: "Automatic"],
        "Không dùng": [.en: "None"],
        "Tắt": [.en: "Off"],
        "Đã tắt": [.en: "Disabled"],
        "Đã bật": [.en: "Enabled"],
        "Tệp (Files)": [.en: "Files"],
        "Tệp tin": [.en: "File"],
        "Ứng dụng Tệp": [.en: "Files App"],
        "Liên kết URL": [.en: "URL"],
        "Liên kết mạng": [.en: "Web URL"],
        "Liên kết": [.en: "Link"],

        // --- Hộp thoại Cảnh báo, Xác nhận & Toast ---
        "Cần Khởi Động Lại": [.en: "Restart Required"],
        "Khởi động lại ngay": [.en: "Restart Now"],
        "Việc thay đổi cấu hình Anisette sẽ làm mất hiệu lực dữ liệu Anisette hiện tại và tài khoản của bạn sẽ được đăng xuất.\n\nThao tác này yêu cầu khởi động lại ứng dụng, bạn có muốn tiếp tục không?": [.en: "Changing the Anisette configuration will invalidate your current Anisette data and sign out your account.\n\nThis action requires restarting the app. Do you want to continue?"],
        "Thay đổi nhân kết nối Minimuxer yêu cầu khởi động lại SideStore. Nếu nhấn Huỷ, thay đổi sẽ không được lưu.": [.en: "Changing the Minimuxer backend requires restarting SideStore. If you tap Cancel, the change will not be saved."],
        "Thao tác này sẽ đăng xuất ID Apple của bạn khỏi SideStore và xoá dữ liệu adi.pb đã cấp phép khỏi Chuỗi khóa bảo mật. Chứng chỉ ký hiện tại của bạn vẫn sẽ được giữ nguyên.": [.en: "This will sign out your Apple ID from SideStore and remove provisioned adi.pb data from Keychain. Your current signing certificate will be preserved."],
        "Đặt lại & Đăng xuất": [.en: "Reset & Sign Out"],
        "Đã đăng xuất ID Apple. Bây giờ bạn có thể đăng nhập lại với dữ liệu cấp phép mới.": [.en: "Signed out of Apple ID. You can now sign in again with new provisioning data."],
        "Đã đăng xuất ID Apple. Đã đặt lại adi.pb và cấu hình tiêu đề về mặc định.": [.en: "Signed out of Apple ID. Reset adi.pb and restored header configuration to default."],
        "Đã xoá dữ liệu adi.pb!": [.en: "Cleared adi.pb data!"],

        // =====================================================================
        // MARK: - RefreshAttemptsView (Lịch Sử Làm Mới)
        // =====================================================================
        "Lịch Sử Làm Mới": [.en: "Refresh History"],
        "Theo dõi chi tiết các lần tự động gia hạn & làm mới ứng dụng": [.en: "Track detailed auto-renewal & app refresh history"],
        "✓ Chưa Có Lịch Sử Làm Mới": [.en: "✓ No Refresh History Yet"],
        "Lịch sử làm mới hiện đang trống.\nKhi bạn sử dụng SideStore, hệ thống sẽ tự động ghi lại chi tiết các lần gia hạn ứng dụng tại đây.": [.en: "Refresh history is currently empty.\nAs you use SideStore, the system will automatically record app renewal details here."],
        "Xoá toàn bộ lịch sử?": [.en: "Clear All History?"],
        "Đã xoá toàn bộ lịch sử làm mới": [.en: "Cleared all refresh history"],
        "  ✓ Thành công  ": [.en: "  ✓ Success  "],
        "✓ Thành công": [.en: "✓ Success"],
        "Tất cả ứng dụng đã được gia hạn thành công.": [.en: "All apps were refreshed successfully."],
        "  ✕ Thất bại  ": [.en: "  ✕ Failed  "],
        "✕ Thất bại": [.en: "✕ Failed"],
        "Đã xảy ra lỗi không xác định trong quá trình làm mới.": [.en: "An unknown error occurred during the refresh process."],

        // =====================================================================
        // MARK: - SideJITServerConfigView.swift (Cấu hình SideJITServer)
        // =====================================================================
        "Đang dò tìm Bonjour…": [.en: "Discovering Bonjour…"],
        "Đang kiểm tra kết nối…": [.en: "Checking connection…"],
        "Không thể kết nối": [.en: "Unable to Connect"],
        "SideJITServer": [.en: "SideJITServer"],
        "Kích hoạt biên dịch JIT tốc độ cao cho ứng dụng trên iOS 17+": [.en: "Enable high-speed JIT compilation for apps on iOS 17+"],
        "KÍCH HOẠT DỊCH VỤ": [.en: "SERVICE ACTIVATION"],
        "Bật máy chủ SideJITServer": [.en: "Enable SideJITServer"],
        "Bắt buộc để kích hoạt JIT trên iOS 17 trở lên": [.en: "Required to enable JIT on iOS 17 and later"],
        "TRẠNG THÁI KẾT NỐI": [.en: "CONNECTION STATUS"],
        "Trạng thái": [.en: "Status"],
        "Địa chỉ phân giải": [.en: "Resolved Address"],
        "Đang phân giải…": [.en: "Resolving…"],
        "Sao chép địa chỉ": [.en: "Copy Address"],
        "Chế độ phân giải": [.en: "Resolution Mode"],
        "Tự động (Bonjour mDNS)": [.en: "Automatic (Bonjour mDNS)"],
        "Thủ công (Tùy chỉnh)": [.en: "Manual (Custom)"],
        "ĐỊA CHỈ MÁY CHỦ": [.en: "SERVER ADDRESS"],
        "Để trống ô này nếu bạn muốn tự động tìm kiếm máy chủ SideJITServer trong mạng nội bộ thông qua giao thức Bonjour.": [.en: "Leave this field blank to automatically discover SideJITServer on your local network via Bonjour."],
        "CHẨN ĐÁN & CÔNG CỤ": [.en: "DIAGNOSTICS & TOOLS"],
        "CHẨN ĐOÁN & CÔNG CỤ": [.en: "DIAGNOSTICS & TOOLS"],
        "Kiểm tra kết nối (Ping)": [.en: "Test Connection (Ping)"],
        "Làm mới bộ nhớ đệm thiết bị (/re/)": [.en: "Refresh Device Cache (/re/)"],
        "Kiểm tra thông tin phiên bản (/ver/)": [.en: "Check Version Info (/ver/)"],
        "PHẢN HỒI MỚI NHẤT TỪ MÁY CHỦ": [.en: "LATEST SERVER RESPONSE"],
        "LỖI": [.en: "ERROR"],
        "Sao chép phản hồi": [.en: "Copy Response"],
        "Đã sao chép vào bộ nhớ tạm!": [.en: "Copied to clipboard!"],
        "URL không hợp lệ": [.en: "Invalid URL"],
        "<dữ liệu nhị phân>": [.en: "<binary data>"],
        "THÔNG TIN GIỚI THIỆU": [.en: "ABOUT"],
        "Cơ chế hoạt động của SideJITServer": [.en: "How SideJITServer Works"],
        "SideJITServer giúp gắn dịch vụ debugserver của Apple từ máy tính vào các ứng dụng đang chạy trên iOS 17+ thông qua mạng Wi-Fi nội bộ hoặc cáp USB.": [.en: "SideJITServer attaches Apple's debugserver from your computer to running apps on iOS 17+ over local Wi-Fi or USB."],
        "Khi SideStore yêu cầu bật JIT, SideJITServer sẽ gửi tín hiệu gỡ lỗi và kích hoạt thực thi Just-In-Time (JIT) ngay lập tức.": [.en: "When SideStore requests JIT, SideJITServer sends a debug signal and enables Just-In-Time (JIT) execution immediately."],

        // =====================================================================
        // MARK: - SourcesViewController.swift (Tin tức, Hướng dẫn & Sửa lỗi)
        // =====================================================================
        "Chạm để phát video hướng dẫn": [.en: "Tap to play video guide"],
        "HƯỚNG DẪN VIDEO": [.en: "VIDEO GUIDE"],
        "Xem video hướng dẫn chi tiết bên dưới để thực hiện từng bước trực quan và chính xác nhất.": [.en: "Watch the detailed video guide below to follow each step visually and accurately."],
        "Tin tức & Sửa lỗi": [.en: "News & Troubleshooting"],
        "Cẩm nang khắc phục sự cố do cộng đồng mạng chia sẻ": [.en: "Community-shared troubleshooting handbook & guides"],
        "TỔNG HỢP CÁC DANH MỤC": [.en: "ALL CATEGORIES"],
        "  Mới nhất ▲  ": [.en: "  Newest ▲  "],
        "Mới nhất ▲": [.en: "Newest ▲"],
        "• Nhấn để xem chi tiết hướng dẫn đầy đủ và hình ảnh minh họa...": [.en: "• Tap to view full step-by-step instructions and illustrations..."],
        "  ★ MỚI NHẤT  ": [.en: "  ★ NEWEST  "],
        "★ MỚI NHẤT": [.en: "★ NEWEST"],
        "  • Chi tiết  ": [.en: "  • Details  "],
        "• Chi tiết": [.en: "• Details"],
        "Không thể tải hình ảnh minh họa": [.en: "Unable to load illustration image"],
        "  Thử tải lại ảnh  ": [.en: "  Retry Loading Image  "],
        "Thử tải lại ảnh": [.en: "Retry Loading Image"],
        "Chờ tải xong bạn chọn Lưu Vào Tệp để lưu file": [.en: "Wait for download to finish, then select Save to Files to save"],
        "Lưu Vào Tệp": [.en: "Save to Files"],
        "Nhấn Vào Đây Để Tải Về": [.en: "Tap Here to Download"],
        "Đang Tải Về": [.en: "Downloading..."],
        "Mọi cách khắc phục không đảm bảo thành công 100%, bạn cần kiên nhẫn và thực hiện lại nhiều lần.": [.en: "Troubleshooting methods are not 100% guaranteed; please be patient and try multiple times if needed."],
        "HƯỚNG DẪN & KHẮC PHỤC SỰ CỐ": [.en: "TROUBLESHOOTING & GUIDE"],
        "Nội dung hướng dẫn đang được cập nhật.": [.en: "Guide content is currently being updated."],
        "Dữ liệu hướng dẫn được đồng bộ trực tiếp từ hệ thống máy chủ\nKéo xuống để cập nhật các hướng dẫn mới nhất": [.en: "Guide data is synced directly from the server\nPull down to refresh the latest guides"],
        "  Tải Lại Hướng Dẫn  ": [.en: "  Reload Guides  "],
        "Tải Lại Hướng Dẫn": [.en: "Reload Guides"],
        "Đang tải danh sách hướng dẫn...": [.en: "Loading guides list..."],
        "Vui lòng chờ trong giây lát khi hệ thống đồng bộ nội dung mới nhất.": [.en: "Please wait a moment while the system syncs the latest content."],
        "Đường dẫn cấu hình hướng dẫn không hợp lệ.": [.en: "Invalid guide configuration URL."],
        "Hiện chưa có bài viết hướng dẫn nào trong tệp cấu hình.": [.en: "There are currently no guide articles in the configuration file."],
        "Không thể kết nối tới máy chủ GitHub. Vui lòng kiểm tra kết nối mạng và thử lại.": [.en: "Unable to connect to GitHub server. Please check your network connection and try again."],
        "Chưa tải được dữ liệu": [.en: "Failed to Load Data"],

        // =====================================================================
        // MARK: - NewsViewController (Tổng quan & Tính năng 4G)
        // =====================================================================
        "Tổng quan & Tính năng": [.en: "Overview & Features"],
        "Tự động làm mới ứng dụng qua 4G/5G & Hướng dẫn Phím tắt": [.en: "Auto-refresh apps over 4G/5G & Shortcuts Guide"],
        "PHÍM TẮT & LÀM MỚI 4G": [.en: "SHORTCUTS & 4G REFRESH"],
        "Bật 'Cellular Refresh' và thêm các phím tắt để tự động gia hạn ứng dụng trực tiếp qua mạng 4G/5G.": [.en: "Enable 'Cellular Refresh' and add shortcuts to automatically refresh apps directly over 4G/5G."],
        "Cellular Refresh (Refresh Qua 4G)": [.en: "Cellular Refresh (Refresh over 4G)"],
        "Đã bật mặc định": [.en: "Enabled by default"],
        "Chưa bật": [.en: "Disabled"],
        "Phím tắt Tắt 4G": [.en: "Turn Off 4G Shortcut"],
        "Phím tắt Bật 4G": [.en: "Turn On 4G Shortcut"],
        "Tự động làm mới App (6:00 sáng)": [.en: "Auto Refresh Apps (6:00 AM)"],
        "Tự động làm mới App (15:00 chiều)": [.en: "Auto Refresh Apps (3:00 PM)"],
        "HƯỚNG DẪN TỰ ĐỘNG HÓA": [.en: "AUTOMATION GUIDE"],
        "BƯỚC 1": [.en: "STEP 1"],
        "Mở Phím Tắt mục Auto Refresh 4G (Auto Refresh 4G 2) và nhấn vào dấu xổ xuống:": [.en: "Open the Shortcuts app, find Auto Refresh 4G (Auto Refresh 4G 2), and tap the dropdown arrow:"],
        "BƯỚC 2": [.en: "STEP 2"],
        "Bật nút Tự động hóa:": [.en: "Turn on the Automation toggle:"],
        "Đang tải ảnh...": [.en: "Loading image..."],
        "Không tải được ảnh. Vui lòng kiểm tra mạng.": [.en: "Failed to load image. Please check your network connection."],
        "HƯỚNG DẪN VIDEO PHÍM TẮT": [.en: "SHORTCUT VIDEO GUIDE"],
        "Nếu phím tắt tải về không tương thích với phiên bản iOS trên máy của bạn, bạn có thể xem video bên dưới để tự tạo phím tắt.": [.en: "If the downloaded shortcut is incompatible with your iOS version, watch the video below to create it yourself."],

        // =====================================================================
        // MARK: - PipelineHandler.swift (Chọn App ID, Tiện ích & Cài đặt)
        // =====================================================================
        "Chọn Định Danh (App ID)": [.en: "Select App ID"],
        "Tự động gộp mọi tiện ích mở rộng vào 1 ID chính duy nhất": [.en: "Automatically merge all app extensions into a single main App ID"],
        "Dùng ID gốc của IPA": [.en: "Use Original IPA Bundle ID"],
        "Dùng lại ID cũ": [.en: "Reuse Existing App ID"],
        "Hiện không có ID cũ nào rảnh rỗi ngoài các ứng dụng đang hoạt động.": [.en: "No unused App IDs are currently available outside of active apps."],
        "0 ID": [.en: "0 ID"],
        "Cài đè lên App": [.en: "Overwrite Existing App"],
        "Chưa có ứng dụng nào trên máy có thể cài đè.": [.en: "No installed apps available to overwrite."],
        "Cài đè": [.en: "Overwrite"],
        "Tự nhập Bundle ID tùy chỉnh khác": [.en: "Enter Custom Bundle ID"],
        "com.example.app": [.en: "com.example.app"],
        "Bắt đầu Cài Đặt": [.en: "Start Installation"],
        "Hủy cài đặt": [.en: "Cancel Installation"],
        "Tiện Ích Mở Rộng (Extensions)": [.en: "App Extensions"],
        "Chọn phương thức xử lý App ID cho các tiện ích đi kèm": [.en: "Choose how to handle App IDs for bundled app extensions"],
        "Giữ tất cả 1 cách thông minh": [.en: "Smart Keep All"],
        "Giữ nguyên tất cả tiện ích chỉ dùng 1 App ID": [.en: "Keep all extensions using only 1 main App ID"],
        "Giữ tất cả và tạo App ID riêng": [.en: "Keep All with Separate App IDs"],
        "Đăng ký từng App ID riêng cho mỗi tiện ích (Tốn nhiều ID)": [.en: "Register a separate App ID for each extension (Uses more IDs)"],
        "Tùy chọn từng tiện ích...": [.en: "Choose Extensions Manually..."],
        "Chọn các tiện ích muốn giữ hoặc gỡ bỏ": [.en: "Select which extensions to keep or remove"],
        "Gỡ bỏ tất cả tiện ích": [.en: "Remove All Extensions"],
        "Chỉ cài ứng dụng chính, chỉ dùng 1 App ID": [.en: "Install main app only, using 1 App ID"],
        "Không Khớp Bundle ID": [.en: "Bundle ID Mismatch"],
        "PipelineHandler: Không thể kiểm tra quyền vì màn hình hiển thị không khả dụng": [.en: "PipelineHandler: Cannot review permissions because presenter is unavailable"],
        "Không thể mở danh sách tiện ích mở rộng.": [.en: "Could not open the app extensions list."],
        "Phiên Bản iOS Không Hỗ Trợ": [.en: "Unsupported iOS Version"],
        "Bạn có muốn tải xuống phiên bản cuối cùng tương thích với thiết bị này không?": [.en: "Would you like to download the last compatible version for this device?"],
        "Hoàn Tất Làm Mới": [.en: "Finish Refreshing"],
        "Để hoàn tất quá trình làm mới, SideStore cần được chuyển xuống chạy nền. Bạn có thể tự thoát ra Màn hình chính hoặc bấm \"Tiếp tục\" bên dưới, sau đó mở lại SideStore.": [.en: "To complete the refresh process, SideStore needs to enter the background. You can swipe to the Home Screen yourself or tap \"Continue\" below, then reopen SideStore."],
        "Mã định danh nhóm nhà phát triển (Team ID) đang trống.": [.en: "Developer Team ID is empty."],
        "Sai Lệch App Group": [.en: "App Group Mismatch"],
        "Sửa & Tiếp tục": [.en: "Fix & Continue"],
        "Giữ nguyên gốc": [.en: "Keep Original"],
        "Tùy Chỉnh Biểu Tượng": [.en: "Customize App Icon"],
        "Chọn từ Thư viện ảnh": [.en: "Choose from Photos"],
        "Tải lên Biểu tượng Tùy chỉnh": [.en: "Upload Custom Icon"],
        "Giữ biểu tượng gốc": [.en: "Keep Original Icon"],
        "Chọn Hồ Sơ Cấu Hình": [.en: "Select Provisioning Profile"],
        "Mặc định (Hồ sơ nhóm tự động)": [.en: "Default (Automatic Team Profile)"],
        "✓ Sẵn sàng": [.en: "✓ Ready"],
        "Thiếu khóa": [.en: "Missing Key"],

        // =====================================================================
        // MARK: - InstalledAppsViewController (Tab Ứng dụng)
        // =====================================================================
        "Quản lý, cài đặt tệp .ipa & gia hạn ứng dụng dễ dàng": [.en: "Easily manage, install .ipa files & refresh your apps"],
        " IPA": [.en: " IPA"],
        "Chuyển qua LiveContainer": [.en: "Switch to LiveContainer"],
        "  Bác Sĩ Hệ Thống • Khám lỗi VPN, Pairing & Chứng chỉ  ": [.en: "  System Doctor • Diagnose VPN, Pairing & Certificates  "],
        "Không tìm thấy LiveContainer": [.en: "LiveContainer Not Found"],
        "Bản cài đặt này chưa được gộp hoặc chưa cài đặt LiveContainer.": [.en: "This installation is not merged with LiveContainer or LiveContainer is not installed."],
        "Hết hạn sau": [.en: "Expires in"],
        "Đã thu hồi": [.en: "Revoked"],
        "ĐÃ THU HỒI": [.en: "REVOKED"],
        "Xem danh sách App ID": [.en: "View App IDs"],
        "ĐÃ CÀI ĐẶT": [.en: "INSTALLED"],
        "ĐANG HOẠT ĐỘNG": [.en: "ACTIVE"],
        "KHÔNG HOẠT ĐỘNG": [.en: "INACTIVE"],
        "  🩺 Bác Sĩ  ": [.en: "  🩺 Doctor  "],
        "🩺 Bác Sĩ": [.en: "🩺 Doctor"],
        "Đang làm mới": [.en: "Refreshing"],
        "Không có mô tả chi tiết cho bản cập nhật này.": [.en: "No detailed description available for this update."],
        "Không thể làm mới 1 ứng dụng.": [.en: "Failed to refresh 1 app."],
        "Không thể kiểm tra cập nhật": [.en: "Could Not Check for Updates"],
        "Cài đặt tệp IPA": [.en: "Install IPA File"],
        "Xuất bản sao lưu ứng dụng": [.en: "Export App Backup"],
        "Tải lên biểu tượng ứng dụng tùy chỉnh": [.en: "Upload Custom App Icon"],
        "Ứng dụng không hoạt động là gì?": [.en: "What Are Inactive Apps?"],
        "Tài khoản ID Apple miễn phí chỉ được phép kích hoạt tối đa 3 ứng dụng và tiện ích mở rộng (App Extensions) cùng lúc. Các ứng dụng không hoạt động sẽ không tính vào giới hạn này, nhưng bạn cần kích hoạt lại chúng khi muốn mở.": [.en: "Free Apple Developer accounts are limited to 3 active apps and app extensions at a time. Inactive apps don't count towards this limit, but you must reactivate them before opening."],
        "Tài khoản ID Apple miễn phí chỉ được phép kích hoạt tối đa 3 ứng dụng cùng lúc. Các ứng dụng không hoạt động sẽ được tự động sao lưu dữ liệu và tạm gỡ khỏi màn hình chính để nhường chỗ, và sẽ được cài đặt lại nguyên vẹn dữ liệu khi bạn kích hoạt lại.": [.en: "Free Apple Developer accounts are limited to 3 active apps at a time. Inactive apps have their data automatically backed up and are temporarily removed from the Home Screen to free up slots, and will be restored with all data intact when reactivated."],
        "Nếu bạn đang bật tính năng mở khóa giới hạn 3 ứng dụng (MacDirtyCow / SparseRestore), bạn có thể kích hoạt tối đa lên đến 10 ứng dụng và tiện ích mở rộng.": [.en: "If you have the 3-app limit bypass enabled (MacDirtyCow / SparseRestore), you can activate up to 10 apps and app extensions simultaneously."],
        "Tài khoản ID Apple miễn phí chỉ được phép kích hoạt tối đa 3 ứng dụng cùng lúc. Các ứng dụng không hoạt động sẽ được tự động sao lưu dữ liệu và tạm gỡ khỏi màn hình chính để nhường chỗ, và sẽ được cài đặt lại nguyên vẹn dữ liệu khi bạn kích hoạt lại.\n\nNếu bạn đang bật tính năng mở khóa giới hạn 3 ứng dụng (MacDirtyCow / SparseRestore), bạn có thể kích hoạt tối đa lên đến 10 ứng dụng và tiện ích mở rộng.": [.en: "Free Apple Developer accounts are limited to 3 active apps at a time. Inactive apps have their data automatically backed up and are temporarily removed from the Home Screen to free up slots, and will be restored with all data intact when reactivated.\n\nIf you have the 3-app limit bypass enabled (MacDirtyCow / SparseRestore), you can activate up to 10 apps and app extensions simultaneously."],
        "Không thể kích hoạt quá 3 ứng dụng": [.en: "Cannot Activate More Than 3 Apps"],
        "Tài khoản ID Apple miễn phí bị giới hạn tối đa 3 ứng dụng và tiện ích mở rộng hoạt động cùng lúc. Vui lòng chọn một ứng dụng bên dưới để tạm ngưng kích hoạt.": [.en: "Free Apple Developer accounts are limited to 3 active apps and app extensions at a time. Please choose an app below to deactivate."],
        "Vượt quá giới hạn 3 ứng dụng & tiện ích": [.en: "3-App & Extension Limit Exceeded"],
        "Tài khoản ID Apple miễn phí bị giới hạn tối đa 3 ứng dụng hoạt động cùng lúc. Vui lòng chọn một ứng dụng bên dưới để tạm ngưng kích hoạt.": [.en: "Free Apple Developer accounts are limited to 3 active apps at a time. Please choose an app below to deactivate."],
        "Có 1 bản cập nhật không tương thích": [.en: "1 Incompatible Update Available"],
        "Xóa hoàn toàn": [.en: "Delete Completely"],
        "Gỡ khỏi danh sách": [.en: "Remove from List"],
        "Gỡ bỏ": [.en: "Remove"],
        "Bạn cũng cần xóa biểu tượng ứng dụng trên Màn hình chính để gỡ cài đặt hoàn toàn.": [.en: "You must also delete the app icon from the Home Screen to completely uninstall it."],
        "Thao tác này cũng sẽ xóa toàn bộ dữ liệu sao lưu của ứng dụng này.": [.en: "This will also delete all backed-up data for this app."],
        "Bắt đầu sao lưu?": [.en: "Start Backup?"],
        "Thao tác này sẽ ghi đè lên bản sao lưu trước đó. Vui lòng giữ SideStore luôn mở cho đến khi quá trình sao lưu hoàn tất.": [.en: "This will overwrite the previous backup. Please keep SideStore open until the backup process is complete."],
        "Sử dụng tùy chọn 'Khôi phục bản sao lưu' để nạp dữ liệu vừa nhập vào ứng dụng.": [.en: "Use the 'Restore Backup' option to load the imported data into the app."],
        "Bạn có chắc chắn muốn khôi phục bản sao lưu này không?": [.en: "Are you sure you want to restore this backup?"],
        "Bạn có chắc chắn muốn xóa bản sao lưu của ứng dụng này không? Hành động này không thể hoàn tác.": [.en: "Are you sure you want to delete this app's backup? This action cannot be undone."],
        "Xóa bản sao lưu": [.en: "Delete Backup"],
        "Mở ứng dụng": [.en: "Open App"],
        "Làm mới (Gia hạn)": [.en: "Refresh"],
        "Ký lại chứng chỉ": [.en: "Re-sign"],
        "Từ bộ nhớ đệm (Cache)": [.en: "From Cache"],
        "Tải lại từ Nguồn": [.en: "Download from Source"],
        "Cài đặt lại": [.en: "Reinstall"],
        "Bật tăng tốc JIT": [.en: "Enable JIT"],
        "Tạo bản sao lưu": [.en: "Back Up"],
        "Xuất thư mục gốc (Raw)": [.en: "Export Raw Directory"],
        "Xuất tệp nén (ZIP)": [.en: "Export ZIP Archive"],
        "Xuất bản sao lưu": [.en: "Export Backup"],
        "Nhập thư mục gốc (Raw)": [.en: "Import Raw Directory"],
        "Nhập tệp nén (ZIP)": [.en: "Import ZIP Archive"],
        "Nhập bản sao lưu": [.en: "Import Backup"],
        "Khôi phục bản sao lưu liền trước": [.en: "Restore Previous Backup"],
        "Khôi phục biểu tượng gốc": [.en: "Restore Original Icon"],
        "Thông tin chi tiết": [.en: "App Info"],
        "Đổi biểu tượng (Icon)": [.en: "Change Icon"],
        "Sao lưu & Khôi phục": [.en: "Backup & Restore"],
        "Đổi hồ sơ cấu hình (Profile)": [.en: "Change Provisioning Profile"],
        "Đặt lại hồ sơ mặc định": [.en: "Reset to Default Profile"],
        "Hồ sơ cấu hình (Profile)": [.en: "Provisioning Profile"],

        // =====================================================================
        // MARK: - BrowseViewController (Kho App Game)
        // =====================================================================
        "File IPA Đã Tải": [.en: "Downloaded IPAs"],
        "Quản Lý Nguồn App": [.en: "Manage App Sources"],
        "📥 Đã tải": [.en: "📥 Downloads"],
        "➕ Nguồn": [.en: "➕ Sources"],
        "🌐 Tất cả nguồn • Chạm để lọc nguồn": [.en: "🌐 All Sources • Tap to Filter"],
        "Tìm tên App, Game, tác giả, Bundle ID...": [.en: "Search apps, games, developers, Bundle ID..."],
        "DANH SÁCH APP & GAME": [.en: "APPS & GAMES LIST"],
        "🗂️ Chọn nguồn": [.en: "🗂️ Select Source"],
        "✍️ KÝ APP": [.en: "✍️ SIGN APP"],
        "⬇️ TẢI VỀ": [.en: "⬇️ DOWNLOAD"],
        "✍️ KÝ APP NGAY": [.en: "✍️ SIGN APP NOW"],
        "⬇️ TẢI VỀ IPA": [.en: "⬇️ DOWNLOAD IPA"],
        "Chưa có file IPA nào được tải về.\nHãy bấm “⬇️ TẢI VỀ” ở ngoài để lưu IPA vào đây!": [.en: "No IPA files downloaded yet.\nTap “⬇️ DOWNLOAD” on any app to save its IPA here!"],
        "Xóa hết": [.en: "Clear All"],
        "Xóa tất cả file IPA?": [.en: "Delete All IPA Files?"],
        "Toàn bộ các file .ipa đã tải trong bộ nhớ sẽ bị xóa để giải phóng dung lượng.": [.en: "All downloaded .ipa files in local storage will be permanently deleted to free up space."],
        "Xóa tất cả": [.en: "Delete All"],
        "📤 Chia sẻ / Lưu vào Tệp (Files)": [.en: "📤 Share / Save to Files"],
        "🗑️ Xóa file IPA này": [.en: "🗑️ Delete This IPA File"],
        "Nguồn Mới": [.en: "New Source"],
        "CHẠM ĐỂ XEM RIÊNG • BẬT CÔNG TẮC ĐỂ GỘP CHUNG": [.en: "TAP TO VIEW ONLY • TOGGLE SWITCH TO MERGE IN ALL"],
        "➕ Thêm Nguồn JSON Mới": [.en: "➕ Add New JSON Source"],
        "Nhập hoặc dán đường dẫn nguồn .json bạn muốn thêm:": [.en: "Enter or paste the .json source URL you want to add:"],
        "⏳ Đang kiểm tra nguồn...": [.en: "⏳ Verifying source..."],
        "✅ Đã thêm nguồn thành công!": [.en: "✅ Source Added Successfully!"],
        "Xem ngay": [.en: "View Now"],
        "Không thể thêm nguồn": [.en: "Unable to Add Source"],
        "Địa chỉ URL không hợp lệ. Hãy nhập link bắt đầu bằng https://": [.en: "Invalid URL address. Please enter a link starting with https://"],
        "Không tìm thấy ứng dụng hợp lệ trong đường dẫn JSON này.": [.en: "No valid apps found in this JSON URL."],
        "🗂️ Chế Độ Hiển Thị Nguồn App": [.en: "🗂️ Source Display Mode"],
        "Chọn xem gộp tất cả các nguồn hoặc lọc riêng từng kho ứng dụng:": [.en: "Choose to merge all enabled sources or filter by a specific repository:"],
        "🌐 Tất cả nguồn đang bật (Gộp chung)": [.en: "🌐 All Enabled Sources (Merged)"],
        "➕ Quản lý / Thêm nguồn JSON mới...": [.en: "➕ Manage / Add New JSON Source..."],
        "Lỗi tải file IPA": [.en: "Failed to Download IPA"],
        "Bạn có muốn hủy tải file IPA này không?": [.en: "Do you want to cancel downloading this IPA file?"],
        "Tiếp tục tải": [.en: "Continue Download"],
        "Hủy tải": [.en: "Cancel Download"],
        "Không tìm thấy file IPA": [.en: "IPA File Not Found"],
        "File IPA đã bị xóa. Vui lòng tải lại.": [.en: "The IPA file has been removed. Please download it again."],
        "Kho App & Game (dvntm0)": [.en: "Apps & Games Repo (dvntm0)"],
        "Kho Giả Lập & Công Cụ (SideStore)": [.en: "Emulators & Tools Repo (SideStore)"],
        "Kho App Tổng Hợp (WuXu++)": [.en: "All-in-One App Repo (WuXu++)"],
        "Kho IPA AppTesters": [.en: "AppTesters IPA Repo"],
        "Kho App & Game Lớn (CyPwn IPA)": [.en: "Large Apps & Games Repo (CyPwn IPA)"],
        "Kho TrollStore IPAs (SwaggyP36000)": [.en: "TrollStore IPAs Repo (SwaggyP36000)"],
        "Kho Ứng Dụng Feather Repo": [.en: "Feather App Repository"],
        "Kho TrollStore IPAs (Neoncat-OG)": [.en: "TrollStore IPAs Repo (Neoncat-OG)"],
        "Kho App FastSign Lite": [.en: "FastSign Lite App Repo"],
        "Kho App & Game (AltStoreRus)": [.en: "Apps & Games Repo (AltStoreRus)"],
        "Kho IPA DriftyWinds": [.en: "DriftyWinds IPA Repo"],
        "Kho Game & Tweaked (Quantum++)": [.en: "Games & Tweaked Apps (Quantum++)"],
        "Kho Ứng Dụng Mở Rộng (WuXu Complete)": [.en: "Extended Apps Repo (WuXu Complete)"],
        "Kho App Tweaked & Mod (Burrito)": [.en: "Tweaked & Modded Apps (Burrito)"],
        "Giả lập GBA, NDS, N64, SNES, NES trên iOS": [.en: "GBA, NDS, N64, SNES, NES emulator for iOS"],
        "Trình giả lập hệ máy Nintendo đa năng (GBA, GBC, NES, SNES, N64, NDS) hỗ trợ tay cầm và Cheat Codes.": [.en: "All-in-one Nintendo console emulator (GBA, GBC, NES, SNES, N64, NDS) with controller and cheat code support."],
        "Giả lập PlayStation Portable (PSP) mượt mà": [.en: "Smooth PlayStation Portable (PSP) emulator"],
        "Chơi mọi tựa game PSP tốc độ cao với độ phân giải Full HD/4K ngay trên iPhone & iPad.": [.en: "Play PSP games at high speed with Full HD/4K resolution right on your iPhone & iPad."],
        "Máy ảo chạy Windows & Linux không cần JIT": [.en: "Run Windows & Linux virtual machines without JIT"],
        "Giả lập hệ điều hành máy tính (Windows XP/7/10, Linux) trực tiếp trên iOS thông qua kiến trúc QEMU.": [.en: "Emulate desktop operating systems (Windows XP/7/10, Linux) directly on iOS powered by QEMU."],
        "Quản lý kho Repo & xử lý gói IPA tốc độ cao": [.en: "High-speed repo manager & IPA package tool"],
        "Công cụ quản lý gói IPA, chỉnh sửa thông tin Bundle ID và kho nguồn AltStore/ESign chuyên nghiệp.": [.en: "Professional IPA package manager, Bundle ID editor, and AltStore/ESign repository tool."],
        "Tải ảnh, Reels, Story chất lượng gốc & ẩn đã xem": [.en: "Download original quality photos, Reels, Stories & hide seen status"],
        "Bản mở rộng hỗ trợ tải video Reels, Story, ảnh chất lượng cao và xem tin nhắn ẩn danh.": [.en: "Enhanced edition supporting high-quality Reels, Story, photo downloads and anonymous message viewing."],
        "Chặn quảng cáo, phát nhạc tắt màn hình, SponsorBlock": [.en: "Block ads, background playback & SponsorBlock"],
        "Trải nghiệm YouTube không quảng cáo, phát trong nền (PiP), tự động bỏ qua đoạn giới thiệu SponsorBlock và tải video.": [.en: "Experience ad-free YouTube, background playback (PiP), automatic SponsorBlock skipping, and video downloads."],

        // =====================================================================
        // MARK: - AnisetteDataView.swift (Cấu Hình Anisette)
        // =====================================================================
        "Cấu Hình Anisette": [.en: "Anisette Configuration"],
        "Tùy chỉnh định danh thiết bị & đồng bộ thông số xác thực ID Apple": [.en: "Customize device identifiers & sync Apple ID authentication parameters"],
        "Giao diện Tương tác": [.en: "Interactive UI"],
        "Mã JSON Thô": [.en: "Raw JSON"],
        "THÔNG TIN TRÌNH KHÁCH CHÍNH": [.en: "PRIMARY CLIENT INFORMATION"],
        "THIẾT BỊ & ĐỊNH DANH": [.en: "DEVICE & IDENTIFIERS"],
        "MÔI TRƯỜNG & VÙNG ĐỊA LÝ": [.en: "ENVIRONMENT & REGION"],
        "MÃ BẢO MẬT ĐỘNG (TỰ ĐỘNG TÍNH TOÁN)": [.en: "DYNAMIC SECURITY TOKENS (AUTO-COMPUTED)"],
        "DỮ LIỆU CẤU HÌNH JSON THÔ": [.en: "RAW JSON CONFIGURATION DATA"],
        "ĐỒNG BỘ TỪ MÁY CHỦ ANISETTE": [.en: "SYNC FROM ANISETTE SERVER"],
        "QUẢN LÝ & KHÔI PHỤC CẤU HÌNH": [.en: "MANAGE & RESTORE CONFIGURATION"],
        "Thông tin Trình khách (Client Info)": [.en: "Client Info"],
        "Định danh Ứng dụng (User Agent)": [.en: "User Agent"],
        "Mã định danh Thiết bị (Device UUID)": [.en: "Device UUID"],
        "UUID thiết bị do hệ thống tự tạo": [.en: "System-generated Device UUID"],
        "ID Người dùng Cục bộ (Local User ID)": [.en: "Local User ID"],
        "Số Sê-ri Thiết bị (Serial Number)": [.en: "Device Serial Number"],
        "Thông tin Định tuyến (Routing Info)": [.en: "Routing Info"],
        "Ngôn ngữ & Khu vực (Locale)": [.en: "Language & Region (Locale)"],
        "Múi giờ Hệ thống (Time Zone)": [.en: "System Time Zone"],
        "VD: UTC, Asia/Ho_Chi_Minh": [.en: "e.g. UTC, Asia/Ho_Chi_Minh"],
        "Mật khẩu Một lần (OTP)": [.en: "One-Time Password (OTP)"],
        "Mã băm HMAC được bộ máy ADI tự động tính toán riêng cho mỗi yêu cầu": [.en: "HMAC hash automatically computed by the ADI engine for each request"],
        "Mã định danh Máy (Machine ID)": [.en: "Machine ID"],
        "Định danh phần cứng được trích xuất từ tệp adi.pb và thông tin thiết bị": [.en: "Hardware identifier extracted from adi.pb and device information"],
        "Thời gian Trình khách (Client Time)": [.en: "Client Time"],
        "Mốc thời gian chuẩn ISO8601 UTC khớp với thời điểm khởi tạo mã OTP": [.en: "Standard ISO8601 UTC timestamp matching OTP generation time"],
        "Lưu Cấu Hình Tùy Chỉnh": [.en: "Save Custom Configuration"],
        "Lưu Mã JSON": [.en: "Save JSON Code"],
        "Đã chép": [.en: "Copied"],
        "Áp Dụng Vào Cấu Hình Hiện Tại": [.en: "Apply to Current Configuration"],
        "Đồng bộ cấu hình máy chủ": [.en: "Sync Server Configuration"],
        "Tải về": [.en: "Fetch"],
        "Nhập tệp JSON Cấu hình Anisette": [.en: "Import Anisette Config JSON File"],
        "Nhập cấu hình từ tệp JSON": [.en: "Import Configuration from JSON File"],
        "Xuất cấu hình ra tệp JSON": [.en: "Export Configuration to JSON File"],
        "Khôi phục về Mặc định": [.en: "Restore to Defaults"],
        "Khôi phục về Mặc định?": [.en: "Restore to Defaults?"],
        "Thao tác này sẽ đặt lại toàn bộ thông số cấu hình Anisette Client về giá trị khuyến nghị ban đầu.": [.en: "This will reset all Anisette Client configuration parameters back to their recommended default values."],
        "Đang xử lý...": [.en: "Processing..."],
        "Đã lưu cấu hình thành công!": [.en: "Configuration saved successfully!"],
        "Lỗi mã hóa dữ liệu": [.en: "Data Encoding Error"],
        "Không thể mã hóa chuỗi JSON sang định dạng UTF-8.": [.en: "Unable to encode JSON string to UTF-8 format."],
        "Đã lưu cấu hình JSON thành công!": [.en: "JSON configuration saved successfully!"],
        "Cấu trúc JSON không hợp lệ": [.en: "Invalid JSON Structure"],
        "Đã khôi phục về cấu hình mặc định.": [.en: "Restored to default configuration."],
        "Nhập cấu hình thành công!": [.en: "Configuration imported successfully!"],
        "Nhập cấu hình thất bại": [.en: "Failed to Import Configuration"],
        "Xuất cấu hình thất bại": [.en: "Failed to Export Configuration"],
        "Chưa cấu hình địa chỉ máy chủ Anisette đang hoạt động.": [.en: "No active Anisette server URL configured."],
        "Phản hồi từ máy chủ không phải là định dạng JSON hợp lệ.": [.en: "Server response is not valid JSON."],
        "Đã tải cấu hình từ máy chủ!": [.en: "Fetched configuration from server!"],
        "Không thể tải từ máy chủ": [.en: "Unable to Fetch from Server"],
        "Chưa có dữ liệu từ máy chủ": [.en: "No Server Data Available"],
        "Vui lòng bấm Tải về từ máy chủ trước.": [.en: "Please tap Fetch from server first."],
        "Đã áp dụng dữ liệu máy chủ vào cấu hình!": [.en: "Applied server data to configuration!"],
        "Không thể chọn tệp": [.en: "Unable to Select File"],

        // =====================================================================
        // MARK: - CertificatesView.swift & Subviews (Quản lý Chứng chỉ)
        // =====================================================================
        "Quản Lý Chứng Chỉ": [.en: "Certificate Management"],
        "Tạo mới, nhập tệp .p12 và quản lý chứng chỉ ký ứng dụng của bạn": [.en: "Create new, import .p12 files, and manage your app signing certificates"],
        "Tạo mới": [.en: "Create New"],
        "Nhập tệp": [.en: "Import File"],
        "Đang ẩn": [.en: "Hidden"],
        "Hiển thị": [.en: "Visible"],
        "Ẩn/Hiện thông tin nhạy cảm": [.en: "Show/Hide Sensitive Information"],
        "Tạo chứng chỉ": [.en: "Create Certificate"],
        "Nhập chứng chỉ": [.en: "Import Certificate"],
        "Nhập khóa riêng tư (.der/.pem)": [.en: "Import Private Key (.der/.pem)"],
        "tệp chứng chỉ": [.en: "certificate file"],
        "khóa riêng tư": [.en: "private key"],
        "Đã xảy ra lỗi": [.en: "An Error Occurred"],
        "Đã xảy ra lỗi không xác định.": [.en: "An unknown error occurred."],
        "Hủy kích hoạt chứng chỉ": [.en: "Deactivate Certificate"],
        "Bạn có chắc chắn muốn hủy kích hoạt chứng chỉ ký ứng dụng đang dùng trên thiết bị này không?": [.en: "Are you sure you want to deactivate the active signing certificate on this device?"],
        "Xóa chứng chỉ": [.en: "Delete Certificate"],
        "Bạn có chắc chắn muốn xóa chứng chỉ này khỏi bộ nhớ cục bộ của thiết bị không?": [.en: "Are you sure you want to delete this certificate from local storage?"],
        "Mật khẩu giải mã chứng chỉ": [.en: "Certificate Decryption Password"],
        "Nhập mật khẩu...": [.en: "Enter password..."],
        "Nhập": [.en: "Submit"],
        "Kết quả nhập chứng chỉ": [.en: "Certificate Import Summary"],
        "Xem chi tiết lỗi": [.en: "View Error Details"],
        "Danh sách lỗi khi nhập": [.en: "Import Errors List"],
        "Đặt mật khẩu xuất chứng chỉ": [.en: "Set Certificate Export Password"],
        "Nhập mật khẩu bảo vệ...": [.en: "Enter protection password..."],
        "Xuất (.p12)": [.en: "Export (.p12)"],
        "Thiết lập mật khẩu để mã hóa và bảo vệ tệp chứng chỉ .p12 khi xuất ra ngoài.": [.en: "Set a password to encrypt and protect the exported .p12 certificate file."],
        "Xóa khóa riêng tư (Private Key)": [.en: "Clear Private Key"],
        "Xóa khóa": [.en: "Clear Key"],
        "Bạn có chắc chắn muốn thu hồi chứng chỉ này không? Thao tác này sẽ xóa vĩnh viễn chứng chỉ trên máy chủ của Apple.": [.en: "Are you sure you want to revoke this certificate? This will permanently revoke it on Apple's servers."],
        "Khởi Tạo Chứng Chỉ Mới": [.en: "Create New Certificate"],
        "Đăng ký chứng chỉ trực tiếp với máy chủ Apple và lưu khóa riêng tư trên máy": [.en: "Register a certificate directly with Apple servers and store the private key locally"],
        "THÔNG TIN CHỨNG CHỈ": [.en: "CERTIFICATE INFORMATION"],
        "Loại chứng chỉ": [.en: "Certificate Type"],
        "Tên thiết bị": [.en: "Machine Name"],
        "Nhập tên thiết bị...": [.en: "Enter machine name..."],
        "⚠️ Loại chứng chỉ này yêu cầu Tài khoản Nhà phát triển Apple trả phí (Paid Developer Account).": [.en: "⚠️ This certificate type requires a Paid Apple Developer Account."],
        "Chạm vào tên loại chứng chỉ màu tím để đổi loại khác và đặt tên thiết bị dễ nhớ để quản lý.": [.en: "Tap the purple certificate type to switch types and enter a recognizable machine name."],
        "Tạo chứng chỉ mới": [.en: "New Certificate"],
        "Tạo ngay": [.en: "Create Now"],
        "Phát triển Apple (Apple Development)": [.en: "Apple Development"],
        "Phân phối Apple (Apple Distribution)": [.en: "Apple Distribution"],
        "Phát triển ứng dụng iOS (iOS Development)": [.en: "iOS App Development"],
        "Phát triển ứng dụng iOS": [.en: "iOS App Development"],
        "Phân phối iOS (App Store & Ad Hoc)": [.en: "iOS Distribution (App Store & Ad Hoc)"],
        "Phát triển ứng dụng Mac (Mac Development)": [.en: "Mac Development"],
        "Phát triển ứng dụng Mac": [.en: "Mac Development"],
        "Phân phối ứng dụng Mac (Mac App Distribution)": [.en: "Mac App Distribution"],
        "Phân phối ứng dụng Mac": [.en: "Mac App Distribution"],
        "Bộ cài đặt Mac (Mac Installer Distribution)": [.en: "Mac Installer Distribution"],
        "Phân phối bộ cài đặt Mac": [.en: "Mac Installer Distribution"],
        "Ứng dụng Developer ID (Developer ID App)": [.en: "Developer ID Application"],
        "Ứng dụng Developer ID": [.en: "Developer ID Application"],
        "Bộ cài đặt Developer ID": [.en: "Developer ID Installer"],

        // --- Subviews của CertificatesView (ActiveCertSectionView, CertificatesListView, DetailView, PrivateKeyTextInputView) ---
        "CHỨNG CHỈ KÝ ĐANG DÙNG": [.en: "ACTIVE SIGNING CERTIFICATE"],
        "Chứng chỉ ký đang dùng": [.en: "Active Signing Certificate"],
        "Chưa có chứng chỉ nào đang kích hoạt": [.en: "No Active Signing Certificate"],
        "Hãy chọn một chứng chỉ có sẵn khóa riêng tư ở danh sách bên dưới để kích hoạt ký ứng dụng.": [.en: "Select a certificate with a private key from the list below to activate app signing."],
        "DANH SÁCH CHỨNG CHỈ": [.en: "CERTIFICATES LIST"],
        "Danh sách chứng chỉ": [.en: "Certificates List"],
        "TẤT CẢ CHỨNG CHỈ": [.en: "ALL CERTIFICATES"],
        "Chưa có chứng chỉ nào": [.en: "No Certificates Found"],
        "Nhấn nút + để tạo chứng chỉ mới hoặc nhập tệp chứng chỉ .p12 có sẵn.": [.en: "Tap + to create a new certificate or import an existing .p12 certificate file."],
        "Dùng để ký": [.en: "Use for Signing"],
        "Kích hoạt ký": [.en: "Activate for Signing"],
        "Đang dùng để ký": [.en: "Active for Signing"],
        "Có khóa riêng tư": [.en: "Private Key Available"],
        "Có khóa": [.en: "Has Key"],
        "Không có khóa riêng tư": [.en: "Missing Private Key"],
        "Thêm khóa riêng tư (Từ tệp)": [.en: "Add Private Key (From File)"],
        "Thêm khóa riêng tư (Dán văn bản)": [.en: "Add Private Key (Paste Text)"],
        "Nhập khóa từ tệp": [.en: "Import Key from File"],
        "Dán mã khóa PEM": [.en: "Paste PEM Key"],
        "Nhập Khóa Riêng Tư (PEM)": [.en: "Import Private Key (PEM)"],
        "Dán nội dung khóa riêng tư định dạng PEM (-----BEGIN PRIVATE KEY-----) vào khung bên dưới:": [.en: "Paste the PEM-formatted private key (-----BEGIN PRIVATE KEY-----) below:"],
        "Lưu khóa": [.en: "Save Key"],
        "Giữ bản sao trên thiết bị": [.en: "Keep Local Copy"],
        "Giữ lại chứng chỉ trên máy sau khi thu hồi": [.en: "Keep local certificate after revoking"],
        "Chi Tiết Chứng Chỉ": [.en: "Certificate Details"],
        "Chi tiết chứng chỉ": [.en: "Certificate Details"],
        "Số Sê-ri": [.en: "Serial Number"],
        "Số Sê-ri (Hex)": [.en: "Serial Number (Hex)"],
        "Số Sê-ri (Thập phân)": [.en: "Serial Number (Decimal)"],
        "Ngày hết hạn": [.en: "Expiration Date"],
        "Ngày yêu cầu": [.en: "Requested Date"],
        "Nền tảng": [.en: "Platform"],
        "Mã định danh": [.en: "Identifier"],
        "Mã thiết bị": [.en: "Machine Identifier"],
        "Người yêu cầu": [.en: "Requester"],
        "Email người yêu cầu": [.en: "Requester Email"],
        "Chủ sở hữu": [.en: "Owner"],
        "Xuất chứng chỉ (.cer)": [.en: "Export Certificate (.cer)"],
        "Xuất chứng chỉ (.pem)": [.en: "Export Certificate (.pem)"],
        "Xuất chứng chỉ & khóa (.p12)": [.en: "Export Certificate & Key (.p12)"],
        "Xuất khóa riêng tư (.pem)": [.en: "Export Private Key (.pem)"],

        // =====================================================================
        // MARK: - ErrorLogViewController.swift (Nhật ký lỗi hệ thống)
        // =====================================================================
        "Nhật Ký Lỗi Hệ Thống": [.en: "System Error Log"],
        "Theo dõi và chẩn đoán chi tiết các sự cố phát sinh khi cài đặt IPA hoặc làm mới ứng dụng": [.en: "Track and diagnose issues that occur when installing IPAs or refreshing apps"],
        "✓ Hệ Thống Hoạt Động Ổn Định": [.en: "✓ System Running Smoothly"],
        "Nhật ký hiện đang trống.\nMọi sự cố phát sinh khi cài đặt IPA hoặc làm mới (Refresh) ứng dụng sẽ được ghi lại tại đây.": [.en: "The error log is currently empty.\nAny issues encountered while installing IPAs or refreshing apps will be recorded here."],
        "Xóa toàn bộ nhật ký lỗi?": [.en: "Clear All Error Logs?"],
        "Thao tác này sẽ xóa vĩnh viễn tất cả lịch sử báo lỗi cài đặt IPA và làm mới ứng dụng.": [.en: "This will permanently delete all recorded IPA installation and app refresh error logs."],
        "Bạn có chắc chắn muốn xóa toàn bộ nhật ký lỗi?": [.en: "Are you sure you want to clear all error logs?"],
        "Xóa tất cả nhật ký": [.en: "Clear All Logs"],
        "Không thể xóa nhật ký lỗi": [.en: "Unable to Clear Error Log"],
        "Tùy chọn lỗi": [.en: "Error Options"],
        "Sao chép nội dung lỗi": [.en: "Copy Error Message"],
        "Sao chép mã lỗi (Code)": [.en: "Copy Error Code"],
        "Tra cứu hướng dẫn sửa lỗi (FAQ)": [.en: "Search Error FAQ"],
        "Xem chi tiết kỹ thuật": [.en: "View Technical Details"],
        "Hôm nay": [.en: "Today"],
        "HÔM NAY": [.en: "TODAY"],
        "Hôm qua": [.en: "Yesterday"],
        "HÔM QUA": [.en: "YESTERDAY"],
        "Thao tác thất bại": [.en: "Operation Failed"],
        "Không thể làm mới ứng dụng": [.en: "Failed to Refresh App"],
        "Không thể làm mới các ứng dụng": [.en: "Failed to Refresh Apps"],
        "Không thể cài đặt ứng dụng (IPA)": [.en: "Failed to Install App"],
        "Không thể cài đặt ứng dụng (Sideload)": [.en: "Failed to Sideload App"],
        "Không thể cập nhật ứng dụng": [.en: "Failed to Update App"],
        "Không thể kích hoạt ứng dụng": [.en: "Failed to Activate App"],
        "Không thể hủy kích hoạt ứng dụng": [.en: "Failed to Deactivate App"],
        "Không thể sao lưu ứng dụng": [.en: "Failed to Backup App"],
        "Không thể khôi phục ứng dụng": [.en: "Failed to Restore App"],
        "Không thể kích hoạt JIT": [.en: "Failed to Enable JIT"],
        "Không thể gỡ bỏ ứng dụng": [.en: "Failed to Remove App"],
        "Không thể ký chứng chỉ ứng dụng": [.en: "Failed to Sign App"],
        "Không thể xác minh gói IPA": [.en: "Failed to Verify App"],
        "Không thể tải dữ liệu nguồn (Source)": [.en: "Failed to Fetch Source"],
        "Đăng nhập tài khoản thất bại": [.en: "Failed to Log In"],
        "Đăng nhập ID Apple thất bại": [.en: "Failed to Sign In"],
        "Thao tác không thể hoàn tất.": [.en: "The operation couldn’t be completed."],
        "Không thể kết nối tới máy chủ.": [.en: "Could not connect to server."],
        "Kết nối mạng có vẻ đang bị ngắt.": [.en: "The Internet connection appears to be offline."],
        "Không tìm thấy máy chủ với tên miền được chỉ định.": [.en: "A server with the specified hostname could not be found."],
        "Yêu cầu kết nối đã quá thời gian chờ (Timeout).": [.en: "The request timed out."],
        "Hãy đảm bảo bạn đang bật Wi-Fi và đã kết nối VPN (StosVPN / WireGuard / LocalDevVPN).": [.en: "Make sure you are connected to Wi-Fi and your VPN/StosVPN/LocalDevVPN is enabled."],
        "Không thể kết nối với thiết bị. Hãy kiểm tra lại VPN hoặc tệp Pairing.": [.en: "Unable to connect to device."],
        "Tệp ghép đôi (Pairing file) không hợp lệ hoặc đã hết hạn": [.en: "Invalid pairing file"],
        "Không tìm thấy tệp ghép đôi (Pairing file)": [.en: "No pairing file found"],
        "Phiên đăng nhập ID Apple đã hết hạn. Vui lòng đăng nhập lại.": [.en: "Your session has expired. Please sign in again."],
        "Đã đạt giới hạn tối đa 10 App ID của tài khoản Apple miễn phí": [.en: "Maximum number of App IDs reached"],
        "Tài khoản miễn phí không thể kích hoạt quá 3 ứng dụng cùng lúc": [.en: "You cannot activate more than 3 apps"],
        "Tệp ứng dụng (.ipa) không hợp lệ hoặc bị hỏng.": [.en: "The app is invalid."],
        "Xác thực chữ ký số (Code Signature) thất bại": [.en: "Failed to verify code signature"],
        "Chứng chỉ phát triển đã bị thu hồi (Revoked)": [.en: "Certificate has been revoked"],
        "Lỗi máy chủ xác thực Anisette": [.en: "Anisette error"],
        "Không thể lấy dữ liệu xác thực Anisette": [.en: "Failed to fetch Anisette data"]
    ]

    // =========================================================================
    // 2. BỘ TỪ ĐIỂN CỤM TỪ ĐỘNG (FRAGMENT MATCH - DÀNH CHO CHUỖI CÓ BIẾN SỐ)
    // =========================================================================
    static let fragmentDictionary: [(String, [AppLanguage: String])] = [
        ("Còn ", [.en: "Expires in "]),
        ("Hết hạn sau ", [.en: "Expires in "]),
        (" Hết hạn sau ", [.en: " Expires in "]),
        ("1 ngày", [.en: "1 day"]),
        (" NGÀY", [.en: " DAYS"]),
        (" ngày", [.en: " days"]),
        ("1 giờ", [.en: "1 hour"]),
        (" GIỜ", [.en: " HRS"]),
        (" giờ", [.en: " hours"]),
        ("1 phút", [.en: "1 minute"]),
        (" PHÚT", [.en: " MINS"]),
        (" phút", [.en: " minutes"]),
        (" giây...", [.en: " seconds..."]),
        (" giây", [.en: " seconds"]),
        ("Ổn định • Máy chủ: ", [.en: "Stable • Server: "]),
        ("Máy chủ tùy chỉnh (", [.en: "Custom Server ("]),
        ("Dung lượng đệm: ", [.en: "Cache Size: "]),
        ("Ứng dụng sẽ đóng sau ", [.en: "App will close in "]),
        ("Phiên bản v", [.en: "Version v"]),
        ("Phiên bản ", [.en: "Version "]),
        ("(Bản dựng ", [.en: "(Build "]),
        ("Cập nhật lên ", [.en: "Update to "]),
        ("Đã cập nhật ", [.en: "Updated "]),

        // --- Cụm từ động trong UserCustomizationsView.swift ---
        ("Đã đặt lại adi.pb (giữ tiêu đề Anisette: ", [.en: "Reset adi.pb (keep Anisette headers: "]),
        (") và đăng xuất", [.en: ") and signed out"]),

        // --- Bước 3: Kết quả kiểm tra Máy chủ Anisette động ---
        ("Cảnh báo Anisette: ", [.en: "Anisette Warning: "]),
        ("❌ Địa chỉ Máy chủ Anisette không hợp lệ: ", [.en: "❌ Invalid Anisette Server URL: "]),
        ("Địa chỉ Máy chủ Anisette không hợp lệ: ", [.en: "Invalid Anisette Server URL: "]),
        ("❌ Máy chủ Anisette phản hồi lỗi HTTP ", [.en: "❌ Anisette Server returned HTTP error "]),
        ("Máy chủ Anisette phản hồi lỗi HTTP ", [.en: "Anisette Server returned HTTP error "]),
        ("). Vui lòng đổi máy chủ khác!", [.en: "). Please switch to another server!"]),
        (" [Đang bật Anisette Nội bộ + Server ", [.en: " [On-Device Anisette + Server "]),
        ("Đủ MD/MD-M/machineID", [.en: "Full MD/MD-M/machineID"]),
        ("Đủ MD/MD-M", [.en: "Full MD/MD-M"]),
        ("✅ Rất tốt (", [.en: "✅ Excellent ("]),
        ("Rất tốt (", [.en: "Excellent ("]),
        ("⚠️ Không kết nối được máy chủ phụ (", [.en: "⚠️ Could not reach secondary server ("]),
        ("Không kết nối được máy chủ phụ (", [.en: "Could not reach secondary server ("]),
        ("), nhưng máy đang bật chế độ Anisette Nội bộ (On-Device).", [.en: "), but On-Device Anisette is enabled."]),
        ("❌ Không thể kết nối tới Máy chủ Anisette (", [.en: "❌ Unable to connect to Anisette Server ("]),
        ("Không thể kết nối tới Máy chủ Anisette (", [.en: "Unable to connect to Anisette Server ("]),
        ("). Vui lòng kiểm tra mạng hoặc đổi máy chủ khác!", [.en: "). Please check your network or switch to another server!"]),

        // --- Bước 4: Kết quả kiểm tra Chứng chỉ gốc động ---
        ("Đã đăng nhập Apple ID", [.en: "Apple ID Signed In"]),
        ("Chứng chỉ lưu sẵn", [.en: "Cached Certificate"]),
        ("✅ Hợp lệ (", [.en: "✅ Valid ("]),
        ("Hợp lệ (", [.en: "Valid ("]),
        (" • Serial: ", [.en: " • Serial: "]),

        // --- Bước 5: Kết quả đối chiếu Chứng chỉ từng App đang cài ---
        ("5. App đang cài (", [.en: "5. Installed Apps ("]),
        (" ứng dụng)", [.en: " apps)"]),
        ("✅ Đồng bộ ứng dụng: Tất cả ", [.en: "✅ App Sync: All "]),
        ("Đồng bộ ứng dụng: Tất cả ", [.en: "App Sync: All "]),
        (" app đều dùng đúng chứng chỉ hiện tại.", [.en: " apps are using the current active certificate."]),
        ("⚠️ Phát hiện lệch chứng chỉ ở ứng dụng: [", [.en: "⚠️ Certificate mismatch detected in apps: ["]),
        ("Phát hiện lệch chứng chỉ ở ứng dụng: [", [.en: "Certificate mismatch detected in apps: ["]),
        ("Ứng dụng [", [.en: "App(s) ["]),
        ("] đang dùng chứng chỉ cũ (khác với chứng chỉ gốc hiện tại): Bạn hãy quay lại màn hình Ứng dụng, nhấn giữ lâu vào ứng dụng [", [.en: "] are using an old certificate (different from the current root certificate): Please return to My Apps, long-press ["]),
        ("] và chọn Ký lại / Làm mới để nạp lại chứng chỉ mới nhé!", [.en: "] and select Resign / Refresh to apply the new certificate!"]),

        // --- Bước 6: Kết quả kiểm tra Chuẩn Gộp ID Mở rộng ---
        ("⚠️ Phát hiện ứng dụng cài theo cấu trúc tách nhiều ID cũ: [", [.en: "⚠️ Detected apps installed with legacy multi-ID structure: ["]),
        ("Phát hiện ứng dụng cài theo cấu trúc tách nhiều ID cũ: [", [.en: "Detected apps installed with legacy multi-ID structure: ["]),
        ("Chuẩn hóa cấu trúc ID cho ứng dụng [", [.en: "Standardize App ID structure for ["]),
        ("]: Các ứng dụng này có chứa phần mở rộng nhưng được cài từ bản cũ (đăng ký tách nhiều ID riêng), dễ gây lỗi hoặc kẹt hạn mức 10 ID khi Làm mới trên phiên bản mới. Bạn hãy quay lại màn hình Ứng dụng, nhấn giữ lâu vào ứng dụng [", [.en: "]: These apps contain extensions but were installed using a legacy multi-ID layout, which can cause errors or hit the 10-App-ID limit during refresh. Please return to My Apps, long-press ["]),
        ("] và chọn Ký lại (hoặc tải file .ipa cài đè lên) để chuyển sang chuẩn 1 ID chính mới nhất mà không mất dữ liệu nhé!", [.en: "] and select Resign (or reinstall the .ipa file over it) to migrate to the latest single Main ID standard without losing data!"]),

        // --- Hộp thoại xác nhận xoá tất cả lịch sử ---
        ("Bạn có chắc chắn muốn xoá tất cả ", [.en: "Are you sure you want to delete all "]),
        (" mục trong lịch sử làm mới ứng dụng không? Thao tác này không thể hoàn tác.", [.en: " items in the app refresh history? This action cannot be undone."]),

        // --- Cụm từ động trong SideJITServerConfigView.swift ---
        ("Sẵn sàng (", [.en: "Ready ("]),
        (" ms)", [.en: " ms)"]),
        (" ms", [.en: " ms"]),
        ("HTTP ", [.en: "HTTP "]),
        ("Lỗi: ", [.en: "Error: "]),

        // --- Cụm từ động trong SourcesViewController.swift ---
        (" bài viết  ", [.en: " articles  "]),
        (" bài viết", [.en: " articles"]),
        ("  • ", [.en: "  • "]),
        (" mục  ", [.en: " steps  "]),
        (" mục", [.en: " steps"]),
        (" ảnh", [.en: " photos"]),
        (" video", [.en: " videos"]),
        (" tệp", [.en: " files"]),
        ("  ✦ CHỦ ĐỀ #", [.en: "  ✦ TOPIC #"]),
        ("✦ CHỦ ĐỀ #", [.en: "✦ TOPIC #"]),

        // --- Cụm từ động trong PipelineHandler.swift ---
        ("Cài đặt: ", [.en: "Install: "]),
        ("Ứng dụng bạn đang cài đặt có Bundle ID (", [.en: "The app you are installing has a Bundle ID ("]),
        (") không khớp với ứng dụng đang hoạt động (", [.en: ") that does not match the active app ("]),
        ("). Bạn có muốn tiếp tục không?", [.en: "). Do you want to continue?"]),
        ("\n\nBạn có muốn tải xuống phiên bản cuối cùng tương thích với thiết bị này không?", [.en: "\n\nWould you like to download the last compatible version for this device?"]),
        ("Tải ", [.en: "Download "]),
        ("Nhóm ứng dụng '", [.en: "App Group '"]),
        ("' không khớp kiểu chữ hoa/thường với Bundle ID. Bạn có muốn tự động sửa thành '", [.en: "' does not match the Bundle ID casing. Would you like to automatically fix it to '"]),
        ("' không?", [.en: "'?"]),
        ("Bạn muốn chọn ảnh biểu tượng (Icon) mới cho '", [.en: "Would you like to choose a new custom icon for '"]),
        ("' hay giữ nguyên biểu tượng gốc?", [.en: "' or keep the original icon?"]),
        ("Chọn hồ sơ cấu hình (Provisioning Profile) cho '", [.en: "Select a provisioning profile for '"]),
        ("' (", [.en: "' ("]),
        (") hoặc dùng hồ sơ tự động mặc định.", [.en: ") or use the default automatic profile."]),
        (", HSD: ", [.en: ", Exp: "]),
        (" (✓ Sẵn sàng, HSD: ", [.en: " (✓ Ready, Exp: "]),
        (" (Hết hạn, HSD: ", [.en: " (Expired, Exp: "]),
        (" (Thiếu khóa, HSD: ", [.en: " (Missing Key, Exp: "]),

        // --- Cụm từ động trong InstalledAppsViewController ---
        (" (Thử nghiệm)", [.en: " (Beta)"]),
        ("Bản cập nhật ", [.en: "Update "]),
        (". Phát hành vào ", [.en: ". Released "]),
        ("Cập nhật ", [.en: "Update "]),
        ("Làm mới ", [.en: "Refresh "]),
        ("Kích hoạt ", [.en: "Activate "]),
        ("Còn lại ", [.en: "Remaining: "]),
        (" App ID khả dụng", [.en: " App IDs Available"]),
        ("Không thể làm mới ", [.en: "Failed to refresh "]),
        (" ứng dụng.", [.en: " apps."]),
        ("Có ", [.en: "Available: "]),
        (" bản cập nhật không tương thích", [.en: " Incompatible Updates"]),
        ("Các bản cập nhật dưới đây không hỗ trợ phiên bản iOS ", [.en: "The following updates are not compatible with iOS "]),
        (". Vui lòng cập nhật thiết bị lên phiên bản iOS phù hợp để cài đặt chúng.", [.en: ". Please update your device to a compatible iOS version to install them."]),
        ("Yêu cầu iOS ", [.en: "Requires iOS "]),
        (" trở lên", [.en: " or later"]),
        (" trở xuống", [.en: " or earlier"]),
        ("Tài khoản ID Apple miễn phí chỉ cho phép tối đa 3 ứng dụng và tiện ích mở rộng hoạt động, trong khi \"", [.en: "Free Apple Developer accounts are limited to 3 active apps and app extensions, while \""]),
        ("\" bao gồm thêm ", [.en: "\" includes "]),
        (" tiện ích mở rộng. Vui lòng chọn ứng dụng để tạm ngưng kích hoạt.", [.en: " app extensions. Please choose an app to deactivate."]),
        ("Xóa ứng dụng “", [.en: "Delete “"]),
        ("Thao tác này sẽ gỡ “", [.en: "This will remove “"]),
        ("” khỏi SideStore và xóa toàn bộ dữ liệu sao lưu của ứng dụng này.", [.en: "” from SideStore and delete all of its backed-up data."]),
        ("Gỡ “", [.en: "Remove “"]),
        ("” khỏi SideStore?", [.en: "” from SideStore?"]),
        ("Sao lưu ", [.en: "Back Up "]),
        ("Đã nhập bản sao lưu cho ", [.en: "Imported backup for "]),
        ("Thao tác này sẽ thay thế toàn bộ dữ liệu hiện tại trong ứng dụng ", [.en: "This will replace all current data in "]),
        ("Xóa bản sao lưu của “", [.en: "Delete backup for “"]),
        ("”?", [.en: "”?"]),

        // --- Cụm từ động trong BrowseViewController ---
        ("DANH SÁCH APP & GAME (", [.en: "APPS & GAMES LIST ("]),
        ("🔄 Đang đồng bộ ngầm ", [.en: "🔄 Syncing "]),
        (" nguồn • Đã hiện ", [.en: " sources • Showing "]),
        ("🌐 Đang gộp ", [.en: "🌐 Merged "]),
        (" nguồn lớn • ", [.en: " sources • "]),
        ("🔄 Đang cập nhật: ", [.en: "🔄 Updating: "]),
        ("📌 Nguồn: ", [.en: "📌 Source: "]),
        (" (Chạm để đổi)", [.en: " (Tap to switch)"]),
        ("Máy chủ phản hồi lỗi HTTP ", [.en: "Server returned HTTP error "]),
        (" ứng dụng • ", [.en: " apps • "]),
        ("Đã nạp nguồn “", [.en: "Loaded source “"]),
        ("Ứng dụng từ nguồn ", [.en: "App from source "]),
        ("Ứng dụng được cung cấp bởi nguồn ", [.en: "App provided by source "]),
        ("👤 Tác giả: ", [.en: "👤 Developer: "]),
        ("🆔 Bundle ID: ", [.en: "🆔 Bundle ID: "]),
        ("💾 Dung lượng: ", [.en: "💾 Size: "]),
        ("📦 Nguồn: ", [.en: "📦 Source: "]),
        ("Dung lượng: ", [.en: "Size: "]),
        ("ĐÃ LƯU ", [.en: "SAVED "]),
        (" FILE IPA • TỔNG DUNG LƯỢNG: ", [.en: " IPA FILES • TOTAL SIZE: "]),
        ("Đang tải ", [.en: "Downloading "]),
        ("Kho App & Game (dvntm0)", [.en: "Apps & Games Repo (dvntm0)"]),
        ("Kho Giả Lập & Công Cụ (SideStore)", [.en: "Emulators & Tools Repo (SideStore)"]),
        ("Kho App Tổng Hợp (WuXu++)", [.en: "All-in-One App Repo (WuXu++)"]),
        ("Kho IPA AppTesters", [.en: "AppTesters IPA Repo"]),
        ("Kho App & Game Lớn (CyPwn IPA)", [.en: "Large Apps & Games Repo (CyPwn IPA)"]),
        ("Kho TrollStore IPAs (SwaggyP36000)", [.en: "TrollStore IPAs Repo (SwaggyP36000)"]),
        ("Kho Ứng Dụng Feather Repo", [.en: "Feather App Repository"]),
        ("Kho TrollStore IPAs (Neoncat-OG)", [.en: "TrollStore IPAs Repo (Neoncat-OG)"]),
        ("Kho App FastSign Lite", [.en: "FastSign Lite App Repo"]),
        ("Kho App & Game (AltStoreRus)", [.en: "Apps & Games Repo (AltStoreRus)"]),
        ("Kho IPA DriftyWinds", [.en: "DriftyWinds IPA Repo"]),
        ("Kho Game & Tweaked (Quantum++)", [.en: "Games & Tweaked Apps (Quantum++)"]),
        ("Kho Ứng Dụng Mở Rộng (WuXu Complete)", [.en: "Extended Apps Repo (WuXu Complete)"]),
        ("Kho App Tweaked & Mod (Burrito)", [.en: "Tweaked & Modded Apps (Burrito)"]),

        // --- Cụm từ động trong CertificatesView & AnisetteDataView ---
        ("Máy chủ: Đang hoạt động", [.en: "Server: Active"]),
        ("Máy chủ: ", [.en: "Server: "]),
        ("Vui lòng nhập mật khẩu để giải mã tệp chứng chỉ.\n\nTệp: ", [.en: "Please enter the password to decrypt the certificate file.\n\nFile: "]),
        ("Thao tác này sẽ xóa khóa riêng tư (Private Key) đang lưu trên máy của chứng chỉ này.\n\nTên: ", [.en: "This will remove the locally stored Private Key for this certificate.\n\nName: "]),
        ("\nSố Sê-ri: ", [.en: "\nSerial Number: "]),
        ("Không thể đọc tệp khóa riêng tư: ", [.en: "Unable to read private key file: "]),
        ("Không thể đọc khóa riêng tư: ", [.en: "Unable to read private key: "]),
        ("Không thể chọn tệp chứng chỉ: ", [.en: "Unable to select certificate file: "]),
        ("Không thể chọn khóa riêng tư: ", [.en: "Unable to select private key: "]),
        ("Không thể chọn ", [.en: "Unable to select "]),
        ("Số Sê-ri: ", [.en: "Serial: "]),
        ("Hết hạn: ", [.en: "Expires: "]),
        ("Đã nhập thành công ", [.en: "Successfully imported "]),

        // --- Cụm từ động trong ErrorLogViewController.swift ---
        ("Lỗi cài đặt IPA ", [.en: "Failed to Sideload "]),
        ("Lỗi cài đặt ", [.en: "Failed to Install "]),
        ("Lỗi ký lại ", [.en: "Failed to Resign "]),
        ("Lỗi cập nhật ", [.en: "Failed to Update "]),
        ("Lỗi làm mới ", [.en: "Failed to Refresh "]),
        ("Lỗi kích hoạt ", [.en: "Failed to Activate "]),
        ("Lỗi tắt kích hoạt ", [.en: "Failed to Deactivate "]),
        ("Lỗi sao lưu ", [.en: "Failed to Backup "]),
        ("Lỗi khôi phục ", [.en: "Failed to Restore "]),
        ("Lỗi gỡ cài đặt ", [.en: "Failed to Remove "]),
        ("Lỗi bật JIT cho ", [.en: "Failed to Enable JIT for "]),
        ("Không thể cài đặt ", [.en: "Could not install "]),
        ("Thao tác không thể hoàn tất.", [.en: "The operation couldn’t be completed."]),
        ("Không thể kết nối tới máy chủ.", [.en: "Could not connect to server."]),
        ("Kết nối mạng có vẻ đang bị ngắt.", [.en: "The Internet connection appears to be offline."]),
        ("Không tìm thấy máy chủ với tên miền được chỉ định.", [.en: "A server with the specified hostname could not be found."]),
        ("Yêu cầu kết nối đã quá thời gian chờ (Timeout).", [.en: "The request timed out."]),
        ("Hãy đảm bảo bạn đang bật Wi-Fi và đã kết nối VPN (StosVPN / WireGuard / LocalDevVPN).", [.en: "Make sure you are connected to Wi-Fi and your VPN/StosVPN/LocalDevVPN is enabled."]),
        ("Không thể kết nối với thiết bị. Hãy kiểm tra lại VPN hoặc tệp Pairing.", [.en: "Unable to connect to device."]),
        ("Tệp ghép đôi (Pairing file) không hợp lệ hoặc đã hết hạn", [.en: "Invalid pairing file"]),
        ("Không tìm thấy tệp ghép đôi (Pairing file)", [.en: "No pairing file found"]),
        ("Phiên đăng nhập ID Apple đã hết hạn. Vui lòng đăng nhập lại.", [.en: "Your session has expired. Please sign in again."]),
        ("Đã đạt giới hạn tối đa 10 App ID của tài khoản Apple miễn phí", [.en: "Maximum number of App IDs reached"]),
        ("Tài khoản miễn phí không thể kích hoạt quá 3 ứng dụng cùng lúc", [.en: "You cannot activate more than 3 apps"]),
        ("Tệp ứng dụng (.ipa) không hợp lệ hoặc bị hỏng.", [.en: "The app is invalid."]),
        ("Xác thực chữ ký số (Code Signature) thất bại", [.en: "Failed to verify code signature"]),
        ("Chứng chỉ phát triển đã bị thu hồi (Revoked)", [.en: "Certificate has been revoked"]),
        ("Lỗi máy chủ xác thực Anisette", [.en: "Anisette error"]),
        ("Không thể lấy dữ liệu xác thực Anisette", [.en: "Failed to fetch Anisette data"]),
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
        fragmentDictionary
            .compactMap { item -> (String, String)? in
                guard let en = item.1[.en], !item.0.isEmpty, !en.isEmpty else { return nil }
                return (item.0, en)
            }
            .sorted { $0.0.count > $1.0.count }
    }()

    static let sortedEnFragments: [(en: String, vi: String)] = {
        fragmentDictionary
            .compactMap { item -> (String, String)? in
                guard let en = item.1[.en], !item.0.isEmpty, !en.isEmpty else { return nil }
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
// SwiftUI trên iOS 16/17+ dùng CFBundleCopyLocalizedStringForLocalization ở tầng C nên sẽ bỏ qua
// Bundle.localizedString(forKey:value:table:) nếu ứng dụng không có thư mục .lproj tương ứng.
// Giải pháp: Trích xuất trực tiếp chuỗi từ LocalizedStringKey / StringProtocol và dịch ngay lập tức
// qua Text(verbatim:) ở mọi thành phần SwiftUI (Text, Button, Label, Toggle, TextField, SecureField, Alert, NavigationTitle).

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
                        if earliestRange == nil || r.lowerBound < earliestRange!.lowerBound {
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
        if translated.contains("**"),
           let attributed = try? AttributedString(markdown: translated, options: AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)) {
            return Text(attributed)
        }
        return Text(verbatim: translated)
    }
}

public extension Text {
    /// Bắt 100% `Text("Chuỗi tĩnh")` hoặc `Text("Chuỗi có \(biến)")` trong mọi View SwiftUI
    /// (UserCustomizationsView, AnisetteDataView, CertificatesView, SideJITServerConfigView...)
    init(
        _ key: LocalizedStringKey,
        tableName: String? = nil,
        bundle: Bundle? = nil,
        comment: StaticString? = nil
    ) {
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

public extension View {
    /// Bắt `.navigationTitle("Tiêu đề")` trong SwiftUI
    func navigationTitle(_ titleKey: LocalizedStringKey) -> some View {
        let translated = SwiftUILocalizedKeyExtractor.translateKey(titleKey)
        return self.navigationTitle(Text(verbatim: translated))
    }

    /// Bắt `.navigationTitle(biến_String)` trong SwiftUI
    func navigationTitle<S>(_ title: S) -> some View where S: StringProtocol {
        let translated = LocalizationManager.shared.translate(String(title))
        return self.navigationTitle(Text(verbatim: translated))
    }

    /// Bắt `.alert("Tiêu đề", isPresented: $binding) { ... } message: { ... }`
    @available(iOS 15.0, tvOS 15.0, *)
    func alert<A: View, M: View>(
        _ titleKey: LocalizedStringKey,
        isPresented: Binding<Bool>,
        @ViewBuilder actions: () -> A,
        @ViewBuilder message: () -> M
    ) -> some View {
        let translated = SwiftUILocalizedKeyExtractor.translateKey(titleKey)
        return self.alert(Text(verbatim: translated), isPresented: isPresented, actions: actions, message: message)
    }

    /// Bắt `.alert(biến_String, isPresented: $binding) { ... } message: { ... }`
    @available(iOS 15.0, tvOS 15.0, *)
    func alert<S: StringProtocol, A: View, M: View>(
        _ title: S,
        isPresented: Binding<Bool>,
        @ViewBuilder actions: () -> A,
        @ViewBuilder message: () -> M
    ) -> some View {
        let translated = LocalizationManager.shared.translate(String(title))
        return self.alert(Text(verbatim: translated), isPresented: isPresented, actions: actions, message: message)
    }

    /// Bắt `.alert("Tiêu đề", isPresented: $binding) { ... }` (không có message)
    @available(iOS 15.0, tvOS 15.0, *)
    func alert<A: View>(
        _ titleKey: LocalizedStringKey,
        isPresented: Binding<Bool>,
        @ViewBuilder actions: () -> A
    ) -> some View {
        let translated = SwiftUILocalizedKeyExtractor.translateKey(titleKey)
        return self.alert(Text(verbatim: translated), isPresented: isPresented, actions: actions)
    }

    /// Bắt `.alert(biến_String, isPresented: $binding) { ... }` (không có message)
    @available(iOS 15.0, tvOS 15.0, *)
    func alert<S: StringProtocol, A: View>(
        _ title: S,
        isPresented: Binding<Bool>,
        @ViewBuilder actions: () -> A
    ) -> some View {
        let translated = LocalizationManager.shared.translate(String(title))
        return self.alert(Text(verbatim: translated), isPresented: isPresented, actions: actions)
    }

    /// Bắt `.accessibilityLabel("Nhãn trợ năng")`
    func accessibilityLabel(_ labelKey: LocalizedStringKey) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        let translated = SwiftUILocalizedKeyExtractor.translateKey(labelKey)
        return self.accessibilityLabel(Text(verbatim: translated))
    }

    /// Bắt `.accessibilityLabel(biến_String)`
    func accessibilityLabel<S>(_ label: S) -> ModifiedContent<Self, AccessibilityAttachmentModifier> where S: StringProtocol {
        let translated = LocalizationManager.shared.translate(String(title: label))
        return self.accessibilityLabel(Text(verbatim: translated))
    }
}

private extension String {
    init<S: StringProtocol>(title: S) {
        self = String(title)
    }
}

// MARK: - 🔄 ĐỘNG CƠ TỰ ĐỘNG ĐỒNG BỘ TOÀN BỘ UIKIT (100% ZERO-TOUCH, GIỮ NGUYÊN LAYOUT)
final class AppAutoLocalizer: @unchecked Sendable {
    static let shared = AppAutoLocalizer()

    private var isActivated = false
    fileprivate var isPerformingInternalSetter = false

    fileprivate static var originalTextKey: UInt8 = 0
    fileprivate static var originalAttrTextKey: UInt8 = 0
    fileprivate static var originalPlaceholderKey: UInt8 = 0
    fileprivate static var originalNavTitleKey: UInt8 = 0
    fileprivate static var originalButtonTitlesKey: UInt8 = 0
    fileprivate static var originalButtonConfigTitleKey: UInt8 = 0
    fileprivate static var originalButtonConfigSubtitleKey: UInt8 = 0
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

    fileprivate func localizeSingleView(_ view: UIView) {
        guard !shouldIgnoreView(view) else { return }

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

        localizeSingleView(view)

        if let tableView = view as? UITableView {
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
            if let currentAttr = label.attributedText, currentAttr.length > 0 {
                let updatedAttr = translateAttributedStringPreservingStyle(currentAttr, forcedBaseString: base)
                label.attributedText = updatedAttr
            } else {
                label.text = translated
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

    fileprivate func translateAttributedStringPreservingStyle(_ attr: NSAttributedString, forcedBaseString: String? = nil) -> NSAttributedString {
        guard attr.length > 0, !attr.string.contains("\u{FFFC}") else {
            return attr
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
        swizzle(UIView.self, #selector(UIView.didMoveToWindow), #selector(UIView.sidestore_loc_didMoveToWindow))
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

        let base = AppAutoLocalizer.shared.captureOrResolveBaseText(
            for: self,
            key: &AppAutoLocalizer.originalTextKey,
            incoming: attr.string
        )
        let translatedAttr = AppAutoLocalizer.shared.translateAttributedStringPreservingStyle(attr, forcedBaseString: base)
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
