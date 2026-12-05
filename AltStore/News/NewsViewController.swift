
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

// MARK: - CẤU HÌNH GOOGLE MIỄN PHÍ (FIREBASE + GOOGLE LOGIN)
private enum GoogleFreeChatConfig {
    /// 1. Link Firebase Realtime Database miễn phí của Google (Gói Spark 0đ).
    /// Ví dụ: "https://ten-project-default-rtdb.asia-southeast1.firebasedatabase.app"
    /// -> Nếu để trống "", app TỰ ĐỘNG dùng máy chủ Cloud Relay dự phòng để bạn CHAT THẬT ĐƯỢC NGAY LẬP TỨC giữa các máy!
    static let firebaseDatabaseURL: String = ""

    /// 2. Mã iOS Client ID miễn phí lấy trong Google Cloud / Firebase Console (Authentication -> Google).
    /// Ví dụ: "1234567890-abcdefg.apps.googleusercontent.com"
    /// -> Code tự động đảo ngược scheme, không cần chỉnh sửa Info.plist!
    /// -> Nếu để trống "", nút Đăng nhập Google sẽ mở bảng nhập Gmail nhanh để bạn test ngay.
    static let googleIOSClientID: String = ""

    /// Tên kênh phòng chat chung (dùng khi chạy chế độ Cloud Relay mặc định)
    static let defaultPublicRoomTopic: String = "altstore_sidestore_vn_livechat_room_v2"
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
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .opacity(configuration.isPressed ? 0.92 : 1.0)
            .animation(.spring(response: 0.26, dampingFraction: 0.68), value: configuration.isPressed)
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
        cache.countLimit = 60
        cache.totalCostLimit = 50 * 1024 * 1024
        let config = URLSessionConfiguration.default
        config.requestCachePolicy = .returnCacheDataElseLoad
        config.urlCache = URLCache(memoryCapacity: 25 * 1024 * 1024, diskCapacity: 100 * 1024 * 1024)
        session = URLSession(configuration: config)
    }

    func cachedImage(for urlString: String) -> UIImage? {
        cache.object(forKey: urlString as NSString)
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

    func loadAndDecodeImage(urlString: String, maxDimension: CGFloat = 1080) async -> UIImage? {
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
                    let (data, response) = try await self.session.data(from: url)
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

// MARK: - CONTAINER CHIA 2 TAB: [TÍNH NĂNG & 4G] | [CHAT CỘNG ĐỒNG]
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
        VStack(spacing: 10) {
            segmentedHeader
                .padding(.horizontal, 16)
                .padding(.top, 6)

            ZStack {
                SystemCheckDashboardView()
                    .opacity(activeTab == .dashboard ? 1 : 0)
                    .allowsHitTesting(activeTab == .dashboard)

                RealtimeGoogleChatView(isTabSelected: activeTab == .liveChat)
                    .opacity(activeTab == .liveChat ? 1 : 0)
                    .allowsHitTesting(activeTab == .liveChat)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(SwiftUI.Color.clear)
        .preferredColorScheme(.light)
    }

    private var segmentedHeader: some SwiftUI.View {
        HStack(spacing: 6) {
            ForEach(NewsSegmentTab.allCases, id: \.rawValue) { tab in
                let isSelected = (activeTab == tab)
                SwiftUI.Button {
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
                        activeTab = tab
                    }
                } label: {
                    HStack(spacing: 7) {
                        SwiftUI.Image(systemName: tab.icon)
                            .font(.system(size: 13.5, weight: .bold))
                        SwiftUI.Text(tab.title)
                            .font(.system(size: 14.5, weight: .heavy, design: .rounded))
                            .lineLimit(1)
                    }
                    .foregroundColor(isSelected ? .white : CSSTheme.pureBlack.opacity(0.72))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10.5)
                    .background(
                        ZStack {
                            if isSelected {
                                Capsule()
                                    .fill(CSSTheme.heroGradient)
                                    .matchedGeometryEffect(id: "SelectedNewsTab", in: tabAnimation)
                                    .shadow(color: CSSTheme.primary.opacity(0.32), radius: 7, x: 0, y: 3)
                            }
                        }
                    )
                }
                .buttonStyle(CSSBounceButtonStyle())
            }
        }
        .padding(5)
        .background(CSSTheme.cardBackground.opacity(0.94))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(CSSTheme.border, lineWidth: 1.1))
        .shadow(color: .black.opacity(0.05), radius: 8, x: 0, y: 4)
    }
}

// MARK: - MODELS & PKCE HELPER CHO GOOGLE OAUTH 2.0
struct GoogleAccountUser: Codable, Equatable {
    let uid: String
    let displayName: String
    let email: String
    let photoURL: String?
    let isVerifiedGoogleOAuth: Bool
}

struct LiveChatMessage: Identifiable, Codable, Equatable {
    let id: String
    let senderId: String
    let senderName: String
    let senderEmail: String
    let senderAvatar: String?
    let text: String
    let replyToName: String?
    let replyToText: String?
    let timestampMs: Int64
    var isDeleted: Bool? = nil

    var date: Date {
        Date(timeIntervalSince1970: TimeInterval(timestampMs) / 1000.0)
    }
}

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

private final class GoogleAuthAnchorProvider: NSObject, ASWebAuthenticationPresentationContextProviding {
    static let shared = GoogleAuthAnchorProvider()
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        for scene in scenes {
            if let keyWin = scene.windows.first(where: { $0.isKeyWindow }) {
                return keyWin
            }
        }
        return ASPresentationAnchor()
    }
}

// MARK: - REALTIME GOOGLE CHAT VIEW MODEL (FIREBASE REALTIME DB + CLOUD STREAM)
@MainActor
final class RealtimeGoogleChatViewModel: ObservableObject {
    @Published var currentUser: GoogleAccountUser? = nil
    @Published var messages: [LiveChatMessage] = []
    @Published var inputText: String = ""
    @Published var replyingTo: LiveChatMessage? = nil
    @Published var isConnected: Bool = false
    @Published var isLoadingHistory: Bool = false
    @Published var isSigningIn: Bool = false
    @Published var isSending: Bool = false
    @Published var errorBanner: String? = nil
    @Published var showQuickGmailSheet: Bool = false

    private let savedUserKey = "com.altstore.chat.googleUser.v2"
    private var authSession: ASWebAuthenticationSession?
    private var streamTask: Task<Void, Never>?
    private var pollingFallbackTask: Task<Void, Never>?
    private var lastSentTime: Date = .distantPast

    var isUsingFirebase: Bool {
        !cleanFirebaseURL.isEmpty
    }

    private var cleanFirebaseURL: String {
        var raw = GoogleFreeChatConfig.firebaseDatabaseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if raw.hasSuffix("/") { raw.removeLast() }
        return raw
    }

    init() {
        restoreUser()
    }

    private func restoreUser() {
        if let data = UserDefaults.standard.data(forKey: savedUserKey),
           let decoded = try? JSONDecoder().decode(GoogleAccountUser.self, from: data) {
            self.currentUser = decoded
        }
    }

    private func persistUser(_ user: GoogleAccountUser?) {
        self.currentUser = user
        if let user = user, let data = try? JSONEncoder().encode(user) {
            UserDefaults.standard.set(data, forKey: savedUserKey)
        } else {
            UserDefaults.standard.removeObject(forKey: savedUserKey)
        }
    }

    // MARK: Đăng nhập Google OAuth 2.0 chuẩn PKCE
    func signInWithGoogle() {
        errorBanner = nil
        let clientID = GoogleFreeChatConfig.googleIOSClientID.trimmingCharacters(in: .whitespacesAndNewlines)

        // Nếu chưa điền Client ID -> Mở bảng nhập Gmail nhanh để chat được ngay lập tức
        guard !clientID.isEmpty, let scheme = OAuthPKCEHelper.reversedClientScheme(from: clientID) else {
            showQuickGmailSheet = true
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

        authSession = ASWebAuthenticationSession(url: authURL, callbackURLScheme: scheme) { [weak self] callbackURL, error in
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
                    self.errorBanner = "Không nhận được mã đăng nhập từ Google."
                    return
                }

                await self.exchangeGoogleCode(code: code, clientID: clientID, redirectURI: redirectURI, verifier: verifier)
            }
        }

        authSession?.presentationContextProvider = GoogleAuthAnchorProvider.shared
        authSession?.prefersEphemeralWebBrowserSession = false
        authSession?.start()
    }

    private func exchangeGoogleCode(code: String, clientID: String, redirectURI: String, verifier: String) async {
        defer { isSigningIn = false }
        guard let tokenURL = URL(string: "https://oauth2.googleapis.com/token") else { return }

        var req = URLRequest(url: tokenURL)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")

        let bodyItems = [
            URLQueryItem(name: "code", value: code),
            URLQueryItem(name: "client_id", value: clientID),
            URLQueryItem(name: "redirect_uri", value: redirectURI),
            URLQueryItem(name: "grant_type", value: "authorization_code"),
            URLQueryItem(name: "code_verifier", value: verifier)
        ]
        var comps = URLComponents()
        comps.queryItems = bodyItems
        req.httpBody = comps.percentEncodedQuery?.data(using: .utf8)

        do {
            let (data, _) = try await URLSession.shared.data(for: req)
            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let accessToken = json["access_token"] as? String else {
                errorBanner = "Không lấy được phiên Google. Vui lòng kiểm tra iOS Client ID."
                return
            }

            var infoReq = URLRequest(url: URL(string: "https://www.googleapis.com/oauth2/v3/userinfo")!)
            infoReq.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
            let (uData, _) = try await URLSession.shared.data(for: infoReq)

            if let uJson = try JSONSerialization.jsonObject(with: uData) as? [String: Any] {
                let uid = (uJson["sub"] as? String) ?? UUID().uuidString
                let name = (uJson["name"] as? String) ?? "Thành viên Google"
                let email = (uJson["email"] as? String) ?? ""
                let picture = uJson["picture"] as? String

                let user = GoogleAccountUser(
                    uid: uid,
                    displayName: name,
                    email: email,
                    photoURL: picture,
                    isVerifiedGoogleOAuth: true
                )
                persistUser(user)
                if let pic = picture {
                    Task.detached { _ = await GuideImageCacheManager.shared.loadAndDecodeImage(urlString: pic, maxDimension: 160) }
                }
            }
        } catch {
            errorBanner = "Lỗi kết nối máy chủ Google."
        }
    }

    func completeQuickGmailLogin(name: String, email: String) {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        var cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !cleanEmail.contains("@") {
            cleanEmail += "@gmail.com"
        }

        // Tạo mã định danh ổn định theo Gmail
        let emailHash = SHA256.hash(data: Data(cleanEmail.utf8)).compactMap { String(format: "%02x", $0) }.joined()
        let avatarURL = "https://www.gravatar.com/avatar/\(emailHash.prefix(32))?d=identicon&s=128"

        let user = GoogleAccountUser(
            uid: "gmail_\(emailHash.prefix(16))",
            displayName: cleanName.isEmpty ? String(cleanEmail.split(separator: "@").first ?? "Thành viên") : cleanName,
            email: cleanEmail,
            photoURL: avatarURL,
            isVerifiedGoogleOAuth: false
        )
        persistUser(user)
        showQuickGmailSheet = false
    }

    func signOut() {
        persistUser(nil)
    }

    // MARK: Kết nối Realtime (Tự động chọn Google Firebase hoặc Cloud Stream)
    func startRealtimeConnection() {
        guard streamTask == nil else { return }
        if isUsingFirebase {
            startFirebaseRealtimeStream()
        } else {
            startInstantCloudRelayStream()
        }
    }

    func stopRealtimeConnection() {
        streamTask?.cancel()
        streamTask = nil
        pollingFallbackTask?.cancel()
        pollingFallbackTask = nil
        isConnected = false
    }

    // --- ENGINE 1: GOOGLE FIREBASE REALTIME DATABASE (FREE SPARK PLAN) ---
    private func startFirebaseRealtimeStream() {
        let baseURL = cleanFirebaseURL
        isLoadingHistory = messages.isEmpty

        streamTask = Task { [weak self] in
            guard let self = self else { return }
            await self.fetchFirebaseSnapshot(baseURL: baseURL)
            self.isLoadingHistory = false

            while !Task.isCancelled {
                guard let streamURL = URL(string: "\(baseURL)/chat_messages.json") else { break }
                var req = URLRequest(url: streamURL)
                req.setValue("text/event-stream", forHTTPHeaderField: "Accept")
                req.timeoutInterval = 300

                do {
                    let (bytes, response) = try await URLSession.shared.bytes(for: req)
                    if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                        self.isConnected = true
                        self.errorBanner = nil
                        var currentEvent = ""

                        for try await line in bytes.lines {
                            if Task.isCancelled { break }
                            if line.hasPrefix("event:") {
                                currentEvent = line.replacingOccurrences(of: "event:", with: "").trimmingCharacters(in: .whitespaces)
                            } else if line.hasPrefix("data:") {
                                if currentEvent == "put" || currentEvent == "patch" {
                                    await self.fetchFirebaseSnapshot(baseURL: baseURL)
                                }
                            }
                        }
                    } else {
                        self.errorBanner = "Firebase chặn quyền đọc. Hãy bật Rules .read/.write = true."
                        try? await Task.sleep(nanoseconds: 5_000_000_000)
                    }
                } catch {
                    if Task.isCancelled { break }
                    self.isConnected = false
                    try? await Task.sleep(nanoseconds: 3_000_000_000)
                }
            }
        }
    }

    private func fetchFirebaseSnapshot(baseURL: String) async {
        guard let url = URL(string: "\(baseURL)/chat_messages.json?orderBy=%22$key%22&limitToLast=80") else { return }
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return }
            guard let dict = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                if String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) == "null" {
                    self.messages = []
                }
                return
            }

            var loaded: [LiveChatMessage] = []
            for (_, val) in dict {
                if let itemData = try? JSONSerialization.data(withJSONObject: val),
                   let msg = try? JSONDecoder().decode(LiveChatMessage.self, from: itemData),
                   msg.isDeleted != true {
                    loaded.append(msg)
                }
            }
            loaded.sort { $0.timestampMs < $1.timestampMs }
            if self.messages != loaded {
                withAnimation(.easeOut(duration: 0.2)) {
                    self.messages = loaded
                }
            }
            self.isConnected = true
        } catch {}
    }

    // --- ENGINE 2: INSTANT LIVE CLOUD RELAY (CHẠY NGAY KHI CHƯA ĐIỀN FIREBASE) ---
    private func startInstantCloudRelayStream() {
        let topic = GoogleFreeChatConfig.defaultPublicRoomTopic
        isLoadingHistory = messages.isEmpty

        streamTask = Task { [weak self] in
            guard let self = self else { return }
            while !Task.isCancelled {
                guard let url = URL(string: "https://ntfy.sh/\(topic)/json?since=24h") else { break }
                var req = URLRequest(url: url)
                req.timeoutInterval = 300

                do {
                    let (bytes, response) = try await URLSession.shared.bytes(for: req)
                    if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                        self.isConnected = true
                        self.isLoadingHistory = false
                        self.errorBanner = nil

                        for try await line in bytes.lines {
                            if Task.isCancelled { break }
                            guard let lineData = line.data(using: .utf8),
                                  let envelope = try? JSONSerialization.jsonObject(with: lineData) as? [String: Any],
                                  let event = envelope["event"] as? String,
                                  event == "message",
                                  let payloadString = envelope["message"] as? String,
                                  let payloadData = payloadString.data(using: .utf8),
                                  let chatMsg = try? JSONDecoder().decode(LiveChatMessage.self, from: payloadData) else {
                                continue
                            }

                            self.applyIncomingRelayMessage(chatMsg)
                        }
                    } else {
                        self.isLoadingHistory = false
                        try? await Task.sleep(nanoseconds: 4_000_000_000)
                    }
                } catch {
                    if Task.isCancelled { break }
                    self.isConnected = false
                    self.isLoadingHistory = false
                    try? await Task.sleep(nanoseconds: 3_000_000_000)
                }
            }
        }
    }

    private func applyIncomingRelayMessage(_ incoming: LiveChatMessage) {
        if incoming.isDeleted == true {
            withAnimation(.easeOut(duration: 0.2)) {
                messages.removeAll { $0.id == incoming.id }
            }
            return
        }
        if !messages.contains(where: { $0.id == incoming.id }) {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                messages.append(incoming)
                messages.sort { $0.timestampMs < $1.timestampMs }
                if messages.count > 100 {
                    messages.removeFirst(messages.count - 100)
                }
            }
        }
    }

    // MARK: Gửi & Xoá tin nhắn
    func sendMessage() {
        guard let user = currentUser else { return }
        let trimmed = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isSending else { return }

        if Date().timeIntervalSince(lastSentTime) < 0.8 {
            return
        }
        lastSentTime = Date()

        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        let shortRand = UUID().uuidString.prefix(6).lowercased()
        let msgID = "\(nowMs)_\(shortRand)"

        let newMsg = LiveChatMessage(
            id: msgID,
            senderId: user.uid,
            senderName: user.displayName,
            senderEmail: user.email,
            senderAvatar: user.photoURL,
            text: String(trimmed.prefix(600)),
            replyToName: replyingTo?.senderName,
            replyToText: replyingTo?.text,
            timestampMs: nowMs,
            isDeleted: nil
        )

        let backupText = inputText
        let backupReply = replyingTo
        inputText = ""
        replyingTo = nil

        // Hiển thị ngay lập tức (Optimistic UI)
        if !messages.contains(where: { $0.id == newMsg.id }) {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                messages.append(newMsg)
            }
        }

        Task {
            let ok = await publishMessageToCloud(newMsg)
            if !ok {
                self.errorBanner = "Không gửi được tin nhắn. Kiểm tra kết nối mạng."
                self.messages.removeAll { $0.id == newMsg.id }
                self.inputText = backupText
                self.replyingTo = backupReply
            }
        }
    }

    func deleteOwnMessage(_ msg: LiveChatMessage) {
        guard msg.senderId == currentUser?.uid else { return }
        withAnimation(.easeOut(duration: 0.2)) {
            messages.removeAll { $0.id == msg.id }
        }

        Task {
            if isUsingFirebase {
                guard let url = URL(string: "\(cleanFirebaseURL)/chat_messages/\(msg.id).json") else { return }
                var req = URLRequest(url: url)
                req.httpMethod = "DELETE"
                _ = try? await URLSession.shared.data(for: req)
            } else {
                var tombstone = msg
                tombstone.isDeleted = true
                _ = await publishMessageToCloud(tombstone)
            }
        }
    }

    private func publishMessageToCloud(_ msg: LiveChatMessage) async -> Bool {
        guard let encoded = try? JSONEncoder().encode(msg) else { return false }

        if isUsingFirebase {
            guard let url = URL(string: "\(cleanFirebaseURL)/chat_messages/\(msg.id).json") else { return false }
            var req = URLRequest(url: url)
            req.httpMethod = "PUT"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = encoded
            do {
                let (_, res) = try await URLSession.shared.data(for: req)
                return (res as? HTTPURLResponse)?.statusCode == 200
            } catch {
                return false
            }
        } else {
            let topic = GoogleFreeChatConfig.defaultPublicRoomTopic
            guard let url = URL(string: "https://ntfy.sh/\(topic)") else { return false }
            var req = URLRequest(url: url)
            req.httpMethod = "POST"
            req.httpBody = encoded
            do {
                let (_, res) = try await URLSession.shared.data(for: req)
                return (res as? HTTPURLResponse)?.statusCode == 200
            } catch {
                return false
            }
        }
    }
}

// MARK: - GIAO DIỆN TAB 2: CHAT TRỰC TUYẾN & GOOGLE LOGIN
struct RealtimeGoogleChatView: SwiftUI.View {
    let isTabSelected: Bool
    @StateObject private var vm = RealtimeGoogleChatViewModel()

    var body: some SwiftUI.View {
        VStack(spacing: 10) {
            chatTopStatusBar
                .padding(.horizontal, 16)

            if let err = vm.errorBanner {
                HStack(spacing: 8) {
                    SwiftUI.Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(CSSTheme.red)
                    SwiftUI.Text(err)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(CSSTheme.red)
                    Spacer()
                    SwiftUI.Button {
                        vm.errorBanner = nil
                    } label: {
                        SwiftUI.Image(systemName: "xmark.circle.fill")
                            .foregroundColor(CSSTheme.red.opacity(0.7))
                    }
                }
                .padding(10)
                .background(CSSTheme.cardBackground)
                .cornerRadius(12)
                .padding(.horizontal, 16)
            }

            messagesScrollArea
                .padding(.horizontal, 16)

            if vm.currentUser != nil {
                composerArea
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8)
            } else {
                googleLoginPromptBar
                    .padding(.horizontal, 16)
                    .padding(.bottom, 10)
            }
        }
        .sheet(isPresented: $vm.showQuickGmailSheet) {
            GoogleQuickSignInSheet { name, email in
                vm.completeQuickGmailLogin(name: name, email: email)
            }
        }
        .onAppear {
            if isTabSelected {
                vm.startRealtimeConnection()
            }
        }
        .onChange(of: isTabSelected) { active in
            if active {
                vm.startRealtimeConnection()
            } else {
                UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            }
        }
        .onDisappear {
            vm.stopRealtimeConnection()
        }
    }

    private var chatTopStatusBar: some SwiftUI.View {
        HStack(spacing: 10) {
            if let user = vm.currentUser {
                CachedAvatarView(urlString: user.photoURL, fallbackName: user.displayName, size: 38)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        SwiftUI.Text(user.displayName)
                            .font(.system(size: 14.5, weight: .heavy))
                            .foregroundColor(CSSTheme.pureBlack)
                            .lineLimit(1)

                        SwiftUI.Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 11.5))
                            .foregroundColor(CSSTheme.primary)
                    }

                    HStack(spacing: 5) {
                        Circle()
                            .fill(vm.isConnected ? CSSTheme.green : SwiftUI.Color.orange)
                            .frame(width: 7, height: 7)
                        SwiftUI.Text(vm.isConnected ? "Trực tuyến • Thời gian thực" : "Đang kết nối...")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(CSSTheme.subText)
                    }
                }

                Spacer()

                SwiftUI.Button {
                    vm.signOut()
                } label: {
                    HStack(spacing: 4) {
                        SwiftUI.Image(systemName: "rectangle.portrait.and.arrow.right")
                            .font(.system(size: 11.5, weight: .bold))
                        SwiftUI.Text("Đổi TK")
                            .font(.system(size: 12, weight: .bold))
                    }
                    .foregroundColor(CSSTheme.red)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6.5)
                    .background(CSSTheme.red.opacity(0.10))
                    .clipShape(Capsule())
                }
                .buttonStyle(CSSBounceButtonStyle())
            } else {
                ZStack {
                    Circle()
                        .fill(CSSTheme.heroGradient)
                        .frame(width: 36, height: 36)
                    SwiftUI.Image(systemName: "person.3.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.white)
                }

                VStack(alignment: .leading, spacing: 2) {
                    SwiftUI.Text("Phòng Chat Cộng Đồng")
                        .font(.system(size: 15, weight: .heavy))
                        .foregroundColor(CSSTheme.pureBlack)

                    HStack(spacing: 5) {
                        Circle()
                            .fill(vm.isConnected ? CSSTheme.green : SwiftUI.Color.orange)
                            .frame(width: 7, height: 7)
                        SwiftUI.Text(vm.isConnected ? "Đang hoạt động trực tiếp" : "Đang đồng bộ tin nhắn...")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(CSSTheme.subText)
                    }
                }

                Spacer()
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(CSSTheme.cardBackground.opacity(0.95))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(CSSTheme.border, lineWidth: 1))
        .shadow(color: .black.opacity(0.04), radius: 6, x: 0, y: 3)
    }

    private var messagesScrollArea: some SwiftUI.View {
        ScrollViewReader { proxy in
            ZStack {
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 11) {
                        if vm.messages.isEmpty && !vm.isLoadingHistory {
                            emptyChatPlaceholder
                                .padding(.top, 40)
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
                                    }
                                )
                                .id(msg.id)
                            }
                        }
                    }
                    .padding(12)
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
                    .cornerRadius(14)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(CSSTheme.cardBackground.opacity(0.86))
            .clipShape(RoundedRectangle(cornerRadius: CSSTheme.cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: CSSTheme.cornerRadius, style: .continuous)
                    .stroke(CSSTheme.border, lineWidth: 1.1)
            )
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
                SwiftUI.Image(systemName: "sparkles.tv.fill")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundColor(CSSTheme.primary)
            }

            SwiftUI.Text("Chưa có tin nhắn nào")
                .font(.system(size: 16, weight: .heavy, design: .rounded))
                .foregroundColor(CSSTheme.pureBlack)

            SwiftUI.Text("Hãy là người đầu tiên gửi lời chào tới cộng đồng!")
                .font(.system(size: 13.5, weight: .medium))
                .foregroundColor(CSSTheme.subText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
        }
        .frame(maxWidth: .infinity)
    }

    private var googleLoginPromptBar: some SwiftUI.View {
        SwiftUI.Button {
            vm.signInWithGoogle()
        } label: {
            HStack(spacing: 12) {
                if vm.isSigningIn {
                    ProgressView()
                        .tint(.white)
                } else {
                    ZStack {
                        Circle()
                            .fill(SwiftUI.Color.white)
                            .frame(width: 30, height: 30)
                        SwiftUI.Text("G")
                            .font(.system(size: 17, weight: .black, design: .rounded))
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [
                                        SwiftUI.Color(red: 66/255, green: 133/255, blue: 244/255),
                                        SwiftUI.Color(red: 234/255, green: 67/255, blue: 53/255),
                                        SwiftUI.Color(red: 52/255, green: 168/255, blue: 83/255)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    }
                }

                SwiftUI.Text(vm.isSigningIn ? "Đang xác thực Google..." : "Đăng nhập Google để nhắn tin")
                    .font(.system(size: 15.5, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12.5)
            .background(CSSTheme.heroGradient)
            .clipShape(Capsule())
            .shadow(color: CSSTheme.primary.opacity(0.32), radius: 8, x: 0, y: 4)
        }
        .buttonStyle(CSSBounceButtonStyle())
        .disabled(vm.isSigningIn)
    }

    private var composerArea: some SwiftUI.View {
        VStack(spacing: 6) {
            if let reply = vm.replyingTo {
                HStack(spacing: 8) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(CSSTheme.primary)
                        .frame(width: 3.5, height: 28)

                    VStack(alignment: .leading, spacing: 1) {
                        SwiftUI.Text("Đang trả lời \(reply.senderName)")
                            .font(.system(size: 11.5, weight: .heavy))
                            .foregroundColor(CSSTheme.primary)
                        SwiftUI.Text(reply.text)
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

            HStack(spacing: 9) {
                TextField("Nhập tin nhắn...", text: $vm.inputText)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(CSSTheme.pureBlack)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10.5)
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
                    SwiftUI.Image(systemName: "paperplane.fill")
                        .font(.system(size: 15.5, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 42, height: 42)
                        .background(
                            vm.inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            ? LinearGradient(colors: [SwiftUI.Color.gray.opacity(0.45), SwiftUI.Color.gray.opacity(0.35)], startPoint: .top, endPoint: .bottom)
                            : CSSTheme.heroGradient
                        )
                        .clipShape(Circle())
                }
                .buttonStyle(CSSBounceButtonStyle())
                .disabled(vm.inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(7)
            .background(CSSTheme.cardBackground)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(CSSTheme.border, lineWidth: 1))
            .shadow(color: .black.opacity(0.05), radius: 8, x: 0, y: 4)
        }
    }
}

private struct LiveChatBubbleRow: SwiftUI.View {
    let msg: LiveChatMessage
    let isMe: Bool
    let onReply: () -> Void
    let onDelete: () -> Void

    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f
    }()

    var body: some SwiftUI.View {
        HStack(alignment: .bottom, spacing: 8) {
            if isMe {
                Spacer(minLength: 44)
            } else {
                CachedAvatarView(urlString: msg.senderAvatar, fallbackName: msg.senderName, size: 30)
            }

            VStack(alignment: isMe ? .trailing : .leading, spacing: 3) {
                if !isMe {
                    SwiftUI.Text(msg.senderName)
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(CSSTheme.secondary)
                        .padding(.leading, 4)
                }

                VStack(alignment: .leading, spacing: 5) {
                    if let rName = msg.replyToName, let rText = msg.replyToText {
                        VStack(alignment: .leading, spacing: 1) {
                            SwiftUI.Text(rName)
                                .font(.system(size: 11, weight: .heavy))
                                .foregroundColor(isMe ? .white.opacity(0.95) : CSSTheme.primary)
                            SwiftUI.Text(rText)
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundColor(isMe ? .white.opacity(0.82) : CSSTheme.subText)
                                .lineLimit(2)
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(isMe ? SwiftUI.Color.white.opacity(0.16) : CSSTheme.cardBackground.opacity(0.9))
                        .cornerRadius(9)
                    }

                    SwiftUI.Text(msg.text)
                        .font(.system(size: 14.5, weight: .medium))
                        .foregroundColor(isMe ? .white : CSSTheme.pureBlack)
                        .fixedSize(horizontal: false, vertical: true)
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
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(isMe ? SwiftUI.Color.clear : CSSTheme.innerBorder, lineWidth: 1)
                )
                .contextMenu {
                    SwiftUI.Button {
                        onReply()
                    } label: {
                        Label("Trả lời", systemImage: "arrowshape.turn.up.left")
                    }

                    SwiftUI.Button {
                        UIPasteboard.general.string = msg.text
                    } label: {
                        Label("Sao chép nội dung", systemImage: "doc.on.doc")
                    }

                    if isMe {
                        SwiftUI.Button(role: .destructive) {
                            onDelete()
                        } label: {
                            Label("Thu hồi tin nhắn", systemImage: "trash")
                        }
                    }
                }

                SwiftUI.Text(Self.formatter.string(from: msg.date))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(CSSTheme.subText.opacity(0.85))
                    .padding(.horizontal, 4)
            }

            if !isMe {
                Spacer(minLength: 44)
            }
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
        .overlay(Circle().stroke(SwiftUI.Color.white.opacity(0.8), lineWidth: 1.2))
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

private struct GoogleQuickSignInSheet: SwiftUI.View {
    @Environment(\.dismiss) private var dismiss
    @State private var displayName: String = ""
    @State private var gmail: String = ""
    let onComplete: (String, String) -> Void

    var body: some SwiftUI.View {
        NavigationView {
            VStack(spacing: 18) {
                ZStack {
                    Circle()
                        .fill(CSSTheme.innerRowBackground)
                        .frame(width: 68, height: 68)
                    SwiftUI.Text("G")
                        .font(.system(size: 34, weight: .black, design: .rounded))
                        .foregroundColor(CSSTheme.primary)
                }
                .padding(.top, 12)

                VStack(spacing: 5) {
                    SwiftUI.Text("Tài khoản Google")
                        .font(.system(size: 20, weight: .heavy, design: .rounded))
                        .foregroundColor(CSSTheme.pureBlack)

                    SwiftUI.Text("Nhập tên hiển thị và Gmail để tham gia trò chuyện trực tuyến cùng mọi người.")
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundColor(CSSTheme.subText)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 10)
                }

                VStack(spacing: 12) {
                    TextField("Tên hiển thị của bạn (VD: Minh Hoàng)", text: $displayName)
                        .font(.system(size: 15, weight: .medium))
                        .padding(13)
                        .background(CSSTheme.innerRowBackground)
                        .cornerRadius(12)
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(CSSTheme.innerBorder, lineWidth: 1))

                    TextField("Địa chỉ Gmail (VD: minhhoang@gmail.com)", text: $gmail)
                        .font(.system(size: 15, weight: .medium))
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .padding(13)
                        .background(CSSTheme.innerRowBackground)
                        .cornerRadius(12)
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(CSSTheme.innerBorder, lineWidth: 1))
                }

                SwiftUI.Button {
                    onComplete(displayName, gmail)
                } label: {
                    SwiftUI.Text("Tiếp tục vào Phòng Chat")
                        .font(.system(size: 16, weight: .heavy, design: .rounded))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(CSSTheme.heroGradient)
                        .cornerRadius(14)
                        .shadow(color: CSSTheme.primary.opacity(0.28), radius: 8, x: 0, y: 4)
                }
                .buttonStyle(CSSBounceButtonStyle())
                .disabled(displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && gmail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                Spacer()
            }
            .padding(20)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    SwiftUI.Button("Đóng") { dismiss() }
                }
            }
        }
        .preferredColorScheme(.light)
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
