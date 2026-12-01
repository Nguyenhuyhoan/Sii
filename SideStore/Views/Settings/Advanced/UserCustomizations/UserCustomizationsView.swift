
//
//  UserCustomizationsView.swift
//  SideStore
//
//  Created by Magesh K on 8/2/26.
//  Copyright © 2026 SideStore. All rights reserved.
//

import SwiftUI
import Minimuxer

// MARK: - 🎨 BỘ GIAO DIỆN CHUẨN CSS THEME (ĐỒNG BỘ 100% VỚI TOÀN BỘ ỨNG DỤNG & CHỮ ĐEN TUYỀN)
private enum CustomizationsCSSTheme {
    static let white = Color.white
    static let pureBlack = Color.black                                               // #000000 (Chữ đen tuyền độ tương phản tuyệt đối)
    static let light = Color(red: 245/255, green: 248/255, blue: 255/255)            // #f5f8ff (Đồng bộ innerRowBackground)
    static let border = Color(red: 220/255, green: 226/255, blue: 236/255)           // #dce2ec (Viền chuẩn toàn hệ thống)
    static let innerBorder = Color(red: 222/255, green: 229/255, blue: 240/255)      // #dee5f0
    static let blue = Color(red: 0/255, green: 123/255, blue: 255/255)               // #007bff
    static let purple = Color(red: 111/255, green: 66/255, blue: 193/255)            // #6f42c1
    static let green = Color(red: 40/255, green: 167/255, blue: 69/255)              // #28a745
    static let magenta = Color(red: 255/255, green: 0/255, blue: 255/255)            // #ff00ff
    static let red = Color(red: 220/255, green: 53/255, blue: 69/255)                // #dc3545
    static let darkText = Color.black                                                // #000000
    static let secondaryText = Color.black                                           // #000000

    // Gradient Background (#f3e0ff -> #e0f7ff) giống hệt CSSGradientBackgroundView
    static let bgGradientStart = Color(red: 243/255, green: 224/255, blue: 255/255)
    static let bgGradientEnd = Color(red: 224/255, green: 247/255, blue: 255/255)

    static var pageBackgroundGradient: LinearGradient {
        LinearGradient(
            colors: [bgGradientStart, bgGradientEnd],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    // Hero Banner Gradient (rgba(0,123,255,.95) -> rgba(111,66,193,.92))
    static let heroStart = Color(red: 0/255, green: 123/255, blue: 255/255).opacity(0.95)
    static let heroEnd = Color(red: 111/255, green: 66/255, blue: 193/255).opacity(0.92)

    static var heroGradient: LinearGradient {
        LinearGradient(
            colors: [heroStart, heroEnd],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static var accentUnderlineGradient: LinearGradient {
        LinearGradient(
            colors: [blue, purple],
            startPoint: .leading,
            endPoint: .trailing
        )
    }

    static let cornerRadius: CGFloat = 18.0
    static let innerCornerRadius: CGFloat = 14.0
    static let cardShadow = Color(red: 0/255, green: 123/255, blue: 255/255).opacity(0.09)
}

// MARK: - Hiệu ứng nhấn nút thu nhỏ mượt mà chuẩn toàn hệ thống
private struct CustomizationsBounceButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .offset(x: configuration.isPressed ? 3 : 0, y: configuration.isPressed ? -1 : 0)
            .animation(.spring(response: 0.28, dampingFraction: 0.62), value: configuration.isPressed)
    }
}

struct UserCustomizationsView: View {
    @State private var customizeInfoPlist: Bool = UserDefaults.standard.customizeInfoPlist
    @State private var customizeAppId: Bool = UserDefaults.standard.customizeAppId
    @State private var customizeAppIcon: Bool = UserDefaults.standard.customizeAppIcon
    @State private var customizeAppExtensions: AppExtensionCustomization = UserDefaults.standard.customizeAppExtensions
    @State private var appImportSourceMode: AppImportSourceMode = UserDefaults.standard.appImportSourceMode
    @State private var isInstallConfirmationEnabled: Bool = UserDefaults.standard.isInstallConfirmationEnabled
    @State private var isClearCustomizationsOnUninstallEnabled: Bool = UserDefaults.standard.isClearCustomizationsOnUninstallEnabled
    @State private var isAutoLaunchAppAfterInstallEnabled: Bool = UserDefaults.standard.isAutoLaunchAppAfterInstallEnabled
    @State private var autoFixAppGroupIDs: Bool = UserDefaults.standard.autoFixAppGroupIDs
    @State private var appVerificationDisabled: Bool = UserDefaults.standard.appVerificationDisabled
    @State private var isBundleIDVerificationEnabled: Bool = UserDefaults.standard.isBundleIDVerificationEnabled
    @State private var isiOSVersionVerificationEnabled: Bool = UserDefaults.standard.isiOSVersionVerificationEnabled
    @State private var isAppVersionVerificationEnabled: Bool = UserDefaults.standard.isAppVersionVerificationEnabled
    @State private var permissionCheckingDisabled: Bool = UserDefaults.standard.permissionCheckingDisabled

    @State private var isFreeAccount: Bool = false
    @State private var animateHero: Bool = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                // Khối Hero Banner đồng bộ với Tab Cài đặt
                heroBannerView

                // Section 1: DỮ LIỆU ĐỊNH DANH ANISETTE
                VStack(alignment: .leading, spacing: 10) {
                    sectionHeader(title: "DỮ LIỆU ĐỊNH DANH ANISETTE", icon: "person.badge.shield.checkmark.fill")
                    
                    sectionCard {
                        NavigationLink(destination: AnisetteDataView()) {
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("Cấu hình máy khách Anisette")
                                        .font(.system(size: 15.5, weight: .bold))
                                        .foregroundColor(CustomizationsCSSTheme.pureBlack)
                                        .fixedSize(horizontal: false, vertical: true)
                                    Text("Xem và quản lý thông tin định danh thiết bị cùng dữ liệu cấp phép Anisette")
                                        .font(.system(size: 12.2, weight: .medium))
                                        .foregroundColor(CustomizationsCSSTheme.pureBlack)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer()
                                ZStack {
                                    Circle()
                                        .fill(CustomizationsCSSTheme.blue.opacity(0.14))
                                        .frame(width: 34, height: 34)
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundColor(CustomizationsCSSTheme.blue)
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                            .frame(minHeight: 54)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(CustomizationsBounceButtonStyle())
                        
                        divider
                        
                        SwiftUI.Button(role: .destructive) {
                            presentResetAdiDialog()
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("Đặt lại dữ liệu adi.pb")
                                        .font(.system(size: 15.5, weight: .bold))
                                        .foregroundColor(CustomizationsCSSTheme.magenta)
                                    Text("Xoá dữ liệu cấp phép Anisette cục bộ khỏi Chuỗi khóa bảo mật")
                                        .font(.system(size: 12.2, weight: .medium))
                                        .foregroundColor(CustomizationsCSSTheme.pureBlack)
                                }
                                Spacer()
                                ZStack {
                                    Circle()
                                        .fill(CustomizationsCSSTheme.magenta.opacity(0.14))
                                        .frame(width: 34, height: 34)
                                    Image(systemName: "trash.fill")
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundColor(CustomizationsCSSTheme.magenta)
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                            .frame(minHeight: 54)
                        }
                        .buttonStyle(CustomizationsBounceButtonStyle())
                    }
                }

                // Section 2: CÀI ĐẶT CHUNG
                generalSection

                // Section 3: XÁC MINH ỨNG DỤNG
                VStack(alignment: .leading, spacing: 10) {
                    sectionHeader(title: "XÁC MINH ỨNG DỤNG", icon: "checkmark.shield.fill")
                    
                    sectionCard {
                        toggleRow(title: "Tắt tất cả bước xác minh", isOn: Binding(
                            get: { appVerificationDisabled },
                            set: { newValue in
                                appVerificationDisabled = newValue
                                UserDefaults.standard.appVerificationDisabled = newValue
                            }
                        ))
                        
                        divider
                        
                        Group {
                            toggleRow(title: "Kiểm tra Mã định danh gói (ID ứng dụng)", isOn: Binding(
                                get: { isBundleIDVerificationEnabled },
                                set: { newValue in
                                    isBundleIDVerificationEnabled = newValue
                                    UserDefaults.standard.isBundleIDVerificationEnabled = newValue
                                }
                            ))
                            
                            divider
                            
                            toggleRow(title: "Kiểm tra phiên bản hệ điều hành iOS", isOn: Binding(
                                get: { isiOSVersionVerificationEnabled },
                                set: { newValue in
                                    isiOSVersionVerificationEnabled = newValue
                                    UserDefaults.standard.isiOSVersionVerificationEnabled = newValue
                                }
                            ))
                            
                            divider
                            
                            toggleRow(title: "Kiểm tra phiên bản ứng dụng", isOn: Binding(
                                get: { isAppVersionVerificationEnabled },
                                set: { newValue in
                                    isAppVersionVerificationEnabled = newValue
                                    UserDefaults.standard.isAppVersionVerificationEnabled = newValue
                                }
                            ))
                            
                            divider
                            
                            toggleRow(title: "Kiểm tra quyền truy cập ứng dụng", isOn: Binding(
                                get: { !permissionCheckingDisabled },
                                set: { newValue in
                                    permissionCheckingDisabled = !newValue
                                    UserDefaults.standard.permissionCheckingDisabled = !newValue
                                }
                            ))
                        }
                        .disabled(appVerificationDisabled)
                        .opacity(appVerificationDisabled ? 0.45 : 1.0)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 50)
        }
        .preferredColorScheme(.light)
        .background(CustomizationsCSSTheme.pageBackgroundGradient.ignoresSafeArea())
        .navigationTitle("")
        #if !os(tvOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.85)) {
                animateHero = true
            }
        }
        .task {
            isFreeAccount = (try? await AuthManager.shared.getAuthenticatedTeam())?.type == .free
        }
    }

    // MARK: - 🌈 HERO BANNER CHUẨN TAB CÀI ĐẶT (ĐỒNG BỘ KÍNH MỜ & VÒNG TRÒN TRANG TRÍ)
    private var heroBannerView: some View {
        ZStack(alignment: .topTrailing) {
            Circle()
                .fill(Color.white.opacity(0.12))
                .frame(width: 110, height: 110)
                .offset(x: 32, y: -42)

            VStack(spacing: 6) {
                HStack(spacing: 8) {
                    ZStack {
                        Circle()
                            .fill(Color.white.opacity(0.22))
                            .frame(width: 30, height: 30)
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundColor(.white)
                    }

                    Text("Tùy Chỉnh Người Dùng")
                        .font(.system(size: 22, weight: .heavy, design: .rounded))
                        .foregroundColor(CustomizationsCSSTheme.white)
                        .multilineTextAlignment(.center)
                        .shadow(color: Color.black.opacity(0.28), radius: 4, x: 0, y: 2)
                }

                Text("Thiết lập chuyên sâu quy trình cài đặt, xác minh và làm mới ứng dụng")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(CustomizationsCSSTheme.white.opacity(0.96))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            .padding(.vertical, 16)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity)
        }
        .background(CustomizationsCSSTheme.heroGradient)
        .clipShape(RoundedRectangle(cornerRadius: CustomizationsCSSTheme.cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: CustomizationsCSSTheme.cornerRadius, style: .continuous)
                .stroke(Color.white.opacity(0.32), lineWidth: 1.2)
        )
        .shadow(color: CustomizationsCSSTheme.blue.opacity(0.26), radius: 14, x: 0, y: 7)
        .opacity(animateHero ? 1.0 : 0.0)
        .offset(y: animateHero ? 0 : -10)
    }

    // MARK: - 🧩 THÀNH PHẦN GIAO DIỆN CHUẨN CSS TAB CÀI ĐẶT (ĐỒNG BỘ ICON BOX & GẠCH CHÂN GRADIENT 38x3.5PT)

    private func sectionHeader(title: String, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 7) {
                ZStack {
                    RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                        .fill(CustomizationsCSSTheme.blue.opacity(0.14))
                        .frame(width: 22, height: 22)
                    Image(systemName: icon)
                        .font(.system(size: 11.5, weight: .heavy))
                        .foregroundColor(CustomizationsCSSTheme.blue)
                }

                Text(title)
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .foregroundColor(CustomizationsCSSTheme.blue)
            }

            RoundedRectangle(cornerRadius: 1.75)
                .fill(CustomizationsCSSTheme.accentUnderlineGradient)
                .frame(width: 38, height: 3.5)
        }
        .padding(.horizontal, 4)
        .padding(.top, 4)
    }

    private func sectionCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 0) {
            content()
        }
        .background(CustomizationsCSSTheme.white)
        .clipShape(RoundedRectangle(cornerRadius: CustomizationsCSSTheme.cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: CustomizationsCSSTheme.cornerRadius, style: .continuous)
                .stroke(CustomizationsCSSTheme.border, lineWidth: 1.1)
        )
        .shadow(color: CustomizationsCSSTheme.cardShadow, radius: 14, x: 0, y: 6)
    }

    private func toggleRow(title: String, subtitle: String? = nil, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 15.5, weight: .bold))
                    .foregroundColor(CustomizationsCSSTheme.pureBlack)
                    .fixedSize(horizontal: false, vertical: true)
                if let subtitle = subtitle {
                    Text(subtitle)
                        .font(.system(size: 12.2, weight: .medium))
                        .foregroundColor(CustomizationsCSSTheme.pureBlack)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer()
            Toggle("", isOn: isOn)
                .labelsHidden()
                .tint(CustomizationsCSSTheme.blue)
                .shadow(color: CustomizationsCSSTheme.blue.opacity(0.28), radius: 6, x: 0, y: 3)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
        .frame(minHeight: 52)
    }

    // MARK: - ⚙️ CÀI ĐẶT CHUNG
    @ViewBuilder
    private var generalSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader(title: "CÀI ĐẶT CHUNG", icon: "gearshape.2.fill")
            
            sectionCard {
                toggleRow(title: "Tùy chỉnh tệp cấu hình Info.plist", isOn: Binding(
                    get: { customizeInfoPlist },
                    set: { newValue in
                        customizeInfoPlist = newValue
                        UserDefaults.standard.customizeInfoPlist = newValue
                    }
                ))
                
                divider
                
                /* [ĐÃ ẨN GIAO DIỆN: TÙY CHỈNH MÃ ĐỊNH DANH ỨNG DỤNG (ID) & TÙY CHỈNH TIỆN ÍCH MỞ RỘNG]
                toggleRow(title: "Tùy chỉnh Mã định danh ứng dụng (ID)", isOn: Binding(
                    get: { customizeInfoPlist ? true : customizeAppId },
                    set: { newValue in
                        customizeAppId = newValue
                        UserDefaults.standard.customizeAppId = newValue
                    }
                ))
                .disabled(customizeInfoPlist)
                .opacity(customizeInfoPlist ? 0.45 : 1.0)
                
                divider
                
                // Nút chọn Tiện ích mở rộng dạng Viên thuốc (Capsule) mở rộng chứa trọn 1 hàng tiếng Việt
                HStack(spacing: 10) {
                    Text("Tùy chỉnh Tiện ích mở rộng")
                        .font(.system(size: 15.5, weight: .bold))
                        .foregroundColor(CustomizationsCSSTheme.pureBlack)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)

                    Spacer(minLength: 6)

                    Menu {
                        ForEach(AppExtensionCustomization.allCases) { option in
                            SwiftUI.Button {
                                customizeAppExtensions = option
                                UserDefaults.standard.customizeAppExtensions = option
                            } label: {
                                HStack {
                                    Text(localizedOptionTitle(option.displayName))
                                    if customizeAppExtensions == option {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                    } label: {
                        capsuleMenuButtonLabel(text: localizedOptionTitle(customizeAppExtensions.displayName))
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .frame(minHeight: 54)
                
                divider
                */
                
                // Nút chọn Chế độ nhập tệp mặc định dạng Viên thuốc (Capsule) mở rộng chứa trọn 1 hàng tiếng Việt
                HStack(spacing: 10) {
                    Text("Chế độ nhập tệp mặc định")
                        .font(.system(size: 15.5, weight: .bold))
                        .foregroundColor(CustomizationsCSSTheme.pureBlack)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)

                    Spacer(minLength: 6)

                    Menu {
                        ForEach(AppImportSourceMode.allCases) { option in
                            SwiftUI.Button {
                                appImportSourceMode = option
                                UserDefaults.standard.appImportSourceMode = option
                            } label: {
                                HStack {
                                    Text(localizedOptionTitle(option.displayName))
                                    if appImportSourceMode == option {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                    } label: {
                        capsuleMenuButtonLabel(text: localizedOptionTitle(appImportSourceMode.displayName))
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .frame(minHeight: 54)
                
                divider

                toggleRow(
                    title: "Xác nhận trước khi cài đặt ứng dụng",
                    subtitle: "Hiển thị hộp thoại xác nhận trước khi cài đặt hoặc nhập tệp ứng dụng",
                    isOn: Binding(
                        get: { isInstallConfirmationEnabled },
                        set: { newValue in
                            isInstallConfirmationEnabled = newValue
                            UserDefaults.standard.isInstallConfirmationEnabled = newValue
                        }
                    )
                )
                
                divider

                toggleRow(
                    title: "Xoá tùy chỉnh khi gỡ cài đặt",
                    subtitle: "Đặt lại hồ sơ cấp phép, chứng chỉ tùy chỉnh và dữ liệu phụ khi xoá ứng dụng",
                    isOn: Binding(
                        get: { isClearCustomizationsOnUninstallEnabled },
                        set: { newValue in
                            isClearCustomizationsOnUninstallEnabled = newValue
                            UserDefaults.standard.isClearCustomizationsOnUninstallEnabled = newValue
                        }
                    )
                )
                
                divider

                toggleRow(
                    title: "Tự động mở ứng dụng sau khi cài xong",
                    subtitle: "Tự động khởi chạy ứng dụng ngay sau khi quá trình cài đặt hoàn tất",
                    isOn: Binding(
                        get: { isAutoLaunchAppAfterInstallEnabled },
                        set: { newValue in
                            isAutoLaunchAppAfterInstallEnabled = newValue
                            UserDefaults.standard.isAutoLaunchAppAfterInstallEnabled = newValue
                        }
                    )
                )
                
                divider
                
                toggleRow(
                    title: "Tự động sửa định danh Nhóm ứng dụng",
                    subtitle: isFreeAccount ? "Bắt buộc đối với tài khoản nhà phát triển miễn phí" : "Tự động sửa lỗi lệch chữ hoa/thường trong Nhóm ứng dụng",
                    isOn: Binding(
                        get: { isFreeAccount ? true : autoFixAppGroupIDs },
                        set: { newValue in
                            guard !isFreeAccount else { return }
                            autoFixAppGroupIDs = newValue
                            UserDefaults.standard.autoFixAppGroupIDs = newValue
                        }
                    )
                )
                .disabled(isFreeAccount)

                divider

                toggleRow(
                    title: "Tùy chỉnh Biểu tượng ứng dụng",
                    subtitle: "Hỏi chọn biểu tượng thay thế trước khi cài đặt",
                    isOn: Binding(
                        get: { customizeAppIcon },
                        set: { newValue in
                            customizeAppIcon = newValue
                            UserDefaults.standard.customizeAppIcon = newValue
                        }
                    )
                )
            }
        }
    }

    // Nhãn nút chọn kiểu viên thuốc tự động mở rộng chiều ngang để chứa trọn chữ tiếng Việt trên 1 hàng duy nhất
    private func capsuleMenuButtonLabel(text: String) -> some View {
        HStack(spacing: 6) {
            Text(text)
                .font(.system(size: 13.5, weight: .bold))
                .foregroundColor(CustomizationsCSSTheme.blue)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)

            Image(systemName: "chevron.up.chevron.down")
                .font(.system(size: 10.5, weight: .bold))
                .foregroundColor(CustomizationsCSSTheme.blue)
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 8)
        .frame(minWidth: 148)
        .fixedSize(horizontal: true, vertical: false)
        .background(CustomizationsCSSTheme.light)
        .clipShape(Capsule())
        .overlay(
            Capsule()
                .stroke(CustomizationsCSSTheme.blue.opacity(0.35), lineWidth: 1.2)
        )
        .shadow(color: CustomizationsCSSTheme.purple.opacity(0.14), radius: 6, x: 0, y: 3)
    }

    private var divider: some View {
        Rectangle()
            .fill(CustomizationsCSSTheme.border)
            .frame(height: 1)
            .padding(.horizontal, 20)
    }

    // MARK: - 🌐 BỘ TỪ ĐIỂN VIỆT HÓA CÁC TÙY CHỌN TIẾNG ANH ĐỘNG TỪ HỆ THỐNG
    private func localizedOptionTitle(_ rawTitle: String) -> String {
        let trimmed = rawTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let dictionary: [String: String] = [
            // AppExtensionCustomization & AppImportSourceMode
            "Prompt User": "Hỏi người dùng",
            "prompt user": "Hỏi người dùng",
            "Use Main Profile": "Dùng hồ sơ chính",
            "use main profile": "Dùng hồ sơ chính",
            "Ask": "Hỏi người dùng",
            "Always Ask": "Luôn hỏi",
            "Prompt": "Hỏi người dùng",
            "Keep": "Giữ nguyên",
            "Keep All": "Giữ tất cả",
            "Keep Extensions": "Giữ tiện ích",
            "Remove": "Xoá bỏ",
            "Remove All": "Xoá tất cả",
            "Remove Extensions": "Xoá tiện ích",
            "Register New": "Đăng ký hồ sơ mới",
            "Create Separate Profiles": "Tạo hồ sơ riêng",
            "Default": "Mặc định",
            "Automatic": "Tự động",
            "None": "Không dùng",
            "Off": "Tắt",
            "Disabled": "Đã tắt",
            "Enabled": "Đã bật",
            
            // AppImportSourceMode
            "Files": "Tệp (Files)",
            "File": "Tệp tin",
            "Files App": "Ứng dụng Tệp",
            "URL": "Liên kết URL",
            "Web URL": "Liên kết mạng",
            "Link": "Liên kết",
            "Both": "Hỏi người dùng"
        ]
        if let exactMatch = dictionary[trimmed] {
            return exactMatch
        }
        let lowercased = trimmed.lowercased()
        if lowercased == "prompt user" {
            return "Hỏi người dùng"
        }
        if lowercased == "use main profile" {
            return "Dùng hồ sơ chính"
        }
        return rawTitle
    }

    // MARK: - 🛠️ CÁC HÀM XỬ LÝ LOGIC HỆ THỐNG
    private func presentResetAdiDialog() {
        guard let top = UIApplication.shared.topViewController() else { return }
        let alertController = UIAlertController(
            title: "Đặt lại dữ liệu adi.pb",
            message: "Thao tác này sẽ đăng xuất ID Apple của bạn khỏi SideStore và xoá dữ liệu adi.pb đã cấp phép khỏi Chuỗi khóa bảo mật. Chứng chỉ ký hiện tại của bạn vẫn sẽ được giữ nguyên.",
            preferredStyle: .alert
        )
        let contentVC = ResetAdiAlertViewController()
        alertController.setValue(contentVC, forKey: "contentViewController")
        
        let cancelAction = UIAlertAction(title: "Huỷ", style: .cancel, handler: nil)
        let resetAction = UIAlertAction(title: "Đặt lại & Đăng xuất", style: .destructive) { _ in
            let keepHeaders = contentVC.isKeepHeadersChecked
            Task {
                await AuthManager.shared.signOut(keepCertificate: true, keepAnisetteData: false, keepAnisetteHeaders: keepHeaders)
                debugLog("Đã đặt lại adi.pb (giữ tiêu đề Anisette: \(keepHeaders)) và đăng xuất")
                if let topVC = UIApplication.shared.topViewController() {
                    let detail = keepHeaders
                        ? "Đã đăng xuất ID Apple. Bây giờ bạn có thể đăng nhập lại với dữ liệu cấp phép mới."
                        : "Đã đăng xuất ID Apple. Đã đặt lại adi.pb và cấu hình tiêu đề về mặc định."
                    ToastView(
                        text: "Đã xoá dữ liệu adi.pb!",
                        detailText: detail
                    ).show(in: topVC)
                }
            }
        }
        
        alertController.addAction(cancelAction)
        alertController.addAction(resetAction)
        top.present(alertController, animated: true, completion: nil)
    }
}
