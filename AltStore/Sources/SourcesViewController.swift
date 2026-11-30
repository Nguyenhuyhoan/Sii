
//
//  SourcesViewController.swift
//  AltStore
//
//  Created by Riley Testut on 3/17/20.
//  Copyright © 2020 Riley Testut. All rights reserved.
//

@preconcurrency import UIKit
import SwiftUI
@preconcurrency import WebKit
import CoreData
import ImageIO
import Nuke

// MARK: - 🎨 BỘ GIAO DIỆN CHUẨN CSS THEME (BẢN CŨ XANH - TÍM + ICON HERO BANNER BẢN MỚI)
private struct SourcesCSSTheme {
    static let white = UIColor.white
    static let pureBlack = UIColor.black                                                      // #000000 (Chữ đen tuyền độ tương phản tuyệt đối)
    static let light = UIColor(red: 245/255, green: 248/255, blue: 255/255, alpha: 1.0)       // #f5f8ff (Đồng bộ innerRowBackground)
    static let border = UIColor(red: 220/255, green: 226/255, blue: 236/255, alpha: 1.0)      // #dce2ec (Viền chuẩn toàn hệ thống)
    static let innerBorder = UIColor(red: 222/255, green: 229/255, blue: 240/255, alpha: 1.0) // #dee5f0
    static let blue = UIColor(red: 0/255, green: 123/255, blue: 255/255, alpha: 1.0)          // #007bff (--primary-blue)
    static let purple = UIColor(red: 111/255, green: 66/255, blue: 193/255, alpha: 1.0)       // #6f42c1 (--primary-purple)
    static let green = UIColor(red: 40/255, green: 167/255, blue: 69/255, alpha: 1.0)         // #28a745 (--primary-green)
    static let magenta = UIColor(red: 255/255, green: 0/255, blue: 255/255, alpha: 1.0)       // #ff00ff
    static let dark = UIColor.black                                                           // #000000

    // Gradient Background (#f3e0ff -> #e0f7ff)
    static let bgGradientStart = UIColor(red: 243/255, green: 224/255, blue: 255/255, alpha: 1.0).cgColor
    static let bgGradientEnd = UIColor(red: 224/255, green: 247/255, blue: 255/255, alpha: 1.0).cgColor

    // Hero Gradient (rgba(0,123,255,.95) -> rgba(111,66,193,.92))
    static let heroStart = UIColor(red: 0/255, green: 123/255, blue: 255/255, alpha: 0.95).cgColor
    static let heroEnd = UIColor(red: 111/255, green: 66/255, blue: 193/255, alpha: 0.92).cgColor

    // Chỉ giữ lại Gradient cho Icon trên cùng "Tin Tức Và Sửa Lỗi" ở bản mới
    static let pinkGradientStart = UIColor(red: 255/255, green: 90/255, blue: 165/255, alpha: 1.0).cgColor
    static let pinkGradientEnd = UIColor(red: 236/255, green: 38/255, blue: 143/255, alpha: 1.0).cgColor

    static let cornerRadius: CGFloat = 18.0
    static let innerCornerRadius: CGFloat = 14.0
    static let iPhoneImageCornerRadius: CGFloat = 22.0

    /// Áp dụng đổ bóng kép (Ambient + Tinted Blue Glow) chuẩn đồng bộ với các màn hình trước
    static func applyCardStyle(to view: UIView, cornerRadius: CGFloat = SourcesCSSTheme.cornerRadius) {
        view.backgroundColor = SourcesCSSTheme.white
        view.layer.cornerRadius = cornerRadius
        if #available(iOS 13.0, tvOS 13.0, *) {
            view.layer.cornerCurve = .continuous
        }
        view.layer.borderWidth = 1.1
        view.layer.borderColor = SourcesCSSTheme.border.cgColor
        view.layer.shadowColor = SourcesCSSTheme.blue.cgColor
        view.layer.shadowOffset = CGSize(width: 0, height: 6)
        view.layer.shadowRadius = 14
        view.layer.shadowOpacity = 0.09
    }
}

// MARK: - 🎬 CÁC THÀNH PHẦN VIDEO ĐỒNG BỘ 100% VỚI TAB TỔNG QUAN (NEWSVIEWCONTROLLER)
private enum OverviewVideoCSSTheme {
    static let primary = SwiftUI.Color(red: 0/255, green: 123/255, blue: 255/255)      // #007bff (--primary-blue)
    static let secondary = SwiftUI.Color(red: 111/255, green: 66/255, blue: 193/255)   // #6f42c1 (--primary-purple)
    static let green = SwiftUI.Color(red: 40/255, green: 167/255, blue: 69/255)        // #28a745 (--primary-green)
    static let red = SwiftUI.Color(red: 220/255, green: 53/255, blue: 69/255)          // #dc3545 (--primary-red)
    static let pureBlack = SwiftUI.Color(red: 0/255, green: 0/255, blue: 0/255)        // #000000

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

    static let mediaFrameCornerRadius: CGFloat = 47.33
    static let mediaFrameLineWidth: CGFloat = 4.0
    static let cornerRadius: CGFloat = 18.0
    static let innerCornerRadius: CGFloat = 14.0
    static let cardBackground = SwiftUI.Color.white
    static let innerRowBackground = SwiftUI.Color(red: 245/255, green: 248/255, blue: 255/255)
    static let border = SwiftUI.Color(red: 220/255, green: 226/255, blue: 236/255)
    static let innerBorder = SwiftUI.Color(red: 222/255, green: 229/255, blue: 240/255)
}

private struct OverviewBounceButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some SwiftUI.View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .opacity(configuration.isPressed ? 0.92 : 1.0)
            .animation(.spring(response: 0.26, dampingFraction: 0.68), value: configuration.isPressed)
    }
}

/// Bộ tải và giải mã Thumbnail Video YouTube trên Background Thread + Cache RAM + Chống tải trùng lặp (Giống hệt NewsViewController)
private final class OverviewVideoPosterCacheManager: @unchecked Sendable {
    static let shared = OverviewVideoPosterCacheManager()
    private let cache = NSCache<NSString, UIImage>()
    private let session: URLSession
    private let lock = NSLock()
    private var inFlightTasks: [String: Task<UIImage?, Never>] = [:]

    private init() {
        cache.countLimit = 30
        cache.totalCostLimit = 50 * 1024 * 1024
        let config = URLSessionConfiguration.default
        config.requestCachePolicy = .returnCacheDataElseLoad
        config.urlCache = URLCache(memoryCapacity: 25 * 1024 * 1024, diskCapacity: 100 * 1024 * 1024)
        session = URLSession(configuration: config)
    }

    func cachedImage(for urlString: String) -> UIImage? {
        cache.object(forKey: urlString as NSString)
    }

    func prefetchThumbnails(for videoIDs: [String]) {
        for videoID in videoIDs {
            let urls = [
                "https://i.ytimg.com/vi/\(videoID)/maxresdefault.jpg",
                "https://i.ytimg.com/vi/\(videoID)/hqdefault.jpg"
            ]
            for urlString in urls where cachedImage(for: urlString) == nil {
                Task.detached(priority: .utility) {
                    _ = await Self.shared.loadAndDecodeImage(urlString: urlString)
                }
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
                    let options: [CFString: Any] = [
                        kCGImageSourceShouldCache: false
                    ]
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

/// Bộ quản lý dùng chung WKProcessPool giúp khi người dùng nhấn Play thì WebView mở tức thì mà không làm giật lúc cuộn
@MainActor
private final class OverviewWebKitWarmupPool {
    static let shared = OverviewWebKitWarmupPool()
    let processPool = WKProcessPool()
    private init() {}
}

private struct OverviewSectionHeaderView: SwiftUI.View {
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
                    .foregroundColor(OverviewVideoCSSTheme.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)

                if let statusOK = statusOK {
                    SwiftUI.Image(systemName: statusOK ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(statusOK ? OverviewVideoCSSTheme.green : OverviewVideoCSSTheme.red)
                        .animation(.spring(), value: statusOK)
                }

                Spacer(minLength: 4)

                if let trailingView = trailingView {
                    trailingView
                }
            }

            RoundedRectangle(cornerRadius: 1.75)
                .fill(OverviewVideoCSSTheme.accentBarGradient)
                .frame(width: 38, height: 3.5)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct OverviewSkySectionCard<Content: SwiftUI.View>: SwiftUI.View {
    let title: String
    let icon: String
    let color: SwiftUI.Color
    var statusOK: Bool? = nil
    var trailingView: AnyView? = nil
    var footerText: String? = nil
    @ViewBuilder let content: Content

    var body: some SwiftUI.View {
        VStack(alignment: .leading, spacing: 9) {
            OverviewSectionHeaderView(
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
            .background(OverviewVideoCSSTheme.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: OverviewVideoCSSTheme.cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: OverviewVideoCSSTheme.cornerRadius, style: .continuous)
                    .stroke(OverviewVideoCSSTheme.border, lineWidth: 1.1)
            )
            .shadow(color: .black.opacity(0.05), radius: 12, x: 0, y: 6)
            .shadow(color: OverviewVideoCSSTheme.primary.opacity(0.08), radius: 16, x: 0, y: 8)

            if let footerText = footerText {
                SwiftUI.Text(footerText)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(OverviewVideoCSSTheme.pureBlack)
                    .padding(.horizontal, 6)
                    .padding(.top, 2)
            }
        }
    }
}

// MARK: - 🎬 KHUNG VIDEO DỌC 9:19.5 SIÊU MƯỢT (CHỐNG ĐƠ/GIẬT 100% KHI LƯỚT CUỘN - GIỐNG HỆT NEWSVIEWCONTROLLER)
/// Khi người dùng lướt cuộn: Hiển thị ảnh Poster tĩnh đã giải mã sẵn trên RAM (nhẹ như 1 bức ảnh thường, không khởi tạo WKWebView lúc đang cuộn).
/// Khi người dùng chạm vào xem: Lập tức bung trình phát YouTube.
private struct OverviewIPhone14VerticalVideoFrameView: SwiftUI.View {
    let videoID: String
    @State private var isPlayerActive: Bool = false
    @State private var isVisibleOnScreen: Bool = false
    @State private var posterImage: UIImage? = nil

    private let iPhone14CornerRadius: CGFloat = OverviewVideoCSSTheme.mediaFrameCornerRadius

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
                OverviewYouTubeVerticalPlayerWebView(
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
                    OverviewVideoCSSTheme.mediaFrameBorderGradient,
                    lineWidth: OverviewVideoCSSTheme.mediaFrameLineWidth
                )
        )
        .shadow(color: OverviewVideoCSSTheme.secondary.opacity(0.24), radius: 14, x: 0, y: 7)
        .padding(.horizontal, 4)
        .task(id: videoID) {
            if let cached = OverviewVideoPosterCacheManager.shared.cachedImage(for: maxResThumbnailURL)
                ?? OverviewVideoPosterCacheManager.shared.cachedImage(for: hqThumbnailURL) {
                self.posterImage = cached
                return
            }
            if let loadedMax = await OverviewVideoPosterCacheManager.shared.loadAndDecodeImage(urlString: maxResThumbnailURL) {
                self.posterImage = loadedMax
            } else if let loadedHQ = await OverviewVideoPosterCacheManager.shared.loadAndDecodeImage(urlString: hqThumbnailURL) {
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
                // Lớp nền Poster Video đã giải mã sẵn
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

                // Lớp phủ tối nhẹ làm nổi bật nút Play
                LinearGradient(
                    colors: [
                        SwiftUI.Color.black.opacity(0.25),
                        SwiftUI.Color.black.opacity(0.10),
                        SwiftUI.Color.black.opacity(0.45)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )

                // Nút Play trung tâm + Nhãn hướng dẫn
                VStack(spacing: 14) {
                    ZStack {
                        Circle()
                            .fill(SwiftUI.Color.white.opacity(0.22))
                            .frame(width: 86, height: 86)

                        Circle()
                            .fill(OverviewVideoCSSTheme.heroGradient)
                            .frame(width: 70, height: 70)
                            .overlay(
                                Circle()
                                    .stroke(SwiftUI.Color.white.opacity(0.85), lineWidth: 2)
                            )
                            .shadow(color: OverviewVideoCSSTheme.primary.opacity(0.45), radius: 12, x: 0, y: 6)

                        SwiftUI.Image(systemName: "play.fill")
                            .font(.system(size: 28, weight: .black))
                            .foregroundColor(.white)
                            .offset(x: 2)
                    }

                    HStack(spacing: 6) {
                        SwiftUI.Image(systemName: "hand.tap.fill")
                            .font(.system(size: 13, weight: .bold))
                        SwiftUI.Text("Chạm để phát video hướng dẫn".loc)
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
        .buttonStyle(OverviewBounceButtonStyle())
    }
}

/// WebView nhúng trình phát YouTube tối ưu cho khung dọc 9:19.5 (Chỉ nạp khi người dùng bấm Play - Giống hệt NewsViewController)
private struct OverviewYouTubeVerticalPlayerWebView: UIViewRepresentable {
    let videoID: String
    let isVisibleOnScreen: Bool
    var autoplay: Bool = true

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.processPool = OverviewWebKitWarmupPool.shared.processPool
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
        if #available(iOS 15.0, tvOS 15.0, *) {
            uiView.pauseAllMediaPlayback()
        }
    }

    final class Coordinator {
        var loadedVideoID: String?
    }
}

/// Mục Video hướng dẫn lấy nguyên bản từ `shortcutVideoGuideSection` của tab Tổng quan
private struct OverviewVideoGuideSectionView: SwiftUI.View {
    let videoID: String

    var body: some SwiftUI.View {
        OverviewSkySectionCard(
            title: "HƯỚNG DẪN VIDEO".loc,
            icon: "play.rectangle.fill",
            color: OverviewVideoCSSTheme.primary
        ) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(OverviewVideoCSSTheme.primary.opacity(0.14))
                            .frame(width: 36, height: 36)
                        SwiftUI.Image(systemName: "sparkles.tv.fill")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundColor(OverviewVideoCSSTheme.primary)
                    }

                    SwiftUI.Text("Xem video hướng dẫn chi tiết bên dưới để thực hiện từng bước trực quan và chính xác nhất.".loc)
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundColor(OverviewVideoCSSTheme.pureBlack)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(13)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(OverviewVideoCSSTheme.innerRowBackground)
                .cornerRadius(OverviewVideoCSSTheme.innerCornerRadius)
                .overlay(
                    RoundedRectangle(cornerRadius: OverviewVideoCSSTheme.innerCornerRadius, style: .continuous)
                        .stroke(OverviewVideoCSSTheme.innerBorder, lineWidth: 1)
                )

                OverviewIPhone14VerticalVideoFrameView(
                    videoID: videoID
                )
            }
        }
    }
}

/// UIKit Wrapper nhúng hoàn chỉnh phần Video của tab Tổng quan vào StackView của trang chi tiết
private final class OverviewHostedVideoSectionView: UIView {
    private let hostingController: UIHostingController<OverviewVideoGuideSectionView>

    init(videoID: String, parentViewController: UIViewController?) {
        let rootView = OverviewVideoGuideSectionView(videoID: videoID)
        self.hostingController = UIHostingController(rootView: rootView)
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = .clear

        hostingController.overrideUserInterfaceStyle = .light
        hostingController.view.translatesAutoresizingMaskIntoConstraints = false
        hostingController.view.backgroundColor = .clear

        if let parentVC = parentViewController {
            parentVC.addChild(hostingController)
        }

        addSubview(hostingController.view)
        NSLayoutConstraint.activate([
            hostingController.view.leadingAnchor.constraint(equalTo: leadingAnchor),
            hostingController.view.trailingAnchor.constraint(equalTo: trailingAnchor),
            hostingController.view.topAnchor.constraint(equalTo: topAnchor),
            hostingController.view.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])

        if let parentVC = parentViewController {
            hostingController.didMove(toParent: parentVC)
        }
    }

    deinit {
        hostingController.willMove(toParent: nil)
        hostingController.view.removeFromSuperview()
        hostingController.removeFromParent()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

// MARK: - 🌈 LỚP NỀN GRADIENT CỐ ĐỊNH (KHÔNG BỊ TRẮNG KHI CUỘN XUỐNG DƯỚI)
private final class SourcesGradientBackgroundView: UIView {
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
        gradientLayer.colors = [SourcesCSSTheme.bgGradientStart, SourcesCSSTheme.bgGradientEnd]
        gradientLayer.startPoint = CGPoint(x: 0.0, y: 0.0)
        gradientLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
    }
}

// MARK: - ➖ THANH GẠCH CHÂN GRADIENT XANH - TÍM (38x3.5pt ĐỒNG BỘ BẢN CŨ)
private final class SourcesAccentUnderlineView: UIView {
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
        gradientLayer.colors = [SourcesCSSTheme.blue.cgColor, SourcesCSSTheme.purple.cgColor]
        gradientLayer.startPoint = CGPoint(x: 0.0, y: 0.5)
        gradientLayer.endPoint = CGPoint(x: 1.0, y: 0.5)
        layer.cornerRadius = 1.75
        clipsToBounds = true
    }
}

// MARK: - 🖼️ LỚP KHUNG VIỀN GRADIENT TỰ ĐỘNG CO GIÃN 100% THEO KÍCH THƯỚC ẢNH (BẢN CŨ XANH - TÍM)
private final class GradientBorderContainerView: UIView {
    override class var layerClass: AnyClass {
        return CAGradientLayer.self
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupGradientBorder()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupGradientBorder()
    }

    private func setupGradientBorder() {
        guard let gradientLayer = self.layer as? CAGradientLayer else { return }
        gradientLayer.colors = [
            SourcesCSSTheme.blue.withAlphaComponent(0.85).cgColor,
            SourcesCSSTheme.purple.withAlphaComponent(0.75).cgColor,
            SourcesCSSTheme.blue.withAlphaComponent(0.85).cgColor
        ]
        gradientLayer.locations = [0.0, 0.5, 1.0]
        gradientLayer.startPoint = CGPoint(x: 0.0, y: 0.0)
        gradientLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
    }
}

// Giữ nguyên class này để Storyboard không bao giờ báo lỗi thiếu class khi load Nib
@objc(SourcesFooterView)
private final class SourcesFooterView: TextCollectionReusableView {
    @IBOutlet var activityIndicatorView: UIActivityIndicatorView!
    @IBOutlet var textView: UITextView!
}

// MARK: - 📚 MÔ HÌNH DỮ LIỆU & BỘ PHÂN TÍCH HƯỚNG DẪN TỪ GITHUB (ĐA NGÔN NGỮ ANH - VIỆT)
private struct GuideContentBlock: Hashable {
    enum BlockType: Hashable {
        case text(String)
        case image(URL)
        case youtube(String)
        case download(URL)
    }
    let id = UUID()
    let type: BlockType
}

private struct GuideArticle: Hashable {
    let id = UUID()
    let orderNumber: Int
    let title: String
    let blocks: [GuideContentBlock]

    var stepCount: Int {
        var count = 0
        for block in blocks {
            if case .text(let str) = block.type {
                let lines = str
                    .components(separatedBy: .newlines)
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }
                count += lines.count
            }
        }
        return count
    }

    var imageCount: Int {
        return blocks.filter {
            if case .image = $0.type { return true }
            return false
        }.count
    }

    var videoCount: Int {
        return blocks.filter {
            if case .youtube = $0.type { return true }
            return false
        }.count
    }

    var downloadCount: Int {
        return blocks.filter {
            if case .download = $0.type { return true }
            return false
        }.count
    }

    var previewSubtitle: String {
        for block in blocks {
            if case .text(let text) = block.type {
                let firstLine = text
                    .components(separatedBy: .newlines)
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .first { !$0.isEmpty }
                if let line = firstLine {
                    let cleaned = GuideParser.stripLeadingNumberOrBullet(from: line)
                    return "• " + cleaned
                }
            }
        }
        return "• " + "Nhấn để xem chi tiết hướng dẫn đầy đủ và hình ảnh minh họa...".loc
    }
}

private enum GuideParser {
    static let githubVietnameseGuideURL = "https://github.com/Nguyenhuyhoan/Config/blob/main/huongdan.txt"
    static let githubEnglishGuideURL = "https://github.com/Nguyenhuyhoan/Config/blob/main/huongdanAnh.txt"

    /// Kiểm tra ngôn ngữ hiện tại của ứng dụng có phải là Tiếng Việt hay không
    static var isAppUsingVietnamese: Bool {
        let activeLang = LocalizationManager.shared.activeLanguage
        let rawCode = String(describing: activeLang).lowercased()
        let displayName = activeLang.displayName.lowercased()

        if displayName.contains("việt")
            || displayName.contains("vietnam")
            || rawCode == "vi"
            || rawCode.hasPrefix("vi_")
            || rawCode.hasPrefix("vi-")
            || rawCode.contains("vietnam") {
            return true
        }
        return false
    }

    /// Trả về đường dẫn tệp hướng dẫn theo đúng ngôn ngữ ứng dụng đang dùng:
    /// - Tiếng Việt: https://github.com/Nguyenhuyhoan/Config/blob/main/huongdan.txt
    /// - Tất cả ngôn ngữ khác: https://github.com/Nguyenhuyhoan/Config/blob/main/huongdanAnh.txt
    static var githubGuideURL: String {
        return isAppUsingVietnamese ? githubVietnameseGuideURL : githubEnglishGuideURL
    }

    /// Khóa lưu Cache riêng cho Tiếng Việt và các ngôn ngữ khác để chuyển ngôn ngữ hiển thị tức thì không bị lẫn dữ liệu
    static var cacheKeyForCurrentLanguage: String {
        return isAppUsingVietnamese ? "CachedGitHubGuidesText_vi" : "CachedGitHubGuidesText_other"
    }

    private enum DetectedLinkType {
        case githubImage(URL)
        case youtubeVideo(String)
        case downloadLink(URL)
    }

    /// Xóa bỏ con số đầu dòng (ví dụ: "1.", "2)", "Bước 1:") hoặc ký tự gạch đầu dòng để chuẩn hóa sang dấu chấm đầu dòng
    static func stripLeadingNumberOrBullet(from line: String) -> String {
        var cleaned = line.trimmingCharacters(in: .whitespacesAndNewlines)
        let pattern = #"^(?:(?:\d+[\.\)\:\-]?)|(?:[•\-\*\+]))\s*"#
        if let range = cleaned.range(of: pattern, options: .regularExpression) {
            cleaned.removeSubrange(range)
        }
        return cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Làm sạch các dấu câu dính ở cuối hoặc đầu URL khi tách từ văn bản
    static func cleanCandidateURLString(_ raw: String) -> String {
        var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let leadingChars = CharacterSet(charactersIn: "<>\"'()[]{}")
        let trailingChars = CharacterSet(charactersIn: "<>\"'()[]{}.,;!")
        cleaned = cleaned.trimmingCharacters(in: leadingChars)
        while let last = cleaned.unicodeScalars.last, trailingChars.contains(last) {
            cleaned.removeLast()
        }
        return cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Tự động chuẩn hóa mọi dạng link GitHub (`github.com/.../blob/...`, `github.com/.../raw/...`, `raw.githubusercontent.com/...`) để tải trực tiếp
    static func convertToRawGitHubURL(_ urlString: String) -> URL? {
        var cleaned = cleanCandidateURLString(urlString)
        guard !cleaned.isEmpty else { return nil }

        // 1. Chuyển https://github.com/user/repo/blob/branch/path -> https://raw.githubusercontent.com/user/repo/branch/path
        if cleaned.contains("github.com") {
            cleaned = cleaned
                .replacingOccurrences(of: "http://github.com/", with: "https://github.com/")
                .replacingOccurrences(of: "https://www.github.com/", with: "https://github.com/")

            if cleaned.contains("/blob/") {
                cleaned = cleaned
                    .replacingOccurrences(of: "https://github.com/", with: "https://raw.githubusercontent.com/")
                    .replacingOccurrences(of: "/blob/refs/heads/", with: "/")
                    .replacingOccurrences(of: "/blob/", with: "/")
            } else if cleaned.contains("/raw/") {
                cleaned = cleaned
                    .replacingOccurrences(of: "https://github.com/", with: "https://raw.githubusercontent.com/")
                    .replacingOccurrences(of: "/raw/refs/heads/", with: "/")
                    .replacingOccurrences(of: "/raw/", with: "/")
            }
        }

        // 2. Chuẩn hóa link raw.githubusercontent.com nếu có chứa /refs/heads/ hoặc ?raw=true
        if cleaned.contains("raw.githubusercontent.com") {
            cleaned = cleaned.replacingOccurrences(of: "/refs/heads/", with: "/")
        }

        if cleaned.lowercased().hasSuffix("?raw=true") {
            cleaned = String(cleaned.dropLast("?raw=true".count))
        } else if cleaned.lowercased().hasSuffix("&raw=true") {
            cleaned = String(cleaned.dropLast("&raw=true".count))
        }

        if let url = URL(string: cleaned) {
            return url
        } else if let decoded = cleaned.removingPercentEncoding,
                  let encoded = decoded.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
                  let url = URL(string: encoded) {
            return url
        } else if let encoded = cleaned.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) {
            return URL(string: encoded)
        }
        return nil
    }

    /// Tách mã Video ID chuẩn từ mọi định dạng link YouTube (watch?v=, youtu.be/, shorts/, embed/, live/)
    static func extractYouTubeVideoID(from urlString: String) -> String? {
        let cleaned = cleanCandidateURLString(urlString)
        guard let url = URL(string: cleaned),
              let host = url.host?.lowercased() else {
            return nil
        }

        let isYouTubeHost = host == "youtu.be"
            || host.hasSuffix(".youtu.be")
            || host == "youtube.com"
            || host.hasSuffix(".youtube.com")
            || host == "youtube-nocookie.com"
            || host.hasSuffix(".youtube-nocookie.com")

        guard isYouTubeHost else { return nil }

        var candidateID: String?

        if host.contains("youtu.be") {
            let comps = url.pathComponents.filter { $0 != "/" && !$0.isEmpty }
            candidateID = comps.first
        } else if let components = URLComponents(url: url, resolvingAgainstBaseURL: false) {
            if let vParam = components.queryItems?.first(where: { $0.name.lowercased() == "v" })?.value,
               !vParam.isEmpty {
                candidateID = vParam
            } else {
                let pathComps = url.pathComponents.filter { $0 != "/" && !$0.isEmpty }
                if let first = pathComps.first?.lowercased(),
                   ["shorts", "embed", "live", "v"].contains(first),
                   pathComps.count >= 2 {
                    candidateID = pathComps[1]
                }
            }
        }

        guard let rawID = candidateID?.trimmingCharacters(in: .whitespacesAndNewlines),
              !rawID.isEmpty else {
            return nil
        }

        let validPattern = #"^[A-Za-z0-9_-]{6,20}$"#
        if rawID.range(of: validPattern, options: .regularExpression) != nil {
            return rawID
        }
        return nil
    }

    /// Kiểm tra xem link có phải là link ảnh trên GitHub hay không
    static func extractGitHubImageURL(from urlString: String) -> URL? {
        let cleaned = cleanCandidateURLString(urlString)
        guard cleaned.lowercased().hasPrefix("http://") || cleaned.lowercased().hasPrefix("https://"),
              !cleaned.contains(" ") else {
            return nil
        }

        let lower = cleaned.lowercased()
        let isGitHubDomain = lower.contains("github.com") || lower.contains("githubusercontent.com")
        guard isGitHubDomain else { return nil }

        let imageExtensions = [".jpg", ".jpeg", ".png", ".gif", ".webp", ".heic", ".bmp", ".svg"]
        let hasImageExtension = imageExtensions.contains {
            lower.hasSuffix($0) || lower.contains("\($0)?") || lower.contains("\($0)#") || lower.contains("\($0)&")
        }

        let isGitHubAssetImage = lower.contains("github.com/user-attachments/assets/")

        if hasImageExtension || isGitHubAssetImage {
            return convertToRawGitHubURL(cleaned)
        }
        return nil
    }

    /// Phân loại bất kỳ đường dẫn http/https nào thành: Ảnh GitHub, Video YouTube, hoặc Nút Tải Về
    private static func classifyURL(from rawCandidate: String) -> DetectedLinkType? {
        let cleaned = cleanCandidateURLString(rawCandidate)
        guard cleaned.lowercased().hasPrefix("http://") || cleaned.lowercased().hasPrefix("https://"),
              !cleaned.contains(" ") else {
            return nil
        }

        // 1. Ưu tiên kiểm tra link Video YouTube trước
        if let ytID = extractYouTubeVideoID(from: cleaned) {
            return .youtubeVideo(ytID)
        }

        // 2. Kiểm tra link ảnh GitHub
        if let ghImageURL = extractGitHubImageURL(from: cleaned) {
            return .githubImage(ghImageURL)
        }

        // 3. Mọi link khác: Nếu là link file trên GitHub (không phải ảnh) thì tự chuyển sang raw URL để tải thẳng file, còn lại giữ nguyên URL
        let lower = cleaned.lowercased()
        if (lower.contains("github.com") || lower.contains("githubusercontent.com")),
           (lower.contains("/blob/") || lower.contains("/raw/")),
           let rawDownloadURL = convertToRawGitHubURL(cleaned) {
            return .downloadLink(rawDownloadURL)
        }

        if let validURL = URL(string: cleaned) {
            return .downloadLink(validURL)
        } else if let encoded = cleaned.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
                  let validURL = URL(string: encoded) {
            return .downloadLink(validURL)
        }
        return nil
    }

    /// Phân tích toàn bộ nội dung file hướng dẫn và sắp xếp số trước `TTT` từ lớn nhất đến nhỏ nhất
    static func parse(_ rawText: String) -> [GuideArticle] {
        let normalized = rawText
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        let lines = normalized.components(separatedBy: "\n")

        // Regex nhận diện tiêu đề dạng: "1TTT: Hướng Dẫn..." hoặc "25TTT: ..."
        let headerPattern = #"^\s*(\d+)\s*TTT\s*:\s*(.+)$"#
        let headerRegex = try? NSRegularExpression(pattern: headerPattern, options: [.caseInsensitive])

        var articles: [GuideArticle] = []
        var currentNumber: Int?
        var currentTitle: String?
        var currentLines: [String] = []

        func finalizeCurrentArticle() {
            guard let num = currentNumber, let title = currentTitle else { return }
            let blocks = parseContentBlocks(from: currentLines)
            let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
            if !cleanTitle.isEmpty {
                articles.append(GuideArticle(orderNumber: num, title: cleanTitle, blocks: blocks))
            }
        }

        for line in lines {
            let nsLine = line as NSString
            let range = NSRange(location: 0, length: nsLine.length)

            if let match = headerRegex?.firstMatch(in: line, options: [], range: range),
               match.numberOfRanges >= 3 {
                finalizeCurrentArticle()

                let numberString = nsLine.substring(with: match.range(at: 1))
                let titleString = nsLine.substring(with: match.range(at: 2))

                currentNumber = Int(numberString) ?? 0
                currentTitle = titleString
                currentLines = []
            } else {
                let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
                // Bỏ qua các dòng ký tự kết thúc rác như "….,,,"
                if !trimmed.isEmpty && trimmed.range(of: #"^[.,…\s]+$"#, options: .regularExpression) != nil {
                    continue
                }
                if currentNumber != nil {
                    currentLines.append(line)
                }
            }
        }

        finalizeCurrentArticle()

        // Sắp xếp giảm dần: Tiêu đề nào có số trước TTT lớn nhất đứng đầu tiên, tiếp tục lớn thứ 2...
        return articles.sorted { $0.orderNumber > $1.orderNumber }
    }

    /// Tách văn bản, link ảnh GitHub, link YouTube và link tải về thành các khối riêng biệt
    private static func parseContentBlocks(from lines: [String]) -> [GuideContentBlock] {
        var blocks: [GuideContentBlock] = []
        var currentTextBuffer: [String] = []

        let inlineURLRegex = try? NSRegularExpression(
            pattern: #"https?://[^\s<>"]+"#,
            options: [.caseInsensitive]
        )

        func flushTextBuffer() {
            let joined = currentTextBuffer.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            if !joined.isEmpty {
                blocks.append(GuideContentBlock(type: .text(joined)))
            }
            currentTextBuffer.removeAll()
        }

        func appendDetectedLink(_ link: DetectedLinkType) {
            switch link {
            case .githubImage(let imgURL):
                blocks.append(GuideContentBlock(type: .image(imgURL)))
            case .youtubeVideo(let videoID):
                blocks.append(GuideContentBlock(type: .youtube(videoID)))
            case .downloadLink(let dlURL):
                blocks.append(GuideContentBlock(type: .download(dlURL)))
            }
        }

        for line in lines {
            let strippedLine = stripLeadingNumberOrBullet(from: line)

            // Trường hợp 1: Cả dòng chỉ là một đường dẫn URL
            if let directLink = classifyURL(from: strippedLine) {
                flushTextBuffer()
                appendDetectedLink(directLink)
                continue
            }

            // Trường hợp 2: Trong dòng văn bản có chứa đường dẫn URL (inline)
            let nsLine = line as NSString
            let matches = inlineURLRegex?.matches(in: line, options: [], range: NSRange(location: 0, length: nsLine.length)) ?? []

            var foundInlineLinks: [DetectedLinkType] = []
            var remainingText = line

            for match in matches.reversed() {
                let matchedString = nsLine.substring(with: match.range)
                if let detected = classifyURL(from: matchedString) {
                    foundInlineLinks.insert(detected, at: 0)
                    if let swiftRange = Range(match.range, in: remainingText) {
                        remainingText.removeSubrange(swiftRange)
                    }
                }
            }

            if !foundInlineLinks.isEmpty {
                let cleanedRemaining = remainingText
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                    .trimmingCharacters(in: CharacterSet(charactersIn: ":-→"))
                    .trimmingCharacters(in: .whitespacesAndNewlines)

                if !cleanedRemaining.isEmpty {
                    let checkStripped = stripLeadingNumberOrBullet(from: cleanedRemaining)
                    if !checkStripped.isEmpty {
                        currentTextBuffer.append(cleanedRemaining)
                    }
                }
                flushTextBuffer()
                for link in foundInlineLinks {
                    appendDetectedLink(link)
                }
            } else {
                currentTextBuffer.append(line)
            }
        }
        flushTextBuffer()

        return blocks
    }
}

// MARK: - 🏷️ HEADER ĐẦU TRANG CHUẨN (GIAO DIỆN BẢN CŨ + CHỈ GIỮ ICON TRÊN CÙNG "TIN TỨC VÀ SỬA LỖI" Ở BẢN MỚI)
private final class GuidesHeroHeaderView: UIView {
    private let heroCard = UIView()
    private let heroClipView = UIView()
    private let heroGradient = CAGradientLayer()
    private let decorCircle = UIView()
    private let heroIconBadge = UIView()
    private let heroIconGradient = CAGradientLayer()
    private let heroIconView = UIImageView()
    private let heroTitleLabel = UILabel()
    private let heroSubtitleLabel = UILabel()

    private let sectionIconBox = UIView()
    private let sectionIconView = UIImageView()
    private let sectionTitleLabel = UILabel()
    private let underlineView = SourcesAccentUnderlineView()
    private let countBadgeButton = UIButton(type: .system)
    private let countBadgeGradient = CAGradientLayer()

    private var lastCount: Int = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupViews()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupViews()
    }

    private func setupViews() {
        backgroundColor = .clear

        // 1. Khối Hero Card đồng bộ 100% với CSSHeroBannerView của NewsViewController
        heroCard.translatesAutoresizingMaskIntoConstraints = false
        heroCard.layer.cornerRadius = SourcesCSSTheme.cornerRadius
        if #available(iOS 13.0, tvOS 13.0, *) {
            heroCard.layer.cornerCurve = .continuous
        }
        heroCard.layer.masksToBounds = false
        heroCard.layer.shadowColor = SourcesCSSTheme.blue.cgColor
        heroCard.layer.shadowOffset = CGSize(width: 0, height: 7)
        heroCard.layer.shadowRadius = 14
        heroCard.layer.shadowOpacity = 0.26

        heroClipView.translatesAutoresizingMaskIntoConstraints = false
        heroClipView.layer.cornerRadius = SourcesCSSTheme.cornerRadius
        if #available(iOS 13.0, tvOS 13.0, *) {
            heroClipView.layer.cornerCurve = .continuous
        }
        heroClipView.clipsToBounds = true
        heroClipView.layer.borderWidth = 1.2
        heroClipView.layer.borderColor = UIColor.white.withAlphaComponent(0.32).cgColor

        heroGradient.colors = [SourcesCSSTheme.heroStart, SourcesCSSTheme.heroEnd]
        heroGradient.startPoint = CGPoint(x: 0, y: 0)
        heroGradient.endPoint = CGPoint(x: 1, y: 1)
        heroClipView.layer.insertSublayer(heroGradient, at: 0)

        // Vòng tròn ánh sáng trang trí góc trên bên phải
        decorCircle.translatesAutoresizingMaskIntoConstraints = false
        decorCircle.backgroundColor = UIColor.white.withAlphaComponent(0.12)
        decorCircle.layer.cornerRadius = 60
        decorCircle.isUserInteractionEnabled = false
        heroClipView.addSubview(decorCircle)

        // Hàng Tiêu đề + Icon trên cùng "Tin Tức Và Sửa Lỗi" được giữ lại từ bản mới
        let titleStack = UIStackView()
        titleStack.translatesAutoresizingMaskIntoConstraints = false
        titleStack.axis = .horizontal
        titleStack.spacing = 9
        titleStack.alignment = .center

        heroIconBadge.translatesAutoresizingMaskIntoConstraints = false
        heroIconBadge.layer.cornerRadius = 16
        heroIconBadge.layer.masksToBounds = true
        heroIconBadge.layer.borderWidth = 1.2
        heroIconBadge.layer.borderColor = UIColor.white.withAlphaComponent(0.65).cgColor

        heroIconGradient.colors = [SourcesCSSTheme.pinkGradientStart, SourcesCSSTheme.pinkGradientEnd]
        heroIconGradient.startPoint = CGPoint(x: 0, y: 0)
        heroIconGradient.endPoint = CGPoint(x: 1, y: 1)
        heroIconBadge.layer.insertSublayer(heroIconGradient, at: 0)

        heroIconView.translatesAutoresizingMaskIntoConstraints = false
        let heroSymConfig = UIImage.SymbolConfiguration(pointSize: 14.5, weight: .bold)
        heroIconView.image = UIImage(systemName: "newspaper.fill", withConfiguration: heroSymConfig)
            ?? UIImage(systemName: "book.fill", withConfiguration: heroSymConfig)
        heroIconView.tintColor = .white
        heroIconBadge.addSubview(heroIconView)

        heroTitleLabel.translatesAutoresizingMaskIntoConstraints = false
        if let roundedDesc = UIFont.systemFont(ofSize: 23, weight: .heavy).fontDescriptor.withDesign(.rounded) {
            heroTitleLabel.font = UIFont(descriptor: roundedDesc, size: 23)
        } else {
            heroTitleLabel.font = UIFont.systemFont(ofSize: 23, weight: .heavy)
        }
        heroTitleLabel.textColor = SourcesCSSTheme.white
        heroTitleLabel.textAlignment = .center
        heroTitleLabel.layer.shadowColor = UIColor.black.cgColor
        heroTitleLabel.layer.shadowOffset = CGSize(width: 0, height: 2)
        heroTitleLabel.layer.shadowRadius = 4
        heroTitleLabel.layer.shadowOpacity = 0.28

        titleStack.addArrangedSubview(heroIconBadge)
        titleStack.addArrangedSubview(heroTitleLabel)

        heroSubtitleLabel.translatesAutoresizingMaskIntoConstraints = false
        heroSubtitleLabel.font = UIFont.systemFont(ofSize: 13.5, weight: .semibold)
        heroSubtitleLabel.textColor = SourcesCSSTheme.white.withAlphaComponent(0.96)
        heroSubtitleLabel.textAlignment = .center
        heroSubtitleLabel.numberOfLines = 2

        heroClipView.addSubview(titleStack)
        heroClipView.addSubview(heroSubtitleLabel)
        heroCard.addSubview(heroClipView)

        // 2. Tiêu đề Section + Hộp Icon + Gạch chân Gradient Xanh-Tím 38x3.5pt đồng bộ bản cũ
        sectionIconBox.translatesAutoresizingMaskIntoConstraints = false
        sectionIconBox.backgroundColor = SourcesCSSTheme.blue.withAlphaComponent(0.14)
        sectionIconBox.layer.cornerRadius = 7
        if #available(iOS 13.0, tvOS 13.0, *) {
            sectionIconBox.layer.cornerCurve = .continuous
        }

        sectionIconView.translatesAutoresizingMaskIntoConstraints = false
        let secIconConfig = UIImage.SymbolConfiguration(pointSize: 12.5, weight: .heavy)
        sectionIconView.image = UIImage(systemName: "square.grid.2x2.fill", withConfiguration: secIconConfig)
        sectionIconView.tintColor = SourcesCSSTheme.blue
        sectionIconBox.addSubview(sectionIconView)

        sectionTitleLabel.translatesAutoresizingMaskIntoConstraints = false
        sectionTitleLabel.textColor = SourcesCSSTheme.blue
        if let roundedSecDesc = UIFont.systemFont(ofSize: 15, weight: .heavy).fontDescriptor.withDesign(.rounded) {
            sectionTitleLabel.font = UIFont(descriptor: roundedSecDesc, size: 15)
        } else {
            sectionTitleLabel.font = UIFont.systemFont(ofSize: 15, weight: .heavy)
        }

        underlineView.translatesAutoresizingMaskIntoConstraints = false

        countBadgeButton.translatesAutoresizingMaskIntoConstraints = false
        countBadgeButton.setTitleColor(SourcesCSSTheme.white, for: .normal)
        countBadgeButton.titleLabel?.font = UIFont.systemFont(ofSize: 11.5, weight: .heavy)
        countBadgeButton.layer.cornerRadius = 11
        countBadgeButton.layer.masksToBounds = true
        countBadgeButton.isUserInteractionEnabled = false

        countBadgeGradient.colors = [SourcesCSSTheme.blue.cgColor, SourcesCSSTheme.purple.cgColor]
        countBadgeGradient.startPoint = CGPoint(x: 0, y: 0.5)
        countBadgeGradient.endPoint = CGPoint(x: 1, y: 0.5)
        countBadgeButton.layer.insertSublayer(countBadgeGradient, at: 0)

        addSubview(heroCard)
        addSubview(sectionIconBox)
        addSubview(sectionTitleLabel)
        addSubview(underlineView)
        addSubview(countBadgeButton)

        NSLayoutConstraint.activate([
            heroCard.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            heroCard.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            heroCard.topAnchor.constraint(equalTo: topAnchor, constant: 6),
            heroCard.heightAnchor.constraint(equalToConstant: 96),

            heroClipView.leadingAnchor.constraint(equalTo: heroCard.leadingAnchor),
            heroClipView.trailingAnchor.constraint(equalTo: heroCard.trailingAnchor),
            heroClipView.topAnchor.constraint(equalTo: heroCard.topAnchor),
            heroClipView.bottomAnchor.constraint(equalTo: heroCard.bottomAnchor),

            decorCircle.widthAnchor.constraint(equalToConstant: 120),
            decorCircle.heightAnchor.constraint(equalToConstant: 120),
            decorCircle.trailingAnchor.constraint(equalTo: heroClipView.trailingAnchor, constant: 35),
            decorCircle.topAnchor.constraint(equalTo: heroClipView.topAnchor, constant: -45),

            heroIconBadge.widthAnchor.constraint(equalToConstant: 32),
            heroIconBadge.heightAnchor.constraint(equalToConstant: 32),
            heroIconView.centerXAnchor.constraint(equalTo: heroIconBadge.centerXAnchor),
            heroIconView.centerYAnchor.constraint(equalTo: heroIconBadge.centerYAnchor),

            titleStack.centerXAnchor.constraint(equalTo: heroClipView.centerXAnchor),
            titleStack.topAnchor.constraint(equalTo: heroClipView.topAnchor, constant: 16),

            heroSubtitleLabel.topAnchor.constraint(equalTo: titleStack.bottomAnchor, constant: 6),
            heroSubtitleLabel.leadingAnchor.constraint(equalTo: heroClipView.leadingAnchor, constant: 14),
            heroSubtitleLabel.trailingAnchor.constraint(equalTo: heroClipView.trailingAnchor, constant: -14),

            sectionIconBox.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            sectionIconBox.topAnchor.constraint(equalTo: heroCard.bottomAnchor, constant: 18),
            sectionIconBox.widthAnchor.constraint(equalToConstant: 24),
            sectionIconBox.heightAnchor.constraint(equalToConstant: 24),

            sectionIconView.centerXAnchor.constraint(equalTo: sectionIconBox.centerXAnchor),
            sectionIconView.centerYAnchor.constraint(equalTo: sectionIconBox.centerYAnchor),

            sectionTitleLabel.leadingAnchor.constraint(equalTo: sectionIconBox.trailingAnchor, constant: 8),
            sectionTitleLabel.centerYAnchor.constraint(equalTo: sectionIconBox.centerYAnchor),

            underlineView.leadingAnchor.constraint(equalTo: sectionIconBox.leadingAnchor),
            underlineView.topAnchor.constraint(equalTo: sectionIconBox.bottomAnchor, constant: 5),
            underlineView.widthAnchor.constraint(equalToConstant: 38),
            underlineView.heightAnchor.constraint(equalToConstant: 3.5),
            underlineView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8),

            countBadgeButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -20),
            countBadgeButton.centerYAnchor.constraint(equalTo: sectionIconBox.centerYAnchor),
            countBadgeButton.heightAnchor.constraint(equalToConstant: 22)
        ])

        refreshLocalization()
    }

    func refreshLocalization() {
        heroTitleLabel.text = "Tin tức & Sửa lỗi".loc
        heroSubtitleLabel.text = "Cẩm nang khắc phục sự cố do cộng đồng mạng chia sẻ".loc
        sectionTitleLabel.text = "TỔNG HỢP CÁC DANH MỤC".loc
        updateCount(lastCount)
    }

    func updateCount(_ count: Int) {
        lastCount = count
        if count > 0 {
            let text = GuideParser.isAppUsingVietnamese ? "  \(count) bài viết  " : "  \(count) articles  "
            countBadgeButton.setTitle(text, for: .normal)
            countBadgeButton.isHidden = false
            setNeedsLayout()
            layoutIfNeeded()
        } else {
            countBadgeButton.isHidden = true
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        heroGradient.frame = heroClipView.bounds
        heroIconGradient.frame = heroIconBadge.bounds
        countBadgeGradient.frame = countBadgeButton.bounds
        CATransaction.commit()
    }
}

// MARK: - 🗂️ THANH TIÊU ĐỀ HƯỚNG DẪN (GIAO DIỆN CARD CELL BẢN CŨ + ĐẦY ĐỦ THÔNG TIN BẢN MỚI)
private final class GuideTopicRowCell: UITableViewCell {
    static let reuseIdentifier = "GuideTopicRowCell"

    private let cardView = UIView()
    private let badgeContainer = UIView()
    private let badgeGradient = CAGradientLayer()
    private let badgeIconView = UIImageView()
    private let badgeNumberLabel = UILabel()

    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let metaStackView = UIStackView()
    private let stepsTagLabel = UILabel()
    private let imagesTagLabel = UILabel()
    private let priorityTagLabel = UILabel()
    private let chevronContainer = UIView()
    private let chevronImageView = UIImageView()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupCell()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupCell()
    }

    override func setHighlighted(_ highlighted: Bool, animated: Bool) {
        super.setHighlighted(highlighted, animated: animated)
        UIView.animate(withDuration: 0.22, delay: 0, usingSpringWithDamping: 0.72, initialSpringVelocity: 0.5, options: [.allowUserInteraction, .beginFromCurrentState]) {
            self.cardView.transform = highlighted ? CGAffineTransform(scaleX: 0.97, y: 0.97) : .identity
            self.cardView.alpha = highlighted ? 0.94 : 1.0
        }
    }

    private func setupCell() {
        backgroundColor = .clear
        contentView.backgroundColor = .clear
        selectionStyle = .none

        // Khối Card trắng chuẩn CSS đồng bộ 100%
        cardView.translatesAutoresizingMaskIntoConstraints = false
        SourcesCSSTheme.applyCardStyle(to: cardView, cornerRadius: SourcesCSSTheme.cornerRadius)

        // Badge bên trái (Huy hiệu Gradient Xanh - Tím của bản cũ)
        badgeContainer.translatesAutoresizingMaskIntoConstraints = false
        badgeContainer.layer.cornerRadius = 14
        if #available(iOS 13.0, tvOS 13.0, *) {
            badgeContainer.layer.cornerCurve = .continuous
        }
        badgeContainer.layer.masksToBounds = true
        badgeContainer.layer.borderWidth = 1.0
        badgeContainer.layer.borderColor = UIColor.white.withAlphaComponent(0.28).cgColor

        badgeGradient.colors = [SourcesCSSTheme.heroStart, SourcesCSSTheme.heroEnd]
        badgeGradient.startPoint = CGPoint(x: 0, y: 0)
        badgeGradient.endPoint = CGPoint(x: 1, y: 1)
        badgeContainer.layer.insertSublayer(badgeGradient, at: 0)

        badgeIconView.translatesAutoresizingMaskIntoConstraints = false
        let iconConfig = UIImage.SymbolConfiguration(pointSize: 13.5, weight: .bold)
        badgeIconView.image = UIImage(systemName: "sparkles", withConfiguration: iconConfig)
        badgeIconView.tintColor = SourcesCSSTheme.white.withAlphaComponent(0.95)
        badgeIconView.contentMode = .scaleAspectFit

        badgeNumberLabel.translatesAutoresizingMaskIntoConstraints = false
        badgeNumberLabel.font = UIFont.systemFont(ofSize: 12.5, weight: .heavy)
        badgeNumberLabel.textColor = SourcesCSSTheme.white
        badgeNumberLabel.textAlignment = .center

        badgeContainer.addSubview(badgeIconView)
        badgeContainer.addSubview(badgeNumberLabel)

        // Tiêu đề chính (Chữ đen tuyền #000000)
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = UIFont.systemFont(ofSize: 16.5, weight: .bold)
        titleLabel.textColor = SourcesCSSTheme.pureBlack
        titleLabel.numberOfLines = 2

        // Phụ đề tóm tắt (Chữ đen tuyền rõ nét)
        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false
        subtitleLabel.font = UIFont.systemFont(ofSize: 13.2, weight: .medium)
        subtitleLabel.textColor = SourcesCSSTheme.pureBlack
        subtitleLabel.numberOfLines = 1

        // Thanh Tags thông tin (Màu sắc chuẩn bản cũ)
        metaStackView.translatesAutoresizingMaskIntoConstraints = false
        metaStackView.axis = .horizontal
        metaStackView.spacing = 6
        metaStackView.alignment = .center

        styleTagLabel(priorityTagLabel, bgColor: SourcesCSSTheme.magenta.withAlphaComponent(0.13), textColor: SourcesCSSTheme.magenta)
        styleTagLabel(stepsTagLabel, bgColor: SourcesCSSTheme.blue.withAlphaComponent(0.12), textColor: SourcesCSSTheme.blue)
        styleTagLabel(imagesTagLabel, bgColor: SourcesCSSTheme.purple.withAlphaComponent(0.12), textColor: SourcesCSSTheme.purple)

        metaStackView.addArrangedSubview(priorityTagLabel)
        metaStackView.addArrangedSubview(stepsTagLabel)
        metaStackView.addArrangedSubview(imagesTagLabel)

        // Nút mũi tên phải (Chuẩn bản cũ)
        chevronContainer.translatesAutoresizingMaskIntoConstraints = false
        chevronContainer.backgroundColor = SourcesCSSTheme.light
        chevronContainer.layer.cornerRadius = 15
        chevronContainer.layer.borderWidth = 1.0
        chevronContainer.layer.borderColor = SourcesCSSTheme.innerBorder.cgColor

        chevronImageView.translatesAutoresizingMaskIntoConstraints = false
        let chevConfig = UIImage.SymbolConfiguration(pointSize: 12.5, weight: .bold)
        chevronImageView.image = UIImage(systemName: "chevron.right", withConfiguration: chevConfig)
        chevronImageView.tintColor = SourcesCSSTheme.blue
        chevronContainer.addSubview(chevronImageView)

        cardView.addSubview(badgeContainer)
        cardView.addSubview(titleLabel)
        cardView.addSubview(subtitleLabel)
        cardView.addSubview(metaStackView)
        cardView.addSubview(chevronContainer)
        contentView.addSubview(cardView)

        NSLayoutConstraint.activate([
            cardView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            cardView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            cardView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 6),
            cardView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -6),

            badgeContainer.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 14),
            badgeContainer.centerYAnchor.constraint(equalTo: cardView.centerYAnchor),
            badgeContainer.widthAnchor.constraint(equalToConstant: 48),
            badgeContainer.heightAnchor.constraint(equalToConstant: 48),

            badgeIconView.centerXAnchor.constraint(equalTo: badgeContainer.centerXAnchor),
            badgeIconView.topAnchor.constraint(equalTo: badgeContainer.topAnchor, constant: 8),
            badgeIconView.widthAnchor.constraint(equalToConstant: 16),
            badgeIconView.heightAnchor.constraint(equalToConstant: 16),

            badgeNumberLabel.topAnchor.constraint(equalTo: badgeIconView.bottomAnchor, constant: 2),
            badgeNumberLabel.leadingAnchor.constraint(equalTo: badgeContainer.leadingAnchor, constant: 2),
            badgeNumberLabel.trailingAnchor.constraint(equalTo: badgeContainer.trailingAnchor, constant: -2),

            chevronContainer.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -14),
            chevronContainer.centerYAnchor.constraint(equalTo: cardView.centerYAnchor),
            chevronContainer.widthAnchor.constraint(equalToConstant: 30),
            chevronContainer.heightAnchor.constraint(equalToConstant: 30),

            chevronImageView.centerXAnchor.constraint(equalTo: chevronContainer.centerXAnchor),
            chevronImageView.centerYAnchor.constraint(equalTo: chevronContainer.centerYAnchor),

            titleLabel.leadingAnchor.constraint(equalTo: badgeContainer.trailingAnchor, constant: 13),
            titleLabel.trailingAnchor.constraint(equalTo: chevronContainer.leadingAnchor, constant: -10),
            titleLabel.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 14),

            subtitleLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            subtitleLabel.trailingAnchor.constraint(equalTo: titleLabel.trailingAnchor),
            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 4),

            metaStackView.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            metaStackView.topAnchor.constraint(equalTo: subtitleLabel.bottomAnchor, constant: 8),
            metaStackView.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -13)
        ])
    }

    private func styleTagLabel(_ label: UILabel, bgColor: UIColor, textColor: UIColor) {
        label.font = UIFont.systemFont(ofSize: 10.5, weight: .heavy)
        label.textColor = textColor
        label.backgroundColor = bgColor
        label.layer.cornerRadius = 7
        label.layer.masksToBounds = true
    }

    func configure(with article: GuideArticle, isTopPriority: Bool) {
        let isVI = GuideParser.isAppUsingVietnamese
        badgeNumberLabel.text = "#\(article.orderNumber)"
        titleLabel.text = article.title
        subtitleLabel.text = article.previewSubtitle

        if isTopPriority {
            priorityTagLabel.text = isVI ? "  ★ MỚI NHẤT  " : "  ★ NEWEST  "
            priorityTagLabel.isHidden = false
        } else {
            priorityTagLabel.isHidden = true
        }

        let steps = article.stepCount
        if isVI {
            stepsTagLabel.text = steps > 0 ? "  • \(steps) mục  " : "  • Chi tiết  "
        } else {
            stepsTagLabel.text = steps > 0 ? "  • \(steps) items  " : "  • Details  "
        }

        let imgs = article.imageCount
        let vids = article.videoCount
        let dls = article.downloadCount

        var mediaParts: [String] = []
        if imgs > 0 { mediaParts.append(isVI ? "🖼 \(imgs) ảnh" : "🖼 \(imgs) img") }
        if vids > 0 { mediaParts.append("🎬 \(vids) video") }
        if dls > 0 { mediaParts.append(isVI ? "⬇️ \(dls) tệp" : "⬇️ \(dls) file") }

        if !mediaParts.isEmpty {
            imagesTagLabel.text = "  " + mediaParts.joined(separator: " • ") + "  "
            imagesTagLabel.isHidden = false
        } else {
            imagesTagLabel.isHidden = true
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        badgeGradient.frame = badgeContainer.bounds
        CATransaction.commit()
    }
}

// MARK: - 📱 KHUNG HIỂN THỊ ẢNH VIỀN ĐẬM GRADIENT BAO TRỌN 100% 4 CẠNH ẢNH (GIAO DIỆN BẢN CŨ)
private final class GuideStyledImageView: UIView {
    private let outerShadowContainer = UIView()
    private let borderContainer = GradientBorderContainerView()
    private let innerClipContainer = UIView()
    private let imageView = UIImageView()
    private let shimmerActivity = UIActivityIndicatorView(style: .medium)
    private let errorLabel = UILabel()
    private let retryButton = UIButton(type: .system)

    private var imageURL: URL?
    private var aspectRatioConstraint: NSLayoutConstraint?
    private var defaultHeightConstraint: NSLayoutConstraint!
    var onTapImage: ((UIImage) -> Void)?

    private let borderThickness: CGFloat = 4.0

    init(url: URL) {
        self.imageURL = GuideParser.convertToRawGitHubURL(url.absoluteString) ?? url
        super.init(frame: .zero)
        setupViews()
        loadImage()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupViews()
    }

    private func setupViews() {
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = .clear

        outerShadowContainer.translatesAutoresizingMaskIntoConstraints = false
        outerShadowContainer.backgroundColor = .clear
        outerShadowContainer.layer.shadowColor = SourcesCSSTheme.purple.cgColor
        outerShadowContainer.layer.shadowOffset = CGSize(width: 0, height: 7)
        outerShadowContainer.layer.shadowRadius = 15
        outerShadowContainer.layer.shadowOpacity = 0.24

        let outerRadius = SourcesCSSTheme.iPhoneImageCornerRadius
        borderContainer.translatesAutoresizingMaskIntoConstraints = false
        borderContainer.layer.cornerRadius = outerRadius
        if #available(iOS 13.0, tvOS 13.0, *) {
            borderContainer.layer.cornerCurve = .continuous
        }
        borderContainer.clipsToBounds = true

        let innerRadius = max(outerRadius - borderThickness, 8.0)
        innerClipContainer.translatesAutoresizingMaskIntoConstraints = false
        innerClipContainer.backgroundColor = SourcesCSSTheme.white
        innerClipContainer.layer.cornerRadius = innerRadius
        if #available(iOS 13.0, tvOS 13.0, *) {
            innerClipContainer.layer.cornerCurve = .continuous
        }
        innerClipContainer.clipsToBounds = true

        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.contentMode = .scaleAspectFill
        imageView.backgroundColor = SourcesCSSTheme.white
        imageView.clipsToBounds = true
        imageView.isUserInteractionEnabled = true

        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(handleImageTap))
        imageView.addGestureRecognizer(tapGesture)

        shimmerActivity.translatesAutoresizingMaskIntoConstraints = false
        shimmerActivity.color = SourcesCSSTheme.blue
        shimmerActivity.hidesWhenStopped = true

        let isVI = GuideParser.isAppUsingVietnamese
        errorLabel.translatesAutoresizingMaskIntoConstraints = false
        errorLabel.text = isVI ? "Không thể tải hình ảnh minh họa" : "Unable to load illustration image"
        errorLabel.font = UIFont.systemFont(ofSize: 13.5, weight: .semibold)
        errorLabel.textColor = SourcesCSSTheme.pureBlack
        errorLabel.textAlignment = .center
        errorLabel.isHidden = true

        retryButton.translatesAutoresizingMaskIntoConstraints = false
        retryButton.setTitle(isVI ? "  Thử tải lại ảnh  " : "  Retry loading image  ", for: .normal)
        retryButton.setTitleColor(SourcesCSSTheme.white, for: .normal)
        retryButton.titleLabel?.font = UIFont.systemFont(ofSize: 12.5, weight: .bold)
        retryButton.backgroundColor = SourcesCSSTheme.blue
        retryButton.layer.cornerRadius = 14
        retryButton.isHidden = true
        retryButton.addTarget(self, action: #selector(loadImage), for: .touchUpInside)

        innerClipContainer.addSubview(imageView)
        innerClipContainer.addSubview(shimmerActivity)
        innerClipContainer.addSubview(errorLabel)
        innerClipContainer.addSubview(retryButton)

        borderContainer.addSubview(innerClipContainer)
        outerShadowContainer.addSubview(borderContainer)
        addSubview(outerShadowContainer)

        defaultHeightConstraint = innerClipContainer.heightAnchor.constraint(equalToConstant: 220)
        defaultHeightConstraint.priority = .defaultHigh

        NSLayoutConstraint.activate([
            outerShadowContainer.leadingAnchor.constraint(equalTo: leadingAnchor),
            outerShadowContainer.trailingAnchor.constraint(equalTo: trailingAnchor),
            outerShadowContainer.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            outerShadowContainer.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4),

            borderContainer.leadingAnchor.constraint(equalTo: outerShadowContainer.leadingAnchor),
            borderContainer.trailingAnchor.constraint(equalTo: outerShadowContainer.trailingAnchor),
            borderContainer.topAnchor.constraint(equalTo: outerShadowContainer.topAnchor),
            borderContainer.bottomAnchor.constraint(equalTo: outerShadowContainer.bottomAnchor),

            innerClipContainer.leadingAnchor.constraint(equalTo: borderContainer.leadingAnchor, constant: borderThickness),
            innerClipContainer.trailingAnchor.constraint(equalTo: borderContainer.trailingAnchor, constant: -borderThickness),
            innerClipContainer.topAnchor.constraint(equalTo: borderContainer.topAnchor, constant: borderThickness),
            innerClipContainer.bottomAnchor.constraint(equalTo: borderContainer.bottomAnchor, constant: -borderThickness),
            defaultHeightConstraint,

            imageView.leadingAnchor.constraint(equalTo: innerClipContainer.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: innerClipContainer.trailingAnchor),
            imageView.topAnchor.constraint(equalTo: innerClipContainer.topAnchor),
            imageView.bottomAnchor.constraint(equalTo: innerClipContainer.bottomAnchor),

            shimmerActivity.centerXAnchor.constraint(equalTo: innerClipContainer.centerXAnchor),
            shimmerActivity.centerYAnchor.constraint(equalTo: innerClipContainer.centerYAnchor),

            errorLabel.centerXAnchor.constraint(equalTo: innerClipContainer.centerXAnchor),
            errorLabel.centerYAnchor.constraint(equalTo: innerClipContainer.centerYAnchor, constant: -14),
            errorLabel.leadingAnchor.constraint(equalTo: innerClipContainer.leadingAnchor, constant: 16),
            errorLabel.trailingAnchor.constraint(equalTo: innerClipContainer.trailingAnchor, constant: -16),

            retryButton.centerXAnchor.constraint(equalTo: innerClipContainer.centerXAnchor),
            retryButton.topAnchor.constraint(equalTo: errorLabel.bottomAnchor, constant: 8),
            retryButton.heightAnchor.constraint(equalToConstant: 28)
        ])
    }

    @objc private func loadImage() {
        guard let originalURL = imageURL else { return }
        let resolvedURL = GuideParser.convertToRawGitHubURL(originalURL.absoluteString) ?? originalURL

        errorLabel.isHidden = true
        retryButton.isHidden = true
        shimmerActivity.startAnimating()

        Task { @MainActor [weak self] in
            guard let self = self else { return }
            do {
                let loadedImage: UIImage
                if let nukeImage = try? await ImagePipeline.shared.image(for: resolvedURL) {
                    loadedImage = nukeImage
                } else {
                    var req = URLRequest(url: resolvedURL)
                    req.timeoutInterval = 25
                    req.cachePolicy = .returnCacheDataElseLoad
                    req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15", forHTTPHeaderField: "User-Agent")
                    req.setValue("image/*,*/*;q=0.8", forHTTPHeaderField: "Accept")
                    let (data, _) = try await URLSession.shared.data(for: req)
                    guard let img = UIImage(data: data) else {
                        throw URLError(.cannotDecodeContentData)
                    }
                    loadedImage = img
                }
                self.applyLoadedImage(loadedImage)
            } catch {
                self.shimmerActivity.stopAnimating()
                self.errorLabel.isHidden = false
                self.retryButton.isHidden = false
            }
        }
    }

    private func applyLoadedImage(_ image: UIImage) {
        shimmerActivity.stopAnimating()
        errorLabel.isHidden = true
        retryButton.isHidden = true

        imageView.alpha = 0
        imageView.image = image

        if image.size.width > 0 && image.size.height > 0 {
            let ratio = image.size.height / image.size.width
            defaultHeightConstraint.isActive = false
            if let oldAspect = aspectRatioConstraint {
                oldAspect.isActive = false
            }
            let newAspect = innerClipContainer.heightAnchor.constraint(equalTo: innerClipContainer.widthAnchor, multiplier: ratio)
            newAspect.priority = .required
            newAspect.isActive = true
            aspectRatioConstraint = newAspect
        }

        self.setNeedsLayout()
        self.layoutIfNeeded()
        self.superview?.setNeedsLayout()
        self.superview?.layoutIfNeeded()

        UIView.animate(withDuration: 0.22) {
            self.imageView.alpha = 1
        }
    }

    @objc private func handleImageTap() {
        guard let img = imageView.image else { return }
        onTapImage?(img)
    }
}

// MARK: - ⬇️ NÚT TẢI NỔI KHỐI RÕ NÉT (GRADIENT XANH - TÍM ĐẬM ĐÀ, CHỮ TRẮNG SẮC NÉT, HIỆU ỨNG NHẤN)
private final class ProminentGradientDownloadButton: UIControl {
    private let shadowWrap = UIView()
    private let gradientContainer = UIView()
    private let gradientLayer = CAGradientLayer()
    private let contentStack = UIStackView()
    private let iconImageView = UIImageView()
    private let spinner = UIActivityIndicatorView(style: .medium)
    private let titleLabel = UILabel()

    override var isHighlighted: Bool {
        didSet {
            animateHighlightState(isHighlighted)
        }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupButton()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupButton()
    }

    private func setupButton() {
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = .clear

        shadowWrap.translatesAutoresizingMaskIntoConstraints = false
        shadowWrap.isUserInteractionEnabled = false
        shadowWrap.backgroundColor = .clear
        shadowWrap.layer.shadowColor = SourcesCSSTheme.blue.cgColor
        shadowWrap.layer.shadowOffset = CGSize(width: 0, height: 6)
        shadowWrap.layer.shadowRadius = 12
        shadowWrap.layer.shadowOpacity = 0.38

        gradientContainer.translatesAutoresizingMaskIntoConstraints = false
        gradientContainer.isUserInteractionEnabled = false
        gradientContainer.backgroundColor = SourcesCSSTheme.blue
        gradientContainer.layer.cornerRadius = 15
        if #available(iOS 13.0, tvOS 13.0, *) {
            gradientContainer.layer.cornerCurve = .continuous
        }
        gradientContainer.clipsToBounds = true
        gradientContainer.layer.borderWidth = 1.4
        gradientContainer.layer.borderColor = UIColor.white.withAlphaComponent(0.45).cgColor

        gradientLayer.colors = [
            SourcesCSSTheme.blue.cgColor,
            SourcesCSSTheme.purple.cgColor
        ]
        gradientLayer.startPoint = CGPoint(x: 0.0, y: 0.0)
        gradientLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
        gradientContainer.layer.insertSublayer(gradientLayer, at: 0)

        contentStack.translatesAutoresizingMaskIntoConstraints = false
        contentStack.isUserInteractionEnabled = false
        contentStack.axis = .horizontal
        contentStack.spacing = 10
        contentStack.alignment = .center

        let iconCfg = UIImage.SymbolConfiguration(pointSize: 18, weight: .heavy)
        iconImageView.image = UIImage(systemName: "icloud.and.arrow.down.fill", withConfiguration: iconCfg)
        iconImageView.tintColor = .white
        iconImageView.contentMode = .scaleAspectFit

        spinner.color = .white
        spinner.hidesWhenStopped = true

        titleLabel.text = GuideParser.isAppUsingVietnamese ? "Nhấn Vào Đây Để Tải Về" : "Tap Here To Download"
        if let roundedDesc = UIFont.systemFont(ofSize: 17, weight: .heavy).fontDescriptor.withDesign(.rounded) {
            titleLabel.font = UIFont(descriptor: roundedDesc, size: 17)
        } else {
            titleLabel.font = UIFont.systemFont(ofSize: 17, weight: .heavy)
        }
        titleLabel.textColor = .white
        titleLabel.textAlignment = .center
        titleLabel.layer.shadowColor = UIColor.black.cgColor
        titleLabel.layer.shadowOffset = CGSize(width: 0, height: 1.5)
        titleLabel.layer.shadowRadius = 2.5
        titleLabel.layer.shadowOpacity = 0.32

        contentStack.addArrangedSubview(iconImageView)
        contentStack.addArrangedSubview(spinner)
        contentStack.addArrangedSubview(titleLabel)

        gradientContainer.addSubview(contentStack)
        shadowWrap.addSubview(gradientContainer)
        addSubview(shadowWrap)

        NSLayoutConstraint.activate([
            shadowWrap.leadingAnchor.constraint(equalTo: leadingAnchor),
            shadowWrap.trailingAnchor.constraint(equalTo: trailingAnchor),
            shadowWrap.topAnchor.constraint(equalTo: topAnchor),
            shadowWrap.bottomAnchor.constraint(equalTo: bottomAnchor),

            gradientContainer.leadingAnchor.constraint(equalTo: shadowWrap.leadingAnchor),
            gradientContainer.trailingAnchor.constraint(equalTo: shadowWrap.trailingAnchor),
            gradientContainer.topAnchor.constraint(equalTo: shadowWrap.topAnchor),
            gradientContainer.bottomAnchor.constraint(equalTo: shadowWrap.bottomAnchor),

            contentStack.centerXAnchor.constraint(equalTo: gradientContainer.centerXAnchor),
            contentStack.centerYAnchor.constraint(equalTo: gradientContainer.centerYAnchor),
            contentStack.leadingAnchor.constraint(greaterThanOrEqualTo: gradientContainer.leadingAnchor, constant: 16),
            contentStack.trailingAnchor.constraint(lessThanOrEqualTo: gradientContainer.trailingAnchor, constant: -16)
        ])
    }

    func setLoadingState(_ isLoading: Bool) {
        let isVI = GuideParser.isAppUsingVietnamese
        if isLoading {
            iconImageView.isHidden = true
            spinner.startAnimating()
            titleLabel.text = isVI ? "Đang Tải Về" : "Downloading..."
            gradientLayer.colors = [
                SourcesCSSTheme.purple.cgColor,
                SourcesCSSTheme.blue.cgColor
            ]
        } else {
            spinner.stopAnimating()
            iconImageView.isHidden = false
            titleLabel.text = isVI ? "Nhấn Vào Đây Để Tải Về" : "Tap Here To Download"
            gradientLayer.colors = [
                SourcesCSSTheme.blue.cgColor,
                SourcesCSSTheme.purple.cgColor
            ]
        }
    }

    private func animateHighlightState(_ highlighted: Bool) {
        UIView.animate(
            withDuration: 0.16,
            delay: 0,
            usingSpringWithDamping: 0.7,
            initialSpringVelocity: 0.6,
            options: [.allowUserInteraction, .beginFromCurrentState]
        ) {
            self.shadowWrap.transform = highlighted ? CGAffineTransform(scaleX: 0.95, y: 0.95) : .identity
            self.gradientContainer.alpha = highlighted ? 0.90 : 1.0
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        gradientLayer.frame = gradientContainer.bounds
        CATransaction.commit()
    }
}

// MARK: - ⬇️ KHUNG TẢI VỀ (HIỆN CỐ ĐỊNH HƯỚNG DẪN TRÊN NÚT + NÚT TẢI NỔI BẬT RÕ NÉT)
private final class GuideDownloadActionCardView: UIView {
    private let downloadURL: URL
    private weak var hostViewController: UIViewController?

    private let cardContainer = UIView()
    private let mainStack = UIStackView()

    // Khung thông báo hiện cố định phía trên nút tải: “Chờ tải xong bạn chọn Lưu Vào Tệp để lưu file”
    private let noticeBannerView = UIView()
    private let noticeIconView = UIImageView()
    private let noticeTextLabel = UILabel()

    // Nút tải nổi bật rõ nét: “Nhấn Vào Đây Để Tải Về” -> khi nhấn đổi thành “Đang Tải Về”
    private let downloadButton = ProminentGradientDownloadButton()

    private var isDownloading = false

    init(url: URL, hostViewController: UIViewController?) {
        self.downloadURL = url
        self.hostViewController = hostViewController
        super.init(frame: .zero)
        setupViews()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupViews() {
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = .clear

        cardContainer.translatesAutoresizingMaskIntoConstraints = false
        SourcesCSSTheme.applyCardStyle(to: cardContainer, cornerRadius: SourcesCSSTheme.cornerRadius)

        mainStack.translatesAutoresizingMaskIntoConstraints = false
        mainStack.axis = .vertical
        mainStack.spacing = 12

        // 1. Dòng chữ cố định phía trên nút tải
        noticeBannerView.translatesAutoresizingMaskIntoConstraints = false
        noticeBannerView.backgroundColor = SourcesCSSTheme.light
        noticeBannerView.layer.cornerRadius = SourcesCSSTheme.innerCornerRadius
        if #available(iOS 13.0, tvOS 13.0, *) {
            noticeBannerView.layer.cornerCurve = .continuous
        }
        noticeBannerView.layer.borderWidth = 1.2
        noticeBannerView.layer.borderColor = SourcesCSSTheme.blue.withAlphaComponent(0.35).cgColor

        noticeIconView.translatesAutoresizingMaskIntoConstraints = false
        let noticeIconCfg = UIImage.SymbolConfiguration(pointSize: 20, weight: .bold)
        noticeIconView.image = UIImage(systemName: "folder.fill.badge.plus", withConfiguration: noticeIconCfg)
        noticeIconView.tintColor = SourcesCSSTheme.blue
        noticeIconView.contentMode = .scaleAspectFit

        noticeTextLabel.translatesAutoresizingMaskIntoConstraints = false
        noticeTextLabel.numberOfLines = 0
        noticeTextLabel.attributedText = makeNoticeAttributedText()

        noticeBannerView.addSubview(noticeIconView)
        noticeBannerView.addSubview(noticeTextLabel)

        // 2. Nút "Nhấn Vào Đây Để Tải Về" ở ngay bên dưới
        downloadButton.addTarget(self, action: #selector(handleDownloadButtonTap), for: .touchUpInside)

        NSLayoutConstraint.activate([
            noticeIconView.leadingAnchor.constraint(equalTo: noticeBannerView.leadingAnchor, constant: 13),
            noticeIconView.centerYAnchor.constraint(equalTo: noticeBannerView.centerYAnchor),
            noticeIconView.widthAnchor.constraint(equalToConstant: 26),
            noticeIconView.heightAnchor.constraint(equalToConstant: 26),

            noticeTextLabel.leadingAnchor.constraint(equalTo: noticeIconView.trailingAnchor, constant: 10),
            noticeTextLabel.trailingAnchor.constraint(equalTo: noticeBannerView.trailingAnchor, constant: -13),
            noticeTextLabel.topAnchor.constraint(equalTo: noticeBannerView.topAnchor, constant: 13),
            noticeTextLabel.bottomAnchor.constraint(equalTo: noticeBannerView.bottomAnchor, constant: -13),

            downloadButton.heightAnchor.constraint(equalToConstant: 54)
        ])

        mainStack.addArrangedSubview(noticeBannerView)
        mainStack.addArrangedSubview(downloadButton)

        cardContainer.addSubview(mainStack)
        addSubview(cardContainer)

        NSLayoutConstraint.activate([
            cardContainer.leadingAnchor.constraint(equalTo: leadingAnchor),
            cardContainer.trailingAnchor.constraint(equalTo: trailingAnchor),
            cardContainer.topAnchor.constraint(equalTo: topAnchor),
            cardContainer.bottomAnchor.constraint(equalTo: bottomAnchor),

            mainStack.leadingAnchor.constraint(equalTo: cardContainer.leadingAnchor, constant: 14),
            mainStack.trailingAnchor.constraint(equalTo: cardContainer.trailingAnchor, constant: -14),
            mainStack.topAnchor.constraint(equalTo: cardContainer.topAnchor, constant: 14),
            mainStack.bottomAnchor.constraint(equalTo: cardContainer.bottomAnchor, constant: -14)
        ])
    }

    private func makeNoticeAttributedText() -> NSAttributedString {
        let isVI = GuideParser.isAppUsingVietnamese
        let mainText = isVI
            ? "Chờ tải xong bạn chọn Lưu Vào Tệp để lưu file"
            : "Wait for download to finish, then select Save to Files"
        let highlightWord = isVI ? "Lưu Vào Tệp" : "Save to Files"

        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 3.5

        let result = NSMutableAttributedString(
            string: mainText,
            attributes: [
                .font: UIFont.systemFont(ofSize: 15.2, weight: .bold),
                .foregroundColor: SourcesCSSTheme.pureBlack,
                .paragraphStyle: paragraph
            ]
        )

        let nsMain = mainText as NSString
        let highlightRange = nsMain.range(of: highlightWord, options: .caseInsensitive)
        if highlightRange.location != NSNotFound {
            result.addAttributes([
                .foregroundColor: SourcesCSSTheme.blue,
                .font: UIFont.systemFont(ofSize: 15.5, weight: .heavy)
            ], range: highlightRange)
        }

        return result
    }

    @objc private func handleDownloadButtonTap() {
        guard !isDownloading else { return }

        #if !os(tvOS)
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.impactOccurred()
        #endif

        // Hiệu ứng nhấn nảy rõ ràng và chuyển chữ thành "Đang Tải Về"
        UIView.animate(withDuration: 0.12, animations: {
            self.downloadButton.transform = CGAffineTransform(scaleX: 0.95, y: 0.95)
        }) { _ in
            UIView.animate(withDuration: 0.28, delay: 0, usingSpringWithDamping: 0.6, initialSpringVelocity: 0.6) {
                self.downloadButton.transform = .identity
            }
        }

        isDownloading = true
        downloadButton.setLoadingState(true)

        let hostLower = (downloadURL.host ?? "").lowercased()
        let isCloudWebPortal = hostLower.contains("icloud.com")
            || hostLower.contains("drive.google.com")
            || hostLower.contains("mega.nz")
            || hostLower.contains("mediafire.com")
            || hostLower.contains("1drv.ms")
            || hostLower.contains("dropbox.com")

        if isCloudWebPortal && !downloadURL.pathExtension.lowercased().isOne(of: ["ipa", "zip", "mobileconfig", "plist", "deb", "tipa"]) {
            Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 450_000_000)
                guard let self = self else { return }
                UIApplication.shared.open(self.downloadURL, options: [:], completionHandler: nil)
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                self.isDownloading = false
                self.downloadButton.setLoadingState(false)
            }
            return
        }

        Task { @MainActor [weak self] in
            guard let self = self else { return }
            defer {
                self.isDownloading = false
                self.downloadButton.setLoadingState(false)
            }

            do {
                var request = URLRequest(url: self.downloadURL)
                request.timeoutInterval = 60
                request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15", forHTTPHeaderField: "User-Agent")

                let (tempLocalURL, response) = try await URLSession.shared.download(for: request)

                if let httpResp = response as? HTTPURLResponse,
                   let mime = httpResp.mimeType?.lowercased(),
                   mime == "text/html",
                   httpResp.value(forHTTPHeaderField: "Content-Disposition") == nil,
                   self.downloadURL.pathExtension.isEmpty {
                    try? FileManager.default.removeItem(at: tempLocalURL)
                    UIApplication.shared.open(self.downloadURL, options: [:], completionHandler: nil)
                    return
                }

                let suggestedName = response.suggestedFilename
                    ?? (self.downloadURL.lastPathComponent.isEmpty ? "Tep_Tai_Ve.bin" : self.downloadURL.lastPathComponent)
                let safeFileName = suggestedName.replacingOccurrences(of: "/", with: "_")
                let destinationURL = FileManager.default.temporaryDirectory.appendingPathComponent(safeFileName)

                if FileManager.default.fileExists(atPath: destinationURL.path) {
                    try? FileManager.default.removeItem(at: destinationURL)
                }
                try FileManager.default.moveItem(at: tempLocalURL, to: destinationURL)

                self.presentSaveToFilesSheet(for: destinationURL)
            } catch {
                UIApplication.shared.open(self.downloadURL, options: [:], completionHandler: nil)
            }
        }
    }

    private func presentSaveToFilesSheet(for fileURL: URL) {
        #if !os(tvOS)
        guard let presenter = hostViewController ?? window?.rootViewController else {
            UIApplication.shared.open(downloadURL, options: [:], completionHandler: nil)
            return
        }

        let activityVC = UIActivityViewController(activityItems: [fileURL], applicationActivities: nil)
        if let popover = activityVC.popoverPresentationController {
            popover.sourceView = downloadButton
            popover.sourceRect = downloadButton.bounds
        }
        presenter.present(activityVC, animated: true)
        #else
        UIApplication.shared.open(downloadURL, options: [:], completionHandler: nil)
        #endif
    }
}

private extension String {
    func isOne(of list: [String]) -> Bool {
        return list.contains(self)
    }
}

// MARK: - 🔍 TRÌNH XEM ẢNH PHÓNG TO TOÀN MÀN HÌNH (GIAO DIỆN BẢN CŨ)
private final class GuideImagePreviewController: UIViewController, UIScrollViewDelegate {
    private let image: UIImage
    private let scrollView = UIScrollView()
    private let imageView = UIImageView()
    private let closeButton = UIButton(type: .system)

    init(image: UIImage) {
        self.image = image
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .overFullScreen
        modalTransitionStyle = .crossDissolve
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor.black.withAlphaComponent(0.92)

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.delegate = self
        scrollView.minimumZoomScale = 1.0
        scrollView.maximumZoomScale = 4.0
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.showsVerticalScrollIndicator = false

        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.image = image
        imageView.contentMode = .scaleAspectFit

        closeButton.translatesAutoresizingMaskIntoConstraints = false
        let config = UIImage.SymbolConfiguration(pointSize: 16, weight: .bold)
        closeButton.setImage(UIImage(systemName: "xmark", withConfiguration: config), for: .normal)
        closeButton.tintColor = .white
        closeButton.backgroundColor = UIColor.white.withAlphaComponent(0.22)
        closeButton.layer.cornerRadius = 18
        closeButton.layer.borderWidth = 1.0
        closeButton.layer.borderColor = UIColor.white.withAlphaComponent(0.3).cgColor
        closeButton.addTarget(self, action: #selector(dismissSelf), for: .touchUpInside)

        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(handleDoubleTap(_:)))
        doubleTap.numberOfTapsRequired = 2
        scrollView.addGestureRecognizer(doubleTap)

        scrollView.addSubview(imageView)
        view.addSubview(scrollView)
        view.addSubview(closeButton)

        NSLayoutConstraint.activate([
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            imageView.widthAnchor.constraint(equalTo: scrollView.widthAnchor),
            imageView.heightAnchor.constraint(equalTo: scrollView.heightAnchor),
            imageView.centerXAnchor.constraint(equalTo: scrollView.centerXAnchor),
            imageView.centerYAnchor.constraint(equalTo: scrollView.centerYAnchor),

            closeButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            closeButton.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16),
            closeButton.widthAnchor.constraint(equalToConstant: 36),
            closeButton.heightAnchor.constraint(equalToConstant: 36)
        ])
    }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? {
        return imageView
    }

    @objc private func handleDoubleTap(_ recognizer: UITapGestureRecognizer) {
        if scrollView.zoomScale > 1.0 {
            scrollView.setZoomScale(1.0, animated: true)
        } else {
            scrollView.setZoomScale(2.5, animated: true)
        }
    }

    @objc private func dismissSelf() {
        dismiss(animated: true)
    }
}

// MARK: - 📖 TRANG CHI TIẾT BÀI HƯỚNG DẪN (GIAO DIỆN BẢN CŨ + VIDEO TỪ TAB TỔNG QUAN + TẢI VỀ MỚI)
private final class GuideArticleDetailViewController: UIViewController {
    private let article: GuideArticle
    private let scrollView = UIScrollView()
    private let contentStackView = UIStackView()
    private let heroCard = UIView()
    private let heroClipView = UIView()
    private let heroGradient = CAGradientLayer()
    private var floatingBackButton: UIButton!

    #if !os(tvOS)
    override var preferredStatusBarStyle: UIStatusBarStyle {
        return .darkContent
    }
    #endif

    init(article: GuideArticle) {
        self.article = article
        super.init(nibName: nil, bundle: nil)
        #if !os(tvOS)
        self.hidesBottomBarWhenPushed = false
        #endif
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        _ = OverviewWebKitWarmupPool.shared
        let videoIDs = article.blocks.compactMap { block -> String? in
            if case .youtube(let id) = block.type { return id }
            return nil
        }
        if !videoIDs.isEmpty {
            OverviewVideoPosterCacheManager.shared.prefetchThumbnails(for: videoIDs)
        }

        overrideUserInterfaceStyle = .light
        title = nil
        navigationItem.title = nil
        navigationController?.setNavigationBarHidden(true, animated: false)

        setupBackground()
        setupScrollView()
        setupHeroHeader()
        setupSectionHeader()
        buildArticleContent()
        setupFloatingBackButton()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: animated)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        heroGradient.frame = heroClipView.bounds
        CATransaction.commit()
    }

    private func setupBackground() {
        let bgView = SourcesGradientBackgroundView(frame: view.bounds)
        bgView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(bgView)
        NSLayoutConstraint.activate([
            bgView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bgView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bgView.topAnchor.constraint(equalTo: view.topAnchor),
            bgView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    private func setupScrollView() {
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.backgroundColor = .clear
        scrollView.showsVerticalScrollIndicator = true
        scrollView.alwaysBounceVertical = true
        scrollView.contentInset = UIEdgeInsets(top: 46, left: 0, bottom: 50, right: 0)

        contentStackView.translatesAutoresizingMaskIntoConstraints = false
        contentStackView.axis = .vertical
        contentStackView.spacing = 16
        contentStackView.isLayoutMarginsRelativeArrangement = true
        contentStackView.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 6, leading: 16, bottom: 24, trailing: 16)

        scrollView.addSubview(contentStackView)
        view.addSubview(scrollView)

        NSLayoutConstraint.activate([
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            contentStackView.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            contentStackView.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            contentStackView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            contentStackView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            contentStackView.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor)
        ])
    }

    // Hero Banner của bài viết đồng bộ với bản cũ
    private func setupHeroHeader() {
        let isVI = GuideParser.isAppUsingVietnamese

        heroCard.translatesAutoresizingMaskIntoConstraints = false
        heroCard.layer.cornerRadius = SourcesCSSTheme.cornerRadius
        if #available(iOS 13.0, tvOS 13.0, *) {
            heroCard.layer.cornerCurve = .continuous
        }
        heroCard.layer.masksToBounds = false
        heroCard.layer.shadowColor = SourcesCSSTheme.blue.cgColor
        heroCard.layer.shadowOffset = CGSize(width: 0, height: 7)
        heroCard.layer.shadowRadius = 14
        heroCard.layer.shadowOpacity = 0.26

        heroClipView.translatesAutoresizingMaskIntoConstraints = false
        heroClipView.layer.cornerRadius = SourcesCSSTheme.cornerRadius
        if #available(iOS 13.0, tvOS 13.0, *) {
            heroClipView.layer.cornerCurve = .continuous
        }
        heroClipView.clipsToBounds = true
        heroClipView.layer.borderWidth = 1.2
        heroClipView.layer.borderColor = UIColor.white.withAlphaComponent(0.32).cgColor

        heroGradient.colors = [SourcesCSSTheme.heroStart, SourcesCSSTheme.heroEnd]
        heroGradient.startPoint = CGPoint(x: 0, y: 0)
        heroGradient.endPoint = CGPoint(x: 1, y: 1)
        heroClipView.layer.insertSublayer(heroGradient, at: 0)

        let decorCircle = UIView()
        decorCircle.translatesAutoresizingMaskIntoConstraints = false
        decorCircle.backgroundColor = UIColor.white.withAlphaComponent(0.12)
        decorCircle.layer.cornerRadius = 60
        decorCircle.isUserInteractionEnabled = false
        heroClipView.addSubview(decorCircle)

        let badgePill = UILabel()
        badgePill.translatesAutoresizingMaskIntoConstraints = false
        badgePill.text = isVI ? "  ✦ CHỦ ĐỀ #\(article.orderNumber)  " : "  ✦ TOPIC #\(article.orderNumber)  "
        badgePill.font = UIFont.systemFont(ofSize: 11.5, weight: .heavy)
        badgePill.textColor = SourcesCSSTheme.blue
        badgePill.backgroundColor = SourcesCSSTheme.white
        badgePill.layer.cornerRadius = 10
        badgePill.layer.masksToBounds = true

        let titleLabel = UILabel()
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = article.title
        if let roundedDesc = UIFont.systemFont(ofSize: 21, weight: .heavy).fontDescriptor.withDesign(.rounded) {
            titleLabel.font = UIFont(descriptor: roundedDesc, size: 21)
        } else {
            titleLabel.font = UIFont.systemFont(ofSize: 21, weight: .heavy)
        }
        titleLabel.textColor = SourcesCSSTheme.white
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 0
        titleLabel.layer.shadowColor = UIColor.black.cgColor
        titleLabel.layer.shadowOffset = CGSize(width: 0, height: 2)
        titleLabel.layer.shadowRadius = 4
        titleLabel.layer.shadowOpacity = 0.28

        let subLabel = UILabel()
        subLabel.translatesAutoresizingMaskIntoConstraints = false
        subLabel.text = isVI
            ? "Mọi cách khắc phục không đảm bảo thành công 100%, bạn cần kiên nhẫn và thực hiện lại nhiều lần."
            : "Every troubleshooting method is not guaranteed 100%, please be patient and try multiple times if needed."
        subLabel.font = UIFont.systemFont(ofSize: 13, weight: .semibold)
        subLabel.textColor = SourcesCSSTheme.white.withAlphaComponent(0.95)
        subLabel.textAlignment = .center
        subLabel.numberOfLines = 0

        heroClipView.addSubview(badgePill)
        heroClipView.addSubview(titleLabel)
        heroClipView.addSubview(subLabel)
        heroCard.addSubview(heroClipView)

        NSLayoutConstraint.activate([
            heroClipView.leadingAnchor.constraint(equalTo: heroCard.leadingAnchor),
            heroClipView.trailingAnchor.constraint(equalTo: heroCard.trailingAnchor),
            heroClipView.topAnchor.constraint(equalTo: heroCard.topAnchor),
            heroClipView.bottomAnchor.constraint(equalTo: heroCard.bottomAnchor),

            decorCircle.widthAnchor.constraint(equalToConstant: 120),
            decorCircle.heightAnchor.constraint(equalToConstant: 120),
            decorCircle.trailingAnchor.constraint(equalTo: heroClipView.trailingAnchor, constant: 35),
            decorCircle.topAnchor.constraint(equalTo: heroClipView.topAnchor, constant: -45),

            badgePill.centerXAnchor.constraint(equalTo: heroClipView.centerXAnchor),
            badgePill.topAnchor.constraint(equalTo: heroClipView.topAnchor, constant: 15),
            badgePill.heightAnchor.constraint(equalToConstant: 22),

            titleLabel.topAnchor.constraint(equalTo: badgePill.bottomAnchor, constant: 8),
            titleLabel.leadingAnchor.constraint(equalTo: heroClipView.leadingAnchor, constant: 16),
            titleLabel.trailingAnchor.constraint(equalTo: heroClipView.trailingAnchor, constant: -16),

            subLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 6),
            subLabel.leadingAnchor.constraint(equalTo: heroClipView.leadingAnchor, constant: 16),
            subLabel.trailingAnchor.constraint(equalTo: heroClipView.trailingAnchor, constant: -16),
            subLabel.bottomAnchor.constraint(equalTo: heroClipView.bottomAnchor, constant: -16)
        ])

        contentStackView.addArrangedSubview(heroCard)
    }

    private func setupSectionHeader() {
        let isVI = GuideParser.isAppUsingVietnamese

        let headerContainer = UIView()
        headerContainer.translatesAutoresizingMaskIntoConstraints = false

        let iconBox = UIView()
        iconBox.translatesAutoresizingMaskIntoConstraints = false
        iconBox.backgroundColor = SourcesCSSTheme.blue.withAlphaComponent(0.14)
        iconBox.layer.cornerRadius = 7
        if #available(iOS 13.0, tvOS 13.0, *) {
            iconBox.layer.cornerCurve = .continuous
        }

        let iconView = UIImageView()
        iconView.translatesAutoresizingMaskIntoConstraints = false
        let iconConfig = UIImage.SymbolConfiguration(pointSize: 12.5, weight: .heavy)
        iconView.image = UIImage(systemName: "wrench.and.screwdriver.fill", withConfiguration: iconConfig)
        iconView.tintColor = SourcesCSSTheme.blue
        iconBox.addSubview(iconView)

        let primaryLabel = UILabel()
        primaryLabel.translatesAutoresizingMaskIntoConstraints = false
        primaryLabel.text = isVI ? "HƯỚNG DẪN & KHẮC PHỤC SỰ CỐ" : "GUIDE & TROUBLESHOOTING"
        primaryLabel.textColor = SourcesCSSTheme.blue
        if let roundedDesc = UIFont.systemFont(ofSize: 15, weight: .heavy).fontDescriptor.withDesign(.rounded) {
            primaryLabel.font = UIFont(descriptor: roundedDesc, size: 15)
        } else {
            primaryLabel.font = UIFont.systemFont(ofSize: 15, weight: .heavy)
        }

        let underline = SourcesAccentUnderlineView()
        underline.translatesAutoresizingMaskIntoConstraints = false

        headerContainer.addSubview(iconBox)
        headerContainer.addSubview(primaryLabel)
        headerContainer.addSubview(underline)

        NSLayoutConstraint.activate([
            iconBox.leadingAnchor.constraint(equalTo: headerContainer.leadingAnchor, constant: 4),
            iconBox.topAnchor.constraint(equalTo: headerContainer.topAnchor, constant: 4),
            iconBox.widthAnchor.constraint(equalToConstant: 24),
            iconBox.heightAnchor.constraint(equalToConstant: 24),

            iconView.centerXAnchor.constraint(equalTo: iconBox.centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: iconBox.centerYAnchor),

            primaryLabel.leadingAnchor.constraint(equalTo: iconBox.trailingAnchor, constant: 8),
            primaryLabel.centerYAnchor.constraint(equalTo: iconBox.centerYAnchor),

            underline.leadingAnchor.constraint(equalTo: iconBox.leadingAnchor),
            underline.topAnchor.constraint(equalTo: iconBox.bottomAnchor, constant: 5),
            underline.widthAnchor.constraint(equalToConstant: 38),
            underline.heightAnchor.constraint(equalToConstant: 3.5),
            underline.bottomAnchor.constraint(equalTo: headerContainer.bottomAnchor, constant: -2)
        ])

        contentStackView.addArrangedSubview(headerContainer)
    }

    private func buildArticleContent() {
        if article.blocks.isEmpty {
            let emptyText = GuideParser.isAppUsingVietnamese
                ? "Nội dung hướng dẫn đang được cập nhật."
                : "Guide content is currently being updated."
            let emptyCard = makeTextCardView(for: emptyText)
            contentStackView.addArrangedSubview(emptyCard)
            return
        }

        for block in article.blocks {
            switch block.type {
            case .text(let textContent):
                let card = makeTextCardView(for: textContent)
                contentStackView.addArrangedSubview(card)

            case .image(let imageURL):
                let imageViewCard = GuideStyledImageView(url: imageURL)
                imageViewCard.onTapImage = { [weak self] tappedImage in
                    let previewVC = GuideImagePreviewController(image: tappedImage)
                    self?.present(previewVC, animated: true)
                }
                contentStackView.addArrangedSubview(imageViewCard)

            case .youtube(let videoID):
                // Sử dụng hoàn toàn khối Video của tab Tổng quan (NewsViewController)
                let overviewVideoView = OverviewHostedVideoSectionView(videoID: videoID, parentViewController: self)
                contentStackView.addArrangedSubview(overviewVideoView)

            case .download(let downloadURL):
                let downloadCard = GuideDownloadActionCardView(url: downloadURL, hostViewController: self)
                contentStackView.addArrangedSubview(downloadCard)
            }
        }
    }

    /// Tạo khối Card trắng chứa các dòng hướng dẫn, thay toàn bộ số đầu dòng bằng dấu chấm đầu dòng
    private func makeTextCardView(for rawText: String) -> UIView {
        let card = UIView()
        card.translatesAutoresizingMaskIntoConstraints = false
        SourcesCSSTheme.applyCardStyle(to: card, cornerRadius: SourcesCSSTheme.cornerRadius)

        let innerStack = UIStackView()
        innerStack.translatesAutoresizingMaskIntoConstraints = false
        innerStack.axis = .vertical
        innerStack.spacing = 10

        let rawLines = rawText.components(separatedBy: .newlines)
        var bulletItems: [String] = []

        for line in rawLines {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }

            let cleanedText = GuideParser.stripLeadingNumberOrBullet(from: trimmed)
            if !cleanedText.isEmpty {
                bulletItems.append(cleanedText)
            }
        }

        for itemText in bulletItems {
            let bulletRow = makeBulletRow(stepText: itemText)
            innerStack.addArrangedSubview(bulletRow)
        }

        card.addSubview(innerStack)
        NSLayoutConstraint.activate([
            innerStack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            innerStack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            innerStack.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
            innerStack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14)
        ])

        return card
    }

    private func makeBulletRow(stepText: String) -> UIView {
        let row = UIView()
        row.translatesAutoresizingMaskIntoConstraints = false
        row.backgroundColor = SourcesCSSTheme.light
        row.layer.cornerRadius = SourcesCSSTheme.innerCornerRadius
        if #available(iOS 13.0, tvOS 13.0, *) {
            row.layer.cornerCurve = .continuous
        }
        row.layer.borderWidth = 1.0
        row.layer.borderColor = SourcesCSSTheme.innerBorder.cgColor

        // Dấu chấm đầu dòng màu xanh chuẩn bản cũ
        let bulletDot = UILabel()
        bulletDot.translatesAutoresizingMaskIntoConstraints = false
        bulletDot.text = "•"
        bulletDot.font = UIFont.systemFont(ofSize: 22, weight: .black)
        bulletDot.textColor = SourcesCSSTheme.blue
        bulletDot.textAlignment = .center

        let bodyLabel = UILabel()
        bodyLabel.translatesAutoresizingMaskIntoConstraints = false
        bodyLabel.numberOfLines = 0
        bodyLabel.attributedText = styleHighlightedInstructionText(stepText)

        row.addSubview(bulletDot)
        row.addSubview(bodyLabel)

        NSLayoutConstraint.activate([
            bulletDot.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 10),
            bulletDot.topAnchor.constraint(equalTo: row.topAnchor, constant: 9),
            bulletDot.widthAnchor.constraint(equalToConstant: 18),

            bodyLabel.leadingAnchor.constraint(equalTo: bulletDot.trailingAnchor, constant: 6),
            bodyLabel.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -12),
            bodyLabel.topAnchor.constraint(equalTo: row.topAnchor, constant: 12),
            bodyLabel.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -12)
        ])

        return row
    }

    /// Tự động làm nổi bật mũi tên `→` màu xanh chuẩn bản cũ và giữ chữ đen tuyền `#000000` sắc nét
    private func styleHighlightedInstructionText(_ text: String) -> NSAttributedString {
        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.lineSpacing = 4

        let attr = NSMutableAttributedString(
            string: text,
            attributes: [
                .font: UIFont.systemFont(ofSize: 15.2, weight: .medium),
                .foregroundColor: SourcesCSSTheme.pureBlack,
                .paragraphStyle: paragraphStyle
            ]
        )

        let nsString = text as NSString
        var searchRange = NSRange(location: 0, length: nsString.length)
        while searchRange.location < nsString.length {
            let found = nsString.range(of: "→", options: [], range: searchRange)
            if found.location != NSNotFound {
                attr.addAttributes([
                    .foregroundColor: SourcesCSSTheme.blue,
                    .font: UIFont.systemFont(ofSize: 16, weight: .heavy)
                ], range: found)
                searchRange.location = found.location + found.length
                searchRange.length = nsString.length - searchRange.location
            } else {
                break
            }
        }

        return attr
    }

    // Nút Quay lại cố định góc trên bên trái chuẩn bản cũ
    private func setupFloatingBackButton() {
        let isVI = GuideParser.isAppUsingVietnamese
        let btn = UIButton(type: .system)
        btn.translatesAutoresizingMaskIntoConstraints = false

        let config = UIImage.SymbolConfiguration(pointSize: 14, weight: .bold)
        btn.setImage(UIImage(systemName: "chevron.left", withConfiguration: config), for: .normal)
        btn.setTitle(isVI ? "  Quay lại  " : "  Back  ", for: .normal)
        btn.titleLabel?.font = UIFont.systemFont(ofSize: 14, weight: .bold)
        btn.tintColor = SourcesCSSTheme.blue
        btn.setTitleColor(SourcesCSSTheme.blue, for: .normal)
        btn.backgroundColor = SourcesCSSTheme.white.withAlphaComponent(0.95)

        btn.layer.cornerRadius = 17
        btn.layer.borderWidth = 1.0
        btn.layer.borderColor = SourcesCSSTheme.border.cgColor
        btn.layer.shadowColor = UIColor.black.cgColor
        btn.layer.shadowOffset = CGSize(width: 0, height: 2)
        btn.layer.shadowRadius = 6
        btn.layer.shadowOpacity = 0.14

        btn.addTarget(self, action: #selector(handleBackButtonTap), for: .touchUpInside)
        view.addSubview(btn)

        NSLayoutConstraint.activate([
            btn.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 16),
            btn.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 6),
            btn.heightAnchor.constraint(equalToConstant: 34),
            btn.widthAnchor.constraint(greaterThanOrEqualToConstant: isVI ? 102 : 84)
        ])

        self.floatingBackButton = btn
    }

    @objc private func handleBackButtonTap() {
        if let nav = navigationController, nav.viewControllers.count > 1 {
            nav.popViewController(animated: true)
        } else {
            dismiss(animated: true)
        }
    }
}

// MARK: - 🚀 CONTROLLER CHÍNH: SOURCESVIEWCONTROLLER (GIAO DIỆN BẢN CŨ + CHỨC NĂNG ĐA NGÔN NGỮ BẢN MỚI)
final class SourcesViewController: UICollectionViewController {
    // Giữ nguyên biến này để tương thích 100% với AppDelegate / SceneDelegate khi build IPA
    var deepLinkSourceURL: URL? {
        didSet {
            self.handleAddSourceDeepLink()
        }
    }

    private var articles: [GuideArticle] = []
    private var isLoadingGuides = false
    private var fetchTask: Task<Void, Never>?
    private var lastLoadedGuideURL: String?

    private let guidesTableView = UITableView(frame: .zero, style: .plain)
    private let heroHeaderView = GuidesHeroHeaderView(frame: CGRect(x: 0, y: 0, width: 375, height: 158))
    private weak var footerInfoLabel: UILabel?
    #if !os(tvOS)
    private let refreshControl = UIRefreshControl()
    #endif

    // Khung trạng thái Đang tải / Lỗi mạng
    private let stateCardView = UIView()
    private let stateActivityIndicator = UIActivityIndicatorView(style: .large)
    private let stateTitleLabel = UILabel()
    private let stateSubtitleLabel = UILabel()
    private let stateRetryButton = UIButton(type: .system)

    #if !os(tvOS)
    override var preferredStatusBarStyle: UIStatusBarStyle {
        return .darkContent
    }
    #endif

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        _ = LocalizationManager.shared
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAppLanguageChanged(_:)),
            name: LocalizationManager.languageDidChangeNotification,
            object: nil
        )
    }

    override init(collectionViewLayout layout: UICollectionViewLayout) {
        super.init(collectionViewLayout: layout)
        _ = LocalizationManager.shared
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAppLanguageChanged(_:)),
            name: LocalizationManager.languageDidChangeNotification,
            object: nil
        )
    }

    deinit {
        fetchTask?.cancel()
        NotificationCenter.default.removeObserver(self)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        _ = OverviewWebKitWarmupPool.shared

        // Khoá giao diện Sáng (Light Mode) để chữ đen tuyền luôn hiển thị rõ nét nhất trên nền thẻ trắng
        overrideUserInterfaceStyle = .light

        // 1. Ẩn hoàn toàn Navigation Bar trắng trên cùng giống hệt SettingsViewController & NewsViewController
        self.title = nil
        self.navigationItem.title = nil
        self.navigationItem.rightBarButtonItem = nil
        self.navigationItem.leftBarButtonItem = nil
        self.navigationController?.setNavigationBarHidden(true, animated: false)
        #if !os(tvOS)
        self.navigationItem.largeTitleDisplayMode = .never
        self.navigationController?.interactivePopGestureRecognizer?.delegate = self
        self.navigationController?.interactivePopGestureRecognizer?.isEnabled = true
        #endif

        // 2. Thiết lập giao diện Bảng Hướng Dẫn chuẩn CSS Theme bản cũ
        setupGuidesTableViewInterface()
        setupStateOverlayCard()
        setupTableFooterInfo()
        refreshLocalizedStaticTexts()

        // 3. Hiển thị tức thì từ Cache theo đúng ngôn ngữ đang chọn và kiểm tra ngầm từ GitHub
        fetchGuidesFromGitHub(showLoadingCard: true)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        self.navigationController?.setNavigationBarHidden(true, animated: animated)

        // Tự động nạp lại đúng tệp hướng dẫn nếu ngôn ngữ app vừa thay đổi khi đang ở tab khác
        if lastLoadedGuideURL != GuideParser.githubGuideURL {
            reloadGuidesForCurrentLanguage()
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if let header = guidesTableView.tableHeaderView {
            let targetHeight: CGFloat = 158
            if header.frame.height != targetHeight || header.frame.width != guidesTableView.bounds.width {
                header.frame = CGRect(x: 0, y: 0, width: guidesTableView.bounds.width, height: targetHeight)
                guidesTableView.tableHeaderView = header
            }
        }
    }

    // Giữ nguyên các @IBSegueAction và @IBAction để Storyboard kết nối hoàn hảo không lỗi
    @IBSegueAction
    func makeSourceDetailViewController(_ coder: NSCoder, sender: Any?) -> UIViewController? {
        guard let source = sender as? Source else { return nil }
        return SourceDetailViewController(source: source, coder: coder)
    }

    @IBAction
    func unwindFromAddSource(_ segue: UIStoryboardSegue) {
    }
}

// MARK: - 🎨 THIẾT LẬP GIAO DIỆN BẢN CŨ & TẢI DỮ LIỆU GITHUB THEO NGÔN NGỮ
private extension SourcesViewController {
    @objc func handleAppLanguageChanged(_ notification: Notification) {
        guard isViewLoaded else { return }
        reloadGuidesForCurrentLanguage()
    }

    func reloadGuidesForCurrentLanguage() {
        fetchTask?.cancel()
        isLoadingGuides = false
        articles.removeAll()
        heroHeaderView.refreshLocalization()
        refreshLocalizedStaticTexts()
        guidesTableView.reloadData()

        // Nếu đang đứng trong trang chi tiết của ngôn ngữ cũ thì pop ra danh sách mới tương ứng
        if let nav = navigationController, nav.viewControllers.count > 1, nav.viewControllers.first === self {
            nav.popToRootViewController(animated: false)
        }

        fetchGuidesFromGitHub(showLoadingCard: true)
    }

    func refreshLocalizedStaticTexts() {
        let isVI = GuideParser.isAppUsingVietnamese
        heroHeaderView.refreshLocalization()

        footerInfoLabel?.text = isVI
            ? "Dữ liệu hướng dẫn được đồng bộ trực tiếp từ hệ thống máy chủ\nKéo xuống để cập nhật các hướng dẫn mới nhất"
            : "Guide data is synced directly from the server\nPull down to update the latest guides"

        stateRetryButton.setTitle(isVI ? "  Tải Lại Hướng Dẫn  " : "  Reload Guides  ", for: .normal)
    }

    func prefetchAllArticleVideoThumbnails(_ articlesList: [GuideArticle]) {
        let allVideoIDs = articlesList.flatMap { article in
            article.blocks.compactMap { block -> String? in
                if case .youtube(let id) = block.type { return id }
                return nil
            }
        }
        if !allVideoIDs.isEmpty {
            OverviewVideoPosterCacheManager.shared.prefetchThumbnails(for: allVideoIDs)
        }
    }

    func setupGuidesTableViewInterface() {
        collectionView.dataSource = nil
        collectionView.prefetchDataSource = nil
        collectionView.backgroundColor = .clear

        let gradientBg = SourcesGradientBackgroundView(frame: UIScreen.main.bounds)
        gradientBg.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        guidesTableView.backgroundView = gradientBg
        guidesTableView.backgroundColor = .clear
        guidesTableView.separatorStyle = .none
        guidesTableView.showsVerticalScrollIndicator = true
        guidesTableView.contentInset = UIEdgeInsets(top: 0, left: 0, bottom: 50, right: 0)
        if #available(iOS 15.0, tvOS 15.0, *) {
            guidesTableView.sectionHeaderTopPadding = 0
        }

        guidesTableView.translatesAutoresizingMaskIntoConstraints = false
        guidesTableView.delegate = self
        guidesTableView.dataSource = self
        guidesTableView.rowHeight = UITableView.automaticDimension
        guidesTableView.estimatedRowHeight = 112
        guidesTableView.register(GuideTopicRowCell.self, forCellReuseIdentifier: GuideTopicRowCell.reuseIdentifier)

        guidesTableView.tableHeaderView = heroHeaderView

        #if !os(tvOS)
        refreshControl.tintColor = SourcesCSSTheme.blue
        refreshControl.addTarget(self, action: #selector(handlePullToRefresh), for: .valueChanged)
        guidesTableView.refreshControl = refreshControl
        #endif

        view.addSubview(guidesTableView)
        NSLayoutConstraint.activate([
            guidesTableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            guidesTableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            guidesTableView.topAnchor.constraint(equalTo: view.topAnchor),
            guidesTableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    func setupTableFooterInfo() {
        let footer = UIView(frame: CGRect(x: 0, y: 0, width: view.bounds.width, height: 58))
        footer.backgroundColor = .clear

        let infoLabel = UILabel()
        infoLabel.translatesAutoresizingMaskIntoConstraints = false
        infoLabel.font = UIFont.systemFont(ofSize: 12.5, weight: .semibold)
        infoLabel.textColor = SourcesCSSTheme.pureBlack
        infoLabel.numberOfLines = 2
        infoLabel.textAlignment = .center
        self.footerInfoLabel = infoLabel

        footer.addSubview(infoLabel)
        NSLayoutConstraint.activate([
            infoLabel.centerXAnchor.constraint(equalTo: footer.centerXAnchor),
            infoLabel.centerYAnchor.constraint(equalTo: footer.centerYAnchor),
            infoLabel.leadingAnchor.constraint(equalTo: footer.leadingAnchor, constant: 16),
            infoLabel.trailingAnchor.constraint(equalTo: footer.trailingAnchor, constant: -16)
        ])

        guidesTableView.tableFooterView = footer
    }

    func setupStateOverlayCard() {
        stateCardView.translatesAutoresizingMaskIntoConstraints = false
        SourcesCSSTheme.applyCardStyle(to: stateCardView, cornerRadius: SourcesCSSTheme.cornerRadius)

        stateActivityIndicator.translatesAutoresizingMaskIntoConstraints = false
        stateActivityIndicator.color = SourcesCSSTheme.blue
        stateActivityIndicator.hidesWhenStopped = true

        stateTitleLabel.translatesAutoresizingMaskIntoConstraints = false
        stateTitleLabel.font = UIFont.systemFont(ofSize: 17, weight: .bold)
        stateTitleLabel.textColor = SourcesCSSTheme.blue
        stateTitleLabel.textAlignment = .center
        stateTitleLabel.numberOfLines = 0

        stateSubtitleLabel.translatesAutoresizingMaskIntoConstraints = false
        stateSubtitleLabel.font = UIFont.systemFont(ofSize: 13.5, weight: .medium)
        stateSubtitleLabel.textColor = SourcesCSSTheme.pureBlack
        stateSubtitleLabel.textAlignment = .center
        stateSubtitleLabel.numberOfLines = 0

        stateRetryButton.translatesAutoresizingMaskIntoConstraints = false
        stateRetryButton.setTitleColor(SourcesCSSTheme.white, for: .normal)
        stateRetryButton.titleLabel?.font = UIFont.systemFont(ofSize: 14, weight: .bold)
        stateRetryButton.backgroundColor = SourcesCSSTheme.blue
        stateRetryButton.layer.cornerRadius = 18
        stateRetryButton.layer.shadowColor = SourcesCSSTheme.blue.cgColor
        stateRetryButton.layer.shadowOffset = CGSize(width: 0, height: 3)
        stateRetryButton.layer.shadowRadius = 6
        stateRetryButton.layer.shadowOpacity = 0.25
        stateRetryButton.addTarget(self, action: #selector(handleRetryButtonTap), for: .touchUpInside)

        stateCardView.addSubview(stateActivityIndicator)
        stateCardView.addSubview(stateTitleLabel)
        stateCardView.addSubview(stateSubtitleLabel)
        stateCardView.addSubview(stateRetryButton)
        view.addSubview(stateCardView)

        NSLayoutConstraint.activate([
            stateCardView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            stateCardView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
            stateCardView.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: 40),

            stateActivityIndicator.topAnchor.constraint(equalTo: stateCardView.topAnchor, constant: 24),
            stateActivityIndicator.centerXAnchor.constraint(equalTo: stateCardView.centerXAnchor),

            stateTitleLabel.topAnchor.constraint(equalTo: stateActivityIndicator.bottomAnchor, constant: 14),
            stateTitleLabel.leadingAnchor.constraint(equalTo: stateCardView.leadingAnchor, constant: 18),
            stateTitleLabel.trailingAnchor.constraint(equalTo: stateCardView.trailingAnchor, constant: -18),

            stateSubtitleLabel.topAnchor.constraint(equalTo: stateTitleLabel.bottomAnchor, constant: 6),
            stateSubtitleLabel.leadingAnchor.constraint(equalTo: stateCardView.leadingAnchor, constant: 18),
            stateSubtitleLabel.trailingAnchor.constraint(equalTo: stateCardView.trailingAnchor, constant: -18),

            stateRetryButton.topAnchor.constraint(equalTo: stateSubtitleLabel.bottomAnchor, constant: 16),
            stateRetryButton.centerXAnchor.constraint(equalTo: stateCardView.centerXAnchor),
            stateRetryButton.heightAnchor.constraint(equalToConstant: 36),
            stateRetryButton.bottomAnchor.constraint(equalTo: stateCardView.bottomAnchor, constant: -22)
        ])
    }

    @objc func handlePullToRefresh() {
        fetchGuidesFromGitHub(showLoadingCard: false)
    }

    @objc func handleRetryButtonTap() {
        fetchGuidesFromGitHub(showLoadingCard: true)
    }

    func fetchGuidesFromGitHub(showLoadingCard: Bool) {
        guard !isLoadingGuides else { return }

        let isVI = GuideParser.isAppUsingVietnamese
        let targetGuideURLString = GuideParser.githubGuideURL
        let cacheKey = GuideParser.cacheKeyForCurrentLanguage
        self.lastLoadedGuideURL = targetGuideURLString

        // Hỗ trợ đọc lại cache cũ cho bản Tiếng Việt nếu máy đã từng lưu trước đó
        let cachedString = UserDefaults.standard.string(forKey: cacheKey)
            ?? (isVI ? UserDefaults.standard.string(forKey: "CachedGitHubGuidesText") : nil)

        // 1. ⚡ HIỂN THỊ NGAY LẬP TỨC TỪ BỘ NHỚ MÁY (NẾU CÓ)
        if articles.isEmpty, let cachedText = cachedString {
            let cachedArticles = GuideParser.parse(cachedText)
            if !cachedArticles.isEmpty {
                self.articles = cachedArticles
                self.heroHeaderView.updateCount(cachedArticles.count)
                self.guidesTableView.reloadData()
                self.stateCardView.isHidden = true
                self.prefetchAllArticleVideoThumbnails(cachedArticles)
            }
        }

        if showLoadingCard && articles.isEmpty {
            stateCardView.isHidden = false
            stateActivityIndicator.startAnimating()
            stateTitleLabel.text = isVI
                ? "Đang tải danh sách hướng dẫn..."
                : "Loading guides list..."
            stateSubtitleLabel.text = isVI
                ? "Vui lòng chờ trong giây lát khi hệ thống đồng bộ nội dung mới nhất."
                : "Please wait a moment while syncing the latest guide content."
            stateRetryButton.isHidden = true
        }

        isLoadingGuides = true
        fetchTask?.cancel()
        fetchTask = Task { @MainActor [weak self] in
            guard let self = self else { return }
            defer {
                self.isLoadingGuides = false
                #if !os(tvOS)
                self.refreshControl.endRefreshing()
                #endif
            }

            guard let rawURL = GuideParser.convertToRawGitHubURL(targetGuideURLString) else {
                if self.articles.isEmpty {
                    let msg = isVI
                        ? "Đường dẫn cấu hình hướng dẫn không hợp lệ."
                        : "Invalid guide configuration URL."
                    self.showErrorState(message: msg)
                }
                return
            }

            do {
                var request = URLRequest(url: rawURL)
                request.cachePolicy = showLoadingCard ? .useProtocolCachePolicy : .reloadIgnoringLocalCacheData
                request.timeoutInterval = 20

                let (data, response) = try await URLSession.shared.data(for: request)
                guard !Task.isCancelled else { return }

                if let httpResponse = response as? HTTPURLResponse, !(200...299).contains(httpResponse.statusCode) {
                    throw URLError(.badServerResponse)
                }

                let rawText = String(decoding: data, as: UTF8.self)

                if rawText == UserDefaults.standard.string(forKey: cacheKey) && !self.articles.isEmpty {
                    self.stateCardView.isHidden = true
                    self.stateActivityIndicator.stopAnimating()
                    return
                }

                let parsedArticles = GuideParser.parse(rawText)
                if !parsedArticles.isEmpty {
                    UserDefaults.standard.set(rawText, forKey: cacheKey)
                    if isVI {
                        UserDefaults.standard.set(rawText, forKey: "CachedGitHubGuidesText")
                    }
                    self.articles = parsedArticles
                    self.heroHeaderView.updateCount(parsedArticles.count)
                    self.guidesTableView.reloadData()
                    self.stateCardView.isHidden = true
                    self.stateActivityIndicator.stopAnimating()
                    self.prefetchAllArticleVideoThumbnails(parsedArticles)
                } else if self.articles.isEmpty {
                    let msg = isVI
                        ? "Hiện chưa có bài viết hướng dẫn nào trong tệp cấu hình."
                        : "No guide articles found in the configuration file."
                    self.showErrorState(message: msg)
                }
            } catch is CancellationError {
                return
            } catch {
                if self.articles.isEmpty {
                    let msg = isVI
                        ? "Không thể kết nối tới máy chủ GitHub. Vui lòng kiểm tra kết nối mạng và thử lại."
                        : "Unable to connect to GitHub server. Please check your internet connection and try again."
                    self.showErrorState(message: msg)
                }
            }
        }
    }

    func showErrorState(message: String) {
        let isVI = GuideParser.isAppUsingVietnamese
        stateCardView.isHidden = false
        stateActivityIndicator.stopAnimating()
        stateTitleLabel.text = isVI ? "Chưa tải được dữ liệu" : "Failed to load data"
        stateSubtitleLabel.text = message
        stateRetryButton.isHidden = false
    }

    func handleAddSourceDeepLink() {
        guard let url = self.deepLinkSourceURL, self.view.window != nil else { return }
        self.deepLinkSourceURL = nil

        Task {
            do {
                let backgroundContext = DatabaseManager.shared.persistentContainer.newBackgroundContext()
                _ = try await AppManager.shared.fetchSource(sourceURL: url, managedObjectContext: backgroundContext)
            } catch {
                debugLog("DeepLink fetch source ignored or failed: \(error)")
            }
        }
    }
}

// MARK: - 📋 UITABLEVIEW DATASOURCE & DELEGATE
extension SourcesViewController: UITableViewDataSource, UITableViewDelegate {
    func numberOfSections(in tableView: UITableView) -> Int {
        return 1
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return articles.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let cell = tableView.dequeueReusableCell(withIdentifier: GuideTopicRowCell.reuseIdentifier, for: indexPath) as? GuideTopicRowCell else {
            return UITableViewCell()
        }
        let article = articles[indexPath.row]
        cell.configure(with: article, isTopPriority: indexPath.row == 0)
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard articles.indices.contains(indexPath.row) else { return }
        let selectedArticle = articles[indexPath.row]

        if let cell = tableView.cellForRow(at: indexPath) {
            UIView.animate(withDuration: 0.12, animations: {
                cell.transform = CGAffineTransform(translationX: 4, y: -2).scaledBy(x: 0.98, y: 0.98)
            }) { _ in
                UIView.animate(withDuration: 0.35, delay: 0, usingSpringWithDamping: 0.55, initialSpringVelocity: 0.5, options: .curveEaseOut, animations: {
                    cell.transform = .identity
                }, completion: nil)
            }
        }

        let detailVC = GuideArticleDetailViewController(article: selectedArticle)
        if let nav = self.navigationController {
            nav.pushViewController(detailVC, animated: true)
        } else {
            self.present(detailVC, animated: true)
        }
    }
}

// MARK: - 👆 HỖ TRỢ VUỐT TỪ CẠNH TRÁI MÀN HÌNH ĐỂ QUAY LẠI
extension SourcesViewController: UIGestureRecognizerDelegate {
    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        #if !os(tvOS)
        if gestureRecognizer === self.navigationController?.interactivePopGestureRecognizer {
            return (self.navigationController?.viewControllers.count ?? 0) > 1
        }
        #endif
        return true
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        return true
    }
}
