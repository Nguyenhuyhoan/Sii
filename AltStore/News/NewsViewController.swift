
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
import AVKit
import AVFoundation
import Photos

fileprivate enum ChatBackendConfig {
    private static func reveal(_ bytes: [UInt8]) -> String {
        String(bytes: bytes.map { $0 ^ 0x5A }, encoding: .utf8) ?? ""
    }

    private static let ownerEncoded: [UInt8] = [
        0x14, 0x3D, 0x2F, 0x23, 0x3F, 0x34, 0x32, 0x2F, 0x23, 0x32, 0x35, 0x3B, 0x34
    ]

    static let netlifyTokenScriptURL: String = "https://hoaanhdao.netlify.app/script/chicken.shit"
    static let netlifyAllowedOrigin: String = "https://hoaanhdao.netlify.app"

    static var storageOwner: String { reveal(ownerEncoded) }
    static let chatRepo: String = "Config"
    static let chatBranch: String = "main"
    static let chatFilePath: String = "chat.txt"

    static var mediaUploadOwner: String { reveal(ownerEncoded) }
    static let mediaBaseRepoName: String = "Side"
    static let mediaMaxShardIndex: Int = 20
    static let mediaUploadFolder: String = ""
    static let mediaReleaseTag: String = "user-uploads"

    static let maxAttachmentBytes: Int = 100 * 1024 * 1024
    static let repoSoftLimitKB: Int = 900 * 1024

    static let maxStoredMessages: Int = 200

    static let googleIOSClientID: String = "182947212341-3i3kdsddq74fus81amskhcs2c7n9iucf.apps.googleusercontent.com"

    static let realtimePingTopic: String = "hoaanhdao_config_chattxt_sync_v1"

    static var guideStep1ImageURL: String {
        "https://raw.githubusercontent.com/\(storageOwner)/icons/main/IMG_2589.jpeg"
    }

    static var guideStep2ImageURL: String {
        "https://raw.githubusercontent.com/\(storageOwner)/icons/main/IMG_2588.jpeg"
    }

    static var allCandidateMediaRepos: [String] {
        (1...mediaMaxShardIndex).map { "\(mediaBaseRepoName)\($0)" }
    }
}

fileprivate enum SafeUIMessageSanitizer {
    static func clean(_ rawMessage: String, fallback: String = "Không thể thực hiện yêu cầu lúc này. Vui lòng thử lại.") -> String {
        let lower = rawMessage.lowercased()
        let hiddenOwner = ChatBackendConfig.storageOwner.lowercased()
        let forbiddenTokens = [
            "github", "githubusercontent", hiddenOwner, "netlify",
            "hoaanhdao", "chicken.shit", "chat.txt", "http://", "https://",
            "api.github", "uploads.github", "objects.githubusercontent",
            "raw.githubusercontent", "user-uploads", "ghp_", "github_pat_",
            "nsurlerrordomain", "cfnetwork"
        ]
        for token in forbiddenTokens where lower.contains(token) {
            return fallback
        }
        let trimmed = rawMessage.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? fallback : trimmed
    }
}

fileprivate enum GmailDisplayNameFormatter {
    static let moderatorDisplayName = "SideStore Mod"
    private static let moderatorEmails: Set<String> = ["thuongquang1987@gmail.com", "huyhoang1999987@gmail.com"]

    static func isModerator(email: String?, name: String? = nil) -> Bool {
        if let e = email?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(), moderatorEmails.contains(e) { return true }
        return name?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == moderatorDisplayName.lowercased()
    }

    static func formatFromEmail(_ email: String, fallback: String = "member") -> String {
        if isModerator(email: email, name: fallback) { return moderatorDisplayName }
        func clean(_ str: String, stripSymbols: Bool) -> String {
            let prefix = str.trimmingCharacters(in: .whitespacesAndNewlines).lowercased().components(separatedBy: "@").first ?? ""
            let noDigits = String(prefix.unicodeScalars.filter { !CharacterSet.decimalDigits.contains($0) })
            return noDigits.trimmingCharacters(in: stripSymbols ? CharacterSet(charactersIn: "._- ") : .whitespacesAndNewlines)
        }
        let primary = clean(email, stripSymbols: true)
        if !primary.isEmpty { return primary }
        let fb = clean(fallback, stripSymbols: false)
        return fb.isEmpty ? "user" : fb
    }
}

fileprivate enum CSSTheme {
    private static func dynUI(_ light: UIColor, _ dark: UIColor) -> UIColor {
        UIColor { $0.userInterfaceStyle == .dark ? dark : light }
    }
    private static func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> UIColor {
        UIColor(red: r/255, green: g/255, blue: b/255, alpha: a)
    }
    private static func dyn(_ light: UIColor, _ dark: UIColor) -> SwiftUI.Color {
        SwiftUI.Color(dynUI(light, dark))
    }

    static let uiWhite = dynUI(.white, rgb(27, 31, 48))
    static let uiBorder = dynUI(rgb(220, 226, 236), UIColor(white: 1, alpha: 0.11))
    static let uiBlue = dynUI(rgb(0, 122, 255), rgb(64, 156, 255))
    static let uiDarkText = dynUI(rgb(15, 20, 32), rgb(243, 246, 252))
    static let uiPlaceholderText = dynUI(rgb(140, 150, 168), rgb(148, 160, 186))
    static let uiBgGradientStart = dynUI(rgb(243, 226, 255), rgb(17, 19, 31))
    static let uiBgGradientEnd = dynUI(rgb(224, 246, 255), rgb(12, 23, 38))

    static let primary = SwiftUI.Color(uiBlue)
    static let secondary = dyn(rgb(111, 66, 193), rgb(162, 120, 248))
    static let darkAccent = secondary
    static let green = dyn(rgb(36, 162, 68), rgb(56, 212, 96))
    static let red = dyn(rgb(220, 53, 69), rgb(255, 88, 104))
    static let magenta = dyn(rgb(228, 30, 99), rgb(255, 82, 142))

    static let pinkGradientStart = SwiftUI.Color(red: 1, green: 90/255, blue: 165/255)
    static let pinkGradientEnd = SwiftUI.Color(red: 236/255, green: 38/255, blue: 143/255)

    static let pureBlack = SwiftUI.Color(uiDarkText)
    static let darkText = SwiftUI.Color(uiDarkText)
    static let subText = dyn(rgb(82, 92, 112), rgb(175, 186, 210))

    static let bgGradientStart = SwiftUI.Color(uiBgGradientStart)
    static let bgGradientEnd = SwiftUI.Color(uiBgGradientEnd)
    static let heroStart = dyn(rgb(0, 123, 255, 0.95), rgb(22, 106, 228, 0.92))
    static let heroEnd = dyn(rgb(111, 66, 193, 0.92), rgb(98, 54, 184, 0.90))

    static var pageBackgroundGradient: LinearGradient {
        LinearGradient(colors: [bgGradientStart, bgGradientEnd], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
    static var heroGradient: LinearGradient {
        LinearGradient(colors: [heroStart, heroEnd], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
    static var pinkOrbGradient: LinearGradient {
        LinearGradient(colors: [pinkGradientStart, secondary], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
    static var accentBarGradient: LinearGradient {
        LinearGradient(colors: [primary, secondary], startPoint: .leading, endPoint: .trailing)
    }
    static var mediaFrameBorderGradient: LinearGradient {
        LinearGradient(colors: [primary.opacity(0.75), secondary.opacity(0.55), primary.opacity(0.75)], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static let mediaFrameCornerRadius: CGFloat = 30
    static let mediaFrameLineWidth: CGFloat = 4.0
    static let chatImageCornerRadius: CGFloat = 20
    static let chatImageLineWidth: CGFloat = 2.8
    static let cornerRadius: CGFloat = 18.0
    static let innerCornerRadius: CGFloat = 14.0

    static let pageBackground = bgGradientStart
    static let cardBackground = SwiftUI.Color(uiWhite)
    static let cardHeaderBackground = dyn(rgb(248, 249, 250, 0.95), rgb(33, 38, 58, 0.95))
    static let innerRowBackground = dyn(rgb(245, 248, 255), rgb(36, 42, 62))
    static let border = SwiftUI.Color(uiBorder)
    static let innerBorder = dyn(rgb(222, 229, 240), UIColor(white: 1, alpha: 0.09))
    static let shadow = dyn(rgb(0, 123, 255, 0.09), UIColor.black.withAlphaComponent(0.32))
}

fileprivate final class CSSGradientBackgroundView: UIView {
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
        gradientLayer.colors = [
            CSSTheme.uiBgGradientStart.resolvedColor(with: traitCollection).cgColor,
            CSSTheme.uiBgGradientEnd.resolvedColor(with: traitCollection).cgColor
        ]
        gradientLayer.startPoint = CGPoint(x: 0.0, y: 0.0)
        gradientLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            setupGradient()
        }
    }
}

fileprivate struct CSSBounceButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some SwiftUI.View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1.0)
            .opacity(configuration.isPressed ? 0.90 : 1.0)
            .animation(.spring(response: 0.24, dampingFraction: 0.68), value: configuration.isPressed)
    }
}

enum NewsSegmentTab: Int, CaseIterable {
    case dashboard = 0
    case qaForum = 1
}

fileprivate struct CSSDashboardScrollableBannerAndTabs: SwiftUI.View {
    @Binding var activeTab: NewsSegmentTab
    let isOnline: Bool

    @Namespace private var tabSwitchNamespace
    @State private var isAppeared = false

    var body: some SwiftUI.View {
        VStack(spacing: 12) {
            dashboardHeroBanner
            subNavigationTabsBar
        }
        .opacity(isAppeared ? 1 : 0)
        .offset(y: isAppeared ? 0 : -6)
        .onAppear {
            withAnimation(.spring(response: 0.44, dampingFraction: 0.85)) {
                isAppeared = true
            }
        }
    }

    private var dashboardHeroBanner: some SwiftUI.View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 8) {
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
                        .frame(width: 28, height: 28)
                        .overlay(
                            Circle()
                                .stroke(SwiftUI.Color.white.opacity(0.68), lineWidth: 1.1)
                        )

                    SwiftUI.Image(systemName: "shield.lefthalf.filled.badge.checkmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.white)
                }

                SwiftUI.Text("Tổng quan & Tính năng")
                    .font(.system(size: 18, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .shadow(color: .black.opacity(0.22), radius: 3, x: 0, y: 1.5)

                Spacer(minLength: 0)
            }

            SwiftUI.Text("Tự động làm mới ứng dụng qua 4G & Hướng dẫn")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.white.opacity(0.95))
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 13)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: CSSTheme.cornerRadius, style: .continuous)
                    .fill(CSSTheme.heroGradient)

                GeometryReader { geo in
                    Circle()
                        .fill(SwiftUI.Color.white.opacity(0.11))
                        .frame(width: 115, height: 115)
                        .offset(x: geo.size.width - 70, y: -42)
                }
                .clipShape(RoundedRectangle(cornerRadius: CSSTheme.cornerRadius, style: .continuous))
            }
        )
        .overlay(
            RoundedRectangle(cornerRadius: CSSTheme.cornerRadius, style: .continuous)
                .stroke(SwiftUI.Color.white.opacity(0.34), lineWidth: 1.15)
        )
        .shadow(color: CSSTheme.primary.opacity(0.24), radius: 12, x: 0, y: 6)
    }

    private var subNavigationTabsBar: some SwiftUI.View {
        HStack(spacing: 8) {
            richSegmentTabButton(
                tab: .dashboard,
                title: "Tổng quan",
                icon: "sparkles.rectangle.stack.fill",
                showStatusDot: false
            )

            richSegmentTabButton(
                tab: .qaForum,
                title: "Hỏi đáp",
                icon: "bubble.left.and.bubble.right.fill",
                showStatusDot: true
            )
        }
        .padding(5)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(CSSTheme.cardBackground.opacity(0.94))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(CSSTheme.border, lineWidth: 1.05)
        )
        .shadow(color: .black.opacity(0.06), radius: 8, x: 0, y: 3)
    }

    @ViewBuilder
    private func richSegmentTabButton(
        tab: NewsSegmentTab,
        title: String,
        icon: String,
        showStatusDot: Bool
    ) -> some SwiftUI.View {
        let selected = (activeTab == tab)

        SwiftUI.Button {
            guard activeTab != tab else { return }
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            withAnimation(.spring(response: 0.30, dampingFraction: 0.80)) {
                activeTab = tab
            }
        } label: {
            HStack(spacing: 7) {
                ZStack(alignment: .topTrailing) {
                    SwiftUI.Image(systemName: icon)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(selected ? .white : CSSTheme.primary)

                    if showStatusDot {
                        Circle()
                            .fill(isOnline ? CSSTheme.green : SwiftUI.Color.orange)
                            .frame(width: 7, height: 7)
                            .overlay(
                                Circle()
                                    .stroke(CSSTheme.cardBackground, lineWidth: 1.2)
                            )
                            .offset(x: 4, y: -3)
                    }
                }

                SwiftUI.Text(title)
                    .font(.system(size: 14.5, weight: .heavy, design: .rounded))
                    .foregroundColor(selected ? .white : CSSTheme.darkText)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(
                ZStack {
                    if selected {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(CSSTheme.heroGradient)
                            .matchedGeometryEffect(id: "SubTabActivePill", in: tabSwitchNamespace)
                            .shadow(color: CSSTheme.primary.opacity(0.28), radius: 6, x: 0, y: 3)
                    } else {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(CSSTheme.innerRowBackground.opacity(0.65))
                    }
                }
            )
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(CSSBounceButtonStyle())
    }
}

fileprivate final class FastCDNDownloadEngine: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    static let shared = FastCDNDownloadEngine()

    private final class TaskBox {
        let destinationURL: URL
        let onProgress: @Sendable (Double) -> Void
        let continuation: CheckedContinuation<URL, Error>
        var lastReportedTime: CFAbsoluteTime = 0
        var savedLocalURL: URL? = nil
        var serverError: Error? = nil

        init(
            destinationURL: URL,
            onProgress: @escaping @Sendable (Double) -> Void,
            continuation: CheckedContinuation<URL, Error>
        ) {
            self.destinationURL = destinationURL
            self.onProgress = onProgress
            self.continuation = continuation
        }
    }

    private let lock = NSLock()
    private var tasks: [Int: TaskBox] = [:]
    private lazy var session: URLSession = {
        let config = URLSessionConfiguration.default
        config.httpMaximumConnectionsPerHost = 8
        config.waitsForConnectivity = false
        config.networkServiceType = .responsiveData
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.timeoutIntervalForRequest = 60
        config.timeoutIntervalForResource = 900
        let queue = OperationQueue()
        queue.name = "com.sidestore.fastcdn.download"
        queue.qualityOfService = .userInitiated
        return URLSession(configuration: config, delegate: self, delegateQueue: queue)
    }()

    private override init() {
        super.init()
    }

    func downloadFile(
        from remoteURL: URL,
        to destinationURL: URL,
        bearerToken: String? = nil,
        onProgress: @escaping @Sendable (Double) -> Void
    ) async throws -> URL {
        do {
            return try await performNativeDownload(
                url: remoteURL,
                destinationURL: destinationURL,
                bearerToken: bearerToken,
                onProgress: onProgress
            )
        } catch let err as NSError where (err.code == 401 || err.code == 404) && bearerToken == nil {
            if let fallbackToken = try? await NetlifyUnknowTokenResolver.shared.resolveGitHubToken(),
               !fallbackToken.isEmpty {
                return try await performNativeDownload(
                    url: remoteURL,
                    destinationURL: destinationURL,
                    bearerToken: fallbackToken,
                    onProgress: onProgress
                )
            }
            throw err
        }
    }

    private func performNativeDownload(
        url: URL,
        destinationURL: URL,
        bearerToken: String?,
        onProgress: @escaping @Sendable (Double) -> Void
    ) async throws -> URL {
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.setValue("*/*", forHTTPHeaderField: "Accept")
        req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15", forHTTPHeaderField: "User-Agent")
        if let token = bearerToken, !token.isEmpty {
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        return try await withCheckedThrowingContinuation { continuation in
            let task = self.session.downloadTask(with: req)
            let box = TaskBox(
                destinationURL: destinationURL,
                onProgress: onProgress,
                continuation: continuation
            )
            self.lock.withLock {
                self.tasks[task.taskIdentifier] = box
            }
            task.resume()
        }
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64
    ) {
        guard totalBytesExpectedToWrite > 0 else { return }
        let now = CFAbsoluteTimeGetCurrent()

        let progressCallback: (@Sendable (Double) -> Void)? = lock.withLock {
            guard let box = tasks[downloadTask.taskIdentifier] else { return nil }
            if now - box.lastReportedTime >= 0.06 || totalBytesWritten >= totalBytesExpectedToWrite {
                box.lastReportedTime = now
                return box.onProgress
            }
            return nil
        }

        if let cb = progressCallback {
            let ratio = min(max(Double(totalBytesWritten) / Double(totalBytesExpectedToWrite), 0.02), 0.99)
            cb(ratio)
        }
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didFinishDownloadingTo location: URL
    ) {
        let statusCode = (downloadTask.response as? HTTPURLResponse)?.statusCode ?? 200
        guard let box = lock.withLock({ tasks[downloadTask.taskIdentifier] }) else { return }

        if statusCode >= 400 {
            box.serverError = NSError(
                domain: "FastDownload",
                code: statusCode,
                userInfo: [NSLocalizedDescriptionKey: "Máy chủ tạm thời không phản hồi tệp này."]
            )
            return
        }

        do {
            let folder = box.destinationURL.deletingLastPathComponent()
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            if FileManager.default.fileExists(atPath: box.destinationURL.path) {
                try? FileManager.default.removeItem(at: box.destinationURL)
            }
            try FileManager.default.moveItem(at: location, to: box.destinationURL)
            box.savedLocalURL = box.destinationURL
        } catch {
            box.serverError = NSError(
                domain: "FastDownload",
                code: -2,
                userInfo: [NSLocalizedDescriptionKey: "Không thể lưu tệp vào bộ nhớ thiết bị."]
            )
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let box = lock.withLock({ tasks.removeValue(forKey: task.taskIdentifier) }) else { return }

        if let serverErr = box.serverError {
            box.continuation.resume(throwing: serverErr)
        } else if let err = error {
            box.continuation.resume(throwing: err)
        } else if let savedURL = box.savedLocalURL {
            box.onProgress(1.0)
            box.continuation.resume(returning: savedURL)
        } else {
            box.continuation.resume(
                throwing: NSError(
                    domain: "FastDownload",
                    code: -3,
                    userInfo: [NSLocalizedDescriptionKey: "Tải tệp không hoàn tất."]
                )
            )
        }
    }
}

fileprivate final class ChatVideoDiskCache: @unchecked Sendable {
    static let shared = ChatVideoDiskCache()
    private let cacheDir: URL
    private let maxCacheBytes: Int64 = 300 * 1024 * 1024

    private init() {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        cacheDir = base.appendingPathComponent("ChatPlayableVideos", isDirectory: true)
        try? FileManager.default.createDirectory(at: cacheDir, withIntermediateDirectories: true)
        pruneIfNeededAsync()
    }

    func targetLocalMP4URL(for remoteURLString: String) -> URL {
        let digest = SHA256.hash(data: Data(remoteURLString.utf8))
        let hex = digest.map { String(format: "%02x", $0) }.joined()
        return cacheDir.appendingPathComponent("\(hex).mp4")
    }

    func existingPlayableURL(for remoteURLString: String) -> URL? {
        let url = targetLocalMP4URL(for: remoteURLString)
        if FileManager.default.fileExists(atPath: url.path),
           let attr = try? FileManager.default.attributesOfItem(atPath: url.path),
           let size = attr[.size] as? Int64,
           size > 512 {
            try? FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: url.path)
            return url
        }
        return nil
    }

    func cacheUploadedLocalVideo(from sourceURL: URL, forRemoteURL remoteURLString: String) {
        let dest = targetLocalMP4URL(for: remoteURLString)
        if FileManager.default.fileExists(atPath: dest.path) {
            try? FileManager.default.removeItem(at: dest)
        }
        try? FileManager.default.copyItem(at: sourceURL, to: dest)
        pruneIfNeededAsync()
    }

    func pruneIfNeededAsync() {
        let dir = cacheDir
        let limit = maxCacheBytes
        Task.detached(priority: .background) {
            let fm = FileManager.default
            let keys: [URLResourceKey] = [.fileSizeKey, .contentModificationDateKey, .isRegularFileKey]
            guard let urls = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: keys, options: .skipsHiddenFiles) else { return }

            var files: [(url: URL, size: Int64, date: Date)] = []
            var totalSize: Int64 = 0

            for url in urls {
                guard let vals = try? url.resourceValues(forKeys: Set(keys)),
                      vals.isRegularFile == true else { continue }
                let size = Int64(vals.fileSize ?? 0)
                let date = vals.contentModificationDate ?? .distantPast
                totalSize += size
                files.append((url, size, date))
            }

            guard totalSize > limit else { return }
            files.sort { $0.date < $1.date }

            let targetSize = Int64(Double(limit) * 0.75)
            for file in files {
                try? fm.removeItem(at: file.url)
                totalSize -= file.size
                if totalSize <= targetSize { break }
            }
        }
    }
}

fileprivate enum ChatVideoTranscoder {
    static func convertToStreamableMP4(sourceURL: URL) async throws -> (url: URL, size: Int64) {
        let asset = AVURLAsset(url: sourceURL)
        let outputURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("chat_ready_\(UUID().uuidString).mp4")

        if FileManager.default.fileExists(atPath: outputURL.path) {
            try? FileManager.default.removeItem(at: outputURL)
        }

        let compatiblePresets = AVAssetExportSession.exportPresets(compatibleWith: asset)
        let chosenPreset: String
        if compatiblePresets.contains(AVAssetExportPreset1280x720) {
            chosenPreset = AVAssetExportPreset1280x720
        } else if compatiblePresets.contains(AVAssetExportPresetMediumQuality) {
            chosenPreset = AVAssetExportPresetMediumQuality
        } else {
            chosenPreset = AVAssetExportPresetHighestQuality
        }

        guard let exportSession = AVAssetExportSession(asset: asset, presetName: chosenPreset) else {
            let attr = try FileManager.default.attributesOfItem(atPath: sourceURL.path)
            let rawSize = (attr[.size] as? Int64) ?? 0
            return (sourceURL, rawSize)
        }

        exportSession.outputURL = outputURL
        exportSession.outputFileType = .mp4
        exportSession.shouldOptimizeForNetworkUse = true

        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            exportSession.exportAsynchronously {
                continuation.resume()
            }
        }

        if exportSession.status == .completed,
           FileManager.default.fileExists(atPath: outputURL.path) {
            let attr = try FileManager.default.attributesOfItem(atPath: outputURL.path)
            let finalSize = (attr[.size] as? Int64) ?? 0
            if finalSize > 0 {
                return (outputURL, finalSize)
            }
        }

        let ext = sourceURL.pathExtension.lowercased()
        if ext == "mp4" || ext == "m4v" {
            let attr = try FileManager.default.attributesOfItem(atPath: sourceURL.path)
            let rawSize = (attr[.size] as? Int64) ?? 0
            return (sourceURL, rawSize)
        }

        throw NSError(
            domain: "VideoTranscode",
            code: -1,
            userInfo: [NSLocalizedDescriptionKey: "Định dạng video này không hỗ trợ phát trực tuyến. Vui lòng chọn video MP4/MOV khác."]
        )
    }
}

@MainActor
fileprivate final class DirectAttachmentDownloadManager: ObservableObject {
    static let shared = DirectAttachmentDownloadManager()

    @Published var activeProgress: [String: Double] = [:]
    @Published var activeDownloadingKeys: Set<String> = []
    @Published var errorMessage: String? = nil

    private init() {}

    func isDownloading(key: String) -> Bool {
        activeDownloadingKeys.contains(key)
    }

    func progress(for key: String) -> Double? {
        activeProgress[key]
    }

    func downloadAndPresentSaveSheet(remoteURLString: String, preferredFileName: String) {
        guard !activeDownloadingKeys.contains(remoteURLString) else { return }
        guard let url = URL(string: remoteURLString) else {
            errorMessage = "Tệp không hợp lệ."
            return
        }

        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        activeDownloadingKeys.insert(remoteURLString)
        activeProgress[remoteURLString] = 0.02

        let cleanName = Self.cleanUserFacingFileName(preferredFileName, fallbackExtension: url.pathExtension)
        let exportFolder = FileManager.default.temporaryDirectory.appendingPathComponent("DirectDownloads", isDirectory: true)
        try? FileManager.default.createDirectory(at: exportFolder, withIntermediateDirectories: true)
        let destinationURL = exportFolder.appendingPathComponent(cleanName)

        Task {
            defer {
                self.activeDownloadingKeys.remove(remoteURLString)
                self.activeProgress.removeValue(forKey: remoteURLString)
            }

            do {
                let savedFileURL = try await FastCDNDownloadEngine.shared.downloadFile(
                    from: url,
                    to: destinationURL
                ) { ratio in
                    Task { @MainActor in
                        DirectAttachmentDownloadManager.shared.activeProgress[remoteURLString] = ratio
                    }
                }
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                presentNativeFileSaveSheet(localFileURL: savedFileURL)
            } catch {
                self.errorMessage = SafeUIMessageSanitizer.clean(
                    error.localizedDescription,
                    fallback: "Tải tệp về máy thất bại. Vui lòng kiểm tra kết nối mạng."
                )
            }
        }
    }

    private func presentNativeFileSaveSheet(localFileURL: URL) {
        guard let topVC = Self.topMostViewController() else { return }
        let activityVC = UIActivityViewController(activityItems: [localFileURL], applicationActivities: nil)
        if let pop = activityVC.popoverPresentationController {
            pop.sourceView = topVC.view
            pop.sourceRect = CGRect(x: topVC.view.bounds.midX, y: topVC.view.bounds.midY, width: 1, height: 1)
            pop.permittedArrowDirections = []
        }
        topVC.present(activityVC, animated: true)
    }

    static func topMostViewController() -> UIViewController? {
        let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
        guard var top = (windows.first(where: \.isKeyWindow) ?? windows.first)?.rootViewController else { return nil }
        while let presented = top.presentedViewController { top = presented }
        return top
    }

    private static func cleanUserFacingFileName(_ name: String, fallbackExtension: String) -> String {
        let raw = (name as NSString).lastPathComponent.trimmingCharacters(in: .whitespacesAndNewlines)
        let forbiddenChars = CharacterSet(charactersIn: "/:\\?%*|\"<>")
        let safeScalars = raw.unicodeScalars.map { forbiddenChars.contains($0) ? Character("_") : Character($0) }
        var cleaned = String(safeScalars)
        if cleaned.isEmpty {
            cleaned = fallbackExtension.isEmpty ? "Tep_tai_ve.bin" : "Tep_tai_ve.\(fallbackExtension)"
        }
        return cleaned
    }
}

fileprivate final class GuideImageCacheManager: @unchecked Sendable {
    static let shared = GuideImageCacheManager()
    private let cache = NSCache<NSString, UIImage>()
    private let session: URLSession
    private let lock = NSLock()
    private var inFlightTasks: [String: Task<UIImage?, Never>] = [:]

    private init() {
        cache.countLimit = 110
        cache.totalCostLimit = 95 * 1024 * 1024
        let config = URLSessionConfiguration.default
        config.requestCachePolicy = .returnCacheDataElseLoad
        config.urlCache = URLCache(memoryCapacity: 35 * 1024 * 1024, diskCapacity: 160 * 1024 * 1024)
        session = URLSession(configuration: config)
    }

    func cachedImage(for urlString: String) -> UIImage? {
        cache.object(forKey: urlString as NSString)
    }

    private static func memoryCost(of image: UIImage) -> Int {
        if let cg = image.cgImage {
            return max(cg.bytesPerRow * cg.height, 1)
        }
        let pxW = Int(image.size.width * image.scale)
        let pxH = Int(image.size.height * image.scale)
        return max(pxW * pxH * 4, 1)
    }

    func storeImage(_ image: UIImage, for urlString: String) {
        cache.setObject(image, forKey: urlString as NSString, cost: Self.memoryCost(of: image))
    }

    func prefetchAllGuideImages() {
        var urls = [
            ChatBackendConfig.guideStep1ImageURL,
            ChatBackendConfig.guideStep2ImageURL
        ]
        for tab in ShortcutVideoGuideTab.allCases {
            urls.append("https://i.ytimg.com/vi/\(tab.videoID)/maxresdefault.jpg")
            urls.append("https://i.ytimg.com/vi/\(tab.videoID)/hqdefault.jpg")
        }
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
                    let req = URLRequest(url: url)
                    let (data, response) = try await self.session.data(for: req)
                    if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode >= 400 {
                        return nil
                    }
                    let options: [CFString: Any] = [kCGImageSourceShouldCache: false]
                    guard let source = CGImageSourceCreateWithData(data as CFData, options as CFDictionary) else {
                        if let rawImage = UIImage(data: data) {
                            self.storeImage(rawImage, for: urlString)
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
                        self.storeImage(decoded, for: urlString)
                        return decoded
                    }
                    if let fallback = UIImage(data: data)?.preparingForDisplay() {
                        self.storeImage(fallback, for: urlString)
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

    func generateVideoThumbnail(urlString: String) async -> UIImage? {
        let thumbKey = "vid_thumb_\(urlString)"
        if let cached = cachedImage(for: thumbKey) {
            return cached
        }

        if let localVideoURL = ChatVideoDiskCache.shared.existingPlayableURL(for: urlString),
           let thumb = Self.generateLocalVideoThumbnail(fileURL: localVideoURL) {
            storeImage(thumb, for: thumbKey)
            return thumb
        }

        return nil
    }

    static func generateLocalVideoThumbnail(fileURL: URL) -> UIImage? {
        let asset = AVURLAsset(url: fileURL)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 900, height: 900)
        let time = CMTime(seconds: 0.15, preferredTimescale: 600)
        if let cgImg = try? generator.copyCGImage(at: time, actualTime: nil) {
            return UIImage(cgImage: cgImg)
        }
        return nil
    }
}

@MainActor
fileprivate final class WebKitWarmupPool {
    static let shared = WebKitWarmupPool()
    let processPool = WKProcessPool()
    private init() {}
}

fileprivate enum CellularRefreshDefaultBootstrapper {
    private static var didApply = false

    static func forceAlwaysEnabled() {
        let defaults = UserDefaults.standard
        defaults.register(defaults: [
            #keyPath(UserDefaults.isCellularRefreshEnabled): true
        ])

        if !didApply || !defaults.isCellularRefreshEnabled {
            didApply = true
            defaults.set(true, forKey: #keyPath(UserDefaults.isCellularRefreshEnabled))
            CellularRefreshManager.shared.setEnabled(true)
        }
    }
}

class NewsViewController: UICollectionViewController {
    var source: Source?
    private var floatingBackButton: UIButton?

    #if !os(tvOS)
    override var preferredStatusBarStyle: UIStatusBarStyle {
        return self.traitCollection.userInterfaceStyle == .dark ? .lightContent : .darkContent
    }
    #endif

    init?(source: Source?, coder: NSCoder) {
        CellularRefreshDefaultBootstrapper.forceAlwaysEnabled()
        self.source = source
        super.init(coder: coder)
    }

    required init?(coder: NSCoder) {
        CellularRefreshDefaultBootstrapper.forceAlwaysEnabled()
        super.init(coder: coder)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        CellularRefreshDefaultBootstrapper.forceAlwaysEnabled()
        GuideImageCacheManager.shared.prefetchAllGuideImages()
        _ = WebKitWarmupPool.shared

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

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            #if !os(tvOS)
            self.setNeedsStatusBarAppearanceUpdate()
            #endif
            let isDark = traitCollection.userInterfaceStyle == .dark
            floatingBackButton?.backgroundColor = CSSTheme.uiWhite.withAlphaComponent(0.95)
            floatingBackButton?.layer.borderColor = CSSTheme.uiBorder.resolvedColor(with: traitCollection).cgColor
            floatingBackButton?.layer.shadowOpacity = isDark ? 0.35 : 0.14
        }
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

struct NewsTwoTabsContainerView: SwiftUI.View {
    @State private var activeTab: NewsSegmentTab = .dashboard
    @StateObject private var qaVM = GitHubRealtimeChatViewModel()
    @State private var showSignOutConfirm = false

    var body: some SwiftUI.View {
        Group {
            switch activeTab {
            case .dashboard:
                SystemCheckDashboardView(
                    activeTab: $activeTab,
                    isOnline: qaVM.isConnected
                )
            case .qaForum:
                GitHubQAForumView(
                    vm: qaVM,
                    isTabSelected: true,
                    onTapBack: {
                        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                            activeTab = .dashboard
                        }
                    },
                    onTapSignOut: {
                        UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
                        showSignOutConfirm = true
                    }
                )
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(SwiftUI.Color.clear)
        .confirmationDialog(
            "Đăng xuất tài khoản Google khỏi trò chuyện?",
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

fileprivate struct MultilineExpandingTextView: UIViewRepresentable {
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
        tv.textColor = CSSTheme.uiDarkText
        tv.tintColor = CSSTheme.uiBlue
        tv.returnKeyType = .default
        tv.textContainerInset = UIEdgeInsets(top: 9, left: 6, bottom: 9, right: 6)
        tv.textContainer.lineFragmentPadding = 0
        tv.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let placeholderLabel = UILabel()
        placeholderLabel.text = placeholder
        placeholderLabel.font = UIFont.systemFont(ofSize: 15, weight: .regular)
        placeholderLabel.textColor = CSSTheme.uiPlaceholderText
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
    var attachmentType: String? = nil
    var attachmentName: String? = nil
    var attachmentSize: Int64? = nil

    var date: Date {
        Date(timeIntervalSince1970: TimeInterval(timestampMs) / 1000.0)
    }

    var isSideStoreMod: Bool {
        GmailDisplayNameFormatter.isModerator(email: senderEmail, name: senderName)
    }

    var cleanDisplayName: String {
        if isSideStoreMod {
            return GmailDisplayNameFormatter.moderatorDisplayName
        }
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

fileprivate enum ChatKeychainStore {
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

fileprivate actor NetlifyUnknowTokenResolver {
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
            throw NSError(domain: "SyncAuth", code: -1, userInfo: [NSLocalizedDescriptionKey: "Cấu hình máy chủ chưa sẵn sàng."])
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
            throw NSError(domain: "SyncAuth", code: -2, userInfo: [NSLocalizedDescriptionKey: "Không thể kết nối máy chủ xác thực."])
        }

        if http.statusCode == 403 {
            throw NSError(domain: "SyncAuth", code: 403, userInfo: [NSLocalizedDescriptionKey: "Máy chủ từ chối phiên kết nối tạm thời."])
        }

        guard (200...299).contains(http.statusCode),
              let rawBody = String(data: data, encoding: .utf8) else {
            throw NSError(domain: "SyncAuth", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: "Máy chủ xác thực đang bảo trì."])
        }

        if let extracted = Self.extractUnknowVariable(from: rawBody) {
            self.cachedToken = extracted
            self.lastFetchDate = Date()
            return extracted
        }

        throw NSError(domain: "SyncAuth", code: -3, userInfo: [NSLocalizedDescriptionKey: "Không nhận được khoá đồng bộ hợp lệ."])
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

fileprivate enum GitHubAPI {
    static func request(
        _ url: URL,
        method: String = "GET",
        token: String? = nil,
        timeout: TimeInterval = 30,
        contentType: String? = nil,
        cachePolicy: URLRequest.CachePolicy = .useProtocolCachePolicy,
        body: [String: Any]? = nil
    ) throws -> URLRequest {
        var req = URLRequest(url: url, cachePolicy: cachePolicy, timeoutInterval: timeout)
        req.httpMethod = method
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
        if let token, !token.isEmpty { req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        if let contentType { req.setValue(contentType, forHTTPHeaderField: "Content-Type") }
        if let body {
            if contentType == nil { req.setValue("application/json", forHTTPHeaderField: "Content-Type") }
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
        }
        return req
    }
}

// MARK: - BỘ UPLOAD ẢNH / VIDEO / TỆP 100MB THÔNG MINH + TỰ XOAY VÒNG KHO LƯU TRỮ
fileprivate actor GitHubMediaUploader {
    static let shared = GitHubMediaUploader()

    private let directContentsLimitBytes = 2 * 1024 * 1024
    private var preferredShardStartIndex = 0
    private var fullOrBlockedRepos: Set<String> = []
    private var cachedDefaultBranches: [String: String] = [:]
    private var cachedReleaseIDs: [String: Int] = [:]

    private struct RepoProbeStatus {
        let exists: Bool, defaultBranch: String, sizeKB: Int, isDisabledOrLocked: Bool
    }

    private func probeRepository(repoName: String, token: String) async throws -> RepoProbeStatus {
        let url = URL(string: "https://api.github.com/repos/\(ChatBackendConfig.mediaUploadOwner)/\(repoName)")!
        let req = try GitHubAPI.request(url, token: token, timeout: 15)
        let (data, res) = try await URLSession.shared.data(for: req)
        guard (res as? HTTPURLResponse)?.statusCode == 200,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return RepoProbeStatus(exists: false, defaultBranch: "main", sizeKB: 0, isDisabledOrLocked: false)
        }
        let branch = (json["default_branch"] as? String) ?? "main"
        cachedDefaultBranches[repoName] = branch
        let locked = ((json["archived"] as? Bool) ?? false) || ((json["disabled"] as? Bool) ?? false)
        return RepoProbeStatus(exists: true, defaultBranch: branch, sizeKB: (json["size"] as? Int) ?? 0, isDisabledOrLocked: locked)
    }

    private func createRepositoryAutomatically(repoName: String, token: String) async throws -> String {
        let req = try GitHubAPI.request(
            URL(string: "https://api.github.com/user/repos")!,
            method: "POST", token: token, timeout: 25,
            body: ["name": repoName, "description": "Q&A media storage shard", "private": false, "auto_init": true]
        )
        let (data, res) = try await URLSession.shared.data(for: req)
        guard let http = res as? HTTPURLResponse else {
            throw NSError(domain: "MediaShard", code: -1, userInfo: [NSLocalizedDescriptionKey: "Mất kết nối khi khởi tạo phân vùng lưu trữ."])
        }
        if http.statusCode == 201 || http.statusCode == 200 {
            let branch = ((try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["default_branch"] as? String) ?? "main"
            cachedDefaultBranches[repoName] = branch
            try? await Task.sleep(nanoseconds: 800_000_000)
            return branch
        }
        if http.statusCode == 422 {
            let probed = try await probeRepository(repoName: repoName, token: token)
            if probed.exists { return probed.defaultBranch }
        }
        throw NSError(domain: "MediaShard", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: "Không thể mở rộng phân vùng lưu trữ đám mây."])
    }

    private func resolveOrCreateReleaseID(repoName: String, defaultBranch: String, token: String) async throws -> Int {
        if let cached = cachedReleaseIDs[repoName] { return cached }
        let owner = ChatBackendConfig.mediaUploadOwner, tag = ChatBackendConfig.mediaReleaseTag
        let getReq = try GitHubAPI.request(URL(string: "https://api.github.com/repos/\(owner)/\(repoName)/releases/tags/\(tag)")!, token: token)
        let (getData, getRes) = try await URLSession.shared.data(for: getReq)
        if (getRes as? HTTPURLResponse)?.statusCode == 200,
           let id = (try? JSONSerialization.jsonObject(with: getData) as? [String: Any])?["id"] as? Int {
            cachedReleaseIDs[repoName] = id
            return id
        }
        let postReq = try GitHubAPI.request(
            URL(string: "https://api.github.com/repos/\(owner)/\(repoName)/releases")!,
            method: "POST", token: token,
            body: ["tag_name": tag, "target_commitish": defaultBranch, "name": "Q&A Media Storage", "body": "Large media storage.", "draft": false, "prerelease": false]
        )
        let (postData, postRes) = try await URLSession.shared.data(for: postReq)
        if let http = postRes as? HTTPURLResponse, (200...299).contains(http.statusCode),
           let id = (try? JSONSerialization.jsonObject(with: postData) as? [String: Any])?["id"] as? Int {
            cachedReleaseIDs[repoName] = id
            return id
        }
        throw NSError(domain: "MediaRelease", code: -10, userInfo: [NSLocalizedDescriptionKey: "Không khởi tạo được luồng tải tệp dung lượng lớn."])
    }

    func uploadAttachment(attachment: PendingChatAttachment, senderName: String) async throws -> String {
        guard attachment.fileSize <= Int64(ChatBackendConfig.maxAttachmentBytes) else {
            throw NSError(domain: "MediaUpload", code: 413, userInfo: [NSLocalizedDescriptionKey: "Tệp hoặc video vượt quá 100MB. Vui lòng chọn dung lượng từ 100MB trở xuống."])
        }
        var token = try await NetlifyUnknowTokenResolver.shared.resolveGitHubToken()
        let candidates = ChatBackendConfig.allCandidateMediaRepos
        let uniqueFileName = "\(Int64(Date().timeIntervalSince1970 * 1000))_\(UUID().uuidString.prefix(5).lowercased())_\(Self.sanitizeFileName(attachment.fileName))"
        var lastError: Error?

        for index in preferredShardStartIndex..<candidates.count {
            let repoName = candidates[index]
            if fullOrBlockedRepos.contains(repoName) { continue }
            do {
                let status = try await probeRepository(repoName: repoName, token: token)
                let activeBranch: String
                if status.exists {
                    if status.isDisabledOrLocked || status.sizeKB >= ChatBackendConfig.repoSoftLimitKB {
                        fullOrBlockedRepos.insert(repoName)
                        preferredShardStartIndex = max(preferredShardStartIndex, index + 1)
                        continue
                    }
                    activeBranch = status.defaultBranch
                } else {
                    activeBranch = try await createRepositoryAutomatically(repoName: repoName, token: token)
                }

                let uploadedURL: String
                if attachment.kind == .video || attachment.fileSize >= Int64(directContentsLimitBytes) || attachment.data == nil {
                    uploadedURL = try await streamLargeBinaryToRelease(repoName: repoName, defaultBranch: activeBranch, attachment: attachment, uniqueFileName: uniqueFileName, token: &token)
                } else if let smallData = attachment.data {
                    do {
                        uploadedURL = try await uploadSmallDataToUserFolder(repoName: repoName, branch: activeBranch, data: smallData, uniqueFileName: uniqueFileName, senderName: senderName, token: &token)
                    } catch {
                        uploadedURL = try await streamLargeBinaryToRelease(repoName: repoName, defaultBranch: activeBranch, attachment: attachment, uniqueFileName: uniqueFileName, token: &token)
                    }
                } else {
                    throw NSError(domain: "MediaUpload", code: -3, userInfo: [NSLocalizedDescriptionKey: "Dữ liệu đính kèm rỗng."])
                }
                preferredShardStartIndex = index
                return uploadedURL
            } catch let err as NSError {
                lastError = err
                if [403, 404, 409, 413, 422, 500, 502, 503, 507, -10].contains(err.code) && index < candidates.count - 1 {
                    fullOrBlockedRepos.insert(repoName)
                    preferredShardStartIndex = index + 1
                    continue
                }
                throw err
            }
        }
        throw lastError ?? NSError(domain: "MediaUpload", code: 507, userInfo: [NSLocalizedDescriptionKey: "Bộ nhớ đám mây hiện đã đầy, vui lòng thử lại sau."])
    }

    private func streamLargeBinaryToRelease(repoName: String, defaultBranch: String, attachment: PendingChatAttachment, uniqueFileName: String, token: inout String) async throws -> String {
        let fileURLToStream: URL
        var tempCreatedURL: URL?
        if let existingURL = attachment.fileURL {
            fileURLToStream = existingURL
        } else if let rawData = attachment.data {
            let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(uniqueFileName)
            try rawData.write(to: tmp)
            fileURLToStream = tmp
            tempCreatedURL = tmp
        } else {
            throw NSError(domain: "MediaUpload", code: -4, userInfo: [NSLocalizedDescriptionKey: "Không đọc được tệp tạm trên thiết bị."])
        }
        defer { if let tmp = tempCreatedURL { try? FileManager.default.removeItem(at: tmp) } }

        let owner = ChatBackendConfig.mediaUploadOwner
        for attempt in 0..<2 {
            let releaseID = try await resolveOrCreateReleaseID(repoName: repoName, defaultBranch: defaultBranch, token: token)
            var comps = URLComponents(string: "https://uploads.github.com/repos/\(owner)/\(repoName)/releases/\(releaseID)/assets")!
            comps.queryItems = [URLQueryItem(name: "name", value: uniqueFileName)]

            var req = try GitHubAPI.request(comps.url!, method: "POST", token: token, timeout: 600, contentType: Self.mimeType(for: uniqueFileName))
            req.setValue("\(attachment.fileSize)", forHTTPHeaderField: "Content-Length")

            let (resData, response) = try await URLSession.shared.upload(for: req, fromFile: fileURLToStream)
            guard let http = response as? HTTPURLResponse else {
                throw NSError(domain: "MediaUpload", code: -1, userInfo: [NSLocalizedDescriptionKey: "Mất kết nối mạng khi đang tải tệp lên."])
            }
            if http.statusCode == 201 || http.statusCode == 200 {
                if let url = (try? JSONSerialization.jsonObject(with: resData) as? [String: Any])?["browser_download_url"] as? String, !url.isEmpty {
                    return url
                }
                return "https://github.com/\(owner)/\(repoName)/releases/download/\(ChatBackendConfig.mediaReleaseTag)/\(uniqueFileName)"
            } else if http.statusCode == 401 && attempt == 0 {
                cachedReleaseIDs.removeValue(forKey: repoName)
                await NetlifyUnknowTokenResolver.shared.invalidateToken()
                token = try await NetlifyUnknowTokenResolver.shared.resolveGitHubToken(forceRefresh: true)
            } else {
                throw NSError(domain: "MediaUpload", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: "Máy chủ lưu trữ từ chối tệp này. Vui lòng thử lại."])
            }
        }
        throw NSError(domain: "MediaUpload", code: -2, userInfo: [NSLocalizedDescriptionKey: "Tải tệp lên không thành công."])
    }

    private func uploadSmallDataToUserFolder(repoName: String, branch: String, data: Data, uniqueFileName: String, senderName: String, token: inout String) async throws -> String {
        let owner = ChatBackendConfig.mediaUploadOwner
        let encoded = uniqueFileName.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? uniqueFileName
        let folder = ChatBackendConfig.mediaUploadFolder.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let repoPath = folder.isEmpty ? encoded : "\(folder)/\(encoded)"
        let apiURL = URL(string: "https://api.github.com/repos/\(owner)/\(repoName)/contents/\(repoPath)")!

        for attempt in 0..<2 {
            let putReq = try GitHubAPI.request(
                apiURL, method: "PUT", token: token, timeout: 90,
                body: ["message": "Upload \(uniqueFileName) by \(senderName)", "content": data.base64EncodedString(), "branch": branch]
            )
            let (resData, response) = try await URLSession.shared.data(for: putReq)
            guard let http = response as? HTTPURLResponse else {
                throw NSError(domain: "MediaUpload", code: -1, userInfo: [NSLocalizedDescriptionKey: "Mất kết nối mạng khi tải ảnh lên."])
            }
            if http.statusCode == 200 || http.statusCode == 201 {
                if let contentObj = (try? JSONSerialization.jsonObject(with: resData) as? [String: Any])?["content"] as? [String: Any],
                   let downloadURL = contentObj["download_url"] as? String, !downloadURL.isEmpty {
                    return downloadURL
                }
                return "https://raw.githubusercontent.com/\(owner)/\(repoName)/\(branch)/\(repoPath)"
            } else if http.statusCode == 401 && attempt == 0 {
                await NetlifyUnknowTokenResolver.shared.invalidateToken()
                token = try await NetlifyUnknowTokenResolver.shared.resolveGitHubToken(forceRefresh: true)
            } else {
                throw NSError(domain: "MediaUpload", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: "Không thể lưu hình ảnh lên đám mây."])
            }
        }
        throw NSError(domain: "MediaUpload", code: -2, userInfo: [NSLocalizedDescriptionKey: "Tải ảnh lên thất bại."])
    }

    private static func mimeType(for fileName: String) -> String {
        switch (fileName as NSString).pathExtension.lowercased() {
        case "mp4", "m4v": return "video/mp4"
        case "mov": return "video/quicktime"
        case "webm": return "video/webm"
        case "jpg", "jpeg": return "image/jpeg"
        case "png": return "image/png"
        case "gif": return "image/gif"
        case "pdf": return "application/pdf"
        case "zip": return "application/zip"
        default: return "application/octet-stream"
        }
    }

    private static func sanitizeFileName(_ name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "file.bin" }
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "._-"))
        return String(String(trimmed.unicodeScalars.map { allowed.contains($0) ? Character($0) : Character("_") }).suffix(65))
    }
}

fileprivate struct GitHubFileResponse: Decodable {
    let sha: String
    let content: String?
    let encoding: String?
}

fileprivate enum ChatMessagesDiskCache {
    private struct PersistedSnapshot: Codable {
        let etag: String?
        let sha: String?
        let messages: [LiveChatMessage]
    }

    private static let ioLock = NSLock()

    private static var cacheFileURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let folder = base.appendingPathComponent("VerifiedQAChatCache", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent("qa_chat_cache_v1.json")
    }

    static func loadSnapshot() -> (messages: [LiveChatMessage], etag: String?, sha: String?) {
        ioLock.withLock {
            guard let data = try? Data(contentsOf: cacheFileURL),
                  let decoded = try? JSONDecoder().decode(PersistedSnapshot.self, from: data) else {
                return ([], nil, nil)
            }
            let valid = decoded.messages
                .filter { $0.isDeleted != true }
                .sorted { $0.timestampMs < $1.timestampMs }
            return (valid, decoded.etag, decoded.sha)
        }
    }

    static func saveSnapshot(messages: [LiveChatMessage], etag: String?, sha: String?) {
        let valid = messages
            .filter { $0.isDeleted != true }
            .sorted { $0.timestampMs < $1.timestampMs }
        let trimmed = valid.count > ChatBackendConfig.maxStoredMessages
            ? Array(valid.suffix(ChatBackendConfig.maxStoredMessages))
            : valid
        let snapshot = PersistedSnapshot(etag: etag, sha: sha, messages: trimmed)

        Task.detached(priority: .utility) {
            guard let data = try? JSONEncoder().encode(snapshot) else { return }
            Self.ioLock.withLock {
                try? data.write(to: Self.cacheFileURL, options: .atomic)
            }
        }
    }
}

fileprivate actor GitHubChatTxtRepository {
    static let shared = GitHubChatTxtRepository()

    private var lastETag: String?
    private var lastKnownSHA: String?
    private var cachedMessages: [LiveChatMessage] = []

    private init() {
        let disk = ChatMessagesDiskCache.loadSnapshot()
        self.cachedMessages = disk.messages
        self.lastETag = disk.etag
        self.lastKnownSHA = disk.sha
    }

    private func persistCurrentState() {
        ChatMessagesDiskCache.saveSnapshot(
            messages: cachedMessages,
            etag: lastETag,
            sha: lastKnownSHA
        )
    }

    private var contentsBaseURL: URL {
        URL(string: "https://api.github.com/repos/\(ChatBackendConfig.storageOwner)/\(ChatBackendConfig.chatRepo)/contents/\(ChatBackendConfig.chatFilePath)")!
    }
    private var contentsAPIURL: URL {
        var comps = URLComponents(url: contentsBaseURL, resolvingAgainstBaseURL: false)!
        comps.queryItems = [URLQueryItem(name: "ref", value: ChatBackendConfig.chatBranch)]
        return comps.url!
    }
    private var rawFallbackURL: URL {
        URL(string: "https://raw.githubusercontent.com/\(ChatBackendConfig.storageOwner)/\(ChatBackendConfig.chatRepo)/\(ChatBackendConfig.chatBranch)/\(ChatBackendConfig.chatFilePath)?t=\(Int(Date().timeIntervalSince1970))")!
    }

    func fetchMessages(forceIgnoreETag: Bool = false) async throws -> [LiveChatMessage] {
        var token = try? await NetlifyUnknowTokenResolver.shared.resolveGitHubToken()
        for attempt in 0..<2 {
            var apiReq = try GitHubAPI.request(contentsAPIURL, token: token, cachePolicy: .reloadIgnoringLocalAndRemoteCacheData)
            if !forceIgnoreETag, let etag = lastETag, !cachedMessages.isEmpty {
                apiReq.setValue(etag, forHTTPHeaderField: "If-None-Match")
            }

            if let (data, response) = try? await URLSession.shared.data(for: apiReq),
               let http = response as? HTTPURLResponse {

                if http.statusCode == 304 {
                    return cachedMessages
                } else if http.statusCode == 200 {
                    if let newETag = http.value(forHTTPHeaderField: "ETag") { lastETag = newETag }
                    let fileObj = try JSONDecoder().decode(GitHubFileResponse.self, from: data)
                    lastKnownSHA = fileObj.sha
                    let decodedContent: String
                    if let content = fileObj.content, !content.isEmpty {
                        decodedContent = Self.decodeGitHubBase64(content)
                    } else {
                        var rawApiReq = try GitHubAPI.request(contentsAPIURL, token: token, cachePolicy: .reloadIgnoringLocalAndRemoteCacheData)
                        rawApiReq.setValue("application/vnd.github.raw+json", forHTTPHeaderField: "Accept")
                        let (rawBytes, _) = try await URLSession.shared.data(for: rawApiReq)
                        decodedContent = String(data: rawBytes, encoding: .utf8) ?? ""
                    }
                    cachedMessages = Self.parseChatTxt(decodedContent)
                    persistCurrentState()
                    return cachedMessages
                } else if (http.statusCode == 401 || http.statusCode == 403) && attempt == 0 {
                    await NetlifyUnknowTokenResolver.shared.invalidateToken()
                    token = try? await NetlifyUnknowTokenResolver.shared.resolveGitHubToken(forceRefresh: true)
                    continue
                } else if http.statusCode == 404 {
                    if token == nil && attempt == 0 {
                        token = try? await NetlifyUnknowTokenResolver.shared.resolveGitHubToken(forceRefresh: true)
                        continue
                    }
                    lastETag = nil
                    lastKnownSHA = nil
                    cachedMessages = []
                    persistCurrentState()
                    return []
                }
            }
            break
        }

        var rawReq = URLRequest(url: rawFallbackURL, cachePolicy: .reloadIgnoringLocalAndRemoteCacheData, timeoutInterval: 15)
        rawReq.httpMethod = "GET"

        if let (rawData, rawRes) = try? await URLSession.shared.data(for: rawReq),
           let http = rawRes as? HTTPURLResponse,
           http.statusCode == 200,
           let rawText = String(data: rawData, encoding: .utf8) {
            let parsed = Self.parseChatTxt(rawText)
            let latestCachedTs = cachedMessages.last?.timestampMs ?? 0
            let latestParsedTs = parsed.last?.timestampMs ?? 0
            if cachedMessages.isEmpty || latestParsedTs >= latestCachedTs {
                cachedMessages = parsed
                persistCurrentState()
            }
            return cachedMessages
        }

        throw NSError(domain: "ChatSync", code: -1009, userInfo: [NSLocalizedDescriptionKey: "Chưa kết nối được máy chủ đồng bộ."])
    }

    func mutateChatTxt(commitMessage: String, mutator: @Sendable ([LiveChatMessage]) -> [LiveChatMessage]) async throws -> [LiveChatMessage] {
        var token = try await NetlifyUnknowTokenResolver.shared.resolveGitHubToken()
        for attempt in 0..<3 {
            let currentSnapshot = try await fetchLatestContentAndSHA(token: token)
            var updatedList = mutator(currentSnapshot.messages).sorted { $0.timestampMs < $1.timestampMs }
            if updatedList.count > ChatBackendConfig.maxStoredMessages {
                updatedList = Array(updatedList.suffix(ChatBackendConfig.maxStoredMessages))
            }

            var body: [String: Any] = [
                "message": commitMessage,
                "content": Data(Self.serializeChatTxt(updatedList).utf8).base64EncodedString(),
                "branch": ChatBackendConfig.chatBranch
            ]
            if let sha = currentSnapshot.sha { body["sha"] = sha }

            let putReq = try GitHubAPI.request(contentsBaseURL, method: "PUT", token: token, body: body)
            let (resData, res) = try await URLSession.shared.data(for: putReq)
            guard let http = res as? HTTPURLResponse else {
                throw NSError(domain: "ChatSync", code: -1, userInfo: [NSLocalizedDescriptionKey: "Mất kết nối mạng tới máy chủ trò chuyện."])
            }

            if http.statusCode == 200 || http.statusCode == 201 {
                if let newSHA = ((try? JSONSerialization.jsonObject(with: resData) as? [String: Any])?["content"] as? [String: Any])?["sha"] as? String {
                    lastKnownSHA = newSHA
                }
                lastETag = nil
                cachedMessages = updatedList
                persistCurrentState()
                return updatedList
            } else if http.statusCode == 409 || http.statusCode == 422 {
                try? await Task.sleep(nanoseconds: UInt64(250_000_000 * (attempt + 1)))
            } else if http.statusCode == 401 {
                await NetlifyUnknowTokenResolver.shared.invalidateToken()
                token = try await NetlifyUnknowTokenResolver.shared.resolveGitHubToken(forceRefresh: true)
            } else {
                throw NSError(domain: "ChatSync", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: "Máy chủ chưa thể lưu tin nhắn lúc này. Vui lòng thử lại."])
            }
        }
        throw NSError(domain: "ChatSync", code: 409, userInfo: [NSLocalizedDescriptionKey: "Đang có nhiều người gửi cùng lúc, vui lòng bấm gửi lại."])
    }

    private func fetchLatestContentAndSHA(token: String) async throws -> (messages: [LiveChatMessage], sha: String?) {
        let req = try GitHubAPI.request(contentsAPIURL, token: token, cachePolicy: .reloadIgnoringLocalAndRemoteCacheData)
        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse else { return (cachedMessages, lastKnownSHA) }
        if http.statusCode == 404 { return ([], nil) }
        if http.statusCode == 200 {
            let fileObj = try JSONDecoder().decode(GitHubFileResponse.self, from: data)
            return (Self.parseChatTxt(Self.decodeGitHubBase64(fileObj.content ?? "")), fileObj.sha)
        }
        return (cachedMessages, lastKnownSHA)
    }

    private static func decodeGitHubBase64(_ rawBase64: String) -> String {
        let cleaned = rawBase64.replacingOccurrences(of: "\n", with: "").replacingOccurrences(of: "\r", with: "")
        guard let data = Data(base64Encoded: cleaned), let text = String(data: data, encoding: .utf8) else { return "" }
        return text
    }

    static func parseChatTxt(_ content: String) -> [LiveChatMessage] {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        let decoder = JSONDecoder()
        if trimmed.hasPrefix("["), let data = trimmed.data(using: .utf8),
           let array = try? decoder.decode([LiveChatMessage].self, from: data) {
            return array.filter { $0.isDeleted != true }.sorted { $0.timestampMs < $1.timestampMs }
        }
        return trimmed.components(separatedBy: .newlines).compactMap { line in
            let clean = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard clean.hasPrefix("{"), let data = clean.data(using: .utf8),
                  let msg = try? decoder.decode(LiveChatMessage.self, from: data), msg.isDeleted != true else { return nil }
            return msg
        }.sorted { $0.timestampMs < $1.timestampMs }
    }

    static func serializeChatTxt(_ messages: [LiveChatMessage]) -> String {
        let encoder = JSONEncoder()
        let lines = messages.compactMap { msg -> String? in
            guard msg.isDeleted != true, let data = try? encoder.encode(msg) else { return nil }
            return String(data: data, encoding: .utf8)
        }
        return lines.isEmpty ? "" : lines.joined(separator: "\n") + "\n"
    }
}

fileprivate enum OAuthPKCEHelper {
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

fileprivate extension Data {
    func base64URLEncodedString() -> String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}

fileprivate final class GoogleAuthWindowAnchorProvider: NSObject, ASWebAuthenticationPresentationContextProviding {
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

fileprivate enum ChatImagePreparer {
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
}

fileprivate enum LocalVideoPreparationHelper {
    static func processTempVideo(
        tempURL: URL,
        baseName: String,
        sizeErrorMessage: String,
        fallbackErrorMessage: String,
        onSuccess: @escaping @MainActor (URL, Int64, String, UIImage?) -> Void,
        onError: @escaping @MainActor (String) -> Void
    ) {
        Task {
            do {
                let converted = try await ChatVideoTranscoder.convertToStreamableMP4(sourceURL: tempURL)
                if converted.url != tempURL { try? FileManager.default.removeItem(at: tempURL) }
                if converted.size > Int64(ChatBackendConfig.maxAttachmentBytes) {
                    try? FileManager.default.removeItem(at: converted.url)
                    await onError(sizeErrorMessage)
                    return
                }
                let thumb = GuideImageCacheManager.generateLocalVideoThumbnail(fileURL: converted.url)
                let cleanBase = (baseName as NSString).deletingPathExtension
                await onSuccess(converted.url, converted.size, "\(cleanBase.isEmpty ? "video" : cleanBase).mp4", thumb)
            } catch {
                try? FileManager.default.removeItem(at: tempURL)
                await onError(SafeUIMessageSanitizer.clean(error.localizedDescription, fallback: fallbackErrorMessage))
            }
        }
    }
}

fileprivate struct ChatMediaLibraryPickerSheet: UIViewControllerRepresentable {
    enum MediaFilterMode { case imageOnly, videoOnly }

    let filterMode: MediaFilterMode
    var onBeginPreparingVideo: () -> Void
    var onSelectImage: (UIImage, String) -> Void
    var onSelectVideo: (URL, Int64, String, UIImage?) -> Void
    var onError: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIViewController(context: Context) -> PHPickerViewController {
        var config = PHPickerConfiguration(photoLibrary: .shared())
        config.filter = (filterMode == .imageOnly) ? .images : .videos
        config.selectionLimit = 1
        config.preferredAssetRepresentationMode = .current
        let picker = PHPickerViewController(configuration: config)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: PHPickerViewController, context: Context) {}

    final class Coordinator: NSObject, PHPickerViewControllerDelegate {
        let parent: ChatMediaLibraryPickerSheet
        init(parent: ChatMediaLibraryPickerSheet) { self.parent = parent }

        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            picker.dismiss(animated: true)
            guard let provider = results.first?.itemProvider else { return }

            if parent.filterMode == .videoOnly || provider.hasItemConformingToTypeIdentifier(UTType.movie.identifier) {
                DispatchQueue.main.async { self.parent.onBeginPreparingVideo() }
                let suggested = provider.suggestedName ?? "video"
                provider.loadFileRepresentation(forTypeIdentifier: UTType.movie.identifier) { [weak self] tempURL, error in
                    guard let self else { return }
                    guard let sourceURL = tempURL, error == nil else {
                        DispatchQueue.main.async { self.parent.onError("Không thể đọc video đã chọn.") }
                        return
                    }
                    let rawCopy = FileManager.default.temporaryDirectory.appendingPathComponent("raw_\(UUID().uuidString).\(sourceURL.pathExtension.isEmpty ? "mov" : sourceURL.pathExtension)")
                    do { try FileManager.default.copyItem(at: sourceURL, to: rawCopy) } catch {
                        DispatchQueue.main.async { self.parent.onError("Không thể sao chép video tạm.") }
                        return
                    }
                    LocalVideoPreparationHelper.processTempVideo(
                        tempURL: rawCopy, baseName: suggested,
                        sizeErrorMessage: "Video sau khi chuẩn hóa vượt quá 100MB. Vui lòng chọn video ngắn hơn.",
                        fallbackErrorMessage: "Không thể chuẩn hóa video để phát.",
                        onSuccess: self.parent.onSelectVideo,
                        onError: self.parent.onError
                    )
                }
                return
            }

            if provider.canLoadObject(ofClass: UIImage.self) {
                let suggested = provider.suggestedName ?? "photo"
                provider.loadObject(ofClass: UIImage.self) { [weak self] object, _ in
                    guard let self, let image = object as? UIImage else { return }
                    DispatchQueue.main.async { self.parent.onSelectImage(image, "\(suggested).jpg") }
                }
            }
        }
    }
}

fileprivate struct ChatDocumentPickerSheet: UIViewControllerRepresentable {
    var onBeginPreparingVideo: () -> Void
    var onSelectFile: (URL, Int64, String, UIImage?, Bool) -> Void
    var onError: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.item, .data, .content], asCopy: true)
        picker.allowsMultipleSelection = false
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        let parent: ChatDocumentPickerSheet
        init(parent: ChatDocumentPickerSheet) { self.parent = parent }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            guard let url = urls.first else { return }
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }

            do {
                let safeTempURL = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString)_\(url.lastPathComponent)")
                if FileManager.default.fileExists(atPath: safeTempURL.path) { try? FileManager.default.removeItem(at: safeTempURL) }
                try FileManager.default.copyItem(at: url, to: safeTempURL)

                let actualSize = ((try? FileManager.default.attributesOfItem(atPath: safeTempURL.path))?[.size] as? Int64) ?? 0
                let fileName = url.lastPathComponent, ext = url.pathExtension.lowercased()

                if ["mp4", "mov", "m4v", "webm"].contains(ext) {
                    parent.onBeginPreparingVideo()
                    LocalVideoPreparationHelper.processTempVideo(
                        tempURL: safeTempURL, baseName: fileName,
                        sizeErrorMessage: "Video vượt quá giới hạn 100MB.",
                        fallbackErrorMessage: "Không thể chuẩn hóa tệp video đã chọn.",
                        onSuccess: { url, size, name, thumb in self.parent.onSelectFile(url, size, name, thumb, true) },
                        onError: parent.onError
                    )
                    return
                }

                if actualSize > Int64(ChatBackendConfig.maxAttachmentBytes) {
                    try? FileManager.default.removeItem(at: safeTempURL)
                    parent.onError("Tệp vượt quá giới hạn 100MB. Vui lòng chọn tệp nhỏ hơn.")
                    return
                }

                if ["jpg", "jpeg", "png", "webp", "heic", "gif"].contains(ext),
                   actualSize < 15 * 1024 * 1024,
                   let data = try? Data(contentsOf: safeTempURL), let img = UIImage(data: data) {
                    parent.onSelectFile(safeTempURL, actualSize, fileName, img, false)
                } else {
                    parent.onSelectFile(safeTempURL, actualSize, fileName, nil, false)
                }
            } catch {
                parent.onError("Không thể đọc tệp đã chọn.")
            }
        }
    }
}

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
    @Published var isPreparingLocalMedia: Bool = false
    @Published var uploadStatusText: String? = nil
    @Published var errorBanner: String? = nil

    private var webAuthSession: ASWebAuthenticationSession?
    private var syncPollingTask: Task<Void, Never>?
    private var instantPingStreamTask: Task<Void, Never>?
    private var lastSentTime: Date = .distantPast
    private let clientInstanceID = UUID().uuidString

    init() {
        self.currentUser = ChatKeychainStore.loadUser()
        let cached = ChatMessagesDiskCache.loadSnapshot().messages
        if !cached.isEmpty {
            self.messages = cached
        }
    }

    var canSendCurrentInput: Bool {
        if isSending || isPreparingLocalMedia { return false }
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
            errorBanner = "Chưa cấu hình đăng nhập Google hợp lệ."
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
                    self.errorBanner = "Xác thực đăng nhập Google bị gián đoạn."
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
        clearPendingAttachment()
        replyingTo = nil
        setVerifiedUser(nil)
    }

    func markBeginPreparingVideo() {
        isPreparingLocalMedia = true
        uploadStatusText = "Đang tối ưu video sang chuẩn MP4 phát mượt..."
        errorBanner = nil
    }

    func attachPickedImage(_ image: UIImage, fileName: String) {
        isPreparingLocalMedia = true
        uploadStatusText = "Đang tối ưu hình ảnh..."
        errorBanner = nil

        Task {
            let compressed = await Task.detached(priority: .userInitiated) {
                ChatImagePreparer.compressForUpload(image)
            }.value

            self.isPreparingLocalMedia = false
            self.uploadStatusText = nil

            guard let compressed else {
                self.errorBanner = "Không thể xử lý ảnh đã chọn."
                return
            }
            self.clearPendingAttachment()
            self.errorBanner = nil
            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                self.pendingAttachment = PendingChatAttachment(
                    kind: .image,
                    data: compressed,
                    fileURL: nil,
                    fileSize: Int64(compressed.count),
                    fileName: fileName,
                    previewImage: image
                )
            }
        }
    }

    func attachPickedVideo(fileURL: URL, fileSize: Int64, fileName: String, thumbnail: UIImage?) {
        isPreparingLocalMedia = false
        uploadStatusText = nil
        clearPendingAttachment()
        errorBanner = nil
        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
            pendingAttachment = PendingChatAttachment(
                kind: .video,
                data: nil,
                fileURL: fileURL,
                fileSize: fileSize,
                fileName: fileName,
                previewImage: thumbnail
            )
        }
    }

    func attachPickedDocument(fileURL: URL, fileSize: Int64, fileName: String, previewImage: UIImage?, isVideo: Bool) {
        isPreparingLocalMedia = false
        uploadStatusText = nil

        if isVideo {
            attachPickedVideo(fileURL: fileURL, fileSize: fileSize, fileName: fileName, thumbnail: previewImage)
            return
        }

        if let preview = previewImage {
            try? FileManager.default.removeItem(at: fileURL)
            attachPickedImage(preview, fileName: fileName)
        } else {
            clearPendingAttachment()
            errorBanner = nil
            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                pendingAttachment = PendingChatAttachment(
                    kind: .file,
                    data: nil,
                    fileURL: fileURL,
                    fileSize: fileSize,
                    fileName: fileName,
                    previewImage: nil
                )
            }
        }
    }

    func startConnection() {
        guard syncPollingTask == nil else { return }
        if messages.isEmpty {
            let cached = ChatMessagesDiskCache.loadSnapshot().messages
            if !cached.isEmpty {
                messages = cached
            }
        }
        isLoadingHistory = messages.isEmpty

        syncPollingTask = Task { [weak self] in
            guard let self = self else { return }

            while !Task.isCancelled {
                do {
                    let loaded = try await GitHubChatTxtRepository.shared.fetchMessages()
                    self.applyLoadedMessages(loaded)
                    self.isConnected = true
                    self.isLoadingHistory = false
                } catch {
                    self.isConnected = false
                    self.isLoadingHistory = false
                }
                try? await Task.sleep(nanoseconds: 25_000_000_000)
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
                                  (env["event"] as? String) == "message" else {
                                continue
                            }
                            if let msgPayload = env["message"] as? String,
                               msgPayload == "sync:\(self.clientInstanceID)" {
                                continue
                            }
                            if let loaded = try? await GitHubChatTxtRepository.shared.fetchMessages(forceIgnoreETag: true) {
                                self.applyLoadedMessages(loaded)
                            }
                        }
                    } else {
                        try? await Task.sleep(nanoseconds: 5_000_000_000)
                    }
                } catch {
                    if Task.isCancelled { break }
                    try? await Task.sleep(nanoseconds: 5_000_000_000)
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

    private func broadcastInstantSignal(_ msg: LiveChatMessage) async {
        guard let url = URL(string: "https://ntfy.sh/\(ChatBackendConfig.realtimePingTopic)") else { return }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.httpBody = Data("sync:\(clientInstanceID)".utf8)
        _ = try? await URLSession.shared.data(for: req)
    }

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
                        self.uploadStatusText = "Đang tải hình ảnh lên..."
                    case .video:
                        self.uploadStatusText = "Đang tải video (\(att.formattedSize)) lên..."
                    case .file:
                        self.uploadStatusText = "Đang tải tệp (\(att.formattedSize)) lên..."
                    }

                    let remoteURL = try await GitHubMediaUploader.shared.uploadAttachment(
                        attachment: att,
                        senderName: cleanSenderName
                    )

                    if let tempURL = att.fileURL {
                        if att.kind == .video {
                            ChatVideoDiskCache.shared.cacheUploadedLocalVideo(from: tempURL, forRemoteURL: remoteURL)
                        }
                        try? FileManager.default.removeItem(at: tempURL)
                    }

                    if let preview = att.previewImage {
                        if att.kind == .video {
                            GuideImageCacheManager.shared.storeImage(preview, for: "vid_thumb_\(remoteURL)")
                        } else {
                            GuideImageCacheManager.shared.storeImage(preview, for: remoteURL)
                        }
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

                let savedList = try await GitHubChatTxtRepository.shared.mutateChatTxt(
                    commitMessage: "Msg from \(cleanSenderName)"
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
                self.errorBanner = SafeUIMessageSanitizer.clean(error.localizedDescription)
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
                    commitMessage: "Delete \(msg.id)"
                ) { existing in
                    existing.filter { $0.id != msg.id }
                }
                self.applyLoadedMessages(updated)

                var tombstone = msg
                tombstone.isDeleted = true
                await self.broadcastInstantSignal(tombstone)
            } catch {
                self.errorBanner = "Không thu hồi được tin nhắn lúc này."
            }
        }
    }
}

fileprivate struct QAForumErrorBannerView: SwiftUI.View {
    @Binding var vmError: String?
    @State private var downloadError: String? = nil

    var body: some SwiftUI.View {
        Group {
            if let err = vmError ?? downloadError {
                HStack(spacing: 8) {
                    SwiftUI.Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(CSSTheme.red)
                    SwiftUI.Text(SafeUIMessageSanitizer.clean(err))
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(CSSTheme.red)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    SwiftUI.Button {
                        vmError = nil
                        DirectAttachmentDownloadManager.shared.errorMessage = nil
                    } label: {
                        SwiftUI.Image(systemName: "xmark.circle.fill")
                            .foregroundColor(CSSTheme.red.opacity(0.75))
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(CSSTheme.cardBackground.opacity(0.95))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(CSSTheme.red.opacity(0.25), lineWidth: 1))
                .padding(.horizontal, 14)
            }
        }
        .onReceive(DirectAttachmentDownloadManager.shared.$errorMessage) { newErr in
            if downloadError != newErr {
                downloadError = newErr
            }
        }
    }
}

struct GitHubQAForumView: SwiftUI.View {
    @ObservedObject var vm: GitHubRealtimeChatViewModel
    let isTabSelected: Bool
    let onTapBack: () -> Void
    let onTapSignOut: () -> Void

    @State private var showPhotoPicker = false
    @State private var showVideoPicker = false
    @State private var showDocumentPicker = false
    @State private var fullScreenImageURL: String? = nil
    @State private var inputFieldHeight: CGFloat = 38

    var body: some SwiftUI.View {
        ZStack(alignment: .top) {
            VStack(spacing: 6) {
                messagesScrollArea

                if vm.currentUser != nil {
                    composerArea
                        .padding(.horizontal, 10)
                        .padding(.bottom, 6)
                } else {
                    googleRealSignInButtonArea
                        .padding(.horizontal, 14)
                        .padding(.bottom, 8)
                }
            }

            VStack(spacing: 8) {
                floatingTopControlsRow
                QAForumErrorBannerView(vmError: $vm.errorBanner)
            }
        }
        .sheet(isPresented: $showPhotoPicker) {
            ChatMediaLibraryPickerSheet(
                filterMode: .imageOnly,
                onBeginPreparingVideo: {},
                onSelectImage: { image, name in
                    vm.attachPickedImage(image, fileName: name)
                },
                onSelectVideo: { _, _, _, _ in },
                onError: { errMsg in
                    vm.isPreparingLocalMedia = false
                    vm.uploadStatusText = nil
                    vm.errorBanner = errMsg
                }
            )
        }
        .sheet(isPresented: $showVideoPicker) {
            ChatMediaLibraryPickerSheet(
                filterMode: .videoOnly,
                onBeginPreparingVideo: {
                    vm.markBeginPreparingVideo()
                },
                onSelectImage: { _, _ in },
                onSelectVideo: { videoURL, size, name, thumb in
                    vm.attachPickedVideo(fileURL: videoURL, fileSize: size, fileName: name, thumbnail: thumb)
                },
                onError: { errMsg in
                    vm.isPreparingLocalMedia = false
                    vm.uploadStatusText = nil
                    vm.errorBanner = errMsg
                }
            )
        }
        .sheet(isPresented: $showDocumentPicker) {
            ChatDocumentPickerSheet(
                onBeginPreparingVideo: {
                    vm.markBeginPreparingVideo()
                },
                onSelectFile: { fileURL, fileSize, name, previewImg, isVideo in
                    vm.attachPickedDocument(
                        fileURL: fileURL,
                        fileSize: fileSize,
                        fileName: name,
                        previewImage: previewImg,
                        isVideo: isVideo
                    )
                },
                onError: { errMsg in
                    vm.isPreparingLocalMedia = false
                    vm.uploadStatusText = nil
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
            if isTabSelected && UIApplication.shared.applicationState != .background {
                vm.startConnection()
            }
        }
        .onChange(of: isTabSelected) { active in
            if active && UIApplication.shared.applicationState != .background {
                vm.startConnection()
            } else {
                vm.stopConnection()
                UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            if isTabSelected {
                vm.startConnection()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)) { _ in
            vm.stopConnection()
        }
        .onDisappear {
            vm.stopConnection()
        }
    }

    private var floatingTopControlsRow: some SwiftUI.View {
        HStack {
            SwiftUI.Button(action: onTapBack) {
                ZStack {
                    Circle()
                        .fill(CSSTheme.cardBackground.opacity(0.95))
                        .frame(width: 35, height: 35)
                        .overlay(
                            Circle()
                                .stroke(CSSTheme.border, lineWidth: 1.0)
                        )
                        .shadow(color: .black.opacity(0.16), radius: 6, x: 0, y: 2)

                    SwiftUI.Image(systemName: "chevron.left")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(CSSTheme.primary)
                        .offset(x: -0.5)
                }
            }
            .buttonStyle(CSSBounceButtonStyle())
            .accessibilityLabel("Quay trở lại Tổng quan")

            Spacer()

            SwiftUI.Button {
                if vm.currentUser != nil {
                    onTapSignOut()
                }
            } label: {
                ZStack {
                    Circle()
                        .fill(CSSTheme.cardBackground.opacity(vm.currentUser != nil ? 0.95 : 0.72))
                        .frame(width: 35, height: 35)
                        .overlay(
                            Circle()
                                .stroke(CSSTheme.border, lineWidth: 1.0)
                        )
                        .shadow(color: .black.opacity(0.11), radius: 6, x: 0, y: 2)

                    SwiftUI.Image(systemName: "rectangle.portrait.and.arrow.right")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(vm.currentUser != nil ? CSSTheme.red : CSSTheme.subText.opacity(0.45))
                        .offset(x: 0.5)
                }
            }
            .buttonStyle(CSSBounceButtonStyle())
            .disabled(vm.currentUser == nil)
            .accessibilityLabel("Đăng xuất")
        }
        .padding(.horizontal, 12)
        .padding(.top, 6)
    }

    private var messagesScrollArea: some SwiftUI.View {
        ScrollViewReader { proxy in
            ZStack(alignment: .top) {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 12) {
                        if vm.messages.isEmpty && !vm.isLoadingHistory {
                            emptyQAPlaceholder
                                .padding(.top, 78)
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
                                    }
                                )
                                .equatable()
                                .id(msg.id)
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.top, 46)
                    .padding(.bottom, 14)
                }
                .background(SwiftUI.Color.clear)
                .simultaneousGesture(
                    DragGesture(minimumDistance: 10).onChanged { _ in
                        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                    }
                )

                if vm.isLoadingHistory {
                    VStack(spacing: 9) {
                        ProgressView()
                            .tint(CSSTheme.primary)
                        SwiftUI.Text("Đang đồng bộ tin nhắn...")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(CSSTheme.subText)
                    }
                    .padding(16)
                    .background(CSSTheme.cardBackground.opacity(0.92))
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .shadow(color: .black.opacity(0.06), radius: 8, x: 0, y: 4)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }

                if !vm.messages.isEmpty {
                    VStack(spacing: 8) {
                        SwiftUI.Button {
                            if let firstID = vm.messages.first?.id {
                                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                withAnimation(.spring(response: 0.32, dampingFraction: 0.85)) {
                                    proxy.scrollTo(firstID, anchor: .top)
                                }
                            }
                        } label: {
                            ZStack {
                                Circle()
                                    .fill(CSSTheme.cardBackground.opacity(0.95))
                                    .frame(width: 35, height: 35)
                                    .overlay(Circle().stroke(CSSTheme.border, lineWidth: 1.0))
                                    .shadow(color: .black.opacity(0.14), radius: 5, x: 0, y: 2)

                                SwiftUI.Image(systemName: "arrow.up.to.line")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(CSSTheme.primary)
                            }
                        }
                        .buttonStyle(CSSBounceButtonStyle())
                        .accessibilityLabel("Cuộn lên trên cùng")

                        SwiftUI.Button {
                            if let lastID = vm.messages.last?.id {
                                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                withAnimation(.spring(response: 0.32, dampingFraction: 0.85)) {
                                    proxy.scrollTo(lastID, anchor: .bottom)
                                }
                            }
                        } label: {
                            ZStack {
                                Circle()
                                    .fill(CSSTheme.cardBackground.opacity(0.95))
                                    .frame(width: 35, height: 35)
                                    .overlay(Circle().stroke(CSSTheme.border, lineWidth: 1.0))
                                    .shadow(color: .black.opacity(0.14), radius: 5, x: 0, y: 2)

                                SwiftUI.Image(systemName: "arrow.down.to.line")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(CSSTheme.primary)
                            }
                        }
                        .buttonStyle(CSSBounceButtonStyle())
                        .accessibilityLabel("Cuộn xuống dưới cùng")
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    .padding(.trailing, 12)
                    .padding(.bottom, 8)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(SwiftUI.Color.clear)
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
                    .fill(
                        LinearGradient(
                            colors: [CSSTheme.primary.opacity(0.16), CSSTheme.secondary.opacity(0.16)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 68, height: 68)
                SwiftUI.Image(systemName: "bubble.left.and.exclamationmark.bubble.right.fill")
                    .font(.system(size: 27, weight: .bold))
                    .foregroundColor(CSSTheme.secondary)
            }

            SwiftUI.Text("Chưa có tin nhắn nào")
                .font(.system(size: 16.5, weight: .heavy, design: .rounded))
                .foregroundColor(CSSTheme.darkText)

            SwiftUI.Text("Hãy đặt câu hỏi, chia sẻ ảnh, video hoặc gửi tệp đính kèm (hỗ trợ tối đa 100MB).")
                .font(.system(size: 13.5, weight: .medium))
                .foregroundColor(CSSTheme.subText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 12)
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

                SwiftUI.Text(vm.isSigningIn ? "Đang xác thực Google..." : "Đăng nhập Google để trò chuyện")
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
                        showPhotoPicker = true
                    } label: {
                        Label("Chọn Ảnh từ Thư viện", systemImage: "photo.on.rectangle.angled")
                    }

                    SwiftUI.Button {
                        showVideoPicker = true
                    } label: {
                        Label("Chọn Video từ Thư viện", systemImage: "video.badge.plus")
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
                .disabled(vm.isSending || vm.isPreparingLocalMedia)
                .padding(.bottom, 1)

                MultilineExpandingTextView(
                    text: $vm.inputText,
                    dynamicHeight: $inputFieldHeight,
                    placeholder: "Nhập tin nhắn...",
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
            .background(CSSTheme.cardBackground.opacity(0.96))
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
                        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .strokeBorder(CSSTheme.mediaFrameBorderGradient, lineWidth: 2.0)
                        )

                    if att.kind == .video {
                        Circle()
                            .fill(SwiftUI.Color.black.opacity(0.55))
                            .frame(width: 22, height: 22)
                        SwiftUI.Image(systemName: "play.fill")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundColor(.white)
                            .offset(x: 0.8)
                    }
                }
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(CSSTheme.primary.opacity(0.12))
                        .frame(width: 46, height: 46)
                    SwiftUI.Image(systemName: att.kind == .video ? "film.fill" : "doc.zipper")
                        .font(.system(size: 19, weight: .bold))
                        .foregroundColor(CSSTheme.primary)
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                SwiftUI.Text(att.fileName)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(CSSTheme.darkText)
                    .lineLimit(1)

                let kindLabel = att.kind == .video ? "Video MP4" : (att.kind == .image ? "Hình ảnh" : "Tệp đính kèm")
                SwiftUI.Text("\(kindLabel) • \(att.formattedSize) • Sẵn sàng gửi")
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
        .background(CSSTheme.cardBackground.opacity(0.96))
        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).stroke(CSSTheme.border, lineWidth: 1))
    }
}

fileprivate struct LiveChatBubbleRow: SwiftUI.View, Equatable {
    let msg: LiveChatMessage
    let isMe: Bool
    let onReply: () -> Void
    let onDelete: () -> Void
    let onTapImage: (String) -> Void

    static func == (lhs: LiveChatBubbleRow, rhs: LiveChatBubbleRow) -> Bool {
        lhs.msg == rhs.msg && lhs.isMe == rhs.isMe
    }

    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm • dd/MM"
        return f
    }()

    private var hasText: Bool {
        !msg.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var isVideoAttachment: Bool {
        guard let url = msg.attachmentURL, !url.isEmpty else { return false }
        if msg.attachmentType == "video" { return true }
        let lower = url.lowercased()
        return lower.hasSuffix(".mp4") || lower.hasSuffix(".mov") || lower.hasSuffix(".m4v") || lower.hasSuffix(".webm")
    }

    private var isImageAttachment: Bool {
        guard let url = msg.attachmentURL, !url.isEmpty, !isVideoAttachment else { return false }
        if msg.attachmentType == "image" { return true }
        let lower = url.lowercased()
        return lower.hasSuffix(".jpg") || lower.hasSuffix(".jpeg") || lower.hasSuffix(".png") || lower.hasSuffix(".webp") || lower.hasSuffix(".gif")
    }

    private var isFileAttachment: Bool {
        guard let url = msg.attachmentURL, !url.isEmpty else { return false }
        return !isImageAttachment && !isVideoAttachment
    }

    var body: some SwiftUI.View {
        let displaySender = msg.cleanDisplayName
        let isMod = msg.isSideStoreMod

        HStack(alignment: .bottom, spacing: 8) {
            if isMe {
                Spacer(minLength: 14)
            } else {
                CachedAvatarView(
                    urlString: msg.senderAvatar,
                    fallbackName: displaySender,
                    isMod: isMod,
                    size: 29
                )
            }

            VStack(alignment: isMe ? .trailing : .leading, spacing: 5) {
                if !isMe || isMod {
                    HStack(spacing: 5) {
                        SwiftUI.Text(displaySender)
                            .font(.system(size: 12, weight: .heavy, design: .rounded))
                            .foregroundColor(isMod ? CSSTheme.primary : CSSTheme.secondary)

                        if isMod {
                            HStack(spacing: 2.5) {
                                SwiftUI.Image(systemName: "shield.lefthalf.filled.badge.checkmark")
                                    .font(.system(size: 8.5, weight: .black))
                                SwiftUI.Text("MOD")
                                    .font(.system(size: 8.5, weight: .black, design: .rounded))
                            }
                            .foregroundColor(.white)
                            .padding(.horizontal, 5.5)
                            .padding(.vertical, 2)
                            .background(CSSTheme.heroGradient)
                            .clipShape(Capsule())
                        } else {
                            SwiftUI.Image(systemName: "checkmark.seal.fill")
                                .font(.system(size: 10))
                                .foregroundColor(CSSTheme.primary)
                        }
                    }
                    .padding(.horizontal, 4)
                }

                if isImageAttachment, let imgURL = msg.attachmentURL {
                    ChatStyledAttachmentImageView(urlString: imgURL) {
                        onTapImage(imgURL)
                    }
                    .contextMenu {
                        messageContextMenu
                    }
                }

                if isVideoAttachment, let videoURL = msg.attachmentURL {
                    ChatStyledAttachmentVideoView(
                        urlString: videoURL,
                        fileName: msg.attachmentName ?? "Video.mp4"
                    )
                    .contextMenu {
                        messageContextMenu
                    }
                }

                if isFileAttachment, let fileURL = msg.attachmentURL {
                    ChatFileAttachmentCard(
                        fileName: msg.attachmentName ?? "Tep_dinh_kem",
                        fileSize: msg.attachmentSize,
                        urlString: fileURL,
                        isMe: isMe
                    )
                    .contextMenu {
                        messageContextMenu
                    }
                }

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
                    .padding(.vertical, 9.5)
                    .background(
                        Group {
                            if isMe {
                                CSSTheme.heroGradient
                            } else {
                                CSSTheme.cardBackground.opacity(0.96)
                            }
                        }
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 19, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 19, style: .continuous)
                            .stroke(isMe ? SwiftUI.Color.clear : CSSTheme.border, lineWidth: 1.1)
                    )
                    .contextMenu {
                        messageContextMenu
                    }
                }

                HStack(spacing: 6) {
                    SwiftUI.Text(Self.formatter.string(from: msg.date))
                        .font(.system(size: 10, weight: .medium))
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
                Spacer(minLength: 14)
            }
        }
    }

    @ViewBuilder
    private var messageContextMenu: some SwiftUI.View {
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

        if let attURL = msg.attachmentURL, !attURL.isEmpty {
            SwiftUI.Button {
                let fallbackName = isVideoAttachment ? "Video.mp4" : (isImageAttachment ? "Hinh_anh.jpg" : "Tep_dinh_kem")
                DirectAttachmentDownloadManager.shared.downloadAndPresentSaveSheet(
                    remoteURLString: attURL,
                    preferredFileName: msg.attachmentName ?? fallbackName
                )
            } label: {
                Label("Tải về máy", systemImage: "arrow.down.circle")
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

fileprivate struct NativeInlineAVPlayerView: UIViewControllerRepresentable {
    let player: AVPlayer

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let vc = AVPlayerViewController()
        vc.player = player
        vc.showsPlaybackControls = true
        vc.allowsPictureInPicturePlayback = true
        vc.videoGravity = .resizeAspect
        vc.view.backgroundColor = .black
        return vc
    }

    func updateUIViewController(_ uiViewController: AVPlayerViewController, context: Context) {
        if uiViewController.player !== player {
            uiViewController.player = player
        }
    }
}

fileprivate struct ChatStyledAttachmentVideoView: SwiftUI.View {
    let urlString: String
    let fileName: String

    @State private var isPlaying: Bool = false
    @State private var isLoadingStream: Bool = false
    @State private var loadProgress: Double = 0.0
    @State private var loadFailed: Bool = false
    @State private var player: AVPlayer? = nil
    @State private var thumbnail: UIImage? = nil
    @State private var aspectRatio: CGFloat = 9.0 / 16.0

    private let frameCornerRadius: CGFloat = CSSTheme.mediaFrameCornerRadius
    private let frameBorderWidth: CGFloat = CSSTheme.mediaFrameLineWidth

    var body: some SwiftUI.View {
        ZStack {
            SwiftUI.Color.black

            if isPlaying, let activePlayer = player {
                NativeInlineAVPlayerView(player: activePlayer)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                SwiftUI.Button {
                    startGuaranteedPlayback()
                } label: {
                    ZStack {
                        if let thumb = thumbnail {
                            SwiftUI.Image(uiImage: thumb)
                                .resizable()
                                .scaledToFill()
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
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

                        LinearGradient(
                            colors: [
                                SwiftUI.Color.black.opacity(0.20),
                                SwiftUI.Color.black.opacity(0.08),
                                SwiftUI.Color.black.opacity(0.45)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )

                        if isLoadingStream {
                            VStack(spacing: 10) {
                                ZStack {
                                    Circle()
                                        .fill(SwiftUI.Color.black.opacity(0.55))
                                        .frame(width: 62, height: 62)

                                    Circle()
                                        .stroke(SwiftUI.Color.white.opacity(0.25), lineWidth: 3.5)
                                        .frame(width: 52, height: 52)

                                    Circle()
                                        .trim(from: 0, to: CGFloat(max(loadProgress, 0.05)))
                                        .stroke(
                                            SwiftUI.Color.white,
                                            style: StrokeStyle(lineWidth: 3.5, lineCap: .round)
                                        )
                                        .rotationEffect(.degrees(-90))
                                        .frame(width: 52, height: 52)

                                    SwiftUI.Text("\(Int(loadProgress * 100))%")
                                        .font(.system(size: 11.5, weight: .heavy, design: .rounded))
                                        .foregroundColor(.white)
                                }

                                SwiftUI.Text("Đang mở video...")
                                    .font(.system(size: 11.5, weight: .bold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4)
                                    .background(SwiftUI.Color.black.opacity(0.55))
                                    .clipShape(Capsule())
                            }
                        } else {
                            VStack(spacing: 8) {
                                ZStack {
                                    Circle()
                                        .fill(SwiftUI.Color.white.opacity(0.22))
                                        .frame(width: 68, height: 68)

                                    Circle()
                                        .fill(CSSTheme.heroGradient)
                                        .frame(width: 54, height: 54)
                                        .overlay(
                                            Circle()
                                                .stroke(SwiftUI.Color.white.opacity(0.88), lineWidth: 1.8)
                                        )
                                        .shadow(color: CSSTheme.primary.opacity(0.42), radius: 10, x: 0, y: 5)

                                    SwiftUI.Image(systemName: loadFailed ? "arrow.clockwise" : "play.fill")
                                        .font(.system(size: 21, weight: .black))
                                        .foregroundColor(.white)
                                        .offset(x: loadFailed ? 0 : 2)
                                }

                                if loadFailed {
                                    SwiftUI.Text("Chạm để thử lại")
                                        .font(.system(size: 11.5, weight: .bold))
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 4)
                                        .background(CSSTheme.red.opacity(0.85))
                                        .clipShape(Capsule())
                                }
                            }
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(CSSBounceButtonStyle())
                .disabled(isLoadingStream)
            }
        }
        .aspectRatio(aspectRatio, contentMode: .fit)
        .frame(maxWidth: 265)
        .clipShape(RoundedRectangle(cornerRadius: frameCornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: frameCornerRadius, style: .continuous)
                .strokeBorder(
                    CSSTheme.mediaFrameBorderGradient,
                    lineWidth: frameBorderWidth
                )
        )
        .shadow(color: CSSTheme.secondary.opacity(0.24), radius: 14, x: 0, y: 7)
        .task(id: urlString) {
            if let loadedThumb = await GuideImageCacheManager.shared.generateVideoThumbnail(urlString: urlString) {
                applyThumbnailAndRatio(loadedThumb)
            }
        }
        .onDisappear {
            stopAndReleaseAudioSession()
        }
    }

    private func stopAndReleaseAudioSession() {
        let wasPlaying = isPlaying || player != nil
        player?.pause()
        player = nil
        isPlaying = false
        if wasPlaying {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    private func applyThumbnailAndRatio(_ img: UIImage) {
        self.thumbnail = img
        let w = img.size.width
        let h = img.size.height
        if w > 0 && h > 0 {
            self.aspectRatio = min(max(w / h, 9.0 / 19.5), 16.0 / 9.0)
        }
    }

    private func startGuaranteedPlayback() {
        guard !isLoadingStream else { return }
        loadFailed = false

        if let localURL = ChatVideoDiskCache.shared.existingPlayableURL(for: urlString) {
            activateAudioAndPlay(fileURL: localURL)
            return
        }

        guard let remoteURL = URL(string: urlString) else {
            loadFailed = true
            return
        }

        isLoadingStream = true
        loadProgress = 0.04
        let targetLocalMP4 = ChatVideoDiskCache.shared.targetLocalMP4URL(for: urlString)

        Task {
            do {
                let downloadedMP4 = try await FastCDNDownloadEngine.shared.downloadFile(
                    from: remoteURL,
                    to: targetLocalMP4
                ) { ratio in
                    Task { @MainActor in
                        self.loadProgress = ratio
                    }
                }

                ChatVideoDiskCache.shared.pruneIfNeededAsync()

                if self.thumbnail == nil,
                   let generated = GuideImageCacheManager.generateLocalVideoThumbnail(fileURL: downloadedMP4) {
                    GuideImageCacheManager.shared.storeImage(generated, for: "vid_thumb_\(urlString)")
                    await MainActor.run {
                        applyThumbnailAndRatio(generated)
                    }
                }

                await MainActor.run {
                    self.isLoadingStream = false
                    activateAudioAndPlay(fileURL: downloadedMP4)
                }
            } catch {
                await MainActor.run {
                    self.isLoadingStream = false
                    self.loadFailed = true
                }
            }
        }
    }

    private func activateAudioAndPlay(fileURL: URL) {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback, options: [])
        try? AVAudioSession.sharedInstance().setActive(true)

        let item = AVPlayerItem(url: fileURL)
        let avPlayer = AVPlayer(playerItem: item)
        NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { _ in
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
        self.player = avPlayer
        withAnimation(.easeInOut(duration: 0.18)) {
            self.isPlaying = true
        }
        avPlayer.play()
    }
}

fileprivate struct ChatStyledAttachmentImageView: SwiftUI.View {
    let urlString: String
    let onTap: () -> Void

    @State private var uiImage: UIImage?
    @State private var didFail: Bool = false

    private let cornerRadius: CGFloat = CSSTheme.chatImageCornerRadius
    private let borderWidth: CGFloat = CSSTheme.chatImageLineWidth

    init(urlString: String, onTap: @escaping () -> Void) {
        self.urlString = urlString
        self.onTap = onTap
        _uiImage = State(initialValue: GuideImageCacheManager.shared.cachedImage(for: urlString))
    }

    var body: some SwiftUI.View {
        SwiftUI.Button(action: onTap) {
            Group {
                if let image = uiImage {
                    SwiftUI.Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: 270, maxHeight: 365)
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
                    .frame(width: 245, height: 175)
                    .background(CSSTheme.cardBackground)
                } else {
                    HStack(spacing: 8) {
                        ProgressView()
                            .tint(CSSTheme.primary)
                        SwiftUI.Text("Đang tải ảnh...")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundColor(CSSTheme.subText)
                    }
                    .frame(width: 245, height: 190)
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
        }
        .buttonStyle(CSSBounceButtonStyle())
        .task(id: urlString) {
            if uiImage != nil { return }
            if let cached = GuideImageCacheManager.shared.cachedImage(for: urlString) {
                self.uiImage = cached
                return
            }
            if let loaded = await GuideImageCacheManager.shared.loadAndDecodeImage(urlString: urlString, maxDimension: 900) {
                self.uiImage = loaded
                self.didFail = false
            } else {
                self.didFail = true
            }
        }
    }
}

fileprivate struct ChatFileAttachmentCard: SwiftUI.View {
    let fileName: String
    let fileSize: Int64?
    let urlString: String
    let isMe: Bool

    @State private var isDownloading: Bool = false
    @State private var progressValue: Double = 0

    private var sizeLabel: String {
        if let bytes = fileSize, bytes > 0 {
            return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
        }
        return "Tệp đính kèm"
    }

    var body: some SwiftUI.View {
        SwiftUI.Button {
            DirectAttachmentDownloadManager.shared.downloadAndPresentSaveSheet(
                remoteURLString: urlString,
                preferredFileName: fileName
            )
        } label: {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(isMe ? SwiftUI.Color.white.opacity(0.22) : CSSTheme.primary.opacity(0.12))
                        .frame(width: 42, height: 42)

                    if isDownloading {
                        ZStack {
                            Circle()
                                .stroke((isMe ? SwiftUI.Color.white : CSSTheme.primary).opacity(0.28), lineWidth: 2.6)
                                .frame(width: 24, height: 24)
                            Circle()
                                .trim(from: 0, to: CGFloat(progressValue))
                                .stroke(
                                    isMe ? SwiftUI.Color.white : CSSTheme.primary,
                                    style: StrokeStyle(lineWidth: 2.6, lineCap: .round)
                                )
                                .rotationEffect(.degrees(-90))
                                .frame(width: 24, height: 24)
                        }
                    } else {
                        SwiftUI.Image(systemName: "arrow.down.doc.fill")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(isMe ? .white : CSSTheme.primary)
                    }
                }

                VStack(alignment: .leading, spacing: 2) {
                    SwiftUI.Text(fileName)
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(isMe ? .white : CSSTheme.darkText)
                        .lineLimit(1)

                    if isDownloading {
                        SwiftUI.Text("Đang tải tốc độ cao... \(Int(progressValue * 100))%")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(isMe ? .white.opacity(0.92) : CSSTheme.primary)
                    } else {
                        SwiftUI.Text("\(sizeLabel) • Chạm để tải ngay")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(isMe ? .white.opacity(0.86) : CSSTheme.subText)
                    }
                }

                Spacer(minLength: 4)

                SwiftUI.Image(systemName: isDownloading ? "bolt.horizontal.circle.fill" : "arrow.down.circle.fill")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundColor(isMe ? .white.opacity(0.92) : CSSTheme.primary)
            }
            .padding(10.5)
            .frame(maxWidth: 245)
            .background(
                Group {
                    if isMe {
                        CSSTheme.heroGradient
                    } else {
                        CSSTheme.cardBackground.opacity(0.96)
                    }
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 17, style: .continuous)
                    .strokeBorder(CSSTheme.mediaFrameBorderGradient, lineWidth: isMe ? 0 : 1.5)
            )
            .shadow(color: .black.opacity(0.06), radius: 6, x: 0, y: 3)
        }
        .buttonStyle(CSSBounceButtonStyle())
        .disabled(isDownloading)
        .onReceive(
            DirectAttachmentDownloadManager.shared.$activeDownloadingKeys
                .map { $0.contains(urlString) }
                .removeDuplicates()
        ) { active in
            isDownloading = active
            if !active { progressValue = 0 }
        }
        .onReceive(
            DirectAttachmentDownloadManager.shared.$activeProgress
                .map { $0[urlString] ?? 0 }
                .removeDuplicates()
        ) { prog in
            if isDownloading {
                progressValue = prog
            }
        }
    }
}

fileprivate struct FullScreenChatImageViewer: SwiftUI.View {
    let urlString: String
    let onClose: () -> Void

    @State private var image: UIImage?
    @State private var scale: CGFloat = 1.0
    @State private var toastMessage: String? = nil
    @State private var didSaveSuccess: Bool = false

    private let expandedCornerRadius: CGFloat = 24

    init(urlString: String, onClose: @escaping () -> Void) {
        self.urlString = urlString
        self.onClose = onClose
        _image = State(initialValue: GuideImageCacheManager.shared.cachedImage(for: urlString))
    }

    private func saveImageToPhotoLibrary(_ img: UIImage) {
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                DispatchQueue.main.async {
                    UINotificationFeedbackGenerator().notificationOccurred(.error)
                    showToast("Chưa cấp quyền lưu vào Thư viện ảnh", success: false)
                }
                return
            }

            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.creationRequestForAsset(from: img)
            }) { success, _ in
                DispatchQueue.main.async {
                    if success {
                        UINotificationFeedbackGenerator().notificationOccurred(.success)
                        showToast("Đã lưu ảnh vào Thư viện", success: true)
                    } else {
                        UINotificationFeedbackGenerator().notificationOccurred(.error)
                        showToast("Lưu ảnh thất bại. Vui lòng thử lại.", success: false)
                    }
                }
            }
        }
    }

    private func showToast(_ text: String, success: Bool) {
        withAnimation(.spring()) {
            didSaveSuccess = success
            toastMessage = text
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            withAnimation {
                toastMessage = nil
                didSaveSuccess = false
            }
        }
    }

    var body: some SwiftUI.View {
        ZStack(alignment: .topTrailing) {
            SwiftUI.Color.black.ignoresSafeArea()

            if let img = image {
                SwiftUI.Image(uiImage: img)
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: expandedCornerRadius, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: expandedCornerRadius, style: .continuous)
                            .strokeBorder(CSSTheme.mediaFrameBorderGradient, lineWidth: 2.2)
                    )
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
                    .padding(16)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ProgressView()
                    .tint(.white)
                    .scaleEffect(1.3)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            HStack(spacing: 12) {
                if let img = image {
                    SwiftUI.Button {
                        saveImageToPhotoLibrary(img)
                    } label: {
                        SwiftUI.Image(systemName: didSaveSuccess ? "checkmark" : "arrow.down.to.line")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 40, height: 40)
                            .background(didSaveSuccess ? CSSTheme.green : CSSTheme.primary)
                            .clipShape(Circle())
                            .overlay(
                                Circle().stroke(SwiftUI.Color.white.opacity(0.85), lineWidth: 1.5)
                            )
                            .shadow(color: SwiftUI.Color.black.opacity(0.55), radius: 6, x: 0, y: 3)
                    }
                    .buttonStyle(CSSBounceButtonStyle())
                }

                SwiftUI.Button(action: onClose) {
                    SwiftUI.Image(systemName: "xmark")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 40, height: 40)
                        .background(SwiftUI.Color.black.opacity(0.82))
                        .clipShape(Circle())
                        .overlay(
                            Circle().stroke(SwiftUI.Color.white.opacity(0.85), lineWidth: 1.5)
                        )
                        .shadow(color: SwiftUI.Color.black.opacity(0.55), radius: 6, x: 0, y: 3)
                }
                .buttonStyle(CSSBounceButtonStyle())
            }
            .padding(.top, 14)
            .padding(.trailing, 18)

            if let msg = toastMessage {
                VStack {
                    Spacer()
                    SwiftUI.Text(msg)
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 9)
                        .background((didSaveSuccess ? SwiftUI.Color.black : CSSTheme.red).opacity(0.82))
                        .clipShape(Capsule())
                        .padding(.bottom, 36)
                }
                .frame(maxWidth: .infinity)
                .transition(.opacity)
            }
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

fileprivate struct CachedAvatarView: SwiftUI.View {
    let urlString: String?
    let fallbackName: String
    var isMod: Bool = false
    let size: CGFloat
    @State private var avatarImage: UIImage?

    init(urlString: String?, fallbackName: String, isMod: Bool = false, size: CGFloat) {
        self.urlString = urlString
        self.fallbackName = fallbackName
        self.isMod = isMod
        self.size = size
        if let url = urlString, !url.isEmpty {
            _avatarImage = State(initialValue: GuideImageCacheManager.shared.cachedImage(for: url))
        } else {
            _avatarImage = State(initialValue: nil)
        }
    }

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
                    .fill(isMod ? CSSTheme.pinkOrbGradient : CSSTheme.heroGradient)
                    .frame(width: size, height: size)
                SwiftUI.Text(String(fallbackName.prefix(1)).uppercased())
                    .font(.system(size: size * 0.44, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
            }
        }
        .overlay(
            Circle().stroke(
                isMod ? CSSTheme.primary : CSSTheme.border,
                lineWidth: isMod ? 1.8 : 1.3
            )
        )
        .task(id: urlString) {
            if avatarImage != nil { return }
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

@MainActor
final class SystemCheckViewModel: ObservableObject {
    @Published var isCellularRefreshEnabled: Bool = true

    private var cancellables = Set<AnyCancellable>()

    init() {
        CellularRefreshDefaultBootstrapper.forceAlwaysEnabled()
        NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.ensureCellularRefreshDefaultOn()
            }
            .store(in: &cancellables)
    }

    func ensureCellularRefreshDefaultOn() {
        CellularRefreshDefaultBootstrapper.forceAlwaysEnabled()
        if !isCellularRefreshEnabled {
            isCellularRefreshEnabled = true
        }
    }
}

fileprivate enum ShortcutVideoGuideTab: String, CaseIterable {
    case localDevVPN = "LocalDevVPN"
    case egern = "Egern"

    var videoURLOrID: String {
        switch self {
        case .localDevVPN:
            return "https://www.youtube.com/watch?v=j0Ng2cYvd1o"
        case .egern:
            return "https://youtube.com/shorts/0KIWr25Vscg?si=7Ac2drkSRPKomWdT"
        }
    }

    var videoID: String {
        Self.extractYouTubeID(from: videoURLOrID)
    }

    static func extractYouTubeID(from input: String) -> String {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let comps = URLComponents(string: trimmed), comps.host != nil else {
            return trimmed.components(separatedBy: CharacterSet(charactersIn: "?&#/")).first ?? trimmed
        }
        if let v = comps.queryItems?.first(where: { $0.name == "v" })?.value, !v.isEmpty {
            return v
        }
        let parts = comps.path.split(separator: "/").map(String.init)
        if let markerIndex = parts.firstIndex(where: { ["shorts", "embed", "live", "v"].contains($0.lowercased()) }),
           parts.indices.contains(markerIndex + 1) {
            return parts[markerIndex + 1]
        }
        if let host = comps.host?.lowercased(), host.contains("youtu.be"), let first = parts.first {
            return first
        }
        return parts.last ?? trimmed
    }
}

struct SystemCheckDashboardView: SwiftUI.View {
    @Binding var activeTab: NewsSegmentTab
    let isOnline: Bool
    @StateObject private var vm = SystemCheckViewModel()
    @State private var selectedVideoTab: ShortcutVideoGuideTab = .localDevVPN
    @Namespace private var videoTabNamespace

    var body: some SwiftUI.View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 20) {
                CSSDashboardScrollableBannerAndTabs(
                    activeTab: $activeTab,
                    isOnline: isOnline
                )

                shortcutsSection
                automationGuideSection
                shortcutVideoGuideSection
            }
            .padding(.top, 6)
            .padding(.horizontal, 14)
            .padding(.bottom, 50)
        }
        .background(SwiftUI.Color.clear)
        .onAppear {
            vm.ensureCellularRefreshDefaultOn()
        }
    }

    private func pushGuidePage<Page: SwiftUI.View>(_ page: Page) {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        let vc = UIHostingController(rootView: page)
        vc.view.backgroundColor = .clear

        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let window = scenes.flatMap({ $0.windows }).first(where: { $0.isKeyWindow }) else { return }

        func findNav(from root: UIViewController?) -> UINavigationController? {
            guard let root = root else { return nil }
            if let tab = root as? UITabBarController {
                return findNav(from: tab.selectedViewController)
            }
            if let nav = root as? UINavigationController {
                return nav
            }
            for child in root.children {
                if let found = findNav(from: child) { return found }
            }
            return root.navigationController
        }

        if let nav = findNav(from: window.rootViewController) {
            nav.pushViewController(vc, animated: true)
        } else {
            window.rootViewController?.present(vc, animated: true)
        }
    }

    private func pushClashMiGuidePage() {
        pushGuidePage(ClashMiSetupGuidePageView())
    }

    private func pushEgernGuidePage() {
        pushGuidePage(EgernSetupGuidePageView())
    }

    private var shortcutsSection: some SwiftUI.View {
        SkySectionCard(
            title: "CÁC PHÍM TẮT CẦN THIẾT",
            icon: "bolt.circle.fill",
            color: CSSTheme.primary
        ) {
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
                title: "Làm mới 4g 6h Local…",
                subtitle: "Tự động làm mới all app qua 4g lúc 6h sáng hằng ngày LocalDevVPN",
                buttonTitle: "Nhận",
                icon: "clock.arrow.2.circlepath",
                color: CSSTheme.green,
                urlString: "https://www.icloud.com/shortcuts/d6644e34ee2d4f6c9952298532993e6e"
            )

            ShortcutActionRow(
                title: "Clash Mi VPN",
                subtitle: "Hướng dẫn cài đặt VPN Clash Mi & Phím tắt thay thế LocalDevVPN (đã bị xoá khỏi App Store)",
                buttonTitle: "Xem",
                icon: "shield.lefthalf.filled.badge.checkmark",
                color: CSSTheme.secondary,
                action: {
                    pushClashMiGuidePage()
                }
            )

            ShortcutActionRow(
                title: "Egern VPN",
                subtitle: "Hướng dẫn cài đặt VPN Egern & Phím tắt thay thế LocalDevVPN (đã bị xoá khỏi App Store)",
                buttonTitle: "Xem",
                icon: "network.badge.shield.half.filled",
                color: CSSTheme.magenta,
                action: {
                    pushEgernGuidePage()
                }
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
                    urlString: ChatBackendConfig.guideStep1ImageURL,
                    caption: "Mở Phím Tắt mục Làm mới 4G (LocalDevVPN / Clash Mi / Egern) và nhấn vào dấu xổ xuống:",
                    loadingText: "Đang tải ảnh...",
                    errorText: "Không tải được ảnh. Vui lòng kiểm tra mạng."
                )

                RemoteGuideImageView(
                    urlString: ChatBackendConfig.guideStep2ImageURL,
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

                HStack(spacing: 8) {
                    ForEach(ShortcutVideoGuideTab.allCases, id: \.self) { tab in
                        let isSelected = (selectedVideoTab == tab)
                        SwiftUI.Button {
                            guard selectedVideoTab != tab else { return }
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                            withAnimation(.spring(response: 0.30, dampingFraction: 0.80)) {
                                selectedVideoTab = tab
                            }
                        } label: {
                            HStack(spacing: 6) {
                                SwiftUI.Image(systemName: tab == .localDevVPN ? "network" : "network.badge.shield.half.filled")
                                    .font(.system(size: 13.5, weight: .bold))
                                    .foregroundColor(isSelected ? .white : CSSTheme.primary)

                                SwiftUI.Text(tab.rawValue)
                                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                                    .foregroundColor(isSelected ? .white : CSSTheme.darkText)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9.5)
                            .background(
                                ZStack {
                                    if isSelected {
                                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                                            .fill(CSSTheme.heroGradient)
                                            .matchedGeometryEffect(id: "ShortcutVideoTabActivePill", in: videoTabNamespace)
                                            .shadow(color: CSSTheme.primary.opacity(0.26), radius: 5, x: 0, y: 2.5)
                                    } else {
                                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                                            .fill(CSSTheme.cardBackground)
                                    }
                                }
                            )
                            .contentShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                        }
                        .buttonStyle(CSSBounceButtonStyle())
                    }
                }
                .padding(5)
                .background(
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .fill(CSSTheme.innerRowBackground)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .stroke(CSSTheme.innerBorder, lineWidth: 1)
                )

                IPhone14VerticalVideoFrameView(
                    videoID: selectedVideoTab.videoID
                )
                .id(selectedVideoTab.videoID)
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

struct ShortcutActionRow: SwiftUI.View {
    let title: String
    var subtitle: String? = nil
    let buttonTitle: String
    let icon: String
    let color: SwiftUI.Color
    let action: () -> Void

    var body: some SwiftUI.View {
        SwiftUI.Button(action: action) {
            HStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(color.opacity(0.14))
                        .frame(width: 44, height: 44)
                    SwiftUI.Image(systemName: icon)
                        .font(.system(size: 19, weight: .bold))
                        .foregroundColor(color)
                }
                .padding(.trailing, 4)

                VStack(alignment: .leading, spacing: 3) {
                    SwiftUI.Text(title)
                        .font(.system(size: 15.5, weight: .bold))
                        .foregroundColor(CSSTheme.pureBlack)
                        .multilineTextAlignment(.leading)

                    if let subtitle = subtitle, !subtitle.isEmpty {
                        SwiftUI.Text(subtitle)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(CSSTheme.subText)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                SwiftUI.Text(buttonTitle)
                    .font(.system(size: 13, weight: .heavy))
                    .padding(.horizontal, 16)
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

struct ShortcutLinkRow: SwiftUI.View {
    let title: String
    var subtitle: String? = nil
    let buttonTitle: String
    let icon: String
    let color: SwiftUI.Color
    let urlString: String

    var body: some SwiftUI.View {
        ShortcutActionRow(
            title: title,
            subtitle: subtitle,
            buttonTitle: buttonTitle,
            icon: icon,
            color: color
        ) {
            if let url = URL(string: urlString) {
                UIApplication.shared.open(url)
            }
        }
    }
}

@MainActor
fileprivate final class ClashMiConfigQuickExporter: NSObject, ObservableObject {
    static let shared = ClashMiConfigQuickExporter()
    @Published var isDownloadingYaml = false

    static var remoteClashMiYamlURL: String {
        "https://raw.githubusercontent.com/\(ChatBackendConfig.storageOwner)/\(ChatBackendConfig.chatRepo)/main/ClashMi.yaml"
    }

    static let clashMiYamlContent = """
mode: direct
ipv6: false
log-level: silent
proxies:
  - name: Direct
    type: direct
dns:
  enable: true
  ipv6: false
  enhanced-mode: redir-host
  nameserver:
    - system
tun:
  enable: true
  stack: gvisor
  mtu: 1280
  auto-route: true
  loopback-address:
    - 10.7.0.1
  route-address:
    - 10.7.0.0/16
    - 172.19.0.0/16
  route-exclude-address:
    - 0.0.0.0/0
  inet4-route-address:
    - 10.7.0.0/16
    - 172.19.0.0/16
  inet4-route-exclude-address:
    - 0.0.0.0/0
"""

    func downloadAndSaveToFiles() {
        guard !isDownloadingYaml else { return }
        isDownloadingYaml = true

        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("ClashMiYamlDownload_\(Int(Date().timeIntervalSince1970))", isDirectory: true)
        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        let destinationURL = tempDir.appendingPathComponent("ClashMi.yaml")

        Task {
            defer { self.isDownloadingYaml = false }
            var readyFileURL: URL?
            if let remoteURL = URL(string: Self.remoteClashMiYamlURL),
               let (data, res) = try? await URLSession.shared.data(for: URLRequest(url: remoteURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)),
               let http = res as? HTTPURLResponse, (200...299).contains(http.statusCode), !data.isEmpty,
               (try? data.write(to: destinationURL, options: .atomic)) != nil {
                readyFileURL = destinationURL
            }
            if readyFileURL == nil {
                try? Self.clashMiYamlContent.write(to: destinationURL, atomically: true, encoding: .utf8)
                if FileManager.default.fileExists(atPath: destinationURL.path) { readyFileURL = destinationURL }
            }
            guard let finalURL = readyFileURL, let topVC = DirectAttachmentDownloadManager.topMostViewController() else { return }
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            let picker = UIDocumentPickerViewController(forExporting: [finalURL], asCopy: true)
            picker.shouldShowFileExtensions = true
            topVC.present(picker, animated: true)
        }
    }

    func openClashMiApp() {
        let schemes = ["clashmi://", "clash://"]
        func tryOpen(_ index: Int) {
            guard index < schemes.count, let url = URL(string: schemes[index]) else {
                if let storeURL = URL(string: "https://apps.apple.com/vn/app/clash-mi/id6744321968") {
                    UIApplication.shared.open(storeURL)
                }
                return
            }
            UIApplication.shared.open(url, options: [:]) { success in
                if !success { tryOpen(index + 1) }
            }
        }
        tryOpen(0)
    }
}

struct ClashMiSetupGuidePageView: SwiftUI.View {
    @ObservedObject private var exporter = ClashMiConfigQuickExporter.shared
    private let clashMiShortcutURL = "https://www.icloud.com/shortcuts/47be88fdb19b448c99e3672b24d92700"

    private func guideBox<C: SwiftUI.View>(spacing: CGFloat = 8, @ViewBuilder _ content: () -> C) -> some SwiftUI.View {
        VStack(alignment: .leading, spacing: spacing, content: content)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CSSTheme.innerRowBackground)
            .cornerRadius(CSSTheme.innerCornerRadius)
            .overlay(RoundedRectangle(cornerRadius: CSSTheme.innerCornerRadius, style: .continuous).stroke(CSSTheme.innerBorder, lineWidth: 1))
    }

    private func stepLine(_ md: LocalizedStringKey, size: CGFloat = 13.5, weight: Font.Weight = .medium, color: SwiftUI.Color = CSSTheme.pureBlack) -> some SwiftUI.View {
        SwiftUI.Text(md).font(.system(size: size, weight: weight)).foregroundColor(color).fixedSize(horizontal: false, vertical: true)
    }

    var body: some SwiftUI.View {
        ZStack {
            CSSTheme.pageBackgroundGradient.ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    headerBanner
                    whyClashMiCard
                    step1DownloadCard
                    step2SaveYamlFileCard
                    step3ImportProfileCard
                    step4ShortcutCard
                }
                .padding(.top, 50)
                .padding(.horizontal, 14)
                .padding(.bottom, 50)
            }
        }
    }

    private var headerBanner: some SwiftUI.View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 8) {
                ZStack {
                    Circle().fill(CSSTheme.pinkOrbGradient).frame(width: 28, height: 28)
                        .overlay(Circle().stroke(SwiftUI.Color.white.opacity(0.68), lineWidth: 1.1))
                    SwiftUI.Image(systemName: "shield.lefthalf.filled.badge.checkmark").font(.system(size: 13, weight: .bold)).foregroundColor(.white)
                }
                SwiftUI.Text("Hướng dẫn Clash Mi VPN").font(.system(size: 18, weight: .heavy, design: .rounded)).foregroundColor(.white).lineLimit(1).minimumScaleFactor(0.75)
                Spacer(minLength: 0)
            }
            SwiftUI.Text("Giải pháp thay thế chính thức cho LocalDevVPN để làm mới ứng dụng qua 4G")
                .font(.system(size: 13, weight: .semibold)).foregroundColor(.white.opacity(0.95)).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14).padding(.vertical, 13)
        .background(RoundedRectangle(cornerRadius: CSSTheme.cornerRadius, style: .continuous).fill(CSSTheme.heroGradient))
        .overlay(RoundedRectangle(cornerRadius: CSSTheme.cornerRadius, style: .continuous).stroke(SwiftUI.Color.white.opacity(0.34), lineWidth: 1.15))
        .shadow(color: CSSTheme.primary.opacity(0.24), radius: 12, x: 0, y: 6)
    }

    private var whyClashMiCard: some SwiftUI.View {
        SkySectionCard(title: "VÌ SAO DÙNG CLASH MI VPN?", icon: "info.circle.fill", color: CSSTheme.secondary) {
            guideBox {
                stepLine("Hiện tại ứng dụng **LocalDevVPN đã bị xoá khỏi App Store**, nên những máy mới cài hoặc lỡ xoá sẽ không thể tải lại được nữa.", size: 14)
                stepLine("Vì vậy, chúng ta sử dụng **Clash Mi VPN** kết hợp tệp cấu hình **ClashMi.yaml** để tạo kết nối nội bộ giúp SideStore làm mới ứng dụng qua Wi-Fi và 4G miễn phí, ổn định tương đương LocalDevVPN.", size: 14, color: CSSTheme.subText)
            }
        }
    }

    private var step1DownloadCard: some SwiftUI.View {
        SkySectionCard(title: "BƯỚC 1: TẢI CLASH MI BẢN CŨ (1.0.33.1905)", icon: "1.circle.fill", color: CSSTheme.primary) {
            guideBox {
                stepLine("⚠️ Phiên bản **Clash Mi** mới nhất trên App Store đã loại bỏ tính năng Loopback, nên bạn không tải trực tiếp từ App Store.", size: 14, weight: .semibold, color: CSSTheme.red)
                stepLine("1. Hãy chuyển qua tab **“Sửa Lỗi”**, tìm mục **“Guide: Tải App Bản Cũ Hoặc Đã Bị Xóa Khỏi AppStore”** và làm theo hướng dẫn để tải về **Clash Mi bản cũ phiên bản 1.0.33.1905**.", size: 14)
                stepLine("2. Sau khi cài xong, mở **Clash Mi** lên và bấm tiếp qua các màn hình giới thiệu ban đầu để vào tới **màn hình chính** của ứng dụng.", size: 14, color: CSSTheme.subText)
            }
        }
    }

    private var step2SaveYamlFileCard: some SwiftUI.View {
        SkySectionCard(title: "BƯỚC 2: TẢI CẤU HÌNH LƯU VÀO TỆP", icon: "2.circle.fill", color: CSSTheme.secondary) {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    stepLine("• Nhấn nút bên dưới để tải tệp cấu hình **ClashMi.yaml** về máy.")
                    stepLine("• Khi cửa sổ **Tệp** hiện lên, chọn thư mục bạn muốn (ví dụ: Trên **“iPhone của tôi”** hoặc **“Tải về”**) rồi nhấn **Lưu** ở góc trên cùng bên phải.", color: CSSTheme.subText)
                }
                SwiftUI.Button {
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    exporter.downloadAndSaveToFiles()
                } label: {
                    HStack(spacing: 8) {
                        if exporter.isDownloadingYaml { ProgressView().tint(.white) }
                        else { SwiftUI.Image(systemName: "arrow.down.doc.fill").font(.system(size: 16, weight: .bold)) }
                        SwiftUI.Text(exporter.isDownloadingYaml ? "Đang tải ClashMi.yaml..." : "Tải ClashMi.yaml • Lưu vào Tệp")
                            .font(.system(size: 14.5, weight: .heavy, design: .rounded))
                    }
                    .foregroundColor(.white).frame(maxWidth: .infinity).padding(.vertical, 12.5)
                    .background(CSSTheme.heroGradient)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .shadow(color: CSSTheme.primary.opacity(0.28), radius: 8, x: 0, y: 4)
                }
                .buttonStyle(CSSBounceButtonStyle())
                .disabled(exporter.isDownloadingYaml)
            }
        }
    }

    private var step3ImportProfileCard: some SwiftUI.View {
        SkySectionCard(title: "BƯỚC 3: NHẬP HỒ SƠ & BẬT VPN TRONG CLASH MI", icon: "3.circle.fill", color: CSSTheme.magenta) {
            VStack(alignment: .leading, spacing: 12) {
                guideBox {
                    stepLine("1. Mở ứng dụng **Clash Mi** lên.")
                    stepLine("2. Nhấn vào nút dấu cộng **(+)** ngay chỗ mục **“My Profiles”**.")
                    stepLine("3. Chọn **Import Profile File** ➔ nhấn **Select File**, sau đó tìm và chọn tệp **ClashMi.yaml** vừa lưu vào **Tệp** ở Bước 2.")
                    stepLine("4. Nhấn vào biểu tượng **dấu tích (✓)** ở **góc trên cùng bên phải** màn hình để lưu hồ sơ.")
                    stepLine("5. Tích chọn vào hồ sơ **ClashMi.yaml** vừa nhập trong danh sách **My Profiles**.")
                    stepLine("6. Nhấn vào nút **Disconnected** để bật sang trạng thái **Connected**.")
                    stepLine("7. Khi iPhone hiện thông báo yêu cầu thêm cấu hình VPN, nhấn **Cho phép (Allow)** và **nhập mật khẩu màn hình** iPhone để hoàn tất kết nối.")
                }
                ShortcutActionRow(
                    title: "Mở ứng dụng Clash Mi",
                    subtitle: "Nhấn để chuyển nhanh sang Clash Mi và thực hiện Import Profile File",
                    buttonTitle: "Mở", icon: "arrow.up.forward.app.fill", color: CSSTheme.secondary
                ) {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    exporter.openClashMiApp()
                }
            }
        }
    }

    private var step4ShortcutCard: some SwiftUI.View {
        SkySectionCard(title: "BƯỚC 4: PHÍM TẮT TỰ ĐỘNG HÓA CLASH MI", icon: "4.circle.fill", color: CSSTheme.green) {
            VStack(alignment: .leading, spacing: 12) {
                guideBox(spacing: 6) {
                    stepLine("• Tải **Phím tắt Clash Mi** ở bên dưới, sau đó quay lại tab **Tổng quan** để xem hướng dẫn kích hoạt tự động cho phím tắt.")
                    stepLine("• Chạy thử phím tắt 2 lần. Nếu xuất hiện thông báo yêu cầu cấp quyền, hãy nhấn **Cho phép** (hoặc **Luôn cho phép**).", color: CSSTheme.subText)
                }
                ShortcutLinkRow(
                    title: "Làm mới 4g 9h Clash Mi",
                    subtitle: "Phím tắt tự động làm mới all app qua 4g lúc 9h sáng hằng ngày với Clash Mi",
                    buttonTitle: "Nhận", icon: "clock.arrow.2.circlepath", color: CSSTheme.green,
                    urlString: clashMiShortcutURL
                )
            }
        }
    }
}

@MainActor
fileprivate final class EgernConfigQuickExporter: NSObject, ObservableObject {
    static let shared = EgernConfigQuickExporter()
    @Published var isDownloadingYaml = false

    static var remoteEgernYamlURL: String {
        "https://raw.githubusercontent.com/\(ChatBackendConfig.storageOwner)/\(ChatBackendConfig.chatRepo)/main/SideStore.yaml"
    }
    static let egernYamlFallbackContent = "vif_included_routes:\n  - 10.7.1.1/32\nvif_hairpin_addresses:\n  - 10.7.0.1"

    func downloadAndSaveToFiles() {
        guard !isDownloadingYaml else { return }
        isDownloadingYaml = true

        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("EgernYamlDownload_\(Int(Date().timeIntervalSince1970))", isDirectory: true)
        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        let destinationURL = tempDir.appendingPathComponent("Egern.yaml")

        Task {
            defer { self.isDownloadingYaml = false }
            var readyFileURL: URL?
            if let remoteURL = URL(string: Self.remoteEgernYamlURL),
               let (data, res) = try? await URLSession.shared.data(for: URLRequest(url: remoteURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)),
               let http = res as? HTTPURLResponse, (200...299).contains(http.statusCode), !data.isEmpty,
               (try? data.write(to: destinationURL, options: .atomic)) != nil {
                readyFileURL = destinationURL
            }
            if readyFileURL == nil {
                try? Self.egernYamlFallbackContent.write(to: destinationURL, atomically: true, encoding: .utf8)
                if FileManager.default.fileExists(atPath: destinationURL.path) { readyFileURL = destinationURL }
            }
            guard let finalURL = readyFileURL, let topVC = DirectAttachmentDownloadManager.topMostViewController() else { return }
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            let picker = UIDocumentPickerViewController(forExporting: [finalURL], asCopy: true)
            picker.shouldShowFileExtensions = true
            topVC.present(picker, animated: true)
        }
    }

    func openEgernApp() {
        guard let egernURL = URL(string: "egern://") else { return }
        UIApplication.shared.open(egernURL, options: [:]) { success in
            if !success, let storeURL = URL(string: "https://apps.apple.com/vn/app/egern/id1616105820") {
                UIApplication.shared.open(storeURL)
            }
        }
    }
}

struct EgernSetupGuidePageView: SwiftUI.View {
    @ObservedObject private var exporter = EgernConfigQuickExporter.shared
    private let egernShortcutURL = "https://www.icloud.com/shortcuts/5bd6596e232944edb48b979ab2946070"

    private func guideBox<C: SwiftUI.View>(spacing: CGFloat = 8, @ViewBuilder _ content: () -> C) -> some SwiftUI.View {
        VStack(alignment: .leading, spacing: spacing, content: content)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CSSTheme.innerRowBackground)
            .cornerRadius(CSSTheme.innerCornerRadius)
            .overlay(RoundedRectangle(cornerRadius: CSSTheme.innerCornerRadius, style: .continuous).stroke(CSSTheme.innerBorder, lineWidth: 1))
    }

    private func stepLine(_ md: LocalizedStringKey, size: CGFloat = 13.5, weight: Font.Weight = .medium, color: SwiftUI.Color = CSSTheme.pureBlack) -> some SwiftUI.View {
        SwiftUI.Text(md).font(.system(size: size, weight: weight)).foregroundColor(color).fixedSize(horizontal: false, vertical: true)
    }

    var body: some SwiftUI.View {
        ZStack {
            CSSTheme.pageBackgroundGradient.ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    headerBanner
                    whyEgernCard
                    step1DownloadCard
                    step2SaveYamlFileCard
                    step3ImportProfileCard
                    step4ShortcutCard
                }
                .padding(.top, 50)
                .padding(.horizontal, 14)
                .padding(.bottom, 50)
            }
        }
    }

    private var headerBanner: some SwiftUI.View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 8) {
                ZStack {
                    Circle().fill(CSSTheme.pinkOrbGradient).frame(width: 28, height: 28)
                        .overlay(Circle().stroke(SwiftUI.Color.white.opacity(0.68), lineWidth: 1.1))
                    SwiftUI.Image(systemName: "network.badge.shield.half.filled").font(.system(size: 13, weight: .bold)).foregroundColor(.white)
                }
                SwiftUI.Text("Hướng dẫn Egern VPN").font(.system(size: 18, weight: .heavy, design: .rounded)).foregroundColor(.white).lineLimit(1).minimumScaleFactor(0.75)
                Spacer(minLength: 0)
            }
            SwiftUI.Text("Giải pháp thay thế chính thức cho LocalDevVPN để làm mới ứng dụng qua 4G")
                .font(.system(size: 13, weight: .semibold)).foregroundColor(.white.opacity(0.95)).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14).padding(.vertical, 13)
        .background(RoundedRectangle(cornerRadius: CSSTheme.cornerRadius, style: .continuous).fill(CSSTheme.heroGradient))
        .overlay(RoundedRectangle(cornerRadius: CSSTheme.cornerRadius, style: .continuous).stroke(SwiftUI.Color.white.opacity(0.34), lineWidth: 1.15))
        .shadow(color: CSSTheme.primary.opacity(0.24), radius: 12, x: 0, y: 6)
    }

    private var whyEgernCard: some SwiftUI.View {
        SkySectionCard(title: "VÌ SAO DÙNG EGERN VPN?", icon: "info.circle.fill", color: CSSTheme.magenta) {
            guideBox {
                stepLine("Hiện tại ứng dụng **LocalDevVPN đã bị xoá khỏi App Store**, nên những máy mới cài hoặc lỡ xoá sẽ không thể tải lại được nữa.", size: 14)
                stepLine("Vì vậy, chúng ta sử dụng **Egern VPN** kết hợp tệp cấu hình **Egern.yaml** để tạo kết nối nội bộ giúp SideStore làm mới ứng dụng qua Wi-Fi và 4G ổn định tương đương LocalDevVPN.", size: 14, color: CSSTheme.subText)
            }
        }
    }

    private var step1DownloadCard: some SwiftUI.View {
        SkySectionCard(title: "BƯỚC 1: TẢI EGERN BẢN CŨ (2.21.0)", icon: "1.circle.fill", color: CSSTheme.primary) {
            guideBox {
                stepLine("⚠️ Phiên bản **Egern** mới nhất trên App Store đã loại bỏ tính năng Loopback, nên bạn không tải trực tiếp từ App Store.", size: 14, weight: .semibold, color: CSSTheme.red)
                stepLine("Hãy chuyển qua tab **“Sửa Lỗi”**, tìm mục **“Guide: Tải App Bản Cũ Hoặc Đã Bị Xóa Khỏi AppStore”** và làm theo hướng dẫn để tải về **Egern bản cũ phiên bản 2.21.0**.", size: 14)
            }
        }
    }

    private var step2SaveYamlFileCard: some SwiftUI.View {
        SkySectionCard(title: "BƯỚC 2: TẢI CẤU HÌNH LƯU VÀO TỆP", icon: "2.circle.fill", color: CSSTheme.secondary) {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    stepLine("• Nhấn nút bên dưới để tải tệp cấu hình **Egern.yaml** về máy.")
                    stepLine("• Khi cửa sổ **Tệp** hiện lên, chọn thư mục bạn muốn (ví dụ: Trên **“iPhone của tôi”** hoặc **“Tải về”**) rồi nhấn **Lưu** ở góc trên cùng bên phải.", color: CSSTheme.subText)
                }
                SwiftUI.Button {
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    exporter.downloadAndSaveToFiles()
                } label: {
                    HStack(spacing: 8) {
                        if exporter.isDownloadingYaml { ProgressView().tint(.white) }
                        else { SwiftUI.Image(systemName: "arrow.down.doc.fill").font(.system(size: 16, weight: .bold)) }
                        SwiftUI.Text(exporter.isDownloadingYaml ? "Đang tải Egern.yaml..." : "Tải Egern.yaml • Lưu vào Tệp")
                            .font(.system(size: 14.5, weight: .heavy, design: .rounded))
                    }
                    .foregroundColor(.white).frame(maxWidth: .infinity).padding(.vertical, 12.5)
                    .background(CSSTheme.heroGradient)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .shadow(color: CSSTheme.primary.opacity(0.28), radius: 8, x: 0, y: 4)
                }
                .buttonStyle(CSSBounceButtonStyle())
                .disabled(exporter.isDownloadingYaml)
            }
        }
    }

    private var step3ImportProfileCard: some SwiftUI.View {
        SkySectionCard(title: "BƯỚC 3: NHẬP HỒ SƠ & BẬT VPN TRONG EGERN", icon: "3.circle.fill", color: CSSTheme.magenta) {
            VStack(alignment: .leading, spacing: 12) {
                guideBox {
                    stepLine("1. Mở ứng dụng **Egern** lên.")
                    stepLine("2. Nhấn vào nút dấu cộng **(+)** ở **góc dưới cùng bên phải** màn hình.")
                    stepLine("3. Chọn mục **Nhập hồ sơ**.")
                    stepLine("4. Tìm và chọn tệp **Egern.yaml** vừa lưu vào **Tệp** ở Bước 2.")
                    stepLine("5. Sau khi nhập tệp xong, tích chọn vào **Egern.yaml** vừa nhập. Sau đó chuyển qua tab **Phân tích** rồi nhấn nút **“Bắt đầu”** ở trên cùng.")
                    stepLine("6. Khi hiện thông báo, nhấn **Cho phép (Allow)** và **nhập mật khẩu màn hình** iPhone để hoàn tất thêm cấu hình VPN.")
                }
                ShortcutActionRow(
                    title: "Mở ứng dụng Egern",
                    subtitle: "Nhấn để chuyển nhanh sang Egern và thực hiện Nhập hồ sơ",
                    buttonTitle: "Mở", icon: "arrow.up.forward.app.fill", color: CSSTheme.magenta
                ) {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    exporter.openEgernApp()
                }
            }
        }
    }

    private var step4ShortcutCard: some SwiftUI.View {
        SkySectionCard(title: "BƯỚC 4: PHÍM TẮT TỰ ĐỘNG HÓA EGERN", icon: "4.circle.fill", color: CSSTheme.green) {
            VStack(alignment: .leading, spacing: 12) {
                guideBox(spacing: 6) {
                    stepLine("• Tải **Phím tắt Egern** ở bên dưới, sau đó quay lại tab **Tổng quan** để xem hướng dẫn kích hoạt tự động cho phím tắt.")
                    stepLine("• Chạy thử phím tắt 2 lần. Nếu xuất hiện thông báo yêu cầu cấp quyền, hãy nhấn **Cho phép** (hoặc **Luôn cho phép**).", color: CSSTheme.subText)
                }
                ShortcutLinkRow(
                    title: "Làm mới 4g 7h Egern",
                    subtitle: "Phím tắt tự động làm mới all app qua 4g lúc 7h sáng hằng ngày với Egern",
                    buttonTitle: "Nhận", icon: "clock.arrow.2.circlepath", color: CSSTheme.green,
                    urlString: egernShortcutURL
                )
            }
        }
    }
}

struct RemoteGuideImageView: SwiftUI.View {
    var stepBadge: String? = nil
    let urlString: String
    let caption: String
    let loadingText: String
    let errorText: String

    @State private var uiImage: UIImage?
    @State private var didFail = false
    private let frameCornerRadius: CGFloat = CSSTheme.mediaFrameCornerRadius

    var body: some SwiftUI.View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(spacing: 6) {
                if let badge = stepBadge, !badge.isEmpty {
                    HStack(spacing: 6) {
                        SwiftUI.Image(systemName: "sparkles").font(.system(size: 11, weight: .heavy))
                        SwiftUI.Text(badge).font(.system(size: 12, weight: .heavy))
                    }
                    .foregroundColor(.white).padding(.horizontal, 12).padding(.vertical, 5)
                    .background(LinearGradient(colors: [CSSTheme.primary, CSSTheme.secondary], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .clipShape(Capsule())
                    .shadow(color: CSSTheme.primary.opacity(0.25), radius: 4, x: 0, y: 2)
                }
                SwiftUI.Text(caption)
                    .font(.system(size: 14.5, weight: .bold)).foregroundColor(CSSTheme.pureBlack)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
            .padding(13).frame(maxWidth: .infinity)
            .background(CSSTheme.innerRowBackground)
            .cornerRadius(CSSTheme.innerCornerRadius)
            .overlay(RoundedRectangle(cornerRadius: CSSTheme.innerCornerRadius, style: .continuous).stroke(CSSTheme.innerBorder, lineWidth: 1))

            Group {
                if let image = uiImage {
                    SwiftUI.Image(uiImage: image).resizable().scaledToFit().frame(maxWidth: .infinity).background(SwiftUI.Color.black)
                } else if didFail {
                    VStack(spacing: 8) {
                        SwiftUI.Image(systemName: "wifi.exclamationmark").font(.title2).foregroundColor(CSSTheme.primary)
                        SwiftUI.Text(errorText).font(.system(size: 13.5, weight: .semibold)).foregroundColor(CSSTheme.pureBlack).multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity, minHeight: 200).background(CSSTheme.cardBackground)
                } else {
                    HStack(spacing: 10) {
                        ProgressView().tint(CSSTheme.primary)
                        SwiftUI.Text(loadingText).font(.system(size: 13.5, weight: .semibold)).foregroundColor(CSSTheme.pureBlack)
                    }
                    .frame(maxWidth: .infinity, minHeight: 260).background(CSSTheme.cardBackground)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: frameCornerRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: frameCornerRadius, style: .continuous).strokeBorder(CSSTheme.mediaFrameBorderGradient, lineWidth: CSSTheme.mediaFrameLineWidth))
            .shadow(color: CSSTheme.secondary.opacity(0.24), radius: 14, x: 0, y: 7)
            .padding(.horizontal, 4)
        }
        .task(id: urlString) {
            if let cached = GuideImageCacheManager.shared.cachedImage(for: urlString) {
                uiImage = cached; return
            }
            if let loaded = await GuideImageCacheManager.shared.loadAndDecodeImage(urlString: urlString) {
                uiImage = loaded; didFail = false
            } else {
                didFail = true
            }
        }
    }
}
