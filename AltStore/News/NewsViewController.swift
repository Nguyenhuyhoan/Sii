
//
//  NewsViewController.swift
//  AltStore
//

@preconcurrency import UIKit
import SwiftUI
import WebKit
import Combine
import ImageIO
import AuthenticationServices
import CryptoKit
import Security
import PhotosUI
import UniformTypeIdentifiers

// MARK: - CẤU HÌNH NETLIFY TOKEN (unknow) + GITHUB chat.txt + UPLOAD MEDIA + GOOGLE OAUTH THẬT
private enum ChatBackendConfig {
    static let netlifyTokenScriptURL: String = "https://hoaanhdao.netlify.app/script/chicken.shit"
    static let netlifyAllowedOrigin: String = "https://hoaanhdao.netlify.app"

    /// 2. Cấu hình kho lưu trữ tin nhắn: https://raw.githubusercontent.com/Nguyenhuyhoan/Config/main/chat.txt
    static let githubOwner: String = "Nguyenhuyhoan"
    static let githubRepo: String = "Config"
    static let githubBranch: String = "main"
    static let githubFilePath: String = "chat.txt"

    /// Kho lưu trữ Ảnh & File đính kèm: Nguyenhuyhoan/Test/User
    static let mediaUploadOwner: String = "Nguyenhuyhoan"
    static let mediaUploadRepo: String = "Test"
    static let mediaUploadFolder: String = "User"
    static let maxAttachmentBytes: Int = 24 * 1024 * 1024 // Giới hạn an toàn GitHub API (~24MB)

    /// Số lượng tin nhắn tối đa giữ lại trong file chat.txt để file luôn nhẹ và tải nhanh
    static let maxStoredMessages: Int = 200

    /// 3. Mã iOS Client ID của Google Cloud
    static let googleIOSClientID: String = "182947212341-3i3kdsddq74fus81amskhcs2c7n9iucf.apps.googleusercontent.com"

    /// Kênh tín hiệu tức thì giúp báo cho các máy khác đọc lại chat.txt ngay lập tức không độ trễ
    static let realtimePingTopic: String = "hoaanhdao_config_chattxt_sync_v1"
}

// MARK: - BỘ XỬ LÝ TÊN HIỂN THỊ TỪ GMAIL (BỎ SỐ + BỎ @GMAIL.COM)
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
    static let darkText = SwiftUI.Color(red: 0/255, green: 0/255, blue: 0/255)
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

    static let heroStart = SwiftUI.Color(red: 0/255, green: 123/255, blue: 255/255).opacity(0.95)
    static let heroEnd = SwiftUI.Color(red: 111/255, green: 66/255, blue: 193/255).opacity(0.92)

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
    static let chatImageLineWidth: CGFloat = 3.2

    static let cornerRadius: CGFloat = 18.0
    static let innerCornerRadius: CGFloat = 14.0
    static let pageBackground = SwiftUI.Color(red: 243/255, green: 224/255, blue: 255/255)
    static let cardBackground = SwiftUI.Color.white
    static let cardHeaderBackground = SwiftUI.Color(red: 248/255, green: 249/255, blue: 250/255).opacity(0.95)
    static let innerRowBackground = SwiftUI.Color(red: 245/255, green: 248/255, blue: 255/255)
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
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .opacity(configuration.isPressed ? 0.90 : 1.0)
            .animation(.spring(response: 0.24, dampingFraction: 0.68), value: configuration.isPressed)
    }
}

private struct CSSHeroBannerView: SwiftUI.View {
    let title: String
    let subtitle: String
    var iconName: String = "shield.lefthalf.filled.badge.checkmark"
    @State private var isAppeared = false

    var body: some SwiftUI.View {
        VStack(spacing: 6) {
            HStack(spacing: 9) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [
                                    CSSTheme.pinkGradientStart,
                                    CSSTheme.pinkGradientEnd
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 32, height: 32)
                        .overlay(
                            Circle()
                                .stroke(SwiftUI.Color.white.opacity(0.65), lineWidth: 1.2)
                        )

                    SwiftUI.Image(systemName: iconName)
                        .font(.system(size: 14.5, weight: .bold))
                        .foregroundColor(.white)
                }

                SwiftUI.Text(title)
                    .font(.system(size: 22, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .multilineTextAlignment(.center)
                    .shadow(color: .black.opacity(0.28), radius: 4, x: 0, y: 2)
            }

            SwiftUI.Text(subtitle)
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundColor(.white.opacity(0.96))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .padding(.horizontal, 14)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: CSSTheme.cornerRadius, style: .continuous)
                    .fill(CSSTheme.heroGradient)

                GeometryReader { geo in
                    Circle()
                        .fill(SwiftUI.Color.white.opacity(0.12))
                        .frame(width: 120, height: 120)
                        .offset(x: geo.size.width - 75, y: -45)
                }
                .clipShape(RoundedRectangle(cornerRadius: CSSTheme.cornerRadius, style: .continuous))
            }
        )
        .overlay(
            RoundedRectangle(cornerRadius: CSSTheme.cornerRadius, style: .continuous)
                .stroke(SwiftUI.Color.white.opacity(0.32), lineWidth: 1.2)
        )
        .shadow(color: CSSTheme.primary.opacity(0.26), radius: 14, x: 0, y: 7)
        .opacity(isAppeared ? 1 : 0)
        .offset(y: isAppeared ? 0 : -10)
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.85).delay(0.05)) {
                isAppeared = true
            }
        }
    }
}

// MARK: - IMAGE CACHE & WEBKIT WARMUP
private final class GuideImageCacheManager: @unchecked Sendable {
    static let shared = GuideImageCacheManager()
    private let cache = NSCache<NSString, UIImage>()
    private let session: URLSession
    private let lock = NSLock()
    private var inFlightTasks: [String: Task<UIImage?, Never>] = [:]

    private init() {
        cache.countLimit = 90
        cache.totalCostLimit = 80 * 1024 * 1024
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
            "https://raw.githubusercontent.com/Nguyenhuyhoan/icons/main/IMG_2589.jpeg",
            "https://raw.githubusercontent.com/Nguyenhuyhoan/icons/main/IMG_2588.jpeg",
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
                    if url.host == "raw.githubusercontent.com",
                       let token = try? await NetlifyUnknowTokenResolver.shared.resolveGitHubToken(),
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

// MARK: - CONTAINER CHIA 2 TAB: [TÍNH NĂNG & 4G] | [CHAT TRỰC TUYẾN]
private enum NewsSegmentTab: Int, CaseIterable {
    case dashboard = 0
    case liveChat = 1

    var title: String {
        switch self {
        case .dashboard: return "Tính năng & 4G"
        case .liveChat: return "Chat Trực Tuyến"
        }
    }

    var icon: String {
        switch self {
        case .dashboard: return "bolt.shield.fill"
        case .liveChat: return "bubble.left.and.bubble.right.fill"
        }
    }
}

struct NewsTwoTabsContainerView: SwiftUI.View {
    @State private var activeTab: NewsSegmentTab = .dashboard
    @Namespace private var tabAnimation

    var body: some SwiftUI.View {
        VStack(spacing: 8) {
            segmentedHeader
                .padding(.horizontal, 10)
                .padding(.top, 4)

            ZStack {
                SystemCheckDashboardView()
                    .opacity(activeTab == .dashboard ? 1 : 0)
                    .allowsHitTesting(activeTab == .dashboard)

                GitHubRealtimeChatView(isTabSelected: activeTab == .liveChat)
                    .opacity(activeTab == .liveChat ? 1 : 0)
                    .allowsHitTesting(activeTab == .liveChat)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(SwiftUI.Color.clear)
        .preferredColorScheme(.light)
    }

    private var segmentedHeader: some SwiftUI.View {
        HStack(spacing: 5) {
            ForEach(NewsSegmentTab.allCases, id: \.rawValue) { tab in
                let isSelected = (activeTab == tab)
                SwiftUI.Button {
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
                        activeTab = tab
                    }
                } label: {
                    HStack(spacing: 6) {
                        SwiftUI.Image(systemName: tab.icon)
                            .font(.system(size: 13, weight: .bold))
                        SwiftUI.Text(tab.title)
                            .font(.system(size: 14, weight: .heavy, design: .rounded))
                            .lineLimit(1)
                    }
                    .foregroundColor(isSelected ? .white : CSSTheme.pureBlack.opacity(0.72))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(
                        ZStack {
                            if isSelected {
                                Capsule()
                                    .fill(CSSTheme.heroGradient)
                                    .matchedGeometryEffect(id: "SelectedNewsTab", in: tabAnimation)
                                    .shadow(color: CSSTheme.primary.opacity(0.28), radius: 6, x: 0, y: 3)
                            }
                        }
                    )
                }
                .buttonStyle(CSSBounceButtonStyle())
            }
        }
        .padding(4)
        .background(CSSTheme.cardBackground.opacity(0.95))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(CSSTheme.border, lineWidth: 1.0))
        .shadow(color: .black.opacity(0.04), radius: 6, x: 0, y: 3)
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
        case file
    }

    let kind: Kind
    let data: Data
    let fileName: String
    let previewImage: UIImage?

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: Int64(data.count), countStyle: .file)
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

    // Trường đính kèm Ảnh / File lưu trên Nguyenhuyhoan/Test/User (Tương thích ngược 100% với tin nhắn cũ)
    var attachmentURL: String? = nil
    var attachmentType: String? = nil // "image" | "file"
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
            return text
        }
        if attachmentType == "image" {
            return "[Hình ảnh]"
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

// MARK: - TRÌNH GỌI LỆNH unknow TỪ NETLIFY (VƯỢT PHONG ẤN ORIGIN/REFERER)
private actor NetlifyUnknowTokenResolver {
    static let shared = NetlifyUnknowTokenResolver()
    private var cachedToken: String? = nil
    private var lastFetchDate: Date = .distantPast

    func resolveGitHubToken(forceRefresh: Bool = false) async throws -> String {
        if !forceRefresh,
           let token = cachedToken,
           !token.isEmpty,
           Date().timeIntervalSince(lastFetchDate) < 1800 {
            return token
        }

        guard let url = URL(string: ChatBackendConfig.netlifyTokenScriptURL) else {
            throw NSError(domain: "NetlifyToken", code: -1, userInfo: [NSLocalizedDescriptionKey: "URL Netlify không hợp lệ."])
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
            throw NSError(domain: "NetlifyToken", code: -2, userInfo: [NSLocalizedDescriptionKey: "Không nhận được phản hồi từ Netlify."])
        }

        if http.statusCode == 403 {
            throw NSError(domain: "NetlifyToken", code: 403, userInfo: [NSLocalizedDescriptionKey: "Bị chặn bởi phong ấn 403 trên Netlify. Hãy kiểm tra Origin."])
        }

        guard (200...299).contains(http.statusCode),
              let rawBody = String(data: data, encoding: .utf8) else {
            throw NSError(domain: "NetlifyToken", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: "Không tìm thấy file chứa lệnh unknow trên Netlify (HTTP \(http.statusCode))."])
        }

        if let extracted = Self.extractUnknowVariable(from: rawBody) {
            self.cachedToken = extracted
            self.lastFetchDate = Date()
            return extracted
        }

        throw NSError(domain: "NetlifyToken", code: -3, userInfo: [NSLocalizedDescriptionKey: "Không tìm thấy biến `unknow` hợp lệ từ máy chủ Netlify."])
    }

    func invalidateToken() {
        cachedToken = nil
    }

    private static func extractUnknowVariable(from text: String) -> String? {
        let patterns = [
            #"unknow\s*[:=]\s*["'`]([^"'`\s]+)["'`]"#,
            #"(ghp_[A-Za-z0-9]{30,})"#,
            #"(github_pat_[A-Za-z0-9_]{30,})"#
        ]

        for pattern in patterns {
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

        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("ghp_") || trimmed.hasPrefix("github_pat_") {
            return trimmed
        }
        return nil
    }
}

// MARK: - BỘ UPLOAD ẢNH & FILE LÊN GITHUB: Nguyenhuyhoan/Test/User
private actor GitHubMediaUploader {
    static let shared = GitHubMediaUploader()
    private var resolvedDefaultBranch: String? = nil

    private func fetchDefaultBranch(token: String) async -> String {
        if let branch = resolvedDefaultBranch {
            return branch
        }
        let repoURL = URL(string: "https://api.github.com/repos/\(ChatBackendConfig.mediaUploadOwner)/\(ChatBackendConfig.mediaUploadRepo)")!
        var req = URLRequest(url: repoURL)
        req.httpMethod = "GET"
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")

        if let (data, res) = try? await URLSession.shared.data(for: req),
           (res as? HTTPURLResponse)?.statusCode == 200,
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let defaultBranch = json["default_branch"] as? String,
           !defaultBranch.isEmpty {
            resolvedDefaultBranch = defaultBranch
            return defaultBranch
        }
        return "main"
    }

    func uploadToUserFolder(data: Data, originalFileName: String, senderName: String) async throws -> String {
        guard data.count <= ChatBackendConfig.maxAttachmentBytes else {
            throw NSError(domain: "GitHubMedia", code: 413, userInfo: [NSLocalizedDescriptionKey: "Tệp quá lớn (tối đa 24MB). Vui lòng chọn tệp nhẹ hơn."])
        }

        var token = try await NetlifyUnknowTokenResolver.shared.resolveGitHubToken()
        let branch = await fetchDefaultBranch(token: token)

        let sanitizedOriginal = Self.sanitizeFileName(originalFileName)
        let timestamp = Int64(Date().timeIntervalSince1970 * 1000)
        let shortID = UUID().uuidString.prefix(5).lowercased()
        let uniqueFileName = "\(timestamp)_\(shortID)_\(sanitizedOriginal)"
        let encodedFileName = uniqueFileName.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? uniqueFileName

        let repoPath = "\(ChatBackendConfig.mediaUploadFolder)/\(encodedFileName)"
        let apiURL = URL(string: "https://api.github.com/repos/\(ChatBackendConfig.mediaUploadOwner)/\(ChatBackendConfig.mediaUploadRepo)/contents/\(repoPath)")!

        for attempt in 0..<2 {
            var putReq = URLRequest(url: apiURL)
            putReq.httpMethod = "PUT"
            putReq.timeoutInterval = 60
            putReq.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            putReq.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            putReq.setValue("application/json", forHTTPHeaderField: "Content-Type")
            putReq.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")

            let body: [String: Any] = [
                "message": "Upload \(uniqueFileName) by \(senderName)",
                "content": data.base64EncodedString(),
                "branch": branch
            ]
            putReq.httpBody = try JSONSerialization.data(withJSONObject: body)

            let (resData, response) = try await URLSession.shared.data(for: putReq)
            guard let http = response as? HTTPURLResponse else {
                throw NSError(domain: "GitHubMedia", code: -1, userInfo: [NSLocalizedDescriptionKey: "Mất kết nối khi tải tệp lên GitHub."])
            }

            if http.statusCode == 200 || http.statusCode == 201 {
                if let json = try? JSONSerialization.jsonObject(with: resData) as? [String: Any],
                   let contentObj = json["content"] as? [String: Any],
                   let downloadURL = contentObj["download_url"] as? String,
                   !downloadURL.isEmpty {
                    return downloadURL
                }
                return "https://raw.githubusercontent.com/\(ChatBackendConfig.mediaUploadOwner)/\(ChatBackendConfig.mediaUploadRepo)/\(branch)/\(ChatBackendConfig.mediaUploadFolder)/\(encodedFileName)"
            } else if http.statusCode == 401 && attempt == 0 {
                await NetlifyUnknowTokenResolver.shared.invalidateToken()
                token = try await NetlifyUnknowTokenResolver.shared.resolveGitHubToken(forceRefresh: true)
                continue
            } else {
                let msg = (try? JSONSerialization.jsonObject(with: resData) as? [String: Any])?["message"] as? String ?? "HTTP \(http.statusCode)"
                throw NSError(domain: "GitHubMedia", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: "Không thể lưu vào \(ChatBackendConfig.mediaUploadOwner)/\(ChatBackendConfig.mediaUploadRepo)/\(ChatBackendConfig.mediaUploadFolder): \(msg)"])
            }
        }

        throw NSError(domain: "GitHubMedia", code: -2, userInfo: [NSLocalizedDescriptionKey: "Tải tệp lên thất bại, vui lòng thử lại."])
    }

    private static func sanitizeFileName(_ name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "file.bin" }
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "._-"))
        let cleanedScalars = trimmed.unicodeScalars.map { allowed.contains($0) ? Character($0) : Character("_") }
        let result = String(cleanedScalars)
        return String(result.suffix(60))
    }
}

// MARK: - GITHUB chat.txt STORAGE ENGINE (ĐỌC / GHI / CHỐNG XUNG ĐỘT SHA)
private struct GitHubFileResponse: Decodable {
    let sha: String
    let content: String?
    let encoding: String?
}

private actor GitHubChatTxtRepository {
    static let shared = GitHubChatTxtRepository()

    private var lastETag: String? = nil
    private var lastKnownSHA: String? = nil
    private var cachedMessages: [LiveChatMessage] = []

    private var contentsAPIURL: URL {
        var comps = URLComponents(string: "https://api.github.com/repos/\(ChatBackendConfig.githubOwner)/\(ChatBackendConfig.githubRepo)/contents/\(ChatBackendConfig.githubFilePath)")!
        comps.queryItems = [URLQueryItem(name: "ref", value: ChatBackendConfig.githubBranch)]
        return comps.url!
    }

    private var rawFallbackURL: URL {
        URL(string: "https://raw.githubusercontent.com/\(ChatBackendConfig.githubOwner)/\(ChatBackendConfig.githubRepo)/\(ChatBackendConfig.githubBranch)/\(ChatBackendConfig.githubFilePath)?t=\(Int(Date().timeIntervalSince1970))")!
    }

    func fetchMessages(forceIgnoreETag: Bool = false) async throws -> [LiveChatMessage] {
        let token = try? await NetlifyUnknowTokenResolver.shared.resolveGitHubToken()

        var req = URLRequest(url: contentsAPIURL)
        req.httpMethod = "GET"
        req.cachePolicy = .reloadIgnoringLocalCacheData
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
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
                let fileObj = try JSONDecoder().decode(GitHubFileResponse.self, from: data)
                self.lastKnownSHA = fileObj.sha
                let textContent = Self.decodeGitHubBase64(fileObj.content ?? "")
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
        var token = try await NetlifyUnknowTokenResolver.shared.resolveGitHubToken()

        for attempt in 0..<3 {
            let currentSnapshot = try await fetchLatestContentAndSHA(token: token)
            var updatedList = mutator(currentSnapshot.messages)
            updatedList.sort { $0.timestampMs < $1.timestampMs }
            if updatedList.count > ChatBackendConfig.maxStoredMessages {
                updatedList = Array(updatedList.suffix(ChatBackendConfig.maxStoredMessages))
            }

            let serializedTxt = Self.serializeChatTxt(updatedList)
            let base64Content = Data(serializedTxt.utf8).base64EncodedString()

            let putURL = URL(string: "https://api.github.com/repos/\(ChatBackendConfig.githubOwner)/\(ChatBackendConfig.githubRepo)/contents/\(ChatBackendConfig.githubFilePath)")!
            var putReq = URLRequest(url: putURL)
            putReq.httpMethod = "PUT"
            putReq.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            putReq.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            putReq.setValue("application/json", forHTTPHeaderField: "Content-Type")
            putReq.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")

            var body: [String: Any] = [
                "message": commitMessage,
                "content": base64Content,
                "branch": ChatBackendConfig.githubBranch
            ]
            if let sha = currentSnapshot.sha {
                body["sha"] = sha
            }
            putReq.httpBody = try JSONSerialization.data(withJSONObject: body)

            let (resData, res) = try await URLSession.shared.data(for: putReq)
            guard let http = res as? HTTPURLResponse else {
                throw NSError(domain: "GitHubChatTxt", code: -1, userInfo: [NSLocalizedDescriptionKey: "Lỗi kết nối tới GitHub."])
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
                token = try await NetlifyUnknowTokenResolver.shared.resolveGitHubToken(forceRefresh: true)
                continue
            } else {
                let serverMsg = (try? JSONSerialization.jsonObject(with: resData) as? [String: Any])?["message"] as? String ?? "HTTP \(http.statusCode)"
                throw NSError(domain: "GitHubChatTxt", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: "GitHub từ chối lưu chat.txt: \(serverMsg)"])
            }
        }

        throw NSError(domain: "GitHubChatTxt", code: 409, userInfo: [NSLocalizedDescriptionKey: "Phòng chat đang đông, vui lòng bấm gửi lại."])
    }

    private func fetchLatestContentAndSHA(token: String) async throws -> (messages: [LiveChatMessage], sha: String?) {
        var req = URLRequest(url: contentsAPIURL)
        req.httpMethod = "GET"
        req.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")

        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            return (cachedMessages, lastKnownSHA)
        }
        if http.statusCode == 404 {
            return ([], nil)
        }
        if http.statusCode == 200 {
            let fileObj = try JSONDecoder().decode(GitHubFileResponse.self, from: data)
            let decoded = Self.decodeGitHubBase64(fileObj.content ?? "")
            return (Self.parseChatTxt(decoded), fileObj.sha)
        }
        return (cachedMessages, lastKnownSHA)
    }

    private static func decodeGitHubBase64(_ rawBase64: String) -> String {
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

// MARK: - HELPER ĐĂNG NHẬP THẬT GOOGLE OAUTH 2.0 (PKCE)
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

// MARK: - IMAGE COMPRESSION HELPER CHO CHAT
private enum ChatImagePreparer {
    static func compressForUpload(_ image: UIImage, maxDimension: CGFloat = 1440, quality: CGFloat = 0.78) -> Data? {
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
}

// MARK: - PICKERS (CHỌN ẢNH & CHỌN FILE)
private struct ChatPhotoPickerSheet: UIViewControllerRepresentable {
    var onSelectImage: (UIImage, String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onSelectImage: onSelectImage)
    }

    func makeUIViewController(context: Context) -> PHPickerViewController {
        var config = PHPickerConfiguration(photoLibrary: .shared())
        config.filter = .images
        config.selectionLimit = 1
        let picker = PHPickerViewController(configuration: config)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: PHPickerViewController, context: Context) {}

    final class Coordinator: NSObject, PHPickerViewControllerDelegate {
        let onSelectImage: (UIImage, String) -> Void

        init(onSelectImage: @escaping (UIImage, String) -> Void) {
            self.onSelectImage = onSelectImage
        }

        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            picker.dismiss(animated: true)
            guard let provider = results.first?.itemProvider,
                  provider.canLoadObject(ofClass: UIImage.self) else { return }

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

private struct ChatDocumentPickerSheet: UIViewControllerRepresentable {
    var onSelectFile: (Data, String, UIImage?) -> Void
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
        let onSelectFile: (Data, String, UIImage?) -> Void
        let onError: (String) -> Void

        init(onSelectFile: @escaping (Data, String, UIImage?) -> Void, onError: @escaping (String) -> Void) {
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
                let data = try Data(contentsOf: url)
                if data.count > ChatBackendConfig.maxAttachmentBytes {
                    onError("File vượt quá 24MB. Vui lòng chọn file nhỏ hơn.")
                    return
                }
                let fileName = url.lastPathComponent
                let ext = url.pathExtension.lowercased()
                let imageExts: Set<String> = ["jpg", "jpeg", "png", "webp", "heic", "gif"]
                if imageExts.contains(ext), let img = UIImage(data: data) {
                    onSelectFile(data, fileName, img)
                } else {
                    onSelectFile(data, fileName, nil)
                }
            } catch {
                onError("Không đọc được file đã chọn.")
            }
        }
    }
}

// MARK: - VIEW MODEL CHAT GITHUB chat.txt + UPLOAD MEDIA Nguyenhuyhoan/Test/User
@MainActor
final class GitHubRealtimeChatViewModel: ObservableObject {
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

    // MARK: Đăng nhập thật bằng Google OAuth 2.0 (PKCE)
    func signInWithGoogleReal() {
        errorBanner = nil
        let clientID = ChatBackendConfig.googleIOSClientID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clientID.isEmpty, let scheme = OAuthPKCEHelper.reversedClientScheme(from: clientID) else {
            errorBanner = "Chưa cấu hình googleIOSClientID hợp lệ."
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
                if let error = error {
                    self.isSigningIn = false
                    self.errorBanner = "Lỗi xác thực Google: \(error.localizedDescription)"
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
                errorBanner = "Tài khoản Google không cung cấp địa chỉ Gmail hợp lệ."
            }
        } catch {
            errorBanner = "Lỗi kết nối máy chủ Google OAuth."
        }
    }

    func signOut() {
        pendingAttachment = nil
        replyingTo = nil
        setVerifiedUser(nil)
    }

    // MARK: Chọn Ảnh & File đính kèm
    func attachPickedImage(_ image: UIImage, fileName: String) {
        guard let compressed = ChatImagePreparer.compressForUpload(image) else {
            errorBanner = "Không thể xử lý ảnh đã chọn."
            return
        }
        errorBanner = nil
        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
            pendingAttachment = PendingChatAttachment(
                kind: .image,
                data: compressed,
                fileName: fileName,
                previewImage: image
            )
        }
    }

    func attachPickedDocument(data: Data, fileName: String, previewImage: UIImage?) {
        errorBanner = nil
        if let preview = previewImage, let compressed = ChatImagePreparer.compressForUpload(preview) {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                pendingAttachment = PendingChatAttachment(
                    kind: .image,
                    data: compressed,
                    fileName: fileName,
                    previewImage: preview
                )
            }
        } else {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                pendingAttachment = PendingChatAttachment(
                    kind: .file,
                    data: data,
                    fileName: fileName,
                    previewImage: nil
                )
            }
        }
    }

    // MARK: Kết nối đồng bộ `chat.txt` + Luồng tín hiệu tức thì
    func startConnection() {
        guard syncPollingTask == nil else { return }
        isLoadingHistory = messages.isEmpty

        syncPollingTask = Task { [weak self] in
            guard let self = self else { return }
            _ = try? await NetlifyUnknowTokenResolver.shared.resolveGitHubToken()

            while !Task.isCancelled {
                do {
                    let loaded = try await GitHubChatTxtRepository.shared.fetchMessages()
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

    // MARK: Gửi tin nhắn + Upload Ảnh/File vào Nguyenhuyhoan/Test/User + Lưu chat.txt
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
                    self.uploadStatusText = att.kind == .image
                        ? "Đang tải ảnh lên Test/User..."
                        : "Đang tải tệp lên Test/User..."

                    let remoteURL = try await GitHubMediaUploader.shared.uploadToUserFolder(
                        data: att.data,
                        originalFileName: att.fileName,
                        senderName: cleanSenderName
                    )

                    if let preview = att.previewImage {
                        GuideImageCacheManager.shared.storeImage(preview, for: remoteURL)
                    }

                    uploadedURL = remoteURL
                    uploadedType = att.kind.rawValue
                    uploadedName = att.fileName
                    uploadedSize = Int64(att.data.count)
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
                    text: String(trimmed.prefix(800)),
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

                let savedList = try await GitHubChatTxtRepository.shared.mutateChatTxt(
                    commitMessage: "Chat from \(cleanSenderName)"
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
                let updated = try await GitHubChatTxtRepository.shared.mutateChatTxt(
                    commitMessage: "Delete message \(msg.id)"
                ) { existing in
                    existing.filter { $0.id != msg.id }
                }
                self.applyLoadedMessages(updated)

                var tombstone = msg
                tombstone.isDeleted = true
                await self.broadcastInstantSignal(tombstone)
            } catch {
                self.errorBanner = "Không xoá được tin nhắn: \(error.localizedDescription)"
            }
        }
    }
}

// MARK: - GIAO DIỆN PHÒNG CHAT RỘNG TỐI ĐA + NÚT ĐĂNG XUẤT GÓC PHẢI + ẢNH/FILE
struct GitHubRealtimeChatView: SwiftUI.View {
    let isTabSelected: Bool
    @StateObject private var vm = GitHubRealtimeChatViewModel()

    @State private var showPhotoPicker = false
    @State private var showDocumentPicker = false
    @State private var fullScreenImageURL: String? = nil
    @State private var showSignOutConfirm = false

    var body: some SwiftUI.View {
        VStack(spacing: 8) {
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
                .padding(.vertical, 9)
                .background(CSSTheme.cardBackground.opacity(0.96))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(CSSTheme.red.opacity(0.25), lineWidth: 1))
                .padding(.horizontal, 8)
            }

            messagesScrollArea
                .padding(.horizontal, 8)

            if vm.currentUser != nil {
                composerArea
                    .padding(.horizontal, 8)
                    .padding(.bottom, 6)
            } else {
                googleRealSignInButtonArea
                    .padding(.horizontal, 10)
                    .padding(.bottom, 8)
            }
        }
        .sheet(isPresented: $showPhotoPicker) {
            ChatPhotoPickerSheet { image, name in
                vm.attachPickedImage(image, fileName: name)
            }
        }
        .sheet(isPresented: $showDocumentPicker) {
            ChatDocumentPickerSheet(
                onSelectFile: { data, name, previewImg in
                    vm.attachPickedDocument(data: data, fileName: name, previewImage: previewImg)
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
        .confirmationDialog(
            "Đăng xuất tài khoản Google khỏi phòng chat?",
            isPresented: $showSignOutConfirm,
            titleVisibility: .visible
        ) {
            SwiftUI.Button("Đăng xuất", role: .destructive) {
                vm.signOut()
            }
            SwiftUI.Button("Huỷ", role: .cancel) {}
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

    private var messagesScrollArea: some SwiftUI.View {
        ScrollViewReader { proxy in
            ZStack(alignment: .topTrailing) {
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 12) {
                        if vm.messages.isEmpty && !vm.isLoadingHistory {
                            emptyChatPlaceholder
                                .padding(.top, 56)
                        } else {
                            ForEach(vm.messages) { msg in
                                LiveChatBubbleRow(
                                    msg: msg,
                                    isMe: msg.senderId == vm.currentUser?.uid,
                                    onReply: {
                                        if vm.currentUser != nil {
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
                                    }
                                )
                                .id(msg.id)
                            }
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.top, vm.currentUser != nil ? 46 : 12)
                    .padding(.bottom, 12)
                }
                .onTapGesture {
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                }

                // Icon Đăng xuất nổi góc trên bên phải trong khung chat (chỉ icon, không chữ)
                if vm.currentUser != nil {
                    SwiftUI.Button {
                        showSignOutConfirm = true
                    } label: {
                        ZStack {
                            Circle()
                                .fill(CSSTheme.cardBackground.opacity(0.94))
                                .frame(width: 34, height: 34)
                                .overlay(
                                    Circle()
                                        .stroke(CSSTheme.red.opacity(0.28), lineWidth: 1.1)
                                )
                                .shadow(color: .black.opacity(0.10), radius: 6, x: 0, y: 3)

                            SwiftUI.Image(systemName: "rectangle.portrait.and.arrow.right")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(CSSTheme.red)
                                .offset(x: 1)
                        }
                    }
                    .buttonStyle(CSSBounceButtonStyle())
                    .padding(.top, 9)
                    .padding(.trailing, 10)
                    .accessibilityLabel("Đăng xuất")
                }

                if vm.isLoadingHistory {
                    VStack(spacing: 8) {
                        ProgressView()
                            .tint(CSSTheme.primary)
                        SwiftUI.Text("Đang tải tin nhắn...")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(CSSTheme.subText)
                    }
                    .padding(16)
                    .background(CSSTheme.cardBackground.opacity(0.95))
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(CSSTheme.cardBackground.opacity(0.90))
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(CSSTheme.border, lineWidth: 1.1)
            )
            .shadow(color: CSSTheme.primary.opacity(0.06), radius: 10, x: 0, y: 4)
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

    private var emptyChatPlaceholder: some SwiftUI.View {
        VStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(CSSTheme.primary.opacity(0.10))
                    .frame(width: 64, height: 64)
                SwiftUI.Image(systemName: "bubble.left.and.bubble.right.fill")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundColor(CSSTheme.primary)
            }

            SwiftUI.Text("Bắt đầu cuộc trò chuyện")
                .font(.system(size: 16, weight: .heavy, design: .rounded))
                .foregroundColor(CSSTheme.pureBlack)

            SwiftUI.Text("Hỗ trợ gửi tin nhắn, hình ảnh và tệp đính kèm tức thì.")
                .font(.system(size: 13.5, weight: .medium))
                .foregroundColor(CSSTheme.subText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)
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

                SwiftUI.Text(vm.isSigningIn ? "Đang xác thực Google..." : "Đăng nhập bằng Google để Chat")
                    .font(.system(size: 15.5, weight: .heavy, design: .rounded))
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
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(CSSTheme.border, lineWidth: 1))
            }

            if let reply = vm.replyingTo {
                HStack(spacing: 8) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(CSSTheme.primary)
                        .frame(width: 3.5, height: 28)

                    VStack(alignment: .leading, spacing: 1) {
                        SwiftUI.Text("Trả lời \(reply.cleanDisplayName)")
                            .font(.system(size: 11.5, weight: .heavy))
                            .foregroundColor(CSSTheme.primary)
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
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(CSSTheme.border, lineWidth: 1))
            }

            if let att = vm.pendingAttachment {
                pendingAttachmentPreviewBar(att)
            }

            HStack(spacing: 7) {
                Menu {
                    SwiftUI.Button {
                        showPhotoPicker = true
                    } label: {
                        Label("Chọn Ảnh từ Thư viện", systemImage: "photo.on.rectangle.angled")
                    }

                    SwiftUI.Button {
                        showDocumentPicker = true
                    } label: {
                        Label("Đính kèm Tệp (File)", systemImage: "doc.badge.plus")
                    }
                } label: {
                    ZStack {
                        Circle()
                            .fill(CSSTheme.innerRowBackground)
                            .frame(width: 39, height: 39)
                            .overlay(
                                Circle().stroke(CSSTheme.innerBorder, lineWidth: 1)
                            )
                        SwiftUI.Image(systemName: "plus")
                            .font(.system(size: 16.5, weight: .bold))
                            .foregroundColor(CSSTheme.primary)
                    }
                }
                .disabled(vm.isSending)

                TextField("Nhập tin nhắn...", text: $vm.inputText)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(CSSTheme.pureBlack)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 10)
                    .background(CSSTheme.innerRowBackground)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(CSSTheme.innerBorder, lineWidth: 1))
                    .submitLabel(.send)
                    .onSubmit {
                        vm.sendMessage()
                    }

                SwiftUI.Button {
                    vm.sendMessage()
                } label: {
                    ZStack {
                        if vm.isSending {
                            ProgressView()
                                .tint(.white)
                        } else {
                            SwiftUI.Image(systemName: "paperplane.fill")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(.white)
                                .offset(x: -1, y: 1)
                        }
                    }
                    .frame(width: 40, height: 40)
                    .background(
                        vm.canSendCurrentInput
                        ? CSSTheme.heroGradient
                        : LinearGradient(colors: [SwiftUI.Color.gray.opacity(0.42), SwiftUI.Color.gray.opacity(0.32)], startPoint: .top, endPoint: .bottom)
                    )
                    .clipShape(Circle())
                }
                .buttonStyle(CSSBounceButtonStyle())
                .disabled(!vm.canSendCurrentInput)
            }
            .padding(6)
            .background(CSSTheme.cardBackground.opacity(0.97))
            .clipShape(Capsule())
            .overlay(Capsule().stroke(CSSTheme.border, lineWidth: 1))
            .shadow(color: .black.opacity(0.05), radius: 8, x: 0, y: 4)
        }
    }

    private func pendingAttachmentPreviewBar(_ att: PendingChatAttachment) -> some SwiftUI.View {
        HStack(spacing: 10) {
            if let img = att.previewImage {
                SwiftUI.Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 48, height: 48)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(CSSTheme.mediaFrameBorderGradient, lineWidth: 2)
                    )
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(CSSTheme.primary.opacity(0.12))
                        .frame(width: 44, height: 44)
                    SwiftUI.Image(systemName: "doc.zipper")
                        .font(.system(size: 19, weight: .bold))
                        .foregroundColor(CSSTheme.primary)
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                SwiftUI.Text(att.fileName)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(CSSTheme.pureBlack)
                    .lineLimit(1)
                SwiftUI.Text("\(att.formattedSize) • Lưu vào Test/User")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(CSSTheme.secondary)
            }

            Spacer()

            SwiftUI.Button {
                withAnimation(.easeOut(duration: 0.18)) {
                    vm.pendingAttachment = nil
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

// MARK: - BONG BÓNG CHAT (HIỂN THỊ ẢNH VIỀN CHUYỂN SẮC BO GÓC + THẺ FILE)
private struct LiveChatBubbleRow: SwiftUI.View {
    let msg: LiveChatMessage
    let isMe: Bool
    let onReply: () -> Void
    let onDelete: () -> Void
    let onTapImage: (String) -> Void

    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm • dd/MM"
        return f
    }()

    private var hasText: Bool {
        !msg.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var isImageAttachment: Bool {
        guard let url = msg.attachmentURL, !url.isEmpty else { return false }
        if msg.attachmentType == "image" { return true }
        let lower = url.lowercased()
        return lower.hasSuffix(".jpg") || lower.hasSuffix(".jpeg") || lower.hasSuffix(".png") || lower.hasSuffix(".webp") || lower.hasSuffix(".gif")
    }

    private var isFileAttachment: Bool {
        guard let url = msg.attachmentURL, !url.isEmpty else { return false }
        return !isImageAttachment
    }

    var body: some SwiftUI.View {
        let displaySender = msg.cleanDisplayName

        HStack(alignment: .bottom, spacing: 7) {
            if isMe {
                Spacer(minLength: 36)
            } else {
                CachedAvatarView(urlString: msg.senderAvatar, fallbackName: displaySender, size: 29)
            }

            VStack(alignment: isMe ? .trailing : .leading, spacing: 5) {
                if !isMe {
                    HStack(spacing: 4) {
                        SwiftUI.Text(displaySender)
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundColor(CSSTheme.secondary)
                        SwiftUI.Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 9.5))
                            .foregroundColor(CSSTheme.primary)
                    }
                    .padding(.leading, 4)
                }

                // Hiển thị Ảnh đính kèm với viền Gradient & bo góc mềm giống ảnh mẫu trong mã
                if isImageAttachment, let imgURL = msg.attachmentURL {
                    ChatStyledAttachmentImageView(urlString: imgURL) {
                        onTapImage(imgURL)
                    }
                    .contextMenu {
                        messageContextMenu
                    }
                }

                // Hiển thị Thẻ File đính kèm
                if isFileAttachment, let fileURL = msg.attachmentURL {
                    ChatFileAttachmentCard(
                        fileName: msg.attachmentName ?? "Tệp đính kèm",
                        fileSize: msg.attachmentSize,
                        urlString: fileURL,
                        isMe: isMe
                    )
                    .contextMenu {
                        messageContextMenu
                    }
                }

                // Nội dung văn bản hoặc Trích dẫn trả lời
                if hasText || msg.replyToText != nil {
                    VStack(alignment: .leading, spacing: 5) {
                        if let rName = msg.replyToName, let rText = msg.replyToText {
                            let cleanReplyName = GmailDisplayNameFormatter.formatFromEmail(rName, fallback: rName)
                            VStack(alignment: .leading, spacing: 1) {
                                SwiftUI.Text(cleanReplyName)
                                    .font(.system(size: 11, weight: .heavy))
                                    .foregroundColor(isMe ? .white.opacity(0.95) : CSSTheme.primary)
                                SwiftUI.Text(rText)
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundColor(isMe ? .white.opacity(0.84) : CSSTheme.subText)
                                    .lineLimit(2)
                            }
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(isMe ? SwiftUI.Color.white.opacity(0.16) : CSSTheme.cardBackground.opacity(0.92))
                            .cornerRadius(9)
                        }

                        if hasText {
                            SwiftUI.Text(msg.text)
                                .font(.system(size: 14.5, weight: .medium))
                                .foregroundColor(isMe ? .white : CSSTheme.pureBlack)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.horizontal, 13)
                    .padding(.vertical, 9)
                    .background(
                        Group {
                            if isMe {
                                CSSTheme.heroGradient
                            } else {
                                CSSTheme.innerRowBackground
                            }
                        }
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 17, style: .continuous)
                            .stroke(isMe ? SwiftUI.Color.clear : CSSTheme.innerBorder, lineWidth: 1)
                    )
                    .contextMenu {
                        messageContextMenu
                    }
                }

                SwiftUI.Text(Self.formatter.string(from: msg.date))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(CSSTheme.subText.opacity(0.85))
                    .padding(.horizontal, 4)
            }

            if !isMe {
                Spacer(minLength: 36)
            }
        }
    }

    @ViewBuilder
    private var messageContextMenu: some SwiftUI.View {
        SwiftUI.Button {
            onReply()
        } label: {
            Label("Trả lời", systemImage: "arrowshape.turn.up.left")
        }

        if hasText {
            SwiftUI.Button {
                UIPasteboard.general.string = msg.text
            } label: {
                Label("Sao chép nội dung", systemImage: "doc.on.doc")
            }
        }

        if let attURL = msg.attachmentURL, !attURL.isEmpty {
            SwiftUI.Button {
                UIPasteboard.general.string = attURL
            } label: {
                Label("Sao chép liên kết tệp", systemImage: "link")
            }
        }

        if isMe {
            SwiftUI.Button(role: .destructive) {
                onDelete()
            } label: {
                Label("Thu hồi tin nhắn", systemImage: "trash")
            }
        }
    }
}

// MARK: - KHUNG ẢNH TRONG CHAT (VIỀN CHUYỂN SẮC + BO GÓC GIỐNG MẪU TRONG MÃ)
private struct ChatStyledAttachmentImageView: SwiftUI.View {
    let urlString: String
    let onTap: () -> Void

    @State private var uiImage: UIImage? = nil
    @State private var didFail: Bool = false

    private let cornerRadius: CGFloat = CSSTheme.chatImageCornerRadius
    private let borderWidth: CGFloat = CSSTheme.chatImageLineWidth

    var body: some SwiftUI.View {
        SwiftUI.Button(action: onTap) {
            Group {
                if let image = uiImage {
                    SwiftUI.Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: 245, maxHeight: 310)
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
                    .frame(width: 210, height: 150)
                    .background(CSSTheme.cardBackground)
                } else {
                    HStack(spacing: 8) {
                        ProgressView()
                            .tint(CSSTheme.primary)
                        SwiftUI.Text("Đang tải ảnh...")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundColor(CSSTheme.subText)
                    }
                    .frame(width: 210, height: 165)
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
            .shadow(color: CSSTheme.secondary.opacity(0.22), radius: 10, x: 0, y: 5)
        }
        .buttonStyle(CSSBounceButtonStyle())
        .task(id: urlString) {
            if let cached = GuideImageCacheManager.shared.cachedImage(for: urlString) {
                self.uiImage = cached
                return
            }
            if let loaded = await GuideImageCacheManager.shared.loadAndDecodeImage(urlString: urlString, maxDimension: 1080) {
                self.uiImage = loaded
                self.didFail = false
            } else {
                self.didFail = true
            }
        }
    }
}

// MARK: - THẺ FILE ĐÍNH KÈM TRONG CHAT
private struct ChatFileAttachmentCard: SwiftUI.View {
    let fileName: String
    let fileSize: Int64?
    let urlString: String
    let isMe: Bool

    private var sizeLabel: String {
        if let bytes = fileSize, bytes > 0 {
            return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
        }
        return "Tệp đính kèm"
    }

    var body: some SwiftUI.View {
        SwiftUI.Button {
            if let url = URL(string: urlString) {
                UIApplication.shared.open(url)
            }
        } label: {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(isMe ? SwiftUI.Color.white.opacity(0.22) : CSSTheme.primary.opacity(0.12))
                        .frame(width: 40, height: 40)
                    SwiftUI.Image(systemName: "arrow.down.doc.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(isMe ? .white : CSSTheme.primary)
                }

                VStack(alignment: .leading, spacing: 2) {
                    SwiftUI.Text(fileName)
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(isMe ? .white : CSSTheme.pureBlack)
                        .lineLimit(1)

                    SwiftUI.Text("\(sizeLabel) • Chạm để mở")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(isMe ? .white.opacity(0.85) : CSSTheme.subText)
                }

                Spacer(minLength: 4)

                SwiftUI.Image(systemName: "arrow.up.right.circle.fill")
                    .font(.system(size: 18))
                    .foregroundColor(isMe ? .white.opacity(0.9) : CSSTheme.primary)
            }
            .padding(10)
            .frame(maxWidth: 255)
            .background(
                Group {
                    if isMe {
                        CSSTheme.heroGradient
                    } else {
                        CSSTheme.cardBackground
                    }
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(CSSTheme.mediaFrameBorderGradient, lineWidth: isMe ? 0 : 1.6)
            )
            .shadow(color: .black.opacity(0.06), radius: 6, x: 0, y: 3)
        }
        .buttonStyle(CSSBounceButtonStyle())
    }
}

// MARK: - XEM ẢNH TOÀN MÀN HÌNH KHI CHẠM VÀO ẢNH TRONG CHAT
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
                if let url = URL(string: urlString) {
                    SwiftUI.Button {
                        UIApplication.shared.open(url)
                    } label: {
                        SwiftUI.Image(systemName: "safari")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 38, height: 38)
                            .background(SwiftUI.Color.white.opacity(0.2))
                            .clipShape(Circle())
                    }
                }

                SwiftUI.Button(action: onClose) {
                    SwiftUI.Image(systemName: "xmark")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 38, height: 38)
                        .background(SwiftUI.Color.white.opacity(0.2))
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
        .overlay(Circle().stroke(SwiftUI.Color.white.opacity(0.85), lineWidth: 1.2))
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

// MARK: - TAB 1: DASHBOARD TỔNG QUAN & 4G (GIỮ NGUYÊN 100%)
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
    @StateObject private var vm = SystemCheckViewModel()

    var body: some SwiftUI.View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 20) {
                CSSHeroBannerView(
                    title: "Tổng quan & Tính năng",
                    subtitle: "Tự động làm mới ứng dụng qua 4G/5G & Hướng dẫn Phím tắt"
                )
                .padding(.top, 4)

                shortcutsSection
                automationGuideSection
                shortcutVideoGuideSection
            }
            .padding(.horizontal, 16)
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
                    urlString: "https://raw.githubusercontent.com/Nguyenhuyhoan/icons/main/IMG_2589.jpeg",
                    caption: "Mở Phím Tắt mục Auto Refresh 4G (Auto Refresh 4G 2) và nhấn vào dấu xổ xuống:",
                    loadingText: "Đang tải ảnh...",
                    errorText: "Không tải được ảnh. Vui lòng kiểm tra mạng."
                )

                RemoteGuideImageView(
                    urlString: "https://raw.githubusercontent.com/Nguyenhuyhoan/icons/main/IMG_2588.jpeg",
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
