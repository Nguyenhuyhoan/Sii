
//
//  NewsViewController.swift
//  AltStore
//

@preconcurrency import UIKit
import SwiftUI
import WebKit
import AVKit
import AVFoundation
import Combine
import ImageIO
import AuthenticationServices
import CryptoKit
import Security
import PhotosUI
import UniformTypeIdentifiers

// MARK: - LÁ CHẮN BẢO MẬT ẨN DANH TUYỆT ĐỐI (CHỐNG DỊCH NGƯỢC CHUỖI NHỊ PHÂN & GIẤU NGUỒN LƯU TRỮ)
private enum VaultStringShield {
    private static let mask: [UInt8] = [0x5A, 0xA5, 0x3C, 0xC3, 0x69, 0x96, 0x0F, 0xF0]

    @inline(__always)
    static func reveal(_ encoded: [UInt8]) -> String {
        var bytes = [UInt8]()
        bytes.reserveCapacity(encoded.count)
        for i in 0..<encoded.count {
            bytes.append(encoded[i] ^ mask[i % mask.count])
        }
        return String(decoding: bytes, as: UTF8.self)
    }

    // Định danh chủ sở hữu & hạ tầng đám mây đã được mã hoá XOR (không tồn tại chuỗi gốc trong binary)
    static var cloudOwner: String {
        reveal([0x14, 0xC2, 0x49, 0xBA, 0x0C, 0xF8, 0x67, 0x85, 0x23, 0xCD, 0x53, 0xA2, 0x07])
    }

    static var apiHost: String {
        reveal([0x3B, 0xD5, 0x55, 0xED, 0x0E, 0xFF, 0x7B, 0x98, 0x2F, 0xC7, 0x12, 0xA0, 0x06, 0xFB])
    }

    static var rawHost: String {
        reveal([0x28, 0xC4, 0x4B, 0xED, 0x0E, 0xFF, 0x7B, 0x98, 0x2F, 0xC7, 0x49, 0xB0, 0x0C, 0xE4, 0x6C, 0x9F, 0x34, 0xD1, 0x59, 0xED, 0x0A, 0xF9, 0x62])
    }

    static var uploadHost: String {
        reveal([0x2F, 0xD5, 0x50, 0xAC, 0x08, 0xF2, 0x7C, 0xDE, 0x3D, 0xCC, 0x48, 0xAB, 0x1C, 0xF4, 0x21, 0x93, 0x35, 0xC8])
    }

    static var webHost: String {
        reveal([0x3D, 0xCC, 0x48, 0xAB, 0x1C, 0xF4, 0x21, 0x93, 0x35, 0xC8])
    }

    static var iconsVault: String {
        reveal([0x33, 0xC6, 0x53, 0xAD, 0x1A])
    }
}

// MARK: - CẤU HÌNH HỆ THỐNG ĐÁM MÂY & LƯU TRỮ TỰ ĐỘNG XOAY VÒNG (Test -> Test1..Test10)
private enum ChatBackendConfig {
    static let netlifyTokenScriptURL: String = "https://hoaanhdao.netlify.app/script/chicken.shit"
    static let netlifyAllowedOrigin: String = "https://hoaanhdao.netlify.app"

    static var storageOwner: String { VaultStringShield.cloudOwner }
    static let configRepo: String = "Config"
    static let defaultBranch: String = "main"
    static let chatDataPath: String = "chat.txt"

    /// Hệ thống kho lưu trữ Ảnh, Video & Tệp tự động mở rộng: Test -> Test1 -> ... -> Test10
    static let mediaBaseRepoName: String = "Test"
    static let mediaMaxShardIndex: Int = 10
    static let mediaUploadFolder: String = "User"
    static let mediaReleaseTag: String = "user-uploads"

    /// Tối đa 100MB mỗi tệp / video
    static let maxAttachmentBytes: Int = 100 * 1024 * 1024
    /// Ngưỡng an toàn mỗi kho (~900MB) trước khi tự tạo kho kế tiếp
    static let repoSoftLimitKB: Int = 900 * 1024
    static let maxStoredMessages: Int = 200

    static let googleIOSClientID: String = "182947212341-3i3kdsddq74fus81amskhcs2c7n9iucf.apps.googleusercontent.com"
    static let realtimePingTopic: String = "hoaanhdao_config_chattxt_sync_v1"

    static var guideImage1URL: String {
        "https://\(VaultStringShield.rawHost)/\(storageOwner)/\(VaultStringShield.iconsVault)/main/IMG_2589.jpeg"
    }

    static var guideImage2URL: String {
        "https://\(VaultStringShield.rawHost)/\(storageOwner)/\(VaultStringShield.iconsVault)/main/IMG_2588.jpeg"
    }

    static var allCandidateMediaRepos: [String] {
        var list = [mediaBaseRepoName]
        for i in 1...mediaMaxShardIndex {
            list.append("\(mediaBaseRepoName)\(i)")
        }
        return list
    }

    static func isProtectedCloudHost(_ host: String?) -> Bool {
        guard let h = host?.lowercased() else { return false }
        return h == VaultStringShield.rawHost
            || h == VaultStringShield.webHost
            || h == VaultStringShield.apiHost
            || h.hasSuffix("githubusercontent.com")
    }
}

// MARK: - BỘ XỬ LÝ TÊN HIỂN THỊ TỪ GMAIL
private enum GmailDisplayNameFormatter {
    static func formatFromEmail(_ email: String, fallback: String = "member") -> String {
        let trimmed = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let prefix = trimmed.components(separatedBy: "@").first ?? trimmed

        let withoutDigits = prefix.unicodeScalars.filter { scalar in
            !CharacterSet.decimalDigits.contains(scalar)
        }
        let cleaned = String(String.UnicodeScalarView(withoutDigits))
            .trimmingCharacters(in: CharacterSet(charactersIn: "._- "))

        if !cleaned.isEmpty {
            return cleaned
        }

        let cleanFallbackScalars = fallback.lowercased()
            .components(separatedBy: "@").first?
            .unicodeScalars.filter { !CharacterSet.decimalDigits.contains($0) }
        if let scalars = cleanFallbackScalars {
            let fb = String(String.UnicodeScalarView(scalars)).trimmingCharacters(in: .whitespacesAndNewlines)
            if !fb.isEmpty { return fb }
        }
        return "user"
    }
}

// MARK: - THEME
private enum CSSTheme {
    static let uiWhite = UIColor.white
    static let uiBorder = UIColor(red: 220/255, green: 226/255, blue: 236/255, alpha: 1.0)
    static let uiBlue = UIColor(red: 0/255, green: 123/255, blue: 255/255, alpha: 1.0)
    static let bgGradientStartCG = UIColor(red: 243/255, green: 224/255, blue: 255/255, alpha: 1.0).cgColor
    static let bgGradientEndCG = UIColor(red: 224/255, green: 247/255, blue: 255/255, alpha: 1.0).cgColor

    static let primary = SwiftUI.Color(red: 0/255, green: 123/255, blue: 255/255)
    static let secondary = SwiftUI.Color(red: 111/255, green: 66/255, blue: 193/255)
    static let darkAccent = SwiftUI.Color(red: 111/255, green: 66/255, blue: 193/255)
    static let green = SwiftUI.Color(red: 40/255, green: 167/255, blue: 69/255)
    static let red = SwiftUI.Color(red: 220/255, green: 53/255, blue: 69/255)
    static let magenta = SwiftUI.Color(red: 255/255, green: 0/255, blue: 255/255)

    static let pinkGradientStart = SwiftUI.Color(red: 255/255, green: 90/255, blue: 165/255)
    static let pinkGradientEnd = SwiftUI.Color(red: 236/255, green: 38/255, blue: 143/255)

    static let pureBlack = SwiftUI.Color(red: 0/255, green: 0/255, blue: 0/255)
    static let darkText = SwiftUI.Color(red: 18/255, green: 24/255, blue: 38/255)
    static let subText = SwiftUI.Color(red: 95/255, green: 106/255, blue: 125/255)

    static let bgGradientStart = SwiftUI.Color(red: 243/255, green: 224/255, blue: 255/255)
    static let bgGradientEnd = SwiftUI.Color(red: 224/255, green: 247/255, blue: 255/255)

    static var pageBackgroundGradient: LinearGradient {
        LinearGradient(
            colors: [bgGradientStart, bgGradientEnd],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static let heroStart = SwiftUI.Color(red: 0/255, green: 123/255, blue: 255/255).opacity(0.96)
    static let heroEnd = SwiftUI.Color(red: 111/255, green: 66/255, blue: 193/255).opacity(0.94)

    static var heroGradient: LinearGradient {
        LinearGradient(
            colors: [heroStart, heroEnd],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static var accentBarGradient: LinearGradient {
        LinearGradient(
            colors: [primary, secondary],
            startPoint: .leading,
            endPoint: .trailing
        )
    }

    static var mediaFrameBorderGradient: LinearGradient {
        LinearGradient(
            colors: [
                primary.opacity(0.75),
                secondary.opacity(0.55),
                primary.opacity(0.75)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static let mediaFrameCornerRadius: CGFloat = 30
    static let mediaFrameLineWidth: CGFloat = 4.0

    static let chatImageCornerRadius: CGFloat = 22
    static let chatImageLineWidth: CGFloat = 3.0

    static let cornerRadius: CGFloat = 18.0
    static let innerCornerRadius: CGFloat = 14.0
    static let pageBackground = SwiftUI.Color(red: 243/255, green: 224/255, blue: 255/255)
    static let cardBackground = SwiftUI.Color.white
    static let cardHeaderBackground = SwiftUI.Color(red: 248/255, green: 249/255, blue: 250/255).opacity(0.95)
    static let innerRowBackground = SwiftUI.Color(red: 244/255, green: 247/255, blue: 254/255)
    static let border = SwiftUI.Color(red: 220/255, green: 226/255, blue: 236/255)
    static let innerBorder = SwiftUI.Color(red: 222/255, green: 229/255, blue: 240/255)
    static let shadow = SwiftUI.Color(red: 0/255, green: 123/255, blue: 255/255).opacity(0.09)
}

private final class CSSGradientBackgroundView: UIView {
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
        gradientLayer.colors = [CSSTheme.bgGradientStartCG, CSSTheme.bgGradientEndCG]
        gradientLayer.startPoint = CGPoint(x: 0.0, y: 0.0)
        gradientLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
    }
}

private struct CSSBounceButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some SwiftUI.View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.93 : 1.0)
            .opacity(configuration.isPressed ? 0.88 : 1.0)
            .animation(.spring(response: 0.24, dampingFraction: 0.68), value: configuration.isPressed)
    }
}

// MARK: - KHUNG HERO BANNER THÔNG MINH TÍCH HỢP SẴN 2 ICON NHỎ GỌN BÊN TRÁI & BÊN PHẢI
private enum NewsSegmentTab: Int, CaseIterable {
    case dashboard = 0
    case qaForum = 1
}

private struct IntegratedBannerSwitchHeader: SwiftUI.View {
    @Binding var activeTab: NewsSegmentTab
    let isOnline: Bool
    let isSignedIn: Bool
    let onTapSignOut: () -> Void
    @State private var isAppeared = false

    private var isQA: Bool {
        activeTab == .qaForum
    }

    var body: some SwiftUI.View {
        VStack(spacing: isQA ? 0 : 5) {
            HStack(spacing: 8) {
                // ICON TRÁI NHỎ GỌN TRONG KHUNG: TÍNH NĂNG & 4G
                BannerEmbeddedNavIcon(
                    systemName: "bolt.horizontal.circle.fill",
                    isSelected: activeTab == .dashboard,
                    showStatusDot: false,
                    isOnline: false,
                    accessibilityLabel: "Tính năng và 4G"
                ) {
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    withAnimation(.spring(response: 0.30, dampingFraction: 0.78)) {
                        activeTab = .dashboard
                    }
                }

                Spacer(minLength: 4)

                // TIÊU ĐỀ TRUNG TÂM
                HStack(spacing: 7) {
                    ZStack {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [CSSTheme.pinkGradientStart, CSSTheme.pinkGradientEnd],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: isQA ? 24 : 27, height: isQA ? 24 : 27)
                            .overlay(Circle().stroke(SwiftUI.Color.white.opacity(0.68), lineWidth: 1.1))

                        SwiftUI.Image(systemName: isQA ? "sparkles" : "shield.lefthalf.filled.badge.checkmark")
                            .font(.system(size: isQA ? 11.5 : 12.5, weight: .bold))
                            .foregroundColor(.white)
                    }

                    SwiftUI.Text(isQA ? "Hỏi Đáp" : "Tổng quan & Tính năng")
                        .font(.system(size: isQA ? 17.5 : 18.5, weight: .heavy, design: .rounded))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .shadow(color: .black.opacity(0.20), radius: 3, x: 0, y: 1.5)

                    if isQA && isSignedIn {
                        SwiftUI.Button(action: onTapSignOut) {
                            SwiftUI.Image(systemName: "rectangle.portrait.and.arrow.right")
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundColor(.white.opacity(0.92))
                                .frame(width: 24, height: 24)
                                .background(SwiftUI.Color.white.opacity(0.18))
                                .clipShape(Circle())
                        }
                        .buttonStyle(CSSBounceButtonStyle())
                        .accessibilityLabel("Đăng xuất")
                    }
                }

                Spacer(minLength: 4)

                // ICON PHẢI NHỎ GỌN TRONG KHUNG: HỎI ĐÁP
                BannerEmbeddedNavIcon(
                    systemName: "bubble.left.and.bubble.right.fill",
                    isSelected: activeTab == .qaForum,
                    showStatusDot: true,
                    isOnline: isOnline,
                    accessibilityLabel: "Hỏi Đáp"
                ) {
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    withAnimation(.spring(response: 0.30, dampingFraction: 0.78)) {
                        activeTab = .qaForum
                    }
                }
            }
            .padding(.horizontal, 11)

            if !isQA {
                SwiftUI.Text("Tự động làm mới ứng dụng qua 4G/5G & Hướng dẫn Phím tắt")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(.white.opacity(0.95))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .padding(.horizontal, 14)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, isQA ? 9 : 13)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: CSSTheme.cornerRadius, style: .continuous)
                    .fill(CSSTheme.heroGradient)

                GeometryReader { geo in
                    Circle()
                        .fill(SwiftUI.Color.white.opacity(0.11))
                        .frame(width: 110, height: 110)
                        .offset(x: geo.size.width - 70, y: -45)
                }
                .clipShape(RoundedRectangle(cornerRadius: CSSTheme.cornerRadius, style: .continuous))
            }
        )
        .overlay(
            RoundedRectangle(cornerRadius: CSSTheme.cornerRadius, style: .continuous)
                .stroke(SwiftUI.Color.white.opacity(0.34), lineWidth: 1.15)
        )
        .shadow(color: CSSTheme.primary.opacity(0.22), radius: 11, x: 0, y: 5)
        .opacity(isAppeared ? 1 : 0)
        .offset(y: isAppeared ? 0 : -8)
        .onAppear {
            withAnimation(.spring(response: 0.48, dampingFraction: 0.85)) {
                isAppeared = true
            }
        }
    }
}

/// Icon chuyển đổi nhỏ gọn (32pt) nằm khít và sang trọng ngay trong khung Banner
private struct BannerEmbeddedNavIcon: SwiftUI.View {
    let systemName: String
    let isSelected: Bool
    let showStatusDot: Bool
    let isOnline: Bool
    let accessibilityLabel: String
    let action: () -> Void

    var body: some SwiftUI.View {
        SwiftUI.Button(action: action) {
            ZStack(alignment: .topTrailing) {
                ZStack {
                    Circle()
                        .fill(
                            isSelected
                            ? SwiftUI.Color.white
                            : SwiftUI.Color.white.opacity(0.17)
                        )
                        .frame(width: 32, height: 32)
                        .overlay(
                            Circle()
                                .stroke(
                                    isSelected
                                    ? SwiftUI.Color.white
                                    : SwiftUI.Color.white.opacity(0.42),
                                    lineWidth: 1.15
                                )
                        )
                        .shadow(color: .black.opacity(isSelected ? 0.16 : 0.0), radius: 4, x: 0, y: 2)

                    SwiftUI.Image(systemName: systemName)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(isSelected ? CSSTheme.secondary : .white.opacity(0.92))
                }

                if showStatusDot {
                    Circle()
                        .fill(isOnline ? CSSTheme.green : SwiftUI.Color.orange)
                        .frame(width: 8.5, height: 8.5)
                        .overlay(Circle().stroke(SwiftUI.Color.white, lineWidth: 1.5))
                        .offset(x: 1, y: -1)
                }
            }
        }
        .buttonStyle(CSSBounceButtonStyle())
        .accessibilityLabel(accessibilityLabel)
    }
}

// MARK: - BỘ LƯU ĐỆM ẢNH, THUMBNAIL VIDEO & TẢI TỆP TRỰC TIẾP VỀ MÁY (KHÔNG QUA SAFARI)
private final class GuideImageCacheManager: @unchecked Sendable {
    static let shared = GuideImageCacheManager()
    private let cache = NSCache<NSString, UIImage>()
    private let session: URLSession
    private let lock = NSLock()
    private var inFlightTasks: [String: Task<UIImage?, Never>] = [:]

    private init() {
        cache.countLimit = 100
        cache.totalCostLimit = 90 * 1024 * 1024
        let config = URLSessionConfiguration.default
        config.requestCachePolicy = .returnCacheDataElseLoad
        config.urlCache = URLCache(memoryCapacity: 35 * 1024 * 1024, diskCapacity: 150 * 1024 * 1024)
        session = URLSession(configuration: config)
    }

    func cachedImage(for urlString: String) -> UIImage? {
        cache.object(forKey: urlString as NSString)
    }

    func storeImage(_ image: UIImage, for urlString: String) {
        cache.setObject(image, forKey: urlString as NSString)
    }

    func prefetchAllGuideImages() {
        let urls = [
            ChatBackendConfig.guideImage1URL,
            ChatBackendConfig.guideImage2URL,
            "https://i.ytimg.com/vi/j0Ng2cYvd1o/maxresdefault.jpg",
            "https://i.ytimg.com/vi/j0Ng2cYvd1o/hqdefault.jpg"
        ]
        for urlString in urls where cachedImage(for: urlString) == nil {
            Task.detached(priority: .utility) {
                _ = await Self.shared.loadAndDecodeImage(urlString: urlString)
            }
        }
    }

    func loadAndDecodeImage(urlString: String, maxDimension: CGFloat = 1200) async -> UIImage? {
        if let existing = cachedImage(for: urlString) {
            return existing
        }

        let task: Task<UIImage?, Never> = lock.withLock {
            if let existingTask = inFlightTasks[urlString] {
                return existingTask
            }
            let newTask = Task.detached(priority: .utility) { [weak self] () -> UIImage? in
                guard let self = self, let url = URL(string: urlString) else { return nil }
                defer {
                    self.lock.withLock {
                        _ = self.inFlightTasks.removeValue(forKey: urlString)
                    }
                }
                if let cached = self.cachedImage(for: urlString) {
                    return cached
                }
                do {
                    var req = URLRequest(url: url)
                    if url.host == VaultStringShield.rawHost,
                       let token = try? await NetlifyUnknowTokenResolver.shared.resolveCloudToken(),
                       !token.isEmpty {
                        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
                    }
                    let (data, response) = try await self.session.data(for: req)
                    if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode >= 400 {
                        return nil
                    }
                    let options: [CFString: Any] = [kCGImageSourceShouldCache: false]
                    guard let source = CGImageSourceCreateWithData(data as CFData, options as CFDictionary) else {
                        if let rawImage = UIImage(data: data) {
                            self.cache.setObject(rawImage, forKey: urlString as NSString)
                            return rawImage
                        }
                        return nil
                    }
                    let downsampleOptions: [CFString: Any] = [
                        kCGImageSourceCreateThumbnailFromImageAlways: true,
                        kCGImageSourceShouldCacheImmediately: true,
                        kCGImageSourceCreateThumbnailWithTransform: true,
                        kCGImageSourceThumbnailMaxPixelSize: maxDimension
                    ]
                    if let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, downsampleOptions as CFDictionary) {
                        let decoded = UIImage(cgImage: cgImage)
                        self.cache.setObject(decoded, forKey: urlString as NSString)
                        return decoded
                    }
                    if let fallback = UIImage(data: data)?.preparingForDisplay() {
                        self.cache.setObject(fallback, forKey: urlString as NSString)
                        return fallback
                    }
                    return nil
                } catch {
                    return nil
                }
            }
            inFlightTasks[urlString] = newTask
            return newTask
        }

        return await task.value
    }

    func generateRemoteVideoThumbnail(urlString: String) async -> UIImage? {
        let cacheKey = "vidthumb_\(urlString)"
        if let existing = cachedImage(for: cacheKey) {
            return existing
        }
        guard let url = URL(string: urlString) else { return nil }
        return await Task.detached(priority: .utility) { () -> UIImage? in
            let asset = AVURLAsset(url: url)
            let generator = AVAssetImageGenerator(asset: asset)
            generator.appliesPreferredTrackTransform = true
            generator.maximumSize = CGSize(width: 900, height: 900)
            let time = CMTime(seconds: 0.5, preferredTimescale: 600)
            if let cgImg = try? generator.copyCGImage(at: time, actualTime: nil) {
                let uiImg = UIImage(cgImage: cgImg)
                GuideImageCacheManager.shared.storeImage(uiImg, for: cacheKey)
                return uiImg
            }
            return nil
        }.value
    }
}

// MARK: - TRÌNH TẢI TỆP TRỰC TIẾP TRONG ỨNG DỤNG (KHÔNG BAO GIỜ MỞ SAFARI, GIẤU KÍN ĐƯỜNG DẪN GỐC)
private final class InAppDirectFileDownloader: NSObject, URLSessionDownloadDelegate {
    private var progressHandler: ((Double) -> Void)?
    private var completionHandler: ((Result<URL, Error>) -> Void)?
    private var targetFileName: String = "Tep_tai_ve"
    private lazy var session: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 300
        cfg.timeoutIntervalForResource = 900
        return URLSession(configuration: cfg, delegate: self, delegateQueue: .main)
    }()

    func startDownload(
        from urlString: String,
        preferredFileName: String,
        onProgress: @escaping (Double) -> Void,
        completion: @escaping (Result<URL, Error>) -> Void
    ) {
        guard let url = URL(string: urlString) else {
            completion(.failure(NSError(domain: "Download", code: -1, userInfo: [NSLocalizedDescriptionKey: "Tệp không hợp lệ."])))
            return
        }
        self.targetFileName = preferredFileName.isEmpty ? "Tep_dinh_kem" : preferredFileName
        self.progressHandler = onProgress
        self.completionHandler = completion

        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        let task = session.downloadTask(with: req)
        task.resume()
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        guard totalBytesExpectedToWrite > 0 else { return }
        let fraction = min(max(Double(totalBytesWritten) / Double(totalBytesExpectedToWrite), 0.0), 1.0)
        progressHandler?(fraction)
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        let cleanName = targetFileName.replacingOccurrences(of: "/", with: "_")
        let destFolder = FileManager.default.temporaryDirectory.appendingPathComponent("DirectDownloads", isDirectory: true)
        try? FileManager.default.createDirectory(at: destFolder, withIntermediateDirectories: true)
        let destURL = destFolder.appendingPathComponent(cleanName)

        if FileManager.default.fileExists(atPath: destURL.path) {
            try? FileManager.default.removeItem(at: destURL)
        }

        do {
            try FileManager.default.moveItem(at: location, to: destURL)
            completionHandler?(.success(destURL))
        } catch {
            completionHandler?(.failure(NSError(domain: "Download", code: -2, userInfo: [NSLocalizedDescriptionKey: "Không thể lưu tệp vào bộ nhớ máy."])))
        }
        session.finishTasksAndInvalidate()
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let error = error {
            completionHandler?(.failure(error))
            session.finishTasksAndInvalidate()
        }
    }

    @MainActor
    static func presentSaveOrShareSheet(for localFileURL: URL) {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let rootVC = scenes.flatMap({ $0.windows }).first(where: { $0.isKeyWindow })?.rootViewController else { return }

        var topVC = rootVC
        while let presented = topVC.presentedViewController {
            topVC = presented
        }

        let activityVC = UIActivityViewController(activityItems: [localFileURL], applicationActivities: nil)
        if let popover = activityVC.popoverPresentationController {
            popover.sourceView = topVC.view
            popover.sourceRect = CGRect(x: topVC.view.bounds.midX, y: topVC.view.bounds.midY, width: 1, height: 1)
            popover.permittedArrowDirections = []
        }
        topVC.present(activityVC, animated: true)
    }
}

@MainActor
private final class WebKitWarmupPool {
    static let shared = WebKitWarmupPool()
    let processPool = WKProcessPool()
    private init() {}
}

private enum CellularRefreshDefaultBootstrapper {
    private static let initializedKey = "com.sidestore.cellularRefresh.defaultEnabledInitialized"
    private static var didApply = false

    static func applyDefaultTrueIfNeeded() {
        guard !didApply else { return }
        didApply = true

        let defaults = UserDefaults.standard
        defaults.register(defaults: [
            #keyPath(UserDefaults.isCellularRefreshEnabled): true
        ])
        if !defaults.bool(forKey: initializedKey) {
            defaults.set(true, forKey: initializedKey)
            CellularRefreshManager.shared.setEnabled(true)
        }
    }
}

// MARK: - NEWS VIEW CONTROLLER
class NewsViewController: UICollectionViewController {
    var source: Source?
    private var floatingBackButton: UIButton?

    #if !os(tvOS)
    override var preferredStatusBarStyle: UIStatusBarStyle {
        return .darkContent
    }
    #endif

    init?(source: Source?, coder: NSCoder) {
        CellularRefreshDefaultBootstrapper.applyDefaultTrueIfNeeded()
        self.source = source
        super.init(coder: coder)
    }

    required init?(coder: NSCoder) {
        CellularRefreshDefaultBootstrapper.applyDefaultTrueIfNeeded()
        super.init(coder: coder)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        CellularRefreshDefaultBootstrapper.applyDefaultTrueIfNeeded()
        GuideImageCacheManager.shared.prefetchAllGuideImages()
        _ = WebKitWarmupPool.shared

        overrideUserInterfaceStyle = .light

        self.title = nil
        self.navigationItem.title = nil
        self.navigationController?.delegate = self
        self.navigationController?.setNavigationBarHidden(true, animated: false)
        #if !os(tvOS)
        self.navigationItem.largeTitleDisplayMode = .never
        self.navigationController?.interactivePopGestureRecognizer?.delegate = self
        self.navigationController?.interactivePopGestureRecognizer?.isEnabled = true
        if let tabAppearance = self.tabBarController?.tabBar.standardAppearance {
            tabAppearance.stackedLayoutAppearance.normal.badgeBackgroundColor = CSSTheme.uiBlue
            self.navigationController?.tabBarItem.scrollEdgeAppearance = tabAppearance
        }
        #endif

        let bgView = CSSGradientBackgroundView(frame: view.bounds)
        bgView.translatesAutoresizingMaskIntoConstraints = false
        view.insertSubview(bgView, at: 0)
        NSLayoutConstraint.activate([
            bgView.topAnchor.constraint(equalTo: view.topAnchor),
            bgView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            bgView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bgView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])

        self.view.backgroundColor = .clear
        self.collectionView.isHidden = true
        self.collectionView.isScrollEnabled = false
        self.collectionView.contentInsetAdjustmentBehavior = .never

        let hostingController = UIHostingController(rootView: NewsTwoTabsContainerView())
        hostingController.overrideUserInterfaceStyle = .light
        addChild(hostingController)
        hostingController.view.translatesAutoresizingMaskIntoConstraints = false
        hostingController.view.backgroundColor = .clear
        view.addSubview(hostingController.view)

        NSLayoutConstraint.activate([
            hostingController.view.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            hostingController.view.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
            hostingController.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            hostingController.view.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
        hostingController.didMove(toParent: self)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        self.navigationController?.setNavigationBarHidden(true, animated: animated)
    }
}

extension NewsViewController: UINavigationControllerDelegate, UIGestureRecognizerDelegate {
    func navigationController(_ navigationController: UINavigationController, willShow viewController: UIViewController, animated: Bool) {
        navigationController.setNavigationBarHidden(true, animated: false)
        viewController.title = nil
        viewController.navigationItem.title = nil
        #if !os(tvOS)
        viewController.navigationItem.largeTitleDisplayMode = .never
        #endif

        let isRoot = (viewController === navigationController.viewControllers.first)
        updateFloatingBackButton(in: navigationController, show: !isRoot)
    }

    private func updateFloatingBackButton(in nav: UINavigationController, show: Bool) {
        if !show && self.floatingBackButton == nil { return }

        if self.floatingBackButton == nil {
            let btn = UIButton(type: .system)
            btn.translatesAutoresizingMaskIntoConstraints = false

            let config = UIImage.SymbolConfiguration(pointSize: 15, weight: .bold)
            btn.setImage(UIImage(systemName: "chevron.left", withConfiguration: config), for: .normal)
            btn.tintColor = CSSTheme.uiBlue
            btn.backgroundColor = CSSTheme.uiWhite.withAlphaComponent(0.95)

            btn.layer.cornerRadius = 17
            btn.layer.borderWidth = 1.0
            btn.layer.borderColor = CSSTheme.uiBorder.cgColor
            btn.layer.shadowColor = UIColor.black.cgColor
            btn.layer.shadowOffset = CGSize(width: 0, height: 2)
            btn.layer.shadowRadius = 6
            btn.layer.shadowOpacity = 0.14

            btn.addTarget(self, action: #selector(handleFloatingBackTap), for: .touchUpInside)
            nav.view.addSubview(btn)

            NSLayoutConstraint.activate([
                btn.leadingAnchor.constraint(equalTo: nav.view.safeAreaLayoutGuide.leadingAnchor, constant: 16),
                btn.topAnchor.constraint(equalTo: nav.view.safeAreaLayoutGuide.topAnchor, constant: 6),
                btn.widthAnchor.constraint(equalToConstant: 34),
                btn.heightAnchor.constraint(equalToConstant: 34)
            ])

            self.floatingBackButton = btn
        }

        guard let btn = self.floatingBackButton else { return }
        nav.view.bringSubviewToFront(btn)

        UIView.animate(withDuration: 0.2) {
            btn.alpha = show ? 1.0 : 0.0
            btn.isHidden = !show
        }
    }

    @objc private func handleFloatingBackTap() {
        self.navigationController?.popViewController(animated: true)
    }

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        #if !os(tvOS)
        if gestureRecognizer === self.navigationController?.interactivePopGestureRecognizer {
            return (self.navigationController?.viewControllers.count ?? 0) > 1
        }
        #endif
        return true
    }
}

// MARK: - CONTAINER CHÍNH VỚI KHUNG BANNER TÍCH HỢP SẴN 2 ICON TRONG KHUNG
struct NewsTwoTabsContainerView: SwiftUI.View {
    @State private var activeTab: NewsSegmentTab = .dashboard
    @StateObject private var qaVM = CloudRealtimeQAViewModel()
    @State private var showSignOutConfirm = false

    var body: some SwiftUI.View {
        ZStack {
            // TAB 1: Tổng quan & Tính năng (Khung Banner nằm ngay đầu ScrollView, chứa sẵn 2 icon)
            SystemCheckDashboardView(
                activeTab: $activeTab,
                isOnline: qaVM.isConnected,
                isSignedIn: qaVM.currentUser != nil,
                onTapSignOut: { showSignOutConfirm = true }
            )
            .opacity(activeTab == .dashboard ? 1 : 0)
            .allowsHitTesting(activeTab == .dashboard)

            // TAB 2: Hỏi Đáp (Không có khung bao quanh tin nhắn - tin nhắn nổi trực tiếp trên nền phía sau)
            CloudQAForumView(
                vm: qaVM,
                activeTab: $activeTab,
                isTabSelected: activeTab == .qaForum,
                onTapSignOut: { showSignOutConfirm = true }
            )
            .opacity(activeTab == .qaForum ? 1 : 0)
            .allowsHitTesting(activeTab == .qaForum)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(SwiftUI.Color.clear)
        .preferredColorScheme(.light)
        .confirmationDialog(
            "Đăng xuất tài khoản Google khỏi Hỏi Đáp?",
            isPresented: $showSignOutConfirm,
            titleVisibility: .visible
        ) {
            SwiftUI.Button("Đăng xuất", role: .destructive) {
                qaVM.signOut()
            }
            SwiftUI.Button("Huỷ", role: .cancel) {}
        }
    }
}

// MARK: - Ô NHẬP TIN NHẮN ĐA DÒNG (HỖ TRỢ XUỐNG DÒNG TỰ NHIÊN)
private struct MultilineExpandingTextView: UIViewRepresentable {
    @Binding var text: String
    @Binding var dynamicHeight: CGFloat
    let placeholder: String
    let minHeight: CGFloat
    let maxHeight: CGFloat

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIView(context: Context) -> UITextView {
        let tv = UITextView()
        tv.delegate = context.coordinator
        tv.isScrollEnabled = false
        tv.backgroundColor = .clear
        tv.font = UIFont.systemFont(ofSize: 15, weight: .medium)
        tv.textColor = UIColor(red: 18/255, green: 24/255, blue: 38/255, alpha: 1.0)
        tv.tintColor = CSSTheme.uiBlue
        tv.returnKeyType = .default
        tv.textContainerInset = UIEdgeInsets(top: 9, left: 6, bottom: 9, right: 6)
        tv.textContainer.lineFragmentPadding = 0
        tv.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let placeholderLabel = UILabel()
        placeholderLabel.text = placeholder
        placeholderLabel.font = UIFont.systemFont(ofSize: 15, weight: .regular)
        placeholderLabel.textColor = UIColor(red: 140/255, green: 150/255, blue: 168/255, alpha: 1.0)
        placeholderLabel.translatesAutoresizingMaskIntoConstraints = false
        placeholderLabel.tag = 999
        tv.addSubview(placeholderLabel)

        NSLayoutConstraint.activate([
            placeholderLabel.leadingAnchor.constraint(equalTo: tv.leadingAnchor, constant: 7),
            placeholderLabel.topAnchor.constraint(equalTo: tv.topAnchor, constant: 9)
        ])

        placeholderLabel.isHidden = !text.isEmpty
        return tv
    }

    func updateUIView(_ uiView: UITextView, context: Context) {
        if uiView.text != text {
            uiView.text = text
        }
        if let ph = uiView.viewWithTag(999) as? UILabel {
            ph.isHidden = !uiView.text.isEmpty
        }
        Coordinator.recalculateHeight(view: uiView, parent: self)
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: MultilineExpandingTextView

        init(parent: MultilineExpandingTextView) {
            self.parent = parent
        }

        func textViewDidChange(_ textView: UITextView) {
            parent.text = textView.text
            if let ph = textView.viewWithTag(999) as? UILabel {
                ph.isHidden = !textView.text.isEmpty
            }
            Self.recalculateHeight(view: textView, parent: parent)
        }

        static func recalculateHeight(view: UITextView, parent: MultilineExpandingTextView) {
            let width = view.bounds.width > 0 ? view.bounds.width : UIScreen.main.bounds.width - 120
            let fittingSize = view.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
            let clamped = min(max(fittingSize.height, parent.minHeight), parent.maxHeight)
            let shouldScroll = fittingSize.height > parent.maxHeight
            if view.isScrollEnabled != shouldScroll {
                view.isScrollEnabled = shouldScroll
            }
            if abs(parent.dynamicHeight - clamped) > 0.5 {
                DispatchQueue.main.async {
                    parent.dynamicHeight = clamped
                }
            }
        }
    }
}

// MARK: - MODELS & KEYCHAIN LƯU TRỮ PHIÊN ĐĂNG NHẬP GOOGLE THẬT
enum VerifiedAuthProvider: String, Codable {
    case google = "Google"
}

struct VerifiedChatUser: Codable, Equatable {
    let uid: String
    let displayName: String
    let email: String
    let photoURL: String?
    let provider: VerifiedAuthProvider
}

struct PendingChatAttachment: Equatable {
    enum Kind: String, Equatable {
        case image
        case video
        case file
    }

    let kind: Kind
    let data: Data?
    let fileURL: URL?
    let fileSize: Int64
    let fileName: String
    let previewImage: UIImage?
    let durationText: String?

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: fileSize, countStyle: .file)
    }
}

struct LiveChatMessage: Identifiable, Codable, Equatable {
    let id: String
    let senderId: String
    let senderName: String
    let senderEmail: String
    let senderAvatar: String?
    let authProvider: String?
    let text: String
    let replyToName: String?
    let replyToText: String?
    let timestampMs: Int64
    var isDeleted: Bool? = nil

    var attachmentURL: String? = nil
    var attachmentType: String? = nil // "image" | "video" | "file"
    var attachmentName: String? = nil
    var attachmentSize: Int64? = nil

    var date: Date {
        Date(timeIntervalSince1970: TimeInterval(timestampMs) / 1000.0)
    }

    var cleanDisplayName: String {
        if !senderEmail.isEmpty {
            return GmailDisplayNameFormatter.formatFromEmail(senderEmail, fallback: senderName)
        }
        return GmailDisplayNameFormatter.formatFromEmail(senderName, fallback: senderName)
    }

    var replySummaryText: String {
        if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return text.replacingOccurrences(of: "\n", with: " ")
        }
        if attachmentType == "image" {
            return "[Hình ảnh]"
        }
        if attachmentType == "video" {
            return "[Video]"
        }
        if let name = attachmentName, !name.isEmpty {
            return "[Tệp] \(name)"
        }
        return "[Đính kèm]"
    }
}

private enum ChatKeychainStore {
    private static let service = "com.altstore.verifiedchat.google.session"
    private static let account = "current_google_verified_user"

    static func saveUser(_ user: VerifiedChatUser?) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)

        guard let user = user, let data = try? JSONEncoder().encode(user) else { return }
        var addQuery = query
        addQuery[kSecValueData as String] = data
        addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(addQuery as CFDictionary, nil)
    }

    static func loadUser() -> VerifiedChatUser? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess,
              let data = item as? Data,
              let loaded = try? JSONDecoder().decode(VerifiedChatUser.self, from: data) else {
            return nil
        }

        let formattedName = GmailDisplayNameFormatter.formatFromEmail(loaded.email, fallback: loaded.displayName)
        return VerifiedChatUser(
            uid: loaded.uid,
            displayName: formattedName,
            email: loaded.email,
            photoURL: loaded.photoURL,
            provider: .google
        )
    }
}

// MARK: - TRÌNH LẤY KHÓA ĐÁM MÂY TỪ NETLIFY
private actor NetlifyUnknowTokenResolver {
    static let shared = NetlifyUnknowTokenResolver()
    private var cachedToken: String? = nil
    private var lastFetchDate: Date = .distantPast

    func resolveCloudToken(forceRefresh: Bool = false) async throws -> String {
        if !forceRefresh,
           let token = cachedToken,
           !token.isEmpty,
           Date().timeIntervalSince(lastFetchDate) < 1800 {
            return token
        }

        guard let url = URL(string: ChatBackendConfig.netlifyTokenScriptURL) else {
            throw NSError(domain: "CloudAuth", code: -1, userInfo: [NSLocalizedDescriptionKey: "Cấu hình xác thực đám mây không hợp lệ."])
        }

        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        req.timeoutInterval = 15

        req.setValue(ChatBackendConfig.netlifyAllowedOrigin, forHTTPHeaderField: "Origin")
        req.setValue("\(ChatBackendConfig.netlifyAllowedOrigin)/", forHTTPHeaderField: "Referer")
        req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15", forHTTPHeaderField: "User-Agent")
        req.setValue("*/*", forHTTPHeaderField: "Accept")

        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw NSError(domain: "CloudAuth", code: -2, userInfo: [NSLocalizedDescriptionKey: "Không thể kết nối máy chủ xác thực."])
        }

        guard (200...299).contains(http.statusCode),
              let rawBody = String(data: data, encoding: .utf8) else {
            throw NSError(domain: "CloudAuth", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: "Máy chủ xác thực tạm thời bận (Mã \(http.statusCode))."])
        }

        if let extracted = Self.extractTokenVariable(from: rawBody) {
            self.cachedToken = extracted
            self.lastFetchDate = Date()
            return extracted
        }

        throw NSError(domain: "CloudAuth", code: -3, userInfo: [NSLocalizedDescriptionKey: "Không nhận được chứng chỉ kết nối hợp lệ."])
    }

    func invalidateToken() {
        cachedToken = nil
    }

    private static func extractTokenVariable(from text: String) -> String? {
        let p1 = #"unknow\s*[:=]\s*["'`]([^"'`\s]+)["'`]"#
        let p2 = #"(gh[pousr]_[A-Za-z0-9]{30,})"#
        let p3 = #"([A-Za-z0-9]+_pat_[A-Za-z0-9_]{30,})"#

        for pattern in [p1, p2, p3] {
            if let regex = try? NSRegularExpression(pattern: pattern, options: []),
               let match = regex.firstMatch(in: text, options: [], range: NSRange(text.startIndex..., in: text)),
               match.numberOfRanges > 1,
               let range = Range(match.range(at: 1), in: text) {
                let candidate = String(text[range]).trimmingCharacters(in: .whitespacesAndNewlines)
                if !candidate.isEmpty {
                    return candidate
                }
            }
        }
        return nil
    }
}

// MARK: - BỘ UPLOAD ĐÁM MÂY 100MB (ẢNH + VIDEO + FILE) + TỰ ĐỘNG XOAY VÒNG Test -> Test1..Test10 (GIẤU MỌI LỖI NHẠY CẢM)
private actor CloudMediaShardUploader {
    static let shared = CloudMediaShardUploader()

    private let directContentsLimitBytes = 20 * 1024 * 1024
    private var preferredShardStartIndex: Int = 0
    private var fullOrBlockedRepos: Set<String> = []
    private var cachedDefaultBranches: [String: String] = [:]
    private var cachedReleaseIDs: [String: Int] = [:]

    private struct ShardProbeStatus {
        let exists: Bool
        let defaultBranch: String
        let sizeKB: Int
        let isLocked: Bool
    }

    private var acceptHeaderValue: String {
        "application/vnd.\(VaultStringShield.reveal([0x3D, 0xCC, 0x48, 0xAB, 0x1C, 0xF4]))+json"
    }

    private var apiVersionHeaderName: String {
        "X-\(VaultStringShield.reveal([0x1D, 0xCC, 0x48, 0x8B, 0x1C, 0xF4]))-Api-Version"
    }

    private func probeShard(shardName: String, token: String) async throws -> ShardProbeStatus {
        let owner = ChatBackendConfig.storageOwner
        let apiHost = VaultStringShield.apiHost
        let url = URL(string: "https://\(apiHost)/repos/\(owner)/\(shardName)")!
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.timeoutInterval = 15
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue(acceptHeaderValue, forHTTPHeaderField: "Accept")
        req.setValue("2022-11-28", forHTTPHeaderField: apiVersionHeaderName)

        let (data, res) = try await URLSession.shared.data(for: req)
        guard let http = res as? HTTPURLResponse else {
            return ShardProbeStatus(exists: false, defaultBranch: "main", sizeKB: 0, isLocked: false)
        }

        if http.statusCode == 404 {
            return ShardProbeStatus(exists: false, defaultBranch: "main", sizeKB: 0, isLocked: false)
        }

        if http.statusCode == 200,
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            let branch = (json["default_branch"] as? String) ?? "main"
            let sizeKB = (json["size"] as? Int) ?? 0
            let archived = (json["archived"] as? Bool) ?? false
            let disabled = (json["disabled"] as? Bool) ?? false
            cachedDefaultBranches[shardName] = branch
            return ShardProbeStatus(exists: true, defaultBranch: branch, sizeKB: sizeKB, isLocked: archived || disabled)
        }

        return ShardProbeStatus(exists: false, defaultBranch: "main", sizeKB: 0, isLocked: false)
    }

    private func createShardAutomatically(shardName: String, token: String) async throws -> String {
        let apiHost = VaultStringShield.apiHost
        let createURL = URL(string: "https://\(apiHost)/user/repos")!
        var req = URLRequest(url: createURL)
        req.httpMethod = "POST"
        req.timeoutInterval = 25
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue(acceptHeaderValue, forHTTPHeaderField: "Accept")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("2022-11-28", forHTTPHeaderField: apiVersionHeaderName)

        let body: [String: Any] = [
            "name": shardName,
            "description": "Cloud media storage node",
            "private": false,
            "auto_init": true
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, res) = try await URLSession.shared.data(for: req)
        guard let http = res as? HTTPURLResponse else {
            throw NSError(domain: "CloudShard", code: -1, userInfo: [NSLocalizedDescriptionKey: "Mất kết nối khi mở rộng phân vùng lưu trữ."])
        }

        if http.statusCode == 201 || http.statusCode == 200 {
            let branch = ((try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["default_branch"] as? String) ?? "main"
            cachedDefaultBranches[shardName] = branch
            try? await Task.sleep(nanoseconds: 800_000_000)
            return branch
        }

        if http.statusCode == 422 {
            let probed = try await probeShard(shardName: shardName, token: token)
            if probed.exists {
                return probed.defaultBranch
            }
        }

        throw NSError(domain: "CloudShard", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: "Không thể khởi tạo phân vùng lưu trữ mới."])
    }

    private func resolveOrCreateReleaseID(shardName: String, defaultBranch: String, token: String) async throws -> Int {
        if let cached = cachedReleaseIDs[shardName] {
            return cached
        }

        let owner = ChatBackendConfig.storageOwner
        let apiHost = VaultStringShield.apiHost
        let tag = ChatBackendConfig.mediaReleaseTag

        let getURL = URL(string: "https://\(apiHost)/repos/\(owner)/\(shardName)/releases/tags/\(tag)")!
        var getReq = URLRequest(url: getURL)
        getReq.httpMethod = "GET"
        getReq.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        getReq.setValue(acceptHeaderValue, forHTTPHeaderField: "Accept")
        getReq.setValue("2022-11-28", forHTTPHeaderField: apiVersionHeaderName)

        let (getData, getRes) = try await URLSession.shared.data(for: getReq)
        if (getRes as? HTTPURLResponse)?.statusCode == 200,
           let json = try? JSONSerialization.jsonObject(with: getData) as? [String: Any],
           let id = json["id"] as? Int {
            cachedReleaseIDs[shardName] = id
            return id
        }

        let createURL = URL(string: "https://\(apiHost)/repos/\(owner)/\(shardName)/releases")!
        var postReq = URLRequest(url: createURL)
        postReq.httpMethod = "POST"
        postReq.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        postReq.setValue(acceptHeaderValue, forHTTPHeaderField: "Accept")
        postReq.setValue("application/json", forHTTPHeaderField: "Content-Type")
        postReq.setValue("2022-11-28", forHTTPHeaderField: apiVersionHeaderName)

        let body: [String: Any] = [
            "tag_name": tag,
            "target_commitish": defaultBranch,
            "name": "Media Storage Node",
            "body": "Automated binary storage.",
            "draft": false,
            "prerelease": false
        ]
        postReq.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (postData, postRes) = try await URLSession.shared.data(for: postReq)
        if let http = postRes as? HTTPURLResponse, (200...299).contains(http.statusCode),
           let json = try? JSONSerialization.jsonObject(with: postData) as? [String: Any],
           let id = json["id"] as? Int {
            cachedReleaseIDs[shardName] = id
            return id
        }

        throw NSError(domain: "CloudRelease", code: -10, userInfo: [NSLocalizedDescriptionKey: "Phân vùng lưu trữ tạm thời bận."])
    }

    func uploadAttachment(
        attachment: PendingChatAttachment,
        senderName: String
    ) async throws -> String {
        guard attachment.fileSize <= Int64(ChatBackendConfig.maxAttachmentBytes) else {
            throw NSError(domain: "CloudMedia", code: 413, userInfo: [NSLocalizedDescriptionKey: "Dung lượng vượt quá 100MB. Vui lòng chọn tệp/video từ 100MB trở xuống."])
        }

        var token = try await NetlifyUnknowTokenResolver.shared.resolveCloudToken()
        let candidates = ChatBackendConfig.allCandidateMediaRepos
        let sanitizedOriginal = Self.sanitizeFileName(attachment.fileName)
        let timestamp = Int64(Date().timeIntervalSince1970 * 1000)
        let shortID = UUID().uuidString.prefix(5).lowercased()
        let uniqueFileName = "\(timestamp)_\(shortID)_\(sanitizedOriginal)"

        for index in preferredShardStartIndex..<candidates.count {
            let shardName = candidates[index]
            if fullOrBlockedRepos.contains(shardName) {
                continue
            }

            do {
                let status = try await probeShard(shardName: shardName, token: token)
                let activeBranch: String

                if status.exists {
                    if status.isLocked || status.sizeKB >= ChatBackendConfig.repoSoftLimitKB {
                        fullOrBlockedRepos.insert(shardName)
                        preferredShardStartIndex = max(preferredShardStartIndex, index + 1)
                        continue
                    }
                    activeBranch = status.defaultBranch
                } else {
                    activeBranch = try await createShardAutomatically(shardName: shardName, token: token)
                }

                let uploadedURL: String
                // Video luôn ưu tiên stream thẳng lên Release CDN để tua & phát mượt mà và không tốn RAM
                if attachment.kind == .video || attachment.fileSize >= Int64(directContentsLimitBytes) || attachment.data == nil {
                    uploadedURL = try await streamBinaryToRelease(
                        shardName: shardName,
                        defaultBranch: activeBranch,
                        attachment: attachment,
                        uniqueFileName: uniqueFileName,
                        token: &token
                    )
                } else if let smallData = attachment.data {
                    do {
                        uploadedURL = try await uploadSmallDataToFolder(
                            shardName: shardName,
                            branch: activeBranch,
                            data: smallData,
                            uniqueFileName: uniqueFileName,
                            senderName: senderName,
                            token: &token
                        )
                    } catch {
                        uploadedURL = try await streamBinaryToRelease(
                            shardName: shardName,
                            defaultBranch: activeBranch,
                            attachment: attachment,
                            uniqueFileName: uniqueFileName,
                            token: &token
                        )
                    }
                } else {
                    throw NSError(domain: "CloudMedia", code: -3, userInfo: [NSLocalizedDescriptionKey: "Dữ liệu đính kèm không hợp lệ."])
                }

                preferredShardStartIndex = index
                return uploadedURL

            } catch let err as NSError {
                let shouldFailover = [403, 404, 409, 413, 422, 500, 502, 503, 507, -10].contains(err.code)
                if shouldFailover && index < candidates.count - 1 {
                    fullOrBlockedRepos.insert(shardName)
                    preferredShardStartIndex = index + 1
                    continue
                } else {
                    throw NSError(domain: "CloudMedia", code: err.code, userInfo: [NSLocalizedDescriptionKey: "Không thể tải tệp lên đám mây lúc này. Vui lòng thử lại."])
                }
            }
        }

        throw NSError(
            domain: "CloudMedia",
            code: 507,
            userInfo: [NSLocalizedDescriptionKey: "Tất cả các phân vùng đám mây hiện đã đầy."]
        )
    }

    private func streamBinaryToRelease(
        shardName: String,
        defaultBranch: String,
        attachment: PendingChatAttachment,
        uniqueFileName: String,
        token: inout String
    ) async throws -> String {
        let fileURLToStream: URL
        var tempCreatedURL: URL? = nil

        if let existingURL = attachment.fileURL {
            fileURLToStream = existingURL
        } else if let rawData = attachment.data {
            let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(uniqueFileName)
            try rawData.write(to: tmp)
            fileURLToStream = tmp
            tempCreatedURL = tmp
        } else {
            throw NSError(domain: "CloudMedia", code: -4, userInfo: [NSLocalizedDescriptionKey: "Không tìm thấy tệp cần tải lên."])
        }

        defer {
            if let tmp = tempCreatedURL {
                try? FileManager.default.removeItem(at: tmp)
            }
        }

        let owner = ChatBackendConfig.storageOwner
        let uploadHost = VaultStringShield.uploadHost
        let webHost = VaultStringShield.webHost

        let mimeType: String = {
            let ext = (uniqueFileName as NSString).pathExtension.lowercased()
            switch ext {
            case "mp4", "m4v": return "video/mp4"
            case "mov": return "video/quicktime"
            default: return "application/octet-stream"
            }
        }()

        for attempt in 0..<2 {
            let releaseID = try await resolveOrCreateReleaseID(shardName: shardName, defaultBranch: defaultBranch, token: token)
            var comps = URLComponents(string: "https://\(uploadHost)/repos/\(owner)/\(shardName)/releases/\(releaseID)/assets")!
            comps.queryItems = [URLQueryItem(name: "name", value: uniqueFileName)]

            var req = URLRequest(url: comps.url!)
            req.httpMethod = "POST"
            req.timeoutInterval = 600
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            req.setValue(acceptHeaderValue, forHTTPHeaderField: "Accept")
            req.setValue(mimeType, forHTTPHeaderField: "Content-Type")
            req.setValue("\(attachment.fileSize)", forHTTPHeaderField: "Content-Length")
            req.setValue("2022-11-28", forHTTPHeaderField: apiVersionHeaderName)

            let (resData, response) = try await URLSession.shared.upload(for: req, fromFile: fileURLToStream)
            guard let http = response as? HTTPURLResponse else {
                throw NSError(domain: "CloudMedia", code: -1, userInfo: [NSLocalizedDescriptionKey: "Mất kết nối mạng khi đang tải dữ liệu."])
            }

            if http.statusCode == 201 || http.statusCode == 200 {
                if let json = try? JSONSerialization.jsonObject(with: resData) as? [String: Any],
                   let browserDownloadURL = json["browser_download_url"] as? String,
                   !browserDownloadURL.isEmpty {
                    return browserDownloadURL
                }
                return "https://\(webHost)/\(owner)/\(shardName)/releases/download/\(ChatBackendConfig.mediaReleaseTag)/\(uniqueFileName)"
            } else if http.statusCode == 401 && attempt == 0 {
                cachedReleaseIDs.removeValue(forKey: shardName)
                await NetlifyUnknowTokenResolver.shared.invalidateToken()
                token = try await NetlifyUnknowTokenResolver.shared.resolveCloudToken(forceRefresh: true)
                continue
            } else {
                throw NSError(domain: "CloudMedia", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: "Máy chủ lưu trữ từ chối tệp (Mã \(http.statusCode))."])
            }
        }

        throw NSError(domain: "CloudMedia", code: -2, userInfo: [NSLocalizedDescriptionKey: "Tải tệp lên không thành công."])
    }

    private func uploadSmallDataToFolder(
        shardName: String,
        branch: String,
        data: Data,
        uniqueFileName: String,
        senderName: String,
        token: inout String
    ) async throws -> String {
        let owner = ChatBackendConfig.storageOwner
        let apiHost = VaultStringShield.apiHost
        let rawHost = VaultStringShield.rawHost
        let encodedFileName = uniqueFileName.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? uniqueFileName
        let repoPath = "\(ChatBackendConfig.mediaUploadFolder)/\(encodedFileName)"
        let apiURL = URL(string: "https://\(apiHost)/repos/\(owner)/\(shardName)/contents/\(repoPath)")!

        for attempt in 0..<2 {
            var putReq = URLRequest(url: apiURL)
            putReq.httpMethod = "PUT"
            putReq.timeoutInterval = 90
            putReq.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            putReq.setValue(acceptHeaderValue, forHTTPHeaderField: "Accept")
            putReq.setValue("application/json", forHTTPHeaderField: "Content-Type")
            putReq.setValue("2022-11-28", forHTTPHeaderField: apiVersionHeaderName)

            let body: [String: Any] = [
                "message": "Media from \(senderName)",
                "content": data.base64EncodedString(),
                "branch": branch
            ]
            putReq.httpBody = try JSONSerialization.data(withJSONObject: body)

            let (resData, response) = try await URLSession.shared.data(for: putReq)
            guard let http = response as? HTTPURLResponse else {
                throw NSError(domain: "CloudMedia", code: -1, userInfo: [NSLocalizedDescriptionKey: "Mất kết nối mạng khi tải ảnh."])
            }

            if http.statusCode == 200 || http.statusCode == 201 {
                if let json = try? JSONSerialization.jsonObject(with: resData) as? [String: Any],
                   let contentObj = json["content"] as? [String: Any],
                   let downloadURL = contentObj["download_url"] as? String,
                   !downloadURL.isEmpty {
                    return downloadURL
                }
                return "https://\(rawHost)/\(owner)/\(shardName)/\(branch)/\(ChatBackendConfig.mediaUploadFolder)/\(encodedFileName)"
            } else if http.statusCode == 401 && attempt == 0 {
                await NetlifyUnknowTokenResolver.shared.invalidateToken()
                token = try await NetlifyUnknowTokenResolver.shared.resolveCloudToken(forceRefresh: true)
                continue
            } else {
                throw NSError(domain: "CloudMedia", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: "Tải ảnh thất bại (Mã \(http.statusCode))."])
            }
        }

        throw NSError(domain: "CloudMedia", code: -2, userInfo: [NSLocalizedDescriptionKey: "Tải ảnh thất bại."])
    }

    private static func sanitizeFileName(_ name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "file.bin" }
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "._-"))
        let cleanedScalars = trimmed.unicodeScalars.map { allowed.contains($0) ? Character($0) : Character("_") }
        let result = String(cleanedScalars)
        return String(result.suffix(65))
    }
}

// MARK: - LƯU TRỮ DỮ LIỆU HỎI ĐÁP ĐÁM MÂY (ẨN DANH HOÀN TOÀN)
private struct CloudFileResponse: Decodable {
    let sha: String
    let content: String?
    let encoding: String?
}

private actor CloudQADataRepository {
    static let shared = CloudQADataRepository()

    private var lastETag: String? = nil
    private var lastKnownSHA: String? = nil
    private var cachedMessages: [LiveChatMessage] = []

    private var acceptHeaderValue: String {
        "application/vnd.\(VaultStringShield.reveal([0x3D, 0xCC, 0x48, 0xAB, 0x1C, 0xF4]))+json"
    }

    private var apiVersionHeaderName: String {
        "X-\(VaultStringShield.reveal([0x1D, 0xCC, 0x48, 0x8B, 0x1C, 0xF4]))-Api-Version"
    }

    private var contentsAPIURL: URL {
        let owner = ChatBackendConfig.storageOwner
        let apiHost = VaultStringShield.apiHost
        var comps = URLComponents(string: "https://\(apiHost)/repos/\(owner)/\(ChatBackendConfig.configRepo)/contents/\(ChatBackendConfig.chatDataPath)")!
        comps.queryItems = [URLQueryItem(name: "ref", value: ChatBackendConfig.defaultBranch)]
        return comps.url!
    }

    private var rawFallbackURL: URL {
        let owner = ChatBackendConfig.storageOwner
        let rawHost = VaultStringShield.rawHost
        return URL(string: "https://\(rawHost)/\(owner)/\(ChatBackendConfig.configRepo)/\(ChatBackendConfig.defaultBranch)/\(ChatBackendConfig.chatDataPath)?t=\(Int(Date().timeIntervalSince1970))")!
    }

    func fetchMessages(forceIgnoreETag: Bool = false) async throws -> [LiveChatMessage] {
        let token = try? await NetlifyUnknowTokenResolver.shared.resolveCloudToken()

        var req = URLRequest(url: contentsAPIURL)
        req.httpMethod = "GET"
        req.cachePolicy = .reloadIgnoringLocalCacheData
        req.setValue(acceptHeaderValue, forHTTPHeaderField: "Accept")
        req.setValue("2022-11-28", forHTTPHeaderField: apiVersionHeaderName)
        if let token = token, !token.isEmpty {
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        if !forceIgnoreETag, let etag = lastETag {
            req.setValue(etag, forHTTPHeaderField: "If-None-Match")
        }

        let (data, response) = try await URLSession.shared.data(for: req)
        if let http = response as? HTTPURLResponse {
            if http.statusCode == 304 {
                return cachedMessages
            }
            if http.statusCode == 404 {
                lastKnownSHA = nil
                cachedMessages = []
                return []
            }
            if http.statusCode == 401 {
                await NetlifyUnknowTokenResolver.shared.invalidateToken()
            }
            if http.statusCode == 200 {
                if let newETag = http.value(forHTTPHeaderField: "ETag") {
                    self.lastETag = newETag
                }
                let fileObj = try JSONDecoder().decode(CloudFileResponse.self, from: data)
                self.lastKnownSHA = fileObj.sha
                let textContent = Self.decodeBase64Payload(fileObj.content ?? "")
                let parsed = Self.parseChatTxt(textContent)
                self.cachedMessages = parsed
                return parsed
            }
        }

        let (rawData, rawRes) = try await URLSession.shared.data(from: rawFallbackURL)
        if let http = rawRes as? HTTPURLResponse, http.statusCode == 200,
           let rawText = String(data: rawData, encoding: .utf8) {
            let parsed = Self.parseChatTxt(rawText)
            self.cachedMessages = parsed
            return parsed
        }

        return cachedMessages
    }

    func mutateChatTxt(
        commitMessage: String,
        mutator: @Sendable ([LiveChatMessage]) -> [LiveChatMessage]
    ) async throws -> [LiveChatMessage] {
        var token = try await NetlifyUnknowTokenResolver.shared.resolveCloudToken()
        let owner = ChatBackendConfig.storageOwner
        let apiHost = VaultStringShield.apiHost

        for attempt in 0..<3 {
            let currentSnapshot = try await fetchLatestContentAndSHA(token: token)
            var updatedList = mutator(currentSnapshot.messages)
            updatedList.sort { $0.timestampMs < $1.timestampMs }
            if updatedList.count > ChatBackendConfig.maxStoredMessages {
                updatedList = Array(updatedList.suffix(ChatBackendConfig.maxStoredMessages))
            }

            let serializedTxt = Self.serializeChatTxt(updatedList)
            let base64Content = Data(serializedTxt.utf8).base64EncodedString()

            let putURL = URL(string: "https://\(apiHost)/repos/\(owner)/\(ChatBackendConfig.configRepo)/contents/\(ChatBackendConfig.chatDataPath)")!
            var putReq = URLRequest(url: putURL)
            putReq.httpMethod = "PUT"
            putReq.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            putReq.setValue(acceptHeaderValue, forHTTPHeaderField: "Accept")
            putReq.setValue("application/json", forHTTPHeaderField: "Content-Type")
            putReq.setValue("2022-11-28", forHTTPHeaderField: apiVersionHeaderName)

            var body: [String: Any] = [
                "message": commitMessage,
                "content": base64Content,
                "branch": ChatBackendConfig.defaultBranch
            ]
            if let sha = currentSnapshot.sha {
                body["sha"] = sha
            }
            putReq.httpBody = try JSONSerialization.data(withJSONObject: body)

            let (resData, res) = try await URLSession.shared.data(for: putReq)
            guard let http = res as? HTTPURLResponse else {
                throw NSError(domain: "CloudQA", code: -1, userInfo: [NSLocalizedDescriptionKey: "Mất kết nối tới máy chủ Hỏi Đáp."])
            }

            if http.statusCode == 200 || http.statusCode == 201 {
                if let json = try? JSONSerialization.jsonObject(with: resData) as? [String: Any],
                   let contentDict = json["content"] as? [String: Any],
                   let newSHA = contentDict["sha"] as? String {
                    self.lastKnownSHA = newSHA
                }
                self.lastETag = nil
                self.cachedMessages = updatedList
                return updatedList
            } else if http.statusCode == 409 || http.statusCode == 422 {
                try? await Task.sleep(nanoseconds: UInt64(250_000_000 * (attempt + 1)))
                continue
            } else if http.statusCode == 401 {
                await NetlifyUnknowTokenResolver.shared.invalidateToken()
                token = try await NetlifyUnknowTokenResolver.shared.resolveCloudToken(forceRefresh: true)
                continue
            } else {
                throw NSError(domain: "CloudQA", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: "Máy chủ đang bận, vui lòng gửi lại sau giây lát."])
            }
        }

        throw NSError(domain: "CloudQA", code: 409, userInfo: [NSLocalizedDescriptionKey: "Đang có nhiều phản hồi cùng lúc, vui lòng bấm gửi lại."])
    }

    private func fetchLatestContentAndSHA(token: String) async throws -> (messages: [LiveChatMessage], sha: String?) {
        var req = URLRequest(url: contentsAPIURL)
        req.httpMethod = "GET"
        req.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue(acceptHeaderValue, forHTTPHeaderField: "Accept")
        req.setValue("2022-11-28", forHTTPHeaderField: apiVersionHeaderName)

        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            return (cachedMessages, lastKnownSHA)
        }
        if http.statusCode == 404 {
            return ([], nil)
        }
        if http.statusCode == 200 {
            let fileObj = try JSONDecoder().decode(CloudFileResponse.self, from: data)
            let decoded = Self.decodeBase64Payload(fileObj.content ?? "")
            return (Self.parseChatTxt(decoded), fileObj.sha)
        }
        return (cachedMessages, lastKnownSHA)
    }

    private static func decodeBase64Payload(_ rawBase64: String) -> String {
        let cleaned = rawBase64.replacingOccurrences(of: "\n", with: "").replacingOccurrences(of: "\r", with: "")
        guard let data = Data(base64Encoded: cleaned),
              let text = String(data: data, encoding: .utf8) else {
            return ""
        }
        return text
    }

    static func parseChatTxt(_ content: String) -> [LiveChatMessage] {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        let decoder = JSONDecoder()

        if trimmed.hasPrefix("["),
           let data = trimmed.data(using: .utf8),
           let array = try? decoder.decode([LiveChatMessage].self, from: data) {
            return array.filter { $0.isDeleted != true }.sorted { $0.timestampMs < $1.timestampMs }
        }

        var list: [LiveChatMessage] = []
        let lines = trimmed.components(separatedBy: .newlines)
        for line in lines {
            let cleanLine = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard cleanLine.hasPrefix("{") else { continue }
            if let lineData = cleanLine.data(using: .utf8),
               let msg = try? decoder.decode(LiveChatMessage.self, from: lineData),
               msg.isDeleted != true {
                list.append(msg)
            }
        }
        list.sort { $0.timestampMs < $1.timestampMs }
        return list
    }

    static func serializeChatTxt(_ messages: [LiveChatMessage]) -> String {
        let encoder = JSONEncoder()
        var lines: [String] = []
        for msg in messages where msg.isDeleted != true {
            if let data = try? encoder.encode(msg),
               let jsonLine = String(data: data, encoding: .utf8) {
                lines.append(jsonLine)
            }
        }
        return lines.joined(separator: "\n") + (lines.isEmpty ? "" : "\n")
    }
}

// MARK: - HELPER GOOGLE OAUTH 2.0 (PKCE)
private enum OAuthPKCEHelper {
    static func generateCodeVerifier() -> String {
        var bytes = [UInt8](repeating: 0, count: 32)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return Data(bytes).base64URLEncodedString()
    }

    static func generateCodeChallenge(from verifier: String) -> String {
        let digest = SHA256.hash(data: Data(verifier.utf8))
        return Data(digest).base64URLEncodedString()
    }

    static func reversedClientScheme(from clientID: String) -> String? {
        let trimmed = clientID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let parts = trimmed.components(separatedBy: ".")
        guard parts.count >= 2 else { return nil }
        return parts.reversed().joined(separator: ".")
    }
}

private extension Data {
    func base64URLEncodedString() -> String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}

private final class GoogleAuthWindowAnchorProvider: NSObject, ASWebAuthenticationPresentationContextProviding {
    static let shared = GoogleAuthWindowAnchorProvider()

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        for scene in scenes {
            if let win = scene.windows.first(where: { $0.isKeyWindow }) {
                return win
            }
        }
        return ASPresentationAnchor()
    }
}

// MARK: - XỬ LÝ ẢNH & VIDEO TRƯỚC KHI UPLOAD
private enum ChatMediaPreparer {
    static func compressForUpload(_ image: UIImage, maxDimension: CGFloat = 1560, quality: CGFloat = 0.80) -> Data? {
        let size = image.size
        let maxSide = max(size.width, size.height)
        let targetImage: UIImage

        if maxSide > maxDimension && maxSide > 0 {
            let ratio = maxDimension / maxSide
            let newSize = CGSize(width: floor(size.width * ratio), height: floor(size.height * ratio))
            let renderer = UIGraphicsImageRenderer(size: newSize)
            targetImage = renderer.image { _ in
                image.draw(in: CGRect(origin: .zero, size: newSize))
            }
        } else {
            targetImage = image
        }

        return targetImage.jpegData(compressionQuality: quality)
    }

    static func extractVideoThumbnailAndDuration(from fileURL: URL) -> (thumbnail: UIImage?, durationText: String?) {
        let asset = AVURLAsset(url: fileURL)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 900, height: 900)

        let thumb: UIImage?
        if let cgImage = try? generator.copyCGImage(at: CMTime(seconds: 0.2, preferredTimescale: 600), actualTime: nil) {
            thumb = UIImage(cgImage: cgImage)
        } else {
            thumb = nil
        }

        let seconds = Int(round(CMTimeGetSeconds(asset.duration)))
        let durStr: String?
        if seconds > 0 {
            let mins = seconds / 60
            let secs = seconds % 60
            durStr = String(format: "%d:%02d", mins, secs)
        } else {
            durStr = nil
        }

        return (thumb, durStr)
    }
}

// MARK: - PICKERS: CHỌN ẢNH + VIDEO TỪ THƯ VIỆN & CHỌN TỆP TỚI 100MB
private struct ChatMediaLibraryPickerSheet: UIViewControllerRepresentable {
    var onSelectImage: (UIImage, String) -> Void
    var onSelectVideo: (URL, Int64, String, UIImage?, String?) -> Void
    var onError: (String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onSelectImage: onSelectImage, onSelectVideo: onSelectVideo, onError: onError)
    }

    func makeUIViewController(context: Context) -> PHPickerViewController {
        var config = PHPickerConfiguration(photoLibrary: .shared())
        config.filter = .any(of: [.images, .videos])
        config.selectionLimit = 1
        config.preferredAssetRepresentationMode = .current
        let picker = PHPickerViewController(configuration: config)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: PHPickerViewController, context: Context) {}

    final class Coordinator: NSObject, PHPickerViewControllerDelegate {
        let onSelectImage: (UIImage, String) -> Void
        let onSelectVideo: (URL, Int64, String, UIImage?, String?) -> Void
        let onError: (String) -> Void

        init(
            onSelectImage: @escaping (UIImage, String) -> Void,
            onSelectVideo: @escaping (URL, Int64, String, UIImage?, String?) -> Void,
            onError: @escaping (String) -> Void
        ) {
            self.onSelectImage = onSelectImage
            self.onSelectVideo = onSelectVideo
            self.onError = onError
        }

        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            picker.dismiss(animated: true)
            guard let provider = results.first?.itemProvider else { return }

            // Kiểm tra Video trước
            if provider.hasItemConformingToTypeIdentifier(UTType.movie.identifier) {
                let suggested = provider.suggestedName ?? "video"
                provider.loadFileRepresentation(forTypeIdentifier: UTType.movie.identifier) { [weak self] url, error in
                    guard let self = self else { return }
                    guard let sourceURL = url, error == nil else {
                        DispatchQueue.main.async {
                            self.onError("Không thể đọc video đã chọn.")
                        }
                        return
                    }

                    let ext = sourceURL.pathExtension.isEmpty ? "mp4" : sourceURL.pathExtension.lowercased()
                    let safeFileName = "\(suggested).\(ext)"
                    let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString)_\(safeFileName)")

                    do {
                        if FileManager.default.fileExists(atPath: tempURL.path) {
                            try? FileManager.default.removeItem(at: tempURL)
                        }
                        try FileManager.default.copyItem(at: sourceURL, to: tempURL)
                        let attrs = try FileManager.default.attributesOfItem(atPath: tempURL.path)
                        let size = (attrs[.size] as? Int64) ?? 0

                        if size > Int64(ChatBackendConfig.maxAttachmentBytes) {
                            try? FileManager.default.removeItem(at: tempURL)
                            DispatchQueue.main.async {
                                self.onError("Video vượt quá giới hạn 100MB. Vui lòng chọn video ngắn hơn.")
                            }
                            return
                        }

                        let meta = ChatMediaPreparer.extractVideoThumbnailAndDuration(from: tempURL)
                        DispatchQueue.main.async {
                            self.onSelectVideo(tempURL, size, safeFileName, meta.thumbnail, meta.durationText)
                        }
                    } catch {
                        DispatchQueue.main.async {
                            self.onError("Không thể chuẩn bị video để tải lên.")
                        }
                    }
                }
                return
            }

            // Nếu là Hình ảnh
            if provider.canLoadObject(ofClass: UIImage.self) {
                let suggested = provider.suggestedName ?? "photo"
                provider.loadObject(ofClass: UIImage.self) { [weak self] object, _ in
                    guard let self = self, let image = object as? UIImage else { return }
                    DispatchQueue.main.async {
                        self.onSelectImage(image, "\(suggested).jpg")
                    }
                }
            }
        }
    }
}

private struct ChatDocumentPickerSheet: UIViewControllerRepresentable {
    var onSelectFile: (URL, Int64, String, PendingChatAttachment.Kind, UIImage?, String?) -> Void
    var onError: (String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onSelectFile: onSelectFile, onError: onError)
    }

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.item, .data, .content], asCopy: true)
        picker.allowsMultipleSelection = false
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        let onSelectFile: (URL, Int64, String, PendingChatAttachment.Kind, UIImage?, String?) -> Void
        let onError: (String) -> Void

        init(
            onSelectFile: @escaping (URL, Int64, String, PendingChatAttachment.Kind, UIImage?, String?) -> Void,
            onError: @escaping (String) -> Void
        ) {
            self.onSelectFile = onSelectFile
            self.onError = onError
        }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            guard let url = urls.first else { return }
            let accessed = url.startAccessingSecurityScopedResource()
            defer {
                if accessed { url.stopAccessingSecurityScopedResource() }
            }

            do {
                let tempDir = FileManager.default.temporaryDirectory
                let safeTempURL = tempDir.appendingPathComponent("\(UUID().uuidString)_\(url.lastPathComponent)")
                if FileManager.default.fileExists(atPath: safeTempURL.path) {
                    try? FileManager.default.removeItem(at: safeTempURL)
                }
                try FileManager.default.copyItem(at: url, to: safeTempURL)

                let attr = try? FileManager.default.attributesOfItem(atPath: safeTempURL.path)
                let actualSize = (attr?[.size] as? Int64) ?? 0

                if actualSize > Int64(ChatBackendConfig.maxAttachmentBytes) {
                    try? FileManager.default.removeItem(at: safeTempURL)
                    onError("Tệp vượt quá giới hạn 100MB. Vui lòng chọn tệp từ 100MB trở xuống.")
                    return
                }

                let fileName = url.lastPathComponent
                let ext = url.pathExtension.lowercased()
                let imageExts: Set<String> = ["jpg", "jpeg", "png", "webp", "heic", "gif"]
                let videoExts: Set<String> = ["mp4", "mov", "m4v"]

                if videoExts.contains(ext) {
                    let meta = ChatMediaPreparer.extractVideoThumbnailAndDuration(from: safeTempURL)
                    onSelectFile(safeTempURL, actualSize, fileName, .video, meta.thumbnail, meta.durationText)
                } else if imageExts.contains(ext), actualSize < 15 * 1024 * 1024,
                          let data = try? Data(contentsOf: safeTempURL),
                          let img = UIImage(data: data) {
                    onSelectFile(safeTempURL, actualSize, fileName, .image, img, nil)
                } else {
                    onSelectFile(safeTempURL, actualSize, fileName, .file, nil, nil)
                }
            } catch {
                onError("Không thể đọc tệp đã chọn.")
            }
        }
    }
}

// MARK: - VIEW MODEL HỎI ĐÁP (Q&A)
@MainActor
final class CloudRealtimeQAViewModel: ObservableObject {
    @Published var currentUser: VerifiedChatUser? = nil
    @Published var messages: [LiveChatMessage] = []
    @Published var inputText: String = ""
    @Published var pendingAttachment: PendingChatAttachment? = nil
    @Published var replyingTo: LiveChatMessage? = nil
    @Published var isConnected: Bool = false
    @Published var isLoadingHistory: Bool = false
    @Published var isSigningIn: Bool = false
    @Published var isSending: Bool = false
    @Published var uploadStatusText: String? = nil
    @Published var errorBanner: String? = nil

    private var webAuthSession: ASWebAuthenticationSession?
    private var syncPollingTask: Task<Void, Never>?
    private var instantPingStreamTask: Task<Void, Never>?
    private var lastSentTime: Date = .distantPast

    init() {
        self.currentUser = ChatKeychainStore.loadUser()
    }

    var canSendCurrentInput: Bool {
        if isSending { return false }
        let hasText = !inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return hasText || pendingAttachment != nil
    }

    private func setVerifiedUser(_ user: VerifiedChatUser?) {
        self.currentUser = user
        ChatKeychainStore.saveUser(user)
    }

    func clearPendingAttachment() {
        if let url = pendingAttachment?.fileURL {
            try? FileManager.default.removeItem(at: url)
        }
        pendingAttachment = nil
    }

    func signInWithGoogleReal() {
        errorBanner = nil
        let clientID = ChatBackendConfig.googleIOSClientID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clientID.isEmpty, let scheme = OAuthPKCEHelper.reversedClientScheme(from: clientID) else {
            errorBanner = "Chưa cấu hình Google Client ID hợp lệ."
            return
        }

        let verifier = OAuthPKCEHelper.generateCodeVerifier()
        let challenge = OAuthPKCEHelper.generateCodeChallenge(from: verifier)
        let redirectURI = "\(scheme):/oauth2redirect"

        var comps = URLComponents(string: "https://accounts.google.com/o/oauth2/v2/auth")!
        comps.queryItems = [
            URLQueryItem(name: "client_id", value: clientID),
            URLQueryItem(name: "redirect_uri", value: redirectURI),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "scope", value: "openid profile email"),
            URLQueryItem(name: "code_challenge", value: challenge),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "prompt", value: "select_account")
        ]

        guard let authURL = comps.url else { return }
        isSigningIn = true

        webAuthSession = ASWebAuthenticationSession(url: authURL, callbackURLScheme: scheme) { [weak self] callbackURL, error in
            Task { @MainActor in
                guard let self = self else { return }
                if let err = error as? ASWebAuthenticationSessionError, err.code == .canceledLogin {
                    self.isSigningIn = false
                    return
                }
                if error != nil {
                    self.isSigningIn = false
                    self.errorBanner = "Xác thực Google không thành công."
                    return
                }
                guard let callbackURL = callbackURL,
                      let items = URLComponents(url: callbackURL, resolvingAgainstBaseURL: false)?.queryItems,
                      let code = items.first(where: { $0.name == "code" })?.value else {
                    self.isSigningIn = false
                    self.errorBanner = "Không nhận được mã xác thực từ Google."
                    return
                }

                await self.exchangeGoogleCode(code: code, clientID: clientID, redirectURI: redirectURI, verifier: verifier)
            }
        }

        webAuthSession?.presentationContextProvider = GoogleAuthWindowAnchorProvider.shared
        webAuthSession?.prefersEphemeralWebBrowserSession = false
        webAuthSession?.start()
    }

    private func exchangeGoogleCode(code: String, clientID: String, redirectURI: String, verifier: String) async {
        defer { isSigningIn = false }
        guard let tokenURL = URL(string: "https://oauth2.googleapis.com/token") else { return }

        var req = URLRequest(url: tokenURL)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")

        var comps = URLComponents()
        comps.queryItems = [
            URLQueryItem(name: "code", value: code),
            URLQueryItem(name: "client_id", value: clientID),
            URLQueryItem(name: "redirect_uri", value: redirectURI),
            URLQueryItem(name: "grant_type", value: "authorization_code"),
            URLQueryItem(name: "code_verifier", value: verifier)
        ]
        req.httpBody = comps.percentEncodedQuery?.data(using: .utf8)

        do {
            let (data, _) = try await URLSession.shared.data(for: req)
            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let accessToken = json["access_token"] as? String else {
                errorBanner = "Xác thực Google thất bại."
                return
            }

            var infoReq = URLRequest(url: URL(string: "https://www.googleapis.com/oauth2/v3/userinfo")!)
            infoReq.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
            let (uData, _) = try await URLSession.shared.data(for: infoReq)

            if let uJson = try JSONSerialization.jsonObject(with: uData) as? [String: Any],
               let sub = uJson["sub"] as? String,
               let email = uJson["email"] as? String,
               !email.isEmpty {
                let rawName = (uJson["name"] as? String) ?? "user"
                let picture = uJson["picture"] as? String
                let formattedGmailName = GmailDisplayNameFormatter.formatFromEmail(email, fallback: rawName)

                let user = VerifiedChatUser(
                    uid: "google_\(sub)",
                    displayName: formattedGmailName,
                    email: email,
                    photoURL: picture,
                    provider: .google
                )
                setVerifiedUser(user)
            } else {
                errorBanner = "Tài khoản Google không hợp lệ."
            }
        } catch {
            errorBanner = "Lỗi kết nối tới máy chủ Google."
        }
    }

    func signOut() {
        clearPendingAttachment()
        replyingTo = nil
        setVerifiedUser(nil)
    }

    // MARK: Đính kèm Ảnh, Video & Tệp
    func attachPickedImage(_ image: UIImage, fileName: String) {
        guard let compressed = ChatMediaPreparer.compressForUpload(image) else {
            errorBanner = "Không thể xử lý ảnh đã chọn."
            return
        }
        clearPendingAttachment()
        errorBanner = nil
        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
            pendingAttachment = PendingChatAttachment(
                kind: .image,
                data: compressed,
                fileURL: nil,
                fileSize: Int64(compressed.count),
                fileName: fileName,
                previewImage: image,
                durationText: nil
            )
        }
    }

    func attachPickedVideo(fileURL: URL, fileSize: Int64, fileName: String, thumbnail: UIImage?, durationText: String?) {
        clearPendingAttachment()
        errorBanner = nil
        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
            pendingAttachment = PendingChatAttachment(
                kind: .video,
                data: nil,
                fileURL: fileURL,
                fileSize: fileSize,
                fileName: fileName,
                previewImage: thumbnail,
                durationText: durationText
            )
        }
    }

    func attachPickedDocument(
        fileURL: URL,
        fileSize: Int64,
        fileName: String,
        kind: PendingChatAttachment.Kind,
        previewImage: UIImage?,
        durationText: String?
    ) {
        clearPendingAttachment()
        errorBanner = nil
        if kind == .image, let preview = previewImage, let compressed = ChatMediaPreparer.compressForUpload(preview) {
            try? FileManager.default.removeItem(at: fileURL)
            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                pendingAttachment = PendingChatAttachment(
                    kind: .image,
                    data: compressed,
                    fileURL: nil,
                    fileSize: Int64(compressed.count),
                    fileName: fileName,
                    previewImage: preview,
                    durationText: nil
                )
            }
        } else {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                pendingAttachment = PendingChatAttachment(
                    kind: kind,
                    data: nil,
                    fileURL: fileURL,
                    fileSize: fileSize,
                    fileName: fileName,
                    previewImage: previewImage,
                    durationText: durationText
                )
            }
        }
    }

    // MARK: Kết nối đồng bộ thời gian thực
    func startConnection() {
        guard syncPollingTask == nil else { return }
        isLoadingHistory = messages.isEmpty

        syncPollingTask = Task { [weak self] in
            guard let self = self else { return }
            _ = try? await NetlifyUnknowTokenResolver.shared.resolveCloudToken()

            while !Task.isCancelled {
                do {
                    let loaded = try await CloudQADataRepository.shared.fetchMessages()
                    self.applyLoadedMessages(loaded)
                    self.isConnected = true
                    self.isLoadingHistory = false
                } catch {
                    self.isLoadingHistory = false
                }
                try? await Task.sleep(nanoseconds: 5_000_000_000)
            }
        }

        instantPingStreamTask = Task { [weak self] in
            guard let self = self else { return }
            let topic = ChatBackendConfig.realtimePingTopic
            while !Task.isCancelled {
                guard let url = URL(string: "https://ntfy.sh/\(topic)/json") else { break }
                var req = URLRequest(url: url)
                req.timeoutInterval = 300
                do {
                    let (bytes, res) = try await URLSession.shared.bytes(for: req)
                    if (res as? HTTPURLResponse)?.statusCode == 200 {
                        for try await line in bytes.lines {
                            if Task.isCancelled { break }
                            guard let data = line.data(using: .utf8),
                                  let env = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                                  (env["event"] as? String) == "message",
                                  let payload = env["message"] as? String,
                                  let msgData = payload.data(using: .utf8),
                                  let incoming = try? JSONDecoder().decode(LiveChatMessage.self, from: msgData) else {
                                continue
                            }
                            self.applyInstantBroadcast(incoming)
                        }
                    } else {
                        try? await Task.sleep(nanoseconds: 4_000_000_000)
                    }
                } catch {
                    if Task.isCancelled { break }
                    try? await Task.sleep(nanoseconds: 4_000_000_000)
                }
            }
        }
    }

    func stopConnection() {
        syncPollingTask?.cancel()
        syncPollingTask = nil
        instantPingStreamTask?.cancel()
        instantPingStreamTask = nil
        isConnected = false
    }

    private func applyLoadedMessages(_ loaded: [LiveChatMessage]) {
        if self.messages != loaded {
            withAnimation(.easeOut(duration: 0.2)) {
                self.messages = loaded
            }
        }
    }

    private func applyInstantBroadcast(_ incoming: LiveChatMessage) {
        if incoming.isDeleted == true {
            withAnimation(.easeOut(duration: 0.2)) {
                messages.removeAll { $0.id == incoming.id }
            }
            return
        }
        if !messages.contains(where: { $0.id == incoming.id }) {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                messages.append(incoming)
                messages.sort { $0.timestampMs < $1.timestampMs }
            }
        }
    }

    private func broadcastInstantSignal(_ msg: LiveChatMessage) async {
        guard let encoded = try? JSONEncoder().encode(msg),
              let url = URL(string: "https://ntfy.sh/\(ChatBackendConfig.realtimePingTopic)") else { return }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.httpBody = encoded
        _ = try? await URLSession.shared.data(for: req)
    }

    // MARK: Gửi câu hỏi / phản hồi
    func sendMessage() {
        guard let user = currentUser, !isSending else { return }
        let trimmed = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        let attachmentToSend = pendingAttachment

        guard !trimmed.isEmpty || attachmentToSend != nil else { return }
        if Date().timeIntervalSince(lastSentTime) < 0.7 { return }
        lastSentTime = Date()

        let cleanSenderName = GmailDisplayNameFormatter.formatFromEmail(user.email, fallback: user.displayName)
        let backupText = inputText
        let backupReply = replyingTo
        let backupAttachment = pendingAttachment

        inputText = ""
        replyingTo = nil
        pendingAttachment = nil
        errorBanner = nil
        isSending = true

        Task {
            defer {
                self.isSending = false
                self.uploadStatusText = nil
            }

            var uploadedURL: String? = nil
            var uploadedType: String? = nil
            var uploadedName: String? = nil
            var uploadedSize: Int64? = nil

            do {
                if let att = attachmentToSend {
                    switch att.kind {
                    case .image:
                        self.uploadStatusText = "Đang tải hình ảnh lên đám mây..."
                    case .video:
                        self.uploadStatusText = "Đang tải video (\(att.formattedSize)) lên đám mây..."
                    case .file:
                        self.uploadStatusText = "Đang tải tệp (\(att.formattedSize)) lên đám mây..."
                    }

                    let remoteURL = try await CloudMediaShardUploader.shared.uploadAttachment(
                        attachment: att,
                        senderName: cleanSenderName
                    )

                    if let tempURL = att.fileURL {
                        try? FileManager.default.removeItem(at: tempURL)
                    }

                    if let preview = att.previewImage {
                        let key = att.kind == .video ? "vidthumb_\(remoteURL)" : remoteURL
                        GuideImageCacheManager.shared.storeImage(preview, for: key)
                    }

                    uploadedURL = remoteURL
                    uploadedType = att.kind.rawValue
                    uploadedName = att.fileName
                    uploadedSize = att.fileSize
                }

                let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
                let msgID = "\(nowMs)_\(UUID().uuidString.prefix(6).lowercased())"

                let newMsg = LiveChatMessage(
                    id: msgID,
                    senderId: user.uid,
                    senderName: cleanSenderName,
                    senderEmail: user.email,
                    senderAvatar: user.photoURL,
                    authProvider: user.provider.rawValue,
                    text: String(trimmed.prefix(2000)),
                    replyToName: backupReply?.cleanDisplayName,
                    replyToText: backupReply?.replySummaryText,
                    timestampMs: nowMs,
                    isDeleted: nil,
                    attachmentURL: uploadedURL,
                    attachmentType: uploadedType,
                    attachmentName: uploadedName,
                    attachmentSize: uploadedSize
                )

                withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                    self.messages.append(newMsg)
                }

                let savedList = try await CloudQADataRepository.shared.mutateChatTxt(
                    commitMessage: "Update Q&A"
                ) { existing in
                    var next = existing
                    if !next.contains(where: { $0.id == newMsg.id }) {
                        next.append(newMsg)
                    }
                    return next
                }

                self.applyLoadedMessages(savedList)
                await self.broadcastInstantSignal(newMsg)
            } catch {
                self.errorBanner = error.localizedDescription
                self.inputText = backupText
                self.replyingTo = backupReply
                self.pendingAttachment = backupAttachment
            }
        }
    }

    func deleteOwnMessage(_ msg: LiveChatMessage) {
        guard msg.senderId == currentUser?.uid else { return }
        withAnimation(.easeOut(duration: 0.2)) {
            messages.removeAll { $0.id == msg.id }
        }

        Task {
            do {
                let updated = try await CloudQADataRepository.shared.mutateChatTxt(
                    commitMessage: "Remove item"
                ) { existing in
                    existing.filter { $0.id != msg.id }
                }
                self.applyLoadedMessages(updated)

                var tombstone = msg
                tombstone.isDeleted = true
                await self.broadcastInstantSignal(tombstone)
            } catch {
                self.errorBanner = "Không thể thu hồi nội dung lúc này."
            }
        }
    }
}

// MARK: - GIAO DIỆN HỎI ĐÁP (TIN NHẮN NỔI TRỰC TIẾP TRÊN NỀN PHÍA SAU - KHÔNG CÒN KHUNG BAO)
struct CloudQAForumView: SwiftUI.View {
    @ObservedObject var vm: CloudRealtimeQAViewModel
    @Binding var activeTab: NewsSegmentTab
    let isTabSelected: Bool
    let onTapSignOut: () -> Void

    @State private var showMediaPicker = false
    @State private var showDocumentPicker = false
    @State private var fullScreenImageURL: String? = nil
    @State private var inputFieldHeight: CGFloat = 38

    var body: some SwiftUI.View {
        VStack(spacing: 0) {
            // Khung Banner đầu trang gọn đẹp có sẵn 2 icon
            IntegratedBannerSwitchHeader(
                activeTab: $activeTab,
                isOnline: vm.isConnected,
                isSignedIn: vm.currentUser != nil,
                onTapSignOut: onTapSignOut
            )
            .padding(.horizontal, 12)
            .padding(.top, 6)
            .padding(.bottom, 4)

            if let err = vm.errorBanner {
                HStack(spacing: 8) {
                    SwiftUI.Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(CSSTheme.red)
                    SwiftUI.Text(err)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(CSSTheme.red)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    SwiftUI.Button {
                        vm.errorBanner = nil
                    } label: {
                        SwiftUI.Image(systemName: "xmark.circle.fill")
                            .foregroundColor(CSSTheme.red.opacity(0.75))
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(CSSTheme.cardBackground.opacity(0.95))
                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(CSSTheme.red.opacity(0.25), lineWidth: 1))
                .padding(.horizontal, 12)
                .padding(.bottom, 4)
            }

            // VÙNG TIN NHẮN TRONG SUỐT HOÀN TOÀN (KHÔNG KHUNG VIỀN, HIỆN THẲNG TRÊN NỀN GRADIENT PHÍA SAU)
            openBackgroundMessagesList

            if vm.currentUser != nil {
                composerArea
                    .padding(.horizontal, 10)
                    .padding(.top, 4)
                    .padding(.bottom, 6)
            } else {
                googleRealSignInButtonArea
                    .padding(.horizontal, 12)
                    .padding(.top, 4)
                    .padding(.bottom, 8)
            }
        }
        .sheet(isPresented: $showMediaPicker) {
            ChatMediaLibraryPickerSheet(
                onSelectImage: { image, name in
                    vm.attachPickedImage(image, fileName: name)
                },
                onSelectVideo: { videoURL, size, name, thumb, duration in
                    vm.attachPickedVideo(fileURL: videoURL, fileSize: size, fileName: name, thumbnail: thumb, durationText: duration)
                },
                onError: { errMsg in
                    vm.errorBanner = errMsg
                }
            )
        }
        .sheet(isPresented: $showDocumentPicker) {
            ChatDocumentPickerSheet(
                onSelectFile: { fileURL, fileSize, name, kind, previewImg, dur in
                    vm.attachPickedDocument(
                        fileURL: fileURL,
                        fileSize: fileSize,
                        fileName: name,
                        kind: kind,
                        previewImage: previewImg,
                        durationText: dur
                    )
                },
                onError: { errMsg in
                    vm.errorBanner = errMsg
                }
            )
        }
        .fullScreenCover(
            isPresented: Binding(
                get: { fullScreenImageURL != nil },
                set: { if !$0 { fullScreenImageURL = nil } }
            )
        ) {
            if let urlStr = fullScreenImageURL {
                FullScreenChatImageViewer(urlString: urlStr) {
                    fullScreenImageURL = nil
                }
            }
        }
        .onAppear {
            if isTabSelected {
                vm.startConnection()
            }
        }
        .onChange(of: isTabSelected) { active in
            if active {
                vm.startConnection()
            } else {
                UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            }
        }
        .onDisappear {
            vm.stopConnection()
        }
    }

    private var openBackgroundMessagesList: some SwiftUI.View {
        ScrollViewReader { proxy in
            ZStack {
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 13) {
                        if vm.messages.isEmpty && !vm.isLoadingHistory {
                            emptyQAPlaceholder
                                .padding(.top, 70)
                        } else {
                            ForEach(vm.messages) { msg in
                                LiveChatBubbleRow(
                                    msg: msg,
                                    isMe: msg.senderId == vm.currentUser?.uid,
                                    onReply: {
                                        if vm.currentUser != nil {
                                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                            withAnimation(.easeInOut(duration: 0.18)) {
                                                vm.replyingTo = msg
                                            }
                                        }
                                    },
                                    onDelete: {
                                        vm.deleteOwnMessage(msg)
                                    },
                                    onTapImage: { imageURL in
                                        fullScreenImageURL = imageURL
                                    },
                                    onReportError: { errMsg in
                                        vm.errorBanner = errMsg
                                    }
                                )
                                .id(msg.id)
                            }
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.top, 8)
                    .padding(.bottom, 14)
                }
                .background(SwiftUI.Color.clear)
                .onTapGesture {
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                }

                if vm.isLoadingHistory {
                    VStack(spacing: 9) {
                        ProgressView()
                            .tint(CSSTheme.primary)
                        SwiftUI.Text("Đang tải câu hỏi...")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(CSSTheme.subText)
                    }
                    .padding(16)
                    .background(CSSTheme.cardBackground.opacity(0.92))
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .shadow(color: .black.opacity(0.06), radius: 8, x: 0, y: 4)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onChange(of: vm.messages.last?.id) { lastID in
                if let lastID = lastID {
                    withAnimation(.easeOut(duration: 0.25)) {
                        proxy.scrollTo(lastID, anchor: .bottom)
                    }
                }
            }
            .onAppear {
                if let lastID = vm.messages.last?.id {
                    proxy.scrollTo(lastID, anchor: .bottom)
                }
            }
        }
    }

    private var emptyQAPlaceholder: some SwiftUI.View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(SwiftUI.Color.white.opacity(0.68))
                    .frame(width: 68, height: 68)
                    .shadow(color: CSSTheme.secondary.opacity(0.12), radius: 8, x: 0, y: 4)
                SwiftUI.Image(systemName: "bubble.left.and.bubble.right.fill")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundColor(CSSTheme.secondary)
            }

            SwiftUI.Text("Chưa có câu hỏi nào")
                .font(.system(size: 16.5, weight: .heavy, design: .rounded))
                .foregroundColor(CSSTheme.darkText)

            SwiftUI.Text("Đặt câu hỏi, chia sẻ ảnh, video hoặc tệp đính kèm (tối đa 100MB).")
                .font(.system(size: 13.5, weight: .medium))
                .foregroundColor(CSSTheme.subText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 30)
        }
        .frame(maxWidth: .infinity)
    }

    private var googleRealSignInButtonArea: some SwiftUI.View {
        SwiftUI.Button {
            vm.signInWithGoogleReal()
        } label: {
            HStack(spacing: 10) {
                if vm.isSigningIn {
                    ProgressView()
                        .tint(.white)
                } else {
                    ZStack {
                        Circle()
                            .fill(SwiftUI.Color.white)
                            .frame(width: 26, height: 26)
                        SwiftUI.Text("G")
                            .font(.system(size: 15, weight: .black, design: .rounded))
                            .foregroundColor(CSSTheme.primary)
                    }
                }

                SwiftUI.Text(vm.isSigningIn ? "Đang xác thực Google..." : "Đăng nhập Google để Hỏi Đáp")
                    .font(.system(size: 15, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12.5)
            .background(CSSTheme.heroGradient)
            .clipShape(Capsule())
            .shadow(color: CSSTheme.primary.opacity(0.28), radius: 8, x: 0, y: 4)
        }
        .buttonStyle(CSSBounceButtonStyle())
        .disabled(vm.isSigningIn)
    }

    private var composerArea: some SwiftUI.View {
        VStack(spacing: 6) {
            if let status = vm.uploadStatusText {
                HStack(spacing: 8) {
                    ProgressView()
                        .scaleEffect(0.85)
                        .tint(CSSTheme.primary)
                    SwiftUI.Text(status)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(CSSTheme.primary)
                    Spacer()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(CSSTheme.cardBackground.opacity(0.96))
                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 13).stroke(CSSTheme.border, lineWidth: 1))
            }

            if let reply = vm.replyingTo {
                HStack(spacing: 8) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(CSSTheme.secondary)
                        .frame(width: 3.5, height: 28)

                    VStack(alignment: .leading, spacing: 1) {
                        SwiftUI.Text("Phản hồi \(reply.cleanDisplayName)")
                            .font(.system(size: 11.5, weight: .heavy))
                            .foregroundColor(CSSTheme.secondary)
                        SwiftUI.Text(reply.replySummaryText)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(CSSTheme.subText)
                            .lineLimit(1)
                    }

                    Spacer()

                    SwiftUI.Button {
                        vm.replyingTo = nil
                    } label: {
                        SwiftUI.Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 16))
                            .foregroundColor(CSSTheme.subText)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(CSSTheme.cardBackground.opacity(0.96))
                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 13).stroke(CSSTheme.border, lineWidth: 1))
            }

            if let att = vm.pendingAttachment {
                pendingAttachmentPreviewBar(att)
            }

            HStack(alignment: .bottom, spacing: 7) {
                Menu {
                    SwiftUI.Button {
                        showMediaPicker = true
                    } label: {
                        Label("Chọn Ảnh hoặc Video", systemImage: "photo.on.rectangle.angled")
                    }

                    SwiftUI.Button {
                        showDocumentPicker = true
                    } label: {
                        Label("Đính kèm Tệp (Tối đa 100MB)", systemImage: "doc.badge.plus")
                    }
                } label: {
                    ZStack {
                        Circle()
                            .fill(CSSTheme.innerRowBackground)
                            .frame(width: 38, height: 38)
                            .overlay(
                                Circle().stroke(CSSTheme.innerBorder, lineWidth: 1)
                            )
                        SwiftUI.Image(systemName: "plus")
                            .font(.system(size: 16.5, weight: .bold))
                            .foregroundColor(CSSTheme.primary)
                    }
                }
                .disabled(vm.isSending)
                .padding(.bottom, 1)

                MultilineExpandingTextView(
                    text: $vm.inputText,
                    dynamicHeight: $inputFieldHeight,
                    placeholder: "Đặt câu hỏi hoặc phản hồi...",
                    minHeight: 38,
                    maxHeight: 118
                )
                .frame(height: inputFieldHeight)
                .padding(.horizontal, 8)
                .background(CSSTheme.innerRowBackground)
                .clipShape(RoundedRectangle(cornerRadius: 19, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 19, style: .continuous)
                        .stroke(CSSTheme.innerBorder, lineWidth: 1)
                )

                SwiftUI.Button {
                    vm.sendMessage()
                } label: {
                    ZStack {
                        if vm.isSending {
                            ProgressView()
                                .tint(.white)
                        } else {
                            SwiftUI.Image(systemName: "arrow.up")
                                .font(.system(size: 16, weight: .heavy))
                                .foregroundColor(.white)
                        }
                    }
                    .frame(width: 38, height: 38)
                    .background(
                        vm.canSendCurrentInput
                        ? CSSTheme.heroGradient
                        : LinearGradient(colors: [SwiftUI.Color.gray.opacity(0.38), SwiftUI.Color.gray.opacity(0.28)], startPoint: .top, endPoint: .bottom)
                    )
                    .clipShape(Circle())
                    .shadow(color: vm.canSendCurrentInput ? CSSTheme.primary.opacity(0.28) : .clear, radius: 5, x: 0, y: 2)
                }
                .buttonStyle(CSSBounceButtonStyle())
                .disabled(!vm.canSendCurrentInput)
                .padding(.bottom, 1)
            }
            .padding(.horizontal, 7)
            .padding(.vertical, 6)
            .background(CSSTheme.cardBackground.opacity(0.97))
            .clipShape(RoundedRectangle(cornerRadius: 25, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 25, style: .continuous)
                    .stroke(CSSTheme.border, lineWidth: 1.05)
            )
            .shadow(color: .black.opacity(0.06), radius: 10, x: 0, y: 4)
        }
    }

    private func pendingAttachmentPreviewBar(_ att: PendingChatAttachment) -> some SwiftUI.View {
        HStack(spacing: 10) {
            if let img = att.previewImage {
                ZStack {
                    SwiftUI.Image(uiImage: img)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 48, height: 48)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(CSSTheme.mediaFrameBorderGradient, lineWidth: 1.8)
                        )

                    if att.kind == .video {
                        Circle()
                            .fill(SwiftUI.Color.black.opacity(0.55))
                            .frame(width: 22, height: 22)
                        SwiftUI.Image(systemName: "play.fill")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.white)
                            .offset(x: 1)
                    }
                }
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(CSSTheme.primary.opacity(0.12))
                        .frame(width: 46, height: 46)
                    SwiftUI.Image(systemName: att.kind == .video ? "video.fill" : "doc.zipper")
                        .font(.system(size: 19, weight: .bold))
                        .foregroundColor(CSSTheme.primary)
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                SwiftUI.Text(att.fileName)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(CSSTheme.darkText)
                    .lineLimit(1)

                let typeText: String = {
                    switch att.kind {
                    case .image: return "Hình ảnh"
                    case .video: return att.durationText != nil ? "Video (\(att.durationText!))" : "Video"
                    case .file: return "Tệp đính kèm"
                    }
                }()

                SwiftUI.Text("\(typeText) • \(att.formattedSize)")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(CSSTheme.secondary)
            }

            Spacer()

            SwiftUI.Button {
                withAnimation(.easeOut(duration: 0.18)) {
                    vm.clearPendingAttachment()
                }
            } label: {
                SwiftUI.Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 18))
                    .foregroundColor(CSSTheme.subText)
            }
        }
        .padding(9)
        .background(CSSTheme.cardBackground.opacity(0.97))
        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).stroke(CSSTheme.border, lineWidth: 1))
    }
}

// MARK: - BONG BÓNG HỎI ĐÁP (HỖ TRỢ ẢNH + VIDEO VIỀN ĐỒNG BỘ + FILE TẢI THẲNG VỀ MÁY, KHÔNG RÒ RỈ LINK)
private struct LiveChatBubbleRow: SwiftUI.View {
    let msg: LiveChatMessage
    let isMe: Bool
    let onReply: () -> Void
    let onDelete: () -> Void
    let onTapImage: (String) -> Void
    let onReportError: (String) -> Void

    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm • dd/MM"
        return f
    }()

    private var hasText: Bool {
        !msg.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var detectedKind: PendingChatAttachment.Kind? {
        guard let url = msg.attachmentURL, !url.isEmpty else { return nil }
        if msg.attachmentType == "video" { return .video }
        if msg.attachmentType == "image" { return .image }
        let lower = url.lowercased()
        if lower.hasSuffix(".mp4") || lower.hasSuffix(".mov") || lower.hasSuffix(".m4v") {
            return .video
        }
        if lower.hasSuffix(".jpg") || lower.hasSuffix(".jpeg") || lower.hasSuffix(".png") || lower.hasSuffix(".webp") || lower.hasSuffix(".gif") {
            return .image
        }
        return .file
    }

    var body: some SwiftUI.View {
        let displaySender = msg.cleanDisplayName

        HStack(alignment: .bottom, spacing: 8) {
            if isMe {
                Spacer(minLength: 24)
            } else {
                CachedAvatarView(urlString: msg.senderAvatar, fallbackName: displaySender, size: 31)
            }

            VStack(alignment: isMe ? .trailing : .leading, spacing: 5) {
                if !isMe {
                    HStack(spacing: 4) {
                        SwiftUI.Text(displaySender)
                            .font(.system(size: 12, weight: .heavy, design: .rounded))
                            .foregroundColor(CSSTheme.secondary)
                        SwiftUI.Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 10))
                            .foregroundColor(CSSTheme.primary)
                    }
                    .padding(.leading, 4)
                }

                // HIỂN THỊ ẢNH ĐÍNH KÈM
                if detectedKind == .image, let imgURL = msg.attachmentURL {
                    ChatStyledAttachmentImageView(urlString: imgURL) {
                        onTapImage(imgURL)
                    }
                    .contextMenu {
                        safeMessageContextMenu
                    }
                }

                // HIỂN THỊ VIDEO ĐÍNH KÈM (BO GÓC 30PT & VIỀN GRADIENT GIỐNG HỆT KHUNG VIDEO TRONG MÃ)
                if detectedKind == .video, let videoURL = msg.attachmentURL {
                    ChatStyledVideoAttachmentView(
                        urlString: videoURL,
                        fileName: msg.attachmentName ?? "Video.mp4"
                    )
                    .contextMenu {
                        safeMessageContextMenu
                    }
                }

                // HIỂN THỊ THẺ TỆP TẢI TRỰC TIẾP VỀ MÁY (KHÔNG QUA SAFARI)
                if detectedKind == .file, let fileURL = msg.attachmentURL {
                    ChatDirectDownloadFileCard(
                        fileName: msg.attachmentName ?? "Tep_dinh_kem",
                        fileSize: msg.attachmentSize,
                        urlString: fileURL,
                        isMe: isMe,
                        onError: onReportError
                    )
                    .contextMenu {
                        safeMessageContextMenu
                    }
                }

                // BONG BÓNG VĂN BẢN NỔI TRỰC TIẾP TRÊN NỀN GRADIENT
                if hasText || msg.replyToText != nil {
                    VStack(alignment: .leading, spacing: 6) {
                        if let rName = msg.replyToName, let rText = msg.replyToText {
                            let cleanReplyName = GmailDisplayNameFormatter.formatFromEmail(rName, fallback: rName)
                            HStack(spacing: 6) {
                                RoundedRectangle(cornerRadius: 1.5)
                                    .fill(isMe ? SwiftUI.Color.white.opacity(0.85) : CSSTheme.secondary)
                                    .frame(width: 3)

                                VStack(alignment: .leading, spacing: 1.5) {
                                    SwiftUI.Text(cleanReplyName)
                                        .font(.system(size: 11, weight: .heavy))
                                        .foregroundColor(isMe ? .white : CSSTheme.secondary)
                                    SwiftUI.Text(rText)
                                        .font(.system(size: 11.5, weight: .medium))
                                        .foregroundColor(isMe ? .white.opacity(0.86) : CSSTheme.subText)
                                        .lineLimit(2)
                                }
                            }
                            .padding(.horizontal, 9)
                            .padding(.vertical, 6)
                            .background(isMe ? SwiftUI.Color.white.opacity(0.17) : CSSTheme.innerRowBackground)
                            .cornerRadius(10)
                        }

                        if hasText {
                            SwiftUI.Text(msg.text)
                                .font(.system(size: 15, weight: .regular))
                                .lineSpacing(2.5)
                                .foregroundColor(isMe ? .white : CSSTheme.darkText)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.horizontal, 13.5)
                    .padding(.vertical, 10)
                    .background(
                        Group {
                            if isMe {
                                CSSTheme.heroGradient
                            } else {
                                SwiftUI.Color.white.opacity(0.96)
                            }
                        }
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 19, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 19, style: .continuous)
                            .stroke(isMe ? SwiftUI.Color.white.opacity(0.25) : SwiftUI.Color.white.opacity(0.9), lineWidth: 1.1)
                    )
                    .shadow(color: .black.opacity(isMe ? 0.10 : 0.05), radius: 7, x: 0, y: 3)
                    .contextMenu {
                        safeMessageContextMenu
                    }
                }

                HStack(spacing: 6) {
                    SwiftUI.Text(Self.formatter.string(from: msg.date))
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(CSSTheme.subText.opacity(0.88))

                    if !isMe {
                        SwiftUI.Button(action: onReply) {
                            SwiftUI.Text("Phản hồi")
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundColor(CSSTheme.primary)
                        }
                    }
                }
                .padding(.horizontal, 4)
            }

            if !isMe {
                Spacer(minLength: 24)
            }
        }
    }

    // Menu an toàn tuyệt đối: KHÔNG có "Sao chép liên kết", không để lộ bất kỳ URL đám mây nào
    @ViewBuilder
    private var safeMessageContextMenu: some SwiftUI.View {
        SwiftUI.Button {
            onReply()
        } label: {
            Label("Phản hồi câu này", systemImage: "arrowshape.turn.up.left")
        }

        if hasText {
            SwiftUI.Button {
                UIPasteboard.general.string = msg.text
            } label: {
                Label("Sao chép nội dung chữ", systemImage: "doc.on.doc")
            }
        }

        if isMe {
            SwiftUI.Button(role: .destructive) {
                onDelete()
            } label: {
                Label("Thu hồi nội dung", systemImage: "trash")
            }
        }
    }
}

// MARK: - KHUNG VIDEO ĐÍNH KÈM TRONG HỎI ĐÁP (BO GÓC 30PT & VIỀN GRADIENT GIỐNG HỆT TRONG MÃ)
private struct ChatStyledVideoAttachmentView: SwiftUI.View {
    let urlString: String
    let fileName: String

    @State private var isPlayingInline = false
    @State private var thumbnail: UIImage? = nil
    @State private var isSavingVideo = false
    @State private var saveProgress: Double = 0

    private let frameCornerRadius: CGFloat = CSSTheme.mediaFrameCornerRadius
    private let frameBorderWidth: CGFloat = CSSTheme.mediaFrameLineWidth

    var body: some SwiftUI.View {
        ZStack(alignment: .bottomTrailing) {
            ZStack {
                SwiftUI.Color.black

                if isPlayingInline, let url = URL(string: urlString) {
                    InlineNativeVideoPlayerView(videoURL: url)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    SwiftUI.Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            isPlayingInline = true
                        }
                    } label: {
                        ZStack {
                            if let thumb = thumbnail {
                                SwiftUI.Image(uiImage: thumb)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 245, height: 340)
                                    .clipped()
                            } else {
                                LinearGradient(
                                    colors: [
                                        SwiftUI.Color(red: 18/255, green: 24/255, blue: 42/255),
                                        SwiftUI.Color(red: 38/255, green: 24/255, blue: 72/255)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                                .frame(width: 245, height: 340)
                            }

                            SwiftUI.Color.black.opacity(0.24)

                            VStack(spacing: 10) {
                                ZStack {
                                    Circle()
                                        .fill(SwiftUI.Color.white.opacity(0.22))
                                        .frame(width: 68, height: 68)

                                    Circle()
                                        .fill(CSSTheme.heroGradient)
                                        .frame(width: 54, height: 54)
                                        .overlay(
                                            Circle().stroke(SwiftUI.Color.white.opacity(0.88), lineWidth: 1.8)
                                        )
                                        .shadow(color: CSSTheme.primary.opacity(0.42), radius: 10, x: 0, y: 5)

                                    SwiftUI.Image(systemName: "play.fill")
                                        .font(.system(size: 22, weight: .black))
                                        .foregroundColor(.white)
                                        .offset(x: 2)
                                }

                                SwiftUI.Text("Chạm để phát video")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(SwiftUI.Color.black.opacity(0.58))
                                    .clipShape(Capsule())
                            }
                        }
                    }
                    .buttonStyle(CSSBounceButtonStyle())
                }
            }
            .frame(width: 245, height: 340)
            .clipShape(RoundedRectangle(cornerRadius: frameCornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: frameCornerRadius, style: .continuous)
                    .strokeBorder(
                        CSSTheme.mediaFrameBorderGradient,
                        lineWidth: frameBorderWidth
                    )
            )
            .shadow(color: CSSTheme.secondary.opacity(0.24), radius: 12, x: 0, y: 6)

            // Nút nhỏ lưu video trực tiếp về máy (không qua Safari)
            SwiftUI.Button {
                guard !isSavingVideo else { return }
                isSavingVideo = true
                saveProgress = 0.05
                let downloader = InAppDirectFileDownloader()
                downloader.startDownload(
                    from: urlString,
                    preferredFileName: fileName,
                    onProgress: { p in
                        saveProgress = p
                    },
                    completion: { result in
                        isSavingVideo = false
                        if case .success(let localURL) = result {
                            InAppDirectFileDownloader.presentSaveOrShareSheet(for: localURL)
                        }
                    }
                )
            } label: {
                ZStack {
                    Circle()
                        .fill(SwiftUI.Color.black.opacity(0.62))
                        .frame(width: 34, height: 34)
                        .overlay(Circle().stroke(SwiftUI.Color.white.opacity(0.45), lineWidth: 1))

                    if isSavingVideo {
                        SwiftUI.Text("\(Int(saveProgress * 100))%")
                            .font(.system(size: 9.5, weight: .heavy))
                            .foregroundColor(.white)
                    } else {
                        SwiftUI.Image(systemName: "arrow.down.to.line")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundColor(.white)
                    }
                }
            }
            .padding(12)
        }
        .task(id: urlString) {
            if let loaded = await GuideImageCacheManager.shared.generateRemoteVideoThumbnail(urlString: urlString) {
                self.thumbnail = loaded
            }
        }
    }
}

private struct InlineNativeVideoPlayerView: UIViewControllerRepresentable {
    let videoURL: URL

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let controller = AVPlayerViewController()
        let player = AVPlayer(url: videoURL)
        controller.player = player
        controller.showsPlaybackControls = true
        controller.videoGravity = .resizeAspect
        controller.view.backgroundColor = .black
        player.play()
        return controller
    }

    func updateUIViewController(_ uiViewController: AVPlayerViewController, context: Context) {}

    static func dismantleUIViewController(_ uiViewController: AVPlayerViewController, coordinator: ()) {
        uiViewController.player?.pause()
        uiViewController.player = nil
    }
}

// MARK: - KHUNG ẢNH ĐÍNH KÈM TRONG HỎI ĐÁP
private struct ChatStyledAttachmentImageView: SwiftUI.View {
    let urlString: String
    let onTap: () -> Void

    @State private var uiImage: UIImage? = nil
    @State private var didFail: Bool = false

    private let cornerRadius: CGFloat = CSSTheme.mediaFrameCornerRadius
    private let borderWidth: CGFloat = CSSTheme.mediaFrameLineWidth

    var body: some SwiftUI.View {
        SwiftUI.Button(action: onTap) {
            Group {
                if let image = uiImage {
                    SwiftUI.Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: 255, maxHeight: 330)
                        .clipped()
                } else if didFail {
                    VStack(spacing: 6) {
                        SwiftUI.Image(systemName: "photo.badge.exclamationmark")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundColor(CSSTheme.primary)
                        SwiftUI.Text("Không tải được ảnh")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(CSSTheme.subText)
                    }
                    .frame(width: 220, height: 150)
                    .background(CSSTheme.cardBackground)
                } else {
                    HStack(spacing: 8) {
                        ProgressView()
                            .tint(CSSTheme.primary)
                        SwiftUI.Text("Đang tải ảnh...")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundColor(CSSTheme.subText)
                    }
                    .frame(width: 220, height: 165)
                    .background(CSSTheme.cardBackground)
                }
            }
            .background(SwiftUI.Color.black.opacity(0.04))
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        CSSTheme.mediaFrameBorderGradient,
                        lineWidth: borderWidth
                    )
            )
            .shadow(color: CSSTheme.secondary.opacity(0.20), radius: 10, x: 0, y: 5)
        }
        .buttonStyle(CSSBounceButtonStyle())
        .task(id: urlString) {
            if let cached = GuideImageCacheManager.shared.cachedImage(for: urlString) {
                self.uiImage = cached
                return
            }
            if let loaded = await GuideImageCacheManager.shared.loadAndDecodeImage(urlString: urlString, maxDimension: 1200) {
                self.uiImage = loaded
                self.didFail = false
            } else {
                self.didFail = true
            }
        }
    }
}

// MARK: - THẺ FILE TẢI TRỰC TIẾP VỀ MÁY (NHẤN LÀ TẢI NGAY TRONG APP, KHÔNG MỞ SAFARI)
private struct ChatDirectDownloadFileCard: SwiftUI.View {
    let fileName: String
    let fileSize: Int64?
    let urlString: String
    let isMe: Bool
    let onError: (String) -> Void

    @State private var isDownloading = false
    @State private var progress: Double = 0.0
    @State private var activeDownloader: InAppDirectFileDownloader? = nil

    private var sizeLabel: String {
        if let bytes = fileSize, bytes > 0 {
            return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
        }
        return "Tệp đính kèm"
    }

    var body: some SwiftUI.View {
        SwiftUI.Button {
            guard !isDownloading else { return }
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            isDownloading = true
            progress = 0.02

            let downloader = InAppDirectFileDownloader()
            activeDownloader = downloader
            downloader.startDownload(
                from: urlString,
                preferredFileName: fileName,
                onProgress: { p in
                    self.progress = p
                },
                completion: { result in
                    self.isDownloading = false
                    self.activeDownloader = nil
                    switch result {
                    case .success(let localFileURL):
                        UINotificationFeedbackGenerator().notificationOccurred(.success)
                        InAppDirectFileDownloader.presentSaveOrShareSheet(for: localFileURL)
                    case .failure:
                        onError("Không thể tải tệp về máy. Vui lòng kiểm tra kết nối mạng.")
                    }
                }
            )
        } label: {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(isMe ? SwiftUI.Color.white.opacity(0.22) : CSSTheme.primary.opacity(0.12))
                        .frame(width: 44, height: 44)

                    if isDownloading {
                        ZStack {
                            Circle()
                                .stroke((isMe ? SwiftUI.Color.white : CSSTheme.primary).opacity(0.28), lineWidth: 3)
                                .frame(width: 28, height: 28)
                            Circle()
                                .trim(from: 0, to: CGFloat(max(progress, 0.05)))
                                .stroke(isMe ? SwiftUI.Color.white : CSSTheme.primary, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                                .frame(width: 28, height: 28)
                        }
                    } else {
                        SwiftUI.Image(systemName: "arrow.down.doc.fill")
                            .font(.system(size: 19, weight: .bold))
                            .foregroundColor(isMe ? .white : CSSTheme.primary)
                    }
                }

                VStack(alignment: .leading, spacing: 2.5) {
                    SwiftUI.Text(fileName)
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(isMe ? .white : CSSTheme.darkText)
                        .lineLimit(1)

                    SwiftUI.Text(
                        isDownloading
                        ? "Đang tải về máy... \(Int(progress * 100))%"
                        : "\(sizeLabel) • Chạm để tải về máy"
                    )
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(isMe ? .white.opacity(0.88) : CSSTheme.subText)
                }

                Spacer(minLength: 4)

                SwiftUI.Image(systemName: isDownloading ? "icloud.and.arrow.down.fill" : "arrow.down.circle.fill")
                    .font(.system(size: 19))
                    .foregroundColor(isMe ? .white.opacity(0.95) : CSSTheme.primary)
            }
            .padding(11)
            .frame(maxWidth: 278)
            .background(
                Group {
                    if isMe {
                        CSSTheme.heroGradient
                    } else {
                        CSSTheme.cardBackground.opacity(0.97)
                    }
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(CSSTheme.mediaFrameBorderGradient, lineWidth: isMe ? 0 : 1.6)
            )
            .shadow(color: .black.opacity(0.07), radius: 7, x: 0, y: 3)
        }
        .buttonStyle(CSSBounceButtonStyle())
    }
}

// MARK: - XEM ẢNH TOÀN MÀN HÌNH + LƯU TRỰC TIẾP VỀ MÁY (ĐÃ GỠ BỎ NÚT SAFARI ĐỂ BẢO MẬT LINK GỐC)
private struct FullScreenChatImageViewer: SwiftUI.View {
    let urlString: String
    let onClose: () -> Void

    @State private var image: UIImage? = nil
    @State private var scale: CGFloat = 1.0

    var body: some SwiftUI.View {
        ZStack(alignment: .topTrailing) {
            SwiftUI.Color.black.ignoresSafeArea()

            if let img = image {
                SwiftUI.Image(uiImage: img)
                    .resizable()
                    .scaledToFit()
                    .scaleEffect(scale)
                    .gesture(
                        MagnificationGesture()
                            .onChanged { val in
                                scale = max(1.0, min(val, 4.0))
                            }
                            .onEnded { _ in
                                withAnimation(.spring()) {
                                    scale = 1.0
                                }
                            }
                    )
                    .padding(14)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ProgressView()
                    .tint(.white)
                    .scaleEffect(1.3)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            HStack(spacing: 10) {
                if let img = image {
                    SwiftUI.Button {
                        if let jpgData = img.jpegData(compressionQuality: 0.95) {
                            let tmpURL = FileManager.default.temporaryDirectory.appendingPathComponent("Hinh_anh_\(Int(Date().timeIntervalSince1970)).jpg")
                            try? jpgData.write(to: tmpURL)
                            InAppDirectFileDownloader.presentSaveOrShareSheet(for: tmpURL)
                        }
                    } label: {
                        SwiftUI.Image(systemName: "arrow.down.to.line")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 38, height: 38)
                            .background(SwiftUI.Color.white.opacity(0.22))
                            .clipShape(Circle())
                    }
                }

                SwiftUI.Button(action: onClose) {
                    SwiftUI.Image(systemName: "xmark")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 38, height: 38)
                        .background(SwiftUI.Color.white.opacity(0.22))
                        .clipShape(Circle())
                }
            }
            .padding(.top, 14)
            .padding(.trailing, 18)
        }
        .task(id: urlString) {
            if let cached = GuideImageCacheManager.shared.cachedImage(for: urlString) {
                self.image = cached
                return
            }
            self.image = await GuideImageCacheManager.shared.loadAndDecodeImage(urlString: urlString, maxDimension: 2048)
        }
    }
}

private struct CachedAvatarView: SwiftUI.View {
    let urlString: String?
    let fallbackName: String
    let size: CGFloat
    @State private var avatarImage: UIImage? = nil

    var body: some SwiftUI.View {
        ZStack {
            if let img = avatarImage {
                SwiftUI.Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size, height: size)
                    .clipShape(Circle())
            } else {
                Circle()
                    .fill(CSSTheme.heroGradient)
                    .frame(width: size, height: size)
                SwiftUI.Text(String(fallbackName.prefix(1)).uppercased())
                    .font(.system(size: size * 0.44, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
            }
        }
        .overlay(Circle().stroke(SwiftUI.Color.white.opacity(0.95), lineWidth: 1.4))
        .shadow(color: .black.opacity(0.09), radius: 3, x: 0, y: 1.5)
        .task(id: urlString) {
            guard let url = urlString, !url.isEmpty else { return }
            if let cached = GuideImageCacheManager.shared.cachedImage(for: url) {
                self.avatarImage = cached
                return
            }
            if let loaded = await GuideImageCacheManager.shared.loadAndDecodeImage(urlString: url, maxDimension: 140) {
                self.avatarImage = loaded
            }
        }
    }
}

// MARK: - TAB 1: DASHBOARD TỔNG QUAN & 4G (CHỨA KHUNG HERO BANNER CÓ SẴN 2 ICON NHỎ GỌN)
@MainActor
final class SystemCheckViewModel: ObservableObject {
    @Published var isCellularRefreshEnabled: Bool = {
        CellularRefreshDefaultBootstrapper.applyDefaultTrueIfNeeded()
        return UserDefaults.standard.isCellularRefreshEnabled
    }()

    private var cancellables = Set<AnyCancellable>()

    init() {
        CellularRefreshDefaultBootstrapper.applyDefaultTrueIfNeeded()
        NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.syncCellularRefreshStatus()
            }
            .store(in: &cancellables)
    }

    func syncCellularRefreshStatus() {
        let current = UserDefaults.standard.isCellularRefreshEnabled
        if isCellularRefreshEnabled != current {
            isCellularRefreshEnabled = current
        }
    }

    func setCellularRefreshEnabled(_ enabled: Bool) {
        guard isCellularRefreshEnabled != enabled || UserDefaults.standard.isCellularRefreshEnabled != enabled else { return }
        isCellularRefreshEnabled = enabled
        CellularRefreshManager.shared.setEnabled(enabled)
    }
}

struct SystemCheckDashboardView: SwiftUI.View {
    @Binding var activeTab: NewsSegmentTab
    let isOnline: Bool
    let isSignedIn: Bool
    let onTapSignOut: () -> Void
    @StateObject private var vm = SystemCheckViewModel()

    var body: some SwiftUI.View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 20) {
                // KHUNG "TỔNG QUAN & TÍNH NĂNG" CHỨA LUÔN 2 ICON CHUYỂN ĐỔI BÊN TRONG
                IntegratedBannerSwitchHeader(
                    activeTab: $activeTab,
                    isOnline: isOnline,
                    isSignedIn: isSignedIn,
                    onTapSignOut: onTapSignOut
                )

                shortcutsSection
                automationGuideSection
                shortcutVideoGuideSection
            }
            .padding(.horizontal, 12)
            .padding(.top, 6)
            .padding(.bottom, 50)
        }
        .background(SwiftUI.Color.clear)
        .preferredColorScheme(.light)
        .onAppear {
            vm.syncCellularRefreshStatus()
        }
    }

    private var shortcutsSection: some SwiftUI.View {
        SkySectionCard(
            title: "PHÍM TẮT & LÀM MỚI 4G",
            icon: "bolt.circle.fill",
            color: CSSTheme.primary
        ) {
            CellularRefreshToggleRow(
                title: "Refresh Qua 4G",
                onText: "",
                offText: "",
                isOn: Binding(
                    get: { vm.isCellularRefreshEnabled },
                    set: { vm.setCellularRefreshEnabled($0) }
                )
            )

            ShortcutLinkRow(
                title: "Phím tắt Tắt 4G",
                buttonTitle: "Nhận",
                icon: "antenna.radiowaves.left.and.right.slash",
                color: CSSTheme.secondary,
                urlString: "https://www.icloud.com/shortcuts/ee47f3710b02435883faa746c7355236"
            )

            ShortcutLinkRow(
                title: "Phím tắt Bật 4G",
                buttonTitle: "Nhận",
                icon: "antenna.radiowaves.left.and.right",
                color: CSSTheme.primary,
                urlString: "https://www.icloud.com/shortcuts/10bd8bb0aa1540c4b1221182b835fc43"
            )

            ShortcutLinkRow(
                title: "Auto Refresh 4g 6AM",
                buttonTitle: "Nhận",
                icon: "clock.arrow.2.circlepath",
                color: CSSTheme.green,
                urlString: "https://www.icloud.com/shortcuts/56b0ab8cb0984d0b9a98543ac879eeec"
            )

            ShortcutLinkRow(
                title: "Auto Refresh 4g 3PM",
                buttonTitle: "Nhận",
                icon: "sun.max.circle.fill",
                color: CSSTheme.primary,
                urlString: "https://www.icloud.com/shortcuts/9f93051e8bf142258ffc93e08f3c0849"
            )
        }
    }

    private var automationGuideSection: some SwiftUI.View {
        SkySectionCard(
            title: "HƯỚNG DẪN TỰ ĐỘNG HÓA",
            icon: "bell.badge.fill",
            color: CSSTheme.secondary
        ) {
            VStack(spacing: 22) {
                RemoteGuideImageView(
                    urlString: ChatBackendConfig.guideImage1URL,
                    caption: "Mở Phím Tắt mục Auto Refresh 4G (Auto Refresh 4G 2) và nhấn vào dấu xổ xuống:",
                    loadingText: "Đang tải ảnh...",
                    errorText: "Không tải được ảnh. Vui lòng kiểm tra mạng."
                )

                RemoteGuideImageView(
                    urlString: ChatBackendConfig.guideImage2URL,
                    caption: "Bật nút Tự động hóa:",
                    loadingText: "Đang tải ảnh...",
                    errorText: "Không tải được ảnh. Vui lòng kiểm tra mạng."
                )
            }
        }
    }

    private var shortcutVideoGuideSection: some SwiftUI.View {
        SkySectionCard(
            title: "HƯỚNG DẪN VIDEO PHÍM TẮT",
            icon: "play.rectangle.fill",
            color: CSSTheme.primary
        ) {
            VStack(alignment: .leading, spacing: 14) {
                SwiftUI.Text("Nếu phím tắt tải về không tương thích với phiên bản iOS trên máy của bạn, bạn có thể xem video bên dưới để tự tạo phím tắt.")
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundColor(CSSTheme.pureBlack)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(13)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CSSTheme.innerRowBackground)
                    .cornerRadius(CSSTheme.innerCornerRadius)
                    .overlay(
                        RoundedRectangle(cornerRadius: CSSTheme.innerCornerRadius, style: .continuous)
                            .stroke(CSSTheme.innerBorder, lineWidth: 1)
                    )

                IPhone14VerticalVideoFrameView(
                    videoID: "j0Ng2cYvd1o"
                )
            }
        }
    }
}

struct IPhone14VerticalVideoFrameView: SwiftUI.View {
    let videoID: String
    @State private var isPlayerActive: Bool = false
    @State private var isVisibleOnScreen: Bool = false
    @State private var posterImage: UIImage? = nil

    private let iPhone14CornerRadius: CGFloat = CSSTheme.mediaFrameCornerRadius

    private var maxResThumbnailURL: String {
        "https://i.ytimg.com/vi/\(videoID)/maxresdefault.jpg"
    }

    private var hqThumbnailURL: String {
        "https://i.ytimg.com/vi/\(videoID)/hqdefault.jpg"
    }

    var body: some SwiftUI.View {
        ZStack {
            SwiftUI.Color.black

            if isPlayerActive {
                YouTubeVerticalPlayerWebView(
                    videoID: videoID,
                    isVisibleOnScreen: isVisibleOnScreen,
                    autoplay: true
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .transition(.opacity)
            } else {
                posterPreviewLayer
            }
        }
        .aspectRatio(9.0 / 19.5, contentMode: .fit)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: iPhone14CornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: iPhone14CornerRadius, style: .continuous)
                .strokeBorder(
                    CSSTheme.mediaFrameBorderGradient,
                    lineWidth: CSSTheme.mediaFrameLineWidth
                )
        )
        .shadow(color: CSSTheme.secondary.opacity(0.24), radius: 14, x: 0, y: 7)
        .padding(.horizontal, 4)
        .task(id: videoID) {
            if let cached = GuideImageCacheManager.shared.cachedImage(for: maxResThumbnailURL)
                ?? GuideImageCacheManager.shared.cachedImage(for: hqThumbnailURL) {
                self.posterImage = cached
                return
            }
            if let loadedMax = await GuideImageCacheManager.shared.loadAndDecodeImage(urlString: maxResThumbnailURL) {
                self.posterImage = loadedMax
            } else if let loadedHQ = await GuideImageCacheManager.shared.loadAndDecodeImage(urlString: hqThumbnailURL) {
                self.posterImage = loadedHQ
            }
        }
        .onAppear {
            isVisibleOnScreen = true
        }
        .onDisappear {
            isVisibleOnScreen = false
        }
    }

    private var posterPreviewLayer: some SwiftUI.View {
        SwiftUI.Button {
            withAnimation(.easeInOut(duration: 0.2)) {
                isPlayerActive = true
            }
        } label: {
            ZStack {
                GeometryReader { geo in
                    if let poster = posterImage {
                        SwiftUI.Image(uiImage: poster)
                            .resizable()
                            .scaledToFill()
                            .frame(width: geo.size.width, height: geo.size.height)
                            .clipped()
                    } else {
                        LinearGradient(
                            colors: [
                                SwiftUI.Color(red: 18/255, green: 24/255, blue: 42/255),
                                SwiftUI.Color(red: 36/255, green: 22/255, blue: 68/255)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    }
                }

                LinearGradient(
                    colors: [
                        SwiftUI.Color.black.opacity(0.25),
                        SwiftUI.Color.black.opacity(0.10),
                        SwiftUI.Color.black.opacity(0.45)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )

                VStack(spacing: 14) {
                    ZStack {
                        Circle()
                            .fill(SwiftUI.Color.white.opacity(0.22))
                            .frame(width: 86, height: 86)

                        Circle()
                            .fill(CSSTheme.heroGradient)
                            .frame(width: 70, height: 70)
                            .overlay(
                                Circle()
                                    .stroke(SwiftUI.Color.white.opacity(0.85), lineWidth: 2)
                            )
                            .shadow(color: CSSTheme.primary.opacity(0.45), radius: 12, x: 0, y: 6)

                        SwiftUI.Image(systemName: "play.fill")
                            .font(.system(size: 28, weight: .black))
                            .foregroundColor(.white)
                            .offset(x: 2)
                    }

                    HStack(spacing: 6) {
                        SwiftUI.Image(systemName: "hand.tap.fill")
                            .font(.system(size: 13, weight: .bold))
                        SwiftUI.Text("Chạm để phát video hướng dẫn")
                            .font(.system(size: 13.5, weight: .bold))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(SwiftUI.Color.black.opacity(0.62))
                    .clipShape(Capsule())
                    .overlay(
                        Capsule()
                            .stroke(SwiftUI.Color.white.opacity(0.28), lineWidth: 1)
                    )
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(CSSBounceButtonStyle())
    }
}

struct YouTubeVerticalPlayerWebView: UIViewRepresentable {
    let videoID: String
    let isVisibleOnScreen: Bool
    var autoplay: Bool = true

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.processPool = WebKitWarmupPool.shared.processPool
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.suppressesIncrementalRendering = false

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.bounces = false
        webView.isOpaque = true
        webView.backgroundColor = .black
        webView.scrollView.backgroundColor = .black
        webView.customUserAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        if !isVisibleOnScreen {
            uiView.evaluateJavaScript(
                "var iframe = document.querySelector('iframe'); if (iframe && iframe.contentWindow) { iframe.contentWindow.postMessage('{\"event\":\"command\",\"func\":\"pauseVideo\",\"args\":\"\"}', '*'); }",
                completionHandler: nil
            )
            return
        }

        guard context.coordinator.loadedVideoID != videoID else { return }
        context.coordinator.loadedVideoID = videoID

        let originDomain = "https://sidestore.io"
        let autoParam = autoplay ? "1" : "0"
        let embedURL = "https://www.youtube-nocookie.com/embed/\(videoID)?playsinline=1&autoplay=\(autoParam)&rel=0&modestbranding=1&fs=1&enablejsapi=1&origin=\(originDomain)"

        let embedHTML = """
        <!DOCTYPE html>
        <html>
        <head>
        <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
        <meta name="referrer" content="strict-origin-when-cross-origin">
        <style>
            * { margin: 0; padding: 0; box-sizing: border-box; }
            html, body {
                width: 100%;
                height: 100%;
                background-color: #000000;
                overflow: hidden;
            }
            .video-container {
                position: fixed;
                top: 0;
                left: 0;
                width: 100%;
                height: 100%;
                background-color: #000000;
            }
            iframe {
                width: 100%;
                height: 100%;
                border: 0;
            }
        </style>
        </head>
        <body>
            <div class="video-container">
                <iframe
                    src="\(embedURL)"
                    title="YouTube video player"
                    referrerpolicy="strict-origin-when-cross-origin"
                    allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share"
                    allowfullscreen>
                </iframe>
            </div>
        </body>
        </html>
        """

        uiView.loadHTMLString(embedHTML, baseURL: URL(string: originDomain))
    }

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        uiView.stopLoading()
        if #available(iOS 15.0, *) {
            uiView.pauseAllMediaPlayback()
        }
    }

    final class Coordinator {
        var loadedVideoID: String?
    }
}

struct SkySectionCard<Content: SwiftUI.View>: SwiftUI.View {
    let title: String
    let icon: String
    let color: SwiftUI.Color
    var statusOK: Bool? = nil
    var trailingView: AnyView? = nil
    var footerText: String? = nil
    @ViewBuilder let content: Content

    var body: some SwiftUI.View {
        VStack(alignment: .leading, spacing: 9) {
            SectionHeaderView(
                title: title,
                icon: icon,
                color: color,
                statusOK: statusOK,
                trailingView: trailingView
            )
            .padding(.horizontal, 4)

            VStack(alignment: .leading, spacing: 11) {
                content
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CSSTheme.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: CSSTheme.cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: CSSTheme.cornerRadius, style: .continuous)
                    .stroke(CSSTheme.border, lineWidth: 1.1)
            )
            .shadow(color: .black.opacity(0.05), radius: 12, x: 0, y: 6)
            .shadow(color: CSSTheme.primary.opacity(0.08), radius: 16, x: 0, y: 8)

            if let footerText = footerText, !footerText.isEmpty {
                SwiftUI.Text(footerText)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(CSSTheme.pureBlack)
                    .padding(.horizontal, 6)
                    .padding(.top, 2)
            }
        }
    }
}

struct SectionHeaderView: SwiftUI.View {
    let title: String
    let icon: String
    let color: SwiftUI.Color
    var statusOK: Bool? = nil
    var trailingView: AnyView? = nil

    var body: some SwiftUI.View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(color.opacity(0.14))
                        .frame(width: 24, height: 24)
                    SwiftUI.Image(systemName: icon)
                        .font(.system(size: 12.5, weight: .heavy))
                        .foregroundColor(color)
                }

                SwiftUI.Text(title.uppercased())
                    .font(.system(size: 15, weight: .heavy, design: .rounded))
                    .foregroundColor(CSSTheme.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)

                if let statusOK = statusOK {
                    SwiftUI.Image(systemName: statusOK ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(statusOK ? CSSTheme.green : CSSTheme.red)
                        .animation(.spring(), value: statusOK)
                }

                Spacer(minLength: 4)

                if let trailingView = trailingView {
                    trailingView
                }
            }

            RoundedRectangle(cornerRadius: 1.75)
                .fill(CSSTheme.accentBarGradient)
                .frame(width: 38, height: 3.5)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct CellularRefreshToggleRow: SwiftUI.View {
    let title: String
    var onText: String = ""
    var offText: String = ""
    @Binding var isOn: Bool

    var body: some SwiftUI.View {
        let statusText = isOn ? onText : offText

        HStack(spacing: 13) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill((isOn ? CSSTheme.primary : CSSTheme.secondary).opacity(0.14))
                    .frame(width: 44, height: 44)
                SwiftUI.Image(systemName: "arrow.triangle.2.circlepath.circle.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(isOn ? CSSTheme.primary : CSSTheme.pureBlack)
            }

            VStack(alignment: .leading, spacing: 3) {
                SwiftUI.Text(title)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(CSSTheme.pureBlack)
                if !statusText.isEmpty {
                    SwiftUI.Text(statusText)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(isOn ? CSSTheme.primary : CSSTheme.pureBlack)
                        .lineLimit(1)
                }
            }

            Spacer()

            Toggle("", isOn: $isOn)
                .labelsHidden()
                .tint(CSSTheme.primary)
                .shadow(color: CSSTheme.primary.opacity(0.28), radius: 6, x: 0, y: 3)
        }
        .padding(12)
        .background(CSSTheme.innerRowBackground)
        .cornerRadius(CSSTheme.innerCornerRadius)
        .overlay(
            RoundedRectangle(cornerRadius: CSSTheme.innerCornerRadius, style: .continuous)
                .stroke(CSSTheme.innerBorder, lineWidth: 1.0)
        )
    }
}

struct ShortcutLinkRow: SwiftUI.View {
    let title: String
    let buttonTitle: String
    let icon: String
    let color: SwiftUI.Color
    let urlString: String

    var body: some SwiftUI.View {
        SwiftUI.Button(action: {
            if let url = URL(string: urlString) {
                UIApplication.shared.open(url)
            }
        }) {
            HStack(spacing: 13) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(color.opacity(0.14))
                        .frame(width: 44, height: 44)
                    SwiftUI.Image(systemName: icon)
                        .font(.system(size: 19, weight: .bold))
                        .foregroundColor(color)
                }

                SwiftUI.Text(title)
                    .font(.system(size: 15.5, weight: .bold))
                    .foregroundColor(CSSTheme.pureBlack)
                    .multilineTextAlignment(.leading)

                Spacer()

                HStack(spacing: 4) {
                    SwiftUI.Text(buttonTitle)
                        .font(.system(size: 13, weight: .heavy))
                    SwiftUI.Image(systemName: "arrow.up.right")
                        .font(.system(size: 11, weight: .heavy))
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 7.5)
                .background(
                    LinearGradient(
                        colors: [color, color.opacity(0.84)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .foregroundColor(.white)
                .clipShape(Capsule())
                .shadow(color: color.opacity(0.28), radius: 5, x: 0, y: 3)
            }
            .padding(12)
            .background(CSSTheme.innerRowBackground)
            .cornerRadius(CSSTheme.innerCornerRadius)
            .overlay(
                RoundedRectangle(cornerRadius: CSSTheme.innerCornerRadius, style: .continuous)
                    .stroke(CSSTheme.innerBorder, lineWidth: 1.0)
            )
        }
        .buttonStyle(CSSBounceButtonStyle())
    }
}

struct RemoteGuideImageView: SwiftUI.View {
    var stepBadge: String? = nil
    let urlString: String
    let caption: String
    let loadingText: String
    let errorText: String

    @State private var uiImage: UIImage? = nil
    @State private var didFail: Bool = false

    private let frameCornerRadius: CGFloat = CSSTheme.mediaFrameCornerRadius

    var body: some SwiftUI.View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(spacing: 6) {
                if let badge = stepBadge, !badge.isEmpty {
                    HStack(spacing: 6) {
                        SwiftUI.Image(systemName: "sparkles")
                            .font(.system(size: 11, weight: .heavy))
                        SwiftUI.Text(badge)
                            .font(.system(size: 12, weight: .heavy))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(
                        LinearGradient(
                            colors: [CSSTheme.primary, CSSTheme.secondary],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .clipShape(Capsule())
                    .shadow(color: CSSTheme.primary.opacity(0.25), radius: 4, x: 0, y: 2)
                }

                SwiftUI.Text(caption)
                    .font(.system(size: 14.5, weight: .bold))
                    .foregroundColor(CSSTheme.pureBlack)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
            .padding(13)
            .frame(maxWidth: .infinity)
            .background(CSSTheme.innerRowBackground)
            .cornerRadius(CSSTheme.innerCornerRadius)
            .overlay(
                RoundedRectangle(cornerRadius: CSSTheme.innerCornerRadius, style: .continuous)
                    .stroke(CSSTheme.innerBorder, lineWidth: 1)
            )

            if let image = uiImage {
                SwiftUI.Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity)
                    .background(SwiftUI.Color.black)
                    .clipShape(RoundedRectangle(cornerRadius: frameCornerRadius, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: frameCornerRadius, style: .continuous)
                            .strokeBorder(
                                CSSTheme.mediaFrameBorderGradient,
                                lineWidth: CSSTheme.mediaFrameLineWidth
                            )
                    )
                    .shadow(color: CSSTheme.secondary.opacity(0.24), radius: 14, x: 0, y: 7)
                    .padding(.horizontal, 4)
            } else if didFail {
                VStack(spacing: 8) {
                    SwiftUI.Image(systemName: "wifi.exclamationmark")
                        .font(.title2)
                        .foregroundColor(CSSTheme.primary)
                    SwiftUI.Text(errorText)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundColor(CSSTheme.pureBlack)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, minHeight: 200)
                .background(CSSTheme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: frameCornerRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: frameCornerRadius, style: .continuous)
                        .strokeBorder(
                            CSSTheme.mediaFrameBorderGradient,
                            lineWidth: CSSTheme.mediaFrameLineWidth
                        )
                )
                .shadow(color: CSSTheme.secondary.opacity(0.24), radius: 14, x: 0, y: 7)
                .padding(.horizontal, 4)
            } else {
                HStack(spacing: 10) {
                    ProgressView()
                        .tint(CSSTheme.primary)
                    SwiftUI.Text(loadingText)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundColor(CSSTheme.pureBlack)
                }
                .frame(maxWidth: .infinity, minHeight: 260)
                .background(CSSTheme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: frameCornerRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: frameCornerRadius, style: .continuous)
                        .strokeBorder(
                            CSSTheme.mediaFrameBorderGradient,
                            lineWidth: CSSTheme.mediaFrameLineWidth
                        )
                )
                .shadow(color: CSSTheme.secondary.opacity(0.24), radius: 14, x: 0, y: 7)
                .padding(.horizontal, 4)
            }
        }
        .task(id: urlString) {
            if let cached = GuideImageCacheManager.shared.cachedImage(for: urlString) {
                self.uiImage = cached
                return
            }
            if let loaded = await GuideImageCacheManager.shared.loadAndDecodeImage(urlString: urlString) {
                self.uiImage = loaded
                self.didFail = false
            } else {
                self.didFail = true
            }
        }
    }
}
