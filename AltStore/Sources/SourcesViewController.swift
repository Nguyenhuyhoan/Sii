
//
//  SourcesViewController.swift
//  AltStore
//

@preconcurrency import UIKit
import SwiftUI
@preconcurrency import WebKit
import AVKit
import AVFoundation
import CoreData
import ImageIO
import Nuke

private struct SourcesCSSTheme {
    static let white = UIColor.white
    static let cardBackground = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 27/255, green: 31/255, blue: 48/255, alpha: 1.0)
            : UIColor.white
    }
    static let heroPillBg = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 27/255, green: 31/255, blue: 48/255, alpha: 0.92)
            : UIColor.white
    }
    static let pureBlack = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 243/255, green: 246/255, blue: 252/255, alpha: 1.0)
            : UIColor(red: 15/255, green: 20/255, blue: 32/255, alpha: 1.0)
    }
    static let subText = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 175/255, green: 186/255, blue: 210/255, alpha: 1.0)
            : UIColor(red: 82/255, green: 92/255, blue: 112/255, alpha: 1.0)
    }
    static let light = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 36/255, green: 42/255, blue: 62/255, alpha: 1.0)
            : UIColor(red: 245/255, green: 248/255, blue: 255/255, alpha: 1.0)
    }
    static let border = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(white: 1.0, alpha: 0.11)
            : UIColor(red: 220/255, green: 226/255, blue: 236/255, alpha: 1.0)
    }
    static let innerBorder = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(white: 1.0, alpha: 0.09)
            : UIColor(red: 222/255, green: 229/255, blue: 240/255, alpha: 1.0)
    }
    static let blue = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 64/255, green: 156/255, blue: 255/255, alpha: 1.0)
            : UIColor(red: 0/255, green: 122/255, blue: 255/255, alpha: 1.0)
    }
    static let heroBlue = blue
    static let purple = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 162/255, green: 120/255, blue: 248/255, alpha: 1.0)
            : UIColor(red: 111/255, green: 66/255, blue: 193/255, alpha: 1.0)
    }
    static let green = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 56/255, green: 212/255, blue: 96/255, alpha: 1.0)
            : UIColor(red: 36/255, green: 162/255, blue: 68/255, alpha: 1.0)
    }
    static let magenta = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 255/255, green: 82/255, blue: 142/255, alpha: 1.0)
            : UIColor(red: 228/255, green: 30/255, blue: 99/255, alpha: 1.0)
    }
    static let dark = pureBlack

    static let uiBgGradientStart = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 17/255, green: 19/255, blue: 31/255, alpha: 1.0)
            : UIColor(red: 243/255, green: 226/255, blue: 255/255, alpha: 1.0)
    }
    static let uiBgGradientEnd = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 12/255, green: 23/255, blue: 38/255, alpha: 1.0)
            : UIColor(red: 224/255, green: 246/255, blue: 255/255, alpha: 1.0)
    }

    static let heroStartColor = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 22/255, green: 106/255, blue: 228/255, alpha: 0.92)
            : UIColor(red: 0/255, green: 123/255, blue: 255/255, alpha: 0.95)
    }
    static let heroEndColor = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 98/255, green: 54/255, blue: 184/255, alpha: 0.90)
            : UIColor(red: 111/255, green: 66/255, blue: 193/255, alpha: 0.92)
    }
    static var heroStart: CGColor { heroStartColor.cgColor }
    static var heroEnd: CGColor { heroEndColor.cgColor }

    static let pinkGradientStart = UIColor(red: 255/255, green: 90/255, blue: 165/255, alpha: 1.0).cgColor
    static let pinkGradientEnd = UIColor(red: 236/255, green: 38/255, blue: 143/255, alpha: 1.0).cgColor

    static let cornerRadius: CGFloat = 18.0
    static let innerCornerRadius: CGFloat = 14.0
    static let iPhoneImageCornerRadius: CGFloat = 22.0

    static func applyCardStyle(to view: UIView, cornerRadius: CGFloat = SourcesCSSTheme.cornerRadius, traitCollection: UITraitCollection? = nil) {
        let trait = traitCollection ?? view.traitCollection
        view.backgroundColor = SourcesCSSTheme.cardBackground
        view.layer.cornerRadius = cornerRadius
        if #available(iOS 13.0, tvOS 13.0, *) {
            view.layer.cornerCurve = .continuous
        }
        view.layer.borderWidth = 1.1
        view.layer.borderColor = SourcesCSSTheme.border.resolvedColor(with: trait).cgColor
        view.layer.shadowColor = (trait.userInterfaceStyle == .dark
            ? UIColor.black
            : SourcesCSSTheme.blue.resolvedColor(with: trait)).cgColor
        view.layer.shadowOffset = CGSize(width: 0, height: 6)
        view.layer.shadowRadius = 14
        view.layer.shadowOpacity = trait.userInterfaceStyle == .dark ? 0.32 : 0.09
    }
}

private final class SourcesThemedCardView: UIView {
    override init(frame: CGRect) {
        super.init(frame: frame)
        SourcesCSSTheme.applyCardStyle(to: self, cornerRadius: SourcesCSSTheme.cornerRadius, traitCollection: traitCollection)
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        SourcesCSSTheme.applyCardStyle(to: self, cornerRadius: SourcesCSSTheme.cornerRadius, traitCollection: traitCollection)
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            SourcesCSSTheme.applyCardStyle(to: self, cornerRadius: layer.cornerRadius, traitCollection: traitCollection)
        }
    }
}

private final class SourcesThemedInnerRowView: UIView {
    override init(frame: CGRect) {
        super.init(frame: frame)
        applyStyle()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        applyStyle()
    }

    private func applyStyle() {
        backgroundColor = SourcesCSSTheme.light
        layer.cornerRadius = SourcesCSSTheme.innerCornerRadius
        if #available(iOS 13.0, tvOS 13.0, *) {
            layer.cornerCurve = .continuous
        }
        layer.borderWidth = 1.0
        layer.borderColor = SourcesCSSTheme.innerBorder.resolvedColor(with: traitCollection).cgColor
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            layer.borderColor = SourcesCSSTheme.innerBorder.resolvedColor(with: traitCollection).cgColor
        }
    }
}

private enum OverviewVideoCSSTheme {
    static let primary = SwiftUI.Color(SourcesCSSTheme.blue)
    static let secondary = SwiftUI.Color(SourcesCSSTheme.purple)
    static let green = SwiftUI.Color(SourcesCSSTheme.green)
    static let red = SwiftUI.Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 255/255, green: 85/255, blue: 102/255, alpha: 1.0)
            : UIColor(red: 220/255, green: 53/255, blue: 69/255, alpha: 1.0)
    })
    static let pureBlack = SwiftUI.Color(SourcesCSSTheme.pureBlack)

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
                primary.opacity(0.85),
                secondary.opacity(0.75),
                primary.opacity(0.85)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    // Đồng bộ bo góc & độ dày viền giống hệt khung ảnh (GuideStyledImageView)
    static let mediaFrameCornerRadius: CGFloat = SourcesCSSTheme.iPhoneImageCornerRadius
    static let mediaFrameLineWidth: CGFloat = 4.0
    static let mediaFrameInnerCornerRadius: CGFloat = max(SourcesCSSTheme.iPhoneImageCornerRadius - 4.0, 8.0)

    static let cornerRadius: CGFloat = 18.0
    static let innerCornerRadius: CGFloat = 14.0
    static let cardBackground = SwiftUI.Color(SourcesCSSTheme.cardBackground)
    static let innerRowBackground = SwiftUI.Color(SourcesCSSTheme.light)
    static let border = SwiftUI.Color(SourcesCSSTheme.border)
    static let innerBorder = SwiftUI.Color(SourcesCSSTheme.innerBorder)
}

private enum OverviewVideoSource: Hashable {
    case youtube(String)
    case directVideo(URL)

    var cacheIdentifier: String {
        switch self {
        case .youtube(let id):
            return "yt_\(id)"
        case .directVideo(let url):
            return "direct_\(url.absoluteString)"
        }
    }
}

private struct OverviewBounceButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some SwiftUI.View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .opacity(configuration.isPressed ? 0.92 : 1.0)
            .animation(.spring(response: 0.26, dampingFraction: 0.68), value: configuration.isPressed)
    }
}

private final class OverviewDirectVideoCacheManager: @unchecked Sendable {
    static let shared = OverviewDirectVideoCacheManager()

    static let standardHTTPHeaders: [String: String] = [
        "User-Agent": "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1",
        "Accept": "video/mp4,video/*;q=0.9,*/*;q=0.8",
        "Accept-Encoding": "identity"
    ]

    private let session: URLSession
    private let lock = NSLock()
    private var inFlightDownloads: [String: Task<URL?, Never>] = [:]
    private let cacheDirectoryURL: URL
    private let thumbDirectoryURL: URL
    private let supportedExtensions = ["mp4", "mov", "m4v"]

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 60
        config.timeoutIntervalForResource = 180
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        session = URLSession(configuration: config)

        let cachesRoot = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        cacheDirectoryURL = cachesRoot.appendingPathComponent("SiidaGuideVideoCache", isDirectory: true)
        thumbDirectoryURL = cacheDirectoryURL.appendingPathComponent("thumbs", isDirectory: true)

        try? FileManager.default.createDirectory(at: cacheDirectoryURL, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: thumbDirectoryURL, withIntermediateDirectories: true)
    }

    static func isStreamingPlaylist(_ url: URL) -> Bool {
        let lower = url.absoluteString.lowercased()
        return url.pathExtension.lowercased() == "m3u8"
            || lower.contains(".m3u8?")
            || lower.contains(".m3u8#")
            || lower.contains(".m3u8&")
    }

    func stableHash(for string: String) -> String {
        var hash: UInt64 = 14695981039346656037
        for byte in string.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 1099511628211
        }
        return String(format: "%016llx", hash)
    }

    func thumbnailFileURL(for url: URL) -> URL {
        thumbDirectoryURL.appendingPathComponent("\(stableHash(for: url.absoluteString)).jpg")
    }

    func cachedLocalFileURL(for url: URL) -> URL? {
        guard !Self.isStreamingPlaylist(url) else { return nil }
        let hash = stableHash(for: url.absoluteString)
        let preferredExt = url.pathExtension.lowercased()
        var candidates: [String] = []
        if supportedExtensions.contains(preferredExt) {
            candidates.append(preferredExt)
        }
        for ext in supportedExtensions where !candidates.contains(ext) {
            candidates.append(ext)
        }

        let fm = FileManager.default
        for ext in candidates {
            let fileURL = cacheDirectoryURL.appendingPathComponent("\(hash).\(ext)")
            if fm.fileExists(atPath: fileURL.path),
               let attrs = try? fm.attributesOfItem(atPath: fileURL.path),
               let size = attrs[.size] as? NSNumber,
               size.int64Value > 1024 {
                return fileURL
            }
        }
        return nil
    }

    func invalidateCache(for url: URL) {
        let hash = stableHash(for: url.absoluteString)
        let fm = FileManager.default
        for ext in supportedExtensions {
            let fileURL = cacheDirectoryURL.appendingPathComponent("\(hash).\(ext)")
            try? fm.removeItem(at: fileURL)
        }
        let thumbURL = thumbnailFileURL(for: url)
        try? fm.removeItem(at: thumbURL)
    }

    func localFileURL(for url: URL) async -> URL? {
        if url.isFileURL {
            return url
        }
        if Self.isStreamingPlaylist(url) {
            return nil
        }
        if let existing = cachedLocalFileURL(for: url) {
            return existing
        }

        let key = url.absoluteString
        let task: Task<URL?, Never> = lock.withLock {
            if let existingTask = inFlightDownloads[key] {
                return existingTask
            }
            let newTask = Task.detached(priority: .userInitiated) { [weak self] () -> URL? in
                guard let self = self else { return nil }
                defer {
                    self.lock.withLock {
                        _ = self.inFlightDownloads.removeValue(forKey: key)
                    }
                }
                if let cached = self.cachedLocalFileURL(for: url) {
                    return cached
                }

                var request = URLRequest(url: url)
                request.timeoutInterval = 90
                request.cachePolicy = .reloadIgnoringLocalCacheData
                for (header, value) in Self.standardHTTPHeaders {
                    request.setValue(value, forHTTPHeaderField: header)
                }

                do {
                    let (tempURL, response) = try await self.session.download(for: request)
                    let fm = FileManager.default

                    if let httpResp = response as? HTTPURLResponse,
                       !(200...299).contains(httpResp.statusCode) {
                        try? fm.removeItem(at: tempURL)
                        return nil
                    }

                    if let mime = response.mimeType?.lowercased(),
                       mime.contains("text/html") || mime.contains("application/json") || mime.contains("text/plain") {
                        try? fm.removeItem(at: tempURL)
                        return nil
                    }

                    if let attrs = try? fm.attributesOfItem(atPath: tempURL.path),
                       let size = attrs[.size] as? NSNumber,
                       size.int64Value <= 1024 {
                        try? fm.removeItem(at: tempURL)
                        return nil
                    }

                    let resolvedExt = self.resolveFileExtension(for: url, mimeType: response.mimeType)
                    let hash = self.stableHash(for: key)
                    let destinationURL = self.cacheDirectoryURL.appendingPathComponent("\(hash).\(resolvedExt)")

                    if fm.fileExists(atPath: destinationURL.path) {
                        try? fm.removeItem(at: destinationURL)
                    }
                    try fm.moveItem(at: tempURL, to: destinationURL)
                    self.cleanupOldCacheIfNeeded(keeping: destinationURL, maxTotalBytes: 180 * 1024 * 1024)
                    return destinationURL
                } catch {
                    return nil
                }
            }
            inFlightDownloads[key] = newTask
            return newTask
        }

        return await task.value
    }

    private func resolveFileExtension(for url: URL, mimeType: String?) -> String {
        let ext = url.pathExtension.lowercased()
        if supportedExtensions.contains(ext) {
            return ext
        }
        if let mime = mimeType?.lowercased() {
            if mime.contains("quicktime") {
                return "mov"
            }
            if mime.contains("x-m4v") {
                return "m4v"
            }
        }
        return "mp4"
    }

    private func cleanupOldCacheIfNeeded(keeping protectedURL: URL, maxTotalBytes: Int64) {
        let fm = FileManager.default
        guard let urls = try? fm.contentsOfDirectory(
            at: cacheDirectoryURL,
            includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey, .isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else { return }

        var entries: [(url: URL, size: Int64, date: Date)] = []
        var totalSize: Int64 = 0

        for fileURL in urls {
            guard let values = try? fileURL.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey, .isRegularFileKey]),
                  values.isRegularFile == true else { continue }
            let size = Int64(values.fileSize ?? 0)
            let date = values.contentModificationDate ?? .distantPast
            entries.append((fileURL, size, date))
            totalSize += size
        }

        guard totalSize > maxTotalBytes else { return }
        let sortedOldestFirst = entries.sorted { $0.date < $1.date }
        for entry in sortedOldestFirst {
            if totalSize <= maxTotalBytes { break }
            if entry.url == protectedURL { continue }
            try? fm.removeItem(at: entry.url)
            totalSize -= entry.size
        }
    }
}

private final class OverviewVideoPosterCacheManager: @unchecked Sendable {
    static let shared = OverviewVideoPosterCacheManager()
    private let cache = NSCache<NSString, UIImage>()
    private let session: URLSession
    private let lock = NSLock()
    private var inFlightTasks: [String: Task<UIImage?, Never>] = [:]

    private init() {
        cache.countLimit = 40
        cache.totalCostLimit = 60 * 1024 * 1024
        let config = URLSessionConfiguration.default
        config.requestCachePolicy = .returnCacheDataElseLoad
        config.urlCache = URLCache(memoryCapacity: 25 * 1024 * 1024, diskCapacity: 100 * 1024 * 1024)
        session = URLSession(configuration: config)
    }

    func cachedImage(for urlString: String) -> UIImage? {
        cache.object(forKey: urlString as NSString)
    }

    func warmCachedDiskPosters(for videoURLs: [URL]) {
        for url in videoURLs where cachedImage(for: url.absoluteString) == nil {
            Task.detached(priority: .utility) {
                let key = url.absoluteString
                let thumbURL = OverviewDirectVideoCacheManager.shared.thumbnailFileURL(for: url)
                if let data = try? Data(contentsOf: thumbURL),
                   let image = UIImage(data: data) {
                    Self.shared.cache.setObject(image, forKey: key as NSString)
                }
            }
        }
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

    func prefetchVideoPosters(for videoURLs: [URL]) {
        for url in videoURLs where cachedImage(for: url.absoluteString) == nil {
            Task.detached(priority: .utility) {
                _ = await Self.shared.generateVideoThumbnail(for: url)
            }
        }
    }

    func generateVideoThumbnail(for videoURL: URL) async -> UIImage? {
        let key = videoURL.absoluteString
        if let existing = cachedImage(for: key) {
            return existing
        }

        let task: Task<UIImage?, Never> = lock.withLock {
            if let existingTask = inFlightTasks[key] {
                return existingTask
            }
            let newTask = Task.detached(priority: .utility) { [weak self] () -> UIImage? in
                guard let self = self else { return nil }
                defer {
                    self.lock.withLock {
                        _ = self.inFlightTasks.removeValue(forKey: key)
                    }
                }
                if let cached = self.cachedImage(for: key) {
                    return cached
                }

                // 1. Ưu tiên nạp ảnh thumbnail đã lưu sẵn trên đĩa (0ms)
                let diskThumbURL = OverviewDirectVideoCacheManager.shared.thumbnailFileURL(for: videoURL)
                if let data = try? Data(contentsOf: diskThumbURL),
                   let diskImage = UIImage(data: data) {
                    self.cache.setObject(diskImage, forKey: key as NSString)
                    return diskImage
                }

                var generatedImage: UIImage? = nil

                // 2. Nếu là Cloudflare Stream (.m3u8), thử tải trực tiếp ảnh poster chính chủ trước
                if OverviewDirectVideoCacheManager.isStreamingPlaylist(videoURL),
                   let streamThumbURLString = Self.cloudflareStreamThumbnailURLString(from: videoURL) {
                    generatedImage = await self.loadAndDecodeImage(urlString: streamThumbURLString)
                }

                // 3. Với video file trực tiếp (.mp4/.mov/.m4v trên Cloudflare Pages, GitHub...):
                // Tải về local cache bằng URLSession (Safari User-Agent) rồi trích xuất frame đầu tiên để tránh lỗi byte-range của AVFoundation
                if generatedImage == nil && !OverviewDirectVideoCacheManager.isStreamingPlaylist(videoURL) {
                    if let localURL = await OverviewDirectVideoCacheManager.shared.localFileURL(for: videoURL) {
                        let localAsset = AVURLAsset(url: localURL)
                        generatedImage = await Self.extractThumbnailImage(from: localAsset)
                        if generatedImage == nil {
                            OverviewDirectVideoCacheManager.shared.invalidateCache(for: videoURL)
                        }
                    }
                }

                // 4. Dự phòng: thử trích xuất trực tiếp từ remote AVURLAsset kèm HTTP headers chuẩn
                if generatedImage == nil {
                    let remoteAsset = AVURLAsset(
                        url: videoURL,
                        options: ["AVURLAssetHTTPHeaderFieldsKey": OverviewDirectVideoCacheManager.standardHTTPHeaders]
                    )
                    generatedImage = await Self.extractThumbnailImage(from: remoteAsset)
                }

                if let image = generatedImage {
                    self.cache.setObject(image, forKey: key as NSString)
                    if let jpegData = image.jpegData(compressionQuality: 0.82) {
                        try? jpegData.write(to: diskThumbURL, options: .atomic)
                    }
                    return image
                }
                return nil
            }
            inFlightTasks[key] = newTask
            return newTask
        }

        return await task.value
    }

    private static func cloudflareStreamThumbnailURLString(from url: URL) -> String? {
        guard let host = url.host?.lowercased(),
              host.contains("cloudflarestream.com") || host.contains("videodelivery.net") else {
            return nil
        }
        let comps = url.pathComponents.filter { $0 != "/" && !$0.isEmpty }
        guard let videoID = comps.first, videoID.count >= 16 else { return nil }
        return "https://\(host)/\(videoID)/thumbnails/thumbnail.jpg?time=1s"
    }

    private static func extractThumbnailImage(from asset: AVURLAsset) async -> UIImage? {
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 1080, height: 1920)
        generator.requestedTimeToleranceBefore = .positiveInfinity
        generator.requestedTimeToleranceAfter = .positiveInfinity

        let candidateTimes = [
            CMTime(seconds: 0.1, preferredTimescale: 600),
            CMTime(seconds: 0.5, preferredTimescale: 600),
            CMTime(seconds: 0.0, preferredTimescale: 600),
            CMTime(seconds: 1.0, preferredTimescale: 600)
        ]

        for time in candidateTimes {
            if #available(iOS 16.0, tvOS 16.0, *) {
                if let result = try? await generator.image(at: time) {
                    return UIImage(cgImage: result.image)
                }
            } else {
                if let cgImage = try? generator.copyCGImage(at: time, actualTime: nil) {
                    return UIImage(cgImage: cgImage)
                }
            }
        }
        return nil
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

@MainActor
private final class OverviewWebKitWarmupPool {
    static let shared = OverviewWebKitWarmupPool()
    let processPool = WKProcessPool()
    private init() {}
}

// MARK: - 🎬 TRÌNH PHÁT VIDEO TRỰC TIẾP CHO CLOUDFLARE / GITHUB VIDEO (AVPlayerViewController INLINE)
private struct OverviewDirectVideoPlayerView: UIViewControllerRepresentable {
    let videoURL: URL
    let isVisibleOnScreen: Bool
    var autoplay: Bool = true
    var onPlaybackFailed: (() -> Void)? = nil

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    private func makePlayerItem(for url: URL) -> AVPlayerItem {
        if url.isFileURL {
            return AVPlayerItem(asset: AVURLAsset(url: url))
        }
        let asset = AVURLAsset(
            url: url,
            options: ["AVURLAssetHTTPHeaderFieldsKey": OverviewDirectVideoCacheManager.standardHTTPHeaders]
        )
        return AVPlayerItem(asset: asset)
    }

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let controller = AVPlayerViewController()
        controller.showsPlaybackControls = true
        controller.videoGravity = .resizeAspect
        controller.view.backgroundColor = .black
        #if !os(tvOS)
        controller.allowsPictureInPicturePlayback = true
        controller.entersFullScreenWhenPlaybackBegins = false
        controller.exitsFullScreenWhenPlaybackEnds = false
        #endif

        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback, options: [])
        try? AVAudioSession.sharedInstance().setActive(true)

        let item = makePlayerItem(for: videoURL)
        let player = AVPlayer(playerItem: item)
        player.automaticallyWaitsToMinimizeStalling = true
        controller.player = player

        context.coordinator.player = player
        context.coordinator.loadedURL = videoURL
        context.coordinator.observe(item: item, onFailed: onPlaybackFailed)

        if autoplay && isVisibleOnScreen {
            player.play()
        }
        return controller
    }

    func updateUIViewController(_ uiViewController: AVPlayerViewController, context: Context) {
        if context.coordinator.loadedURL != videoURL {
            context.coordinator.loadedURL = videoURL
            let newItem = makePlayerItem(for: videoURL)
            context.coordinator.observe(item: newItem, onFailed: onPlaybackFailed)

            if let existingPlayer = context.coordinator.player {
                existingPlayer.replaceCurrentItem(with: newItem)
                if autoplay && isVisibleOnScreen {
                    existingPlayer.play()
                }
            } else {
                let player = AVPlayer(playerItem: newItem)
                player.automaticallyWaitsToMinimizeStalling = true
                uiViewController.player = player
                context.coordinator.player = player
                if autoplay && isVisibleOnScreen {
                    player.play()
                }
            }
        }

        if !isVisibleOnScreen {
            context.coordinator.player?.pause()
        }
    }

    static func dismantleUIViewController(_ uiViewController: AVPlayerViewController, coordinator: Coordinator) {
        coordinator.statusObservation?.invalidate()
        coordinator.statusObservation = nil
        coordinator.player?.pause()
        uiViewController.player = nil
        coordinator.player = nil
    }

    final class Coordinator {
        var player: AVPlayer?
        var loadedURL: URL?
        var statusObservation: NSKeyValueObservation?

        func observe(item: AVPlayerItem, onFailed: (() -> Void)?) {
            statusObservation?.invalidate()
            statusObservation = item.observe(\.status, options: [.new]) { observedItem, _ in
                if observedItem.status == .failed {
                    DispatchQueue.main.async {
                        onFailed?()
                    }
                }
            }
        }

        deinit {
            statusObservation?.invalidate()
        }
    }
}

private struct OverviewDirectVideoContainerView: SwiftUI.View {
    let videoURL: URL
    let isVisibleOnScreen: Bool
    let posterImage: UIImage?
    var autoplay: Bool = true

    @State private var resolvedPlaybackURL: URL? = nil
    @State private var isResolving: Bool = false
    @State private var hasFailed: Bool = false
    @State private var reloadToken: Int = 0

    var body: some SwiftUI.View {
        ZStack {
            SwiftUI.Color.black

            if let playbackURL = resolvedPlaybackURL, !hasFailed {
                OverviewDirectVideoPlayerView(
                    videoURL: playbackURL,
                    isVisibleOnScreen: isVisibleOnScreen,
                    autoplay: autoplay,
                    onPlaybackFailed: {
                        if playbackURL.isFileURL {
                            OverviewDirectVideoCacheManager.shared.invalidateCache(for: videoURL)
                        }
                        hasFailed = true
                    }
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                if let poster = posterImage {
                    GeometryReader { geo in
                        SwiftUI.Image(uiImage: poster)
                            .resizable()
                            .scaledToFill()
                            .frame(width: geo.size.width, height: geo.size.height)
                            .clipped()
                            .opacity(0.35)
                    }
                }

                if hasFailed {
                    VStack(spacing: 12) {
                        SwiftUI.Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 30, weight: .bold))
                            .foregroundColor(.yellow)

                        SwiftUI.Text("Không thể phát video này")
                            .font(.system(size: 14.5, weight: .bold))
                            .foregroundColor(.white)

                        SwiftUI.Button {
                            OverviewDirectVideoCacheManager.shared.invalidateCache(for: videoURL)
                            hasFailed = false
                            resolvedPlaybackURL = nil
                            reloadToken += 1
                        } label: {
                            HStack(spacing: 6) {
                                SwiftUI.Image(systemName: "arrow.clockwise")
                                    .font(.system(size: 13, weight: .bold))
                                SwiftUI.Text("Thử tải lại")
                                    .font(.system(size: 13.5, weight: .bold))
                            }
                            .foregroundColor(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 9)
                            .background(OverviewVideoCSSTheme.heroGradient)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(OverviewBounceButtonStyle())
                    }
                    .padding(16)
                } else {
                    VStack(spacing: 12) {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                            .scaleEffect(1.25)

                        SwiftUI.Text("Đang tải video...")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(SwiftUI.Color.black.opacity(0.6))
                            .clipShape(Capsule())
                    }
                }
            }
        }
        .task(id: "\(videoURL.absoluteString)_\(reloadToken)") {
            if OverviewDirectVideoCacheManager.isStreamingPlaylist(videoURL) {
                resolvedPlaybackURL = videoURL
                isResolving = false
                hasFailed = false
                return
            }

            if let cached = OverviewDirectVideoCacheManager.shared.cachedLocalFileURL(for: videoURL) {
                resolvedPlaybackURL = cached
                isResolving = false
                hasFailed = false
                return
            }

            isResolving = true
            hasFailed = false
            resolvedPlaybackURL = nil

            if let downloadedURL = await OverviewDirectVideoCacheManager.shared.localFileURL(for: videoURL) {
                resolvedPlaybackURL = downloadedURL
                isResolving = false
            } else {
                // Dự phòng: thử stream trực tiếp kèm HTTP headers nếu không tải local được
                resolvedPlaybackURL = videoURL
                isResolving = false
            }
        }
    }
}

// MARK: - 📱 KHUNG VIDEO CÓ KÍCH THƯỚC & KIỂU DÁNG GIỐNG HỆT KHUNG ẢNH (GuideStyledImageView)
private struct OverviewIPhone14VerticalVideoFrameView: SwiftUI.View {
    let source: OverviewVideoSource
    @State private var isPlayerActive: Bool = false
    @State private var isVisibleOnScreen: Bool = true
    @State private var posterImage: UIImage? = nil
    @State private var videoAspectRatio: CGFloat = 9.0 / 19.5

    private let outerCornerRadius: CGFloat = OverviewVideoCSSTheme.mediaFrameCornerRadius
    private let innerCornerRadius: CGFloat = OverviewVideoCSSTheme.mediaFrameInnerCornerRadius
    private let borderThickness: CGFloat = OverviewVideoCSSTheme.mediaFrameLineWidth

    var body: some SwiftUI.View {
        ZStack {
            SwiftUI.Color.black

            if isPlayerActive {
                switch source {
                case .youtube(let videoID):
                    OverviewYouTubeVerticalPlayerWebView(
                        videoID: videoID,
                        isVisibleOnScreen: isVisibleOnScreen,
                        autoplay: true
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .transition(.opacity)

                case .directVideo(let videoURL):
                    OverviewDirectVideoContainerView(
                        videoURL: videoURL,
                        isVisibleOnScreen: isVisibleOnScreen,
                        posterImage: posterImage,
                        autoplay: true
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .transition(.opacity)
                }
            } else {
                posterPreviewLayer
            }
        }
        .aspectRatio(videoAspectRatio, contentMode: .fit)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: innerCornerRadius, style: .continuous))
        .padding(borderThickness)
        .background(
            RoundedRectangle(cornerRadius: outerCornerRadius, style: .continuous)
                .fill(OverviewVideoCSSTheme.mediaFrameBorderGradient)
        )
        .clipShape(RoundedRectangle(cornerRadius: outerCornerRadius, style: .continuous))
        .shadow(color: OverviewVideoCSSTheme.secondary.opacity(0.24), radius: 15, x: 0, y: 7)
        .padding(.vertical, 4)
        .task(id: source.cacheIdentifier) {
            switch source {
            case .youtube(let videoID):
                let maxResThumbnailURL = "https://i.ytimg.com/vi/\(videoID)/maxresdefault.jpg"
                let hqThumbnailURL = "https://i.ytimg.com/vi/\(videoID)/hqdefault.jpg"

                if let cached = OverviewVideoPosterCacheManager.shared.cachedImage(for: maxResThumbnailURL)
                    ?? OverviewVideoPosterCacheManager.shared.cachedImage(for: hqThumbnailURL) {
                    applyPosterAndUpdateAspect(cached, isDirectVideo: false)
                    return
                }
                if let loadedMax = await OverviewVideoPosterCacheManager.shared.loadAndDecodeImage(urlString: maxResThumbnailURL) {
                    applyPosterAndUpdateAspect(loadedMax, isDirectVideo: false)
                } else if let loadedHQ = await OverviewVideoPosterCacheManager.shared.loadAndDecodeImage(urlString: hqThumbnailURL) {
                    applyPosterAndUpdateAspect(loadedHQ, isDirectVideo: false)
                }

            case .directVideo(let videoURL):
                if let cached = OverviewVideoPosterCacheManager.shared.cachedImage(for: videoURL.absoluteString) {
                    applyPosterAndUpdateAspect(cached, isDirectVideo: true)
                    return
                }
                if let generated = await OverviewVideoPosterCacheManager.shared.generateVideoThumbnail(for: videoURL) {
                    applyPosterAndUpdateAspect(generated, isDirectVideo: true)
                }
            }
        }
        .onAppear {
            isVisibleOnScreen = true
        }
        .onDisappear {
            isVisibleOnScreen = false
        }
    }

    private func applyPosterAndUpdateAspect(_ image: UIImage, isDirectVideo: Bool) {
        self.posterImage = image
        guard isDirectVideo, image.size.width > 0, image.size.height > 0 else { return }
        let ratio = image.size.width / image.size.height
        if ratio > 0.2 && ratio < 4.0 {
            self.videoAspectRatio = ratio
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
        .buttonStyle(OverviewBounceButtonStyle())
    }
}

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

private struct OverviewVideoGuideSectionView: SwiftUI.View {
    let source: OverviewVideoSource

    var body: some SwiftUI.View {
        OverviewIPhone14VerticalVideoFrameView(source: source)
    }
}

private final class OverviewHostedVideoSectionView: UIView {
    private let hostingController: UIHostingController<OverviewVideoGuideSectionView>

    init(source: OverviewVideoSource, parentViewController: UIViewController?) {
        let rootView = OverviewVideoGuideSectionView(source: source)
        self.hostingController = UIHostingController(rootView: rootView)
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = .clear

        hostingController.view.translatesAutoresizingMaskIntoConstraints = false
        hostingController.view.backgroundColor = .clear
        if #available(iOS 16.0, tvOS 16.0, *) {
            hostingController.sizingOptions = .intrinsicContentSize
        }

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

    convenience init(videoID: String, parentViewController: UIViewController?) {
        self.init(source: .youtube(videoID), parentViewController: parentViewController)
    }

    convenience init(videoURL: URL, parentViewController: UIViewController?) {
        self.init(source: .directVideo(videoURL), parentViewController: parentViewController)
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

// MARK: - 🔄 XỬ LÝ TỰ ĐỘNG LINK GITHUB USER-ATTACHMENTS (CÓ THỂ LÀ ẢNH HOẶC VIDEO KHÔNG ĐUÔI FILE)
private final class GuideGitHubAttachmentDynamicView: UIView {
    private let attachmentURL: URL
    private weak var parentViewController: UIViewController?
    private let onTapImage: ((UIImage) -> Void)?

    private let loadingContainer = SourcesThemedCardView()
    private let spinner = UIActivityIndicatorView(style: .medium)
    private var loadingHeightConstraint: NSLayoutConstraint?

    init(url: URL, parentViewController: UIViewController?, onTapImage: ((UIImage) -> Void)?) {
        self.attachmentURL = url
        self.parentViewController = parentViewController
        self.onTapImage = onTapImage
        super.init(frame: .zero)
        setupPlaceholder()
        resolveMediaTypeAndMount()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupPlaceholder() {
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = .clear

        loadingContainer.translatesAutoresizingMaskIntoConstraints = false
        SourcesCSSTheme.applyCardStyle(to: loadingContainer, cornerRadius: SourcesCSSTheme.cornerRadius)

        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.color = SourcesCSSTheme.blue
        spinner.startAnimating()

        loadingContainer.addSubview(spinner)
        addSubview(loadingContainer)

        let heightConstraint = loadingContainer.heightAnchor.constraint(equalToConstant: 120)
        self.loadingHeightConstraint = heightConstraint

        NSLayoutConstraint.activate([
            loadingContainer.leadingAnchor.constraint(equalTo: leadingAnchor),
            loadingContainer.trailingAnchor.constraint(equalTo: trailingAnchor),
            loadingContainer.topAnchor.constraint(equalTo: topAnchor),
            loadingContainer.bottomAnchor.constraint(equalTo: bottomAnchor),
            heightConstraint,

            spinner.centerXAnchor.constraint(equalTo: loadingContainer.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: loadingContainer.centerYAnchor)
        ])
    }

    private func resolveMediaTypeAndMount() {
        Task { @MainActor [weak self] in
            guard let self = self else { return }
            let isVideo = await Self.detectIfURLIsVideo(self.attachmentURL)
            self.loadingHeightConstraint?.isActive = false
            self.loadingContainer.removeFromSuperview()

            let contentView: UIView
            if isVideo {
                contentView = OverviewHostedVideoSectionView(
                    videoURL: self.attachmentURL,
                    parentViewController: self.parentViewController
                )
            } else {
                let imageViewCard = GuideStyledImageView(url: self.attachmentURL)
                imageViewCard.onTapImage = self.onTapImage
                contentView = imageViewCard
            }

            contentView.translatesAutoresizingMaskIntoConstraints = false
            self.addSubview(contentView)
            NSLayoutConstraint.activate([
                contentView.leadingAnchor.constraint(equalTo: self.leadingAnchor),
                contentView.trailingAnchor.constraint(equalTo: self.trailingAnchor),
                contentView.topAnchor.constraint(equalTo: self.topAnchor),
                contentView.bottomAnchor.constraint(equalTo: self.bottomAnchor)
            ])

            self.setNeedsLayout()
            self.layoutIfNeeded()
            self.superview?.setNeedsLayout()
            self.superview?.layoutIfNeeded()
        }
    }

    private static func detectIfURLIsVideo(_ url: URL) async -> Bool {
        var headRequest = URLRequest(url: url)
        headRequest.httpMethod = "HEAD"
        headRequest.timeoutInterval = 12
        headRequest.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15", forHTTPHeaderField: "User-Agent")

        if let (_, response) = try? await URLSession.shared.data(for: headRequest) {
            if let mime = response.mimeType?.lowercased(), mime.hasPrefix("video/") {
                return true
            }
            if let finalURL = response.url?.absoluteString.lowercased(),
               GuideParser.hasVideoExtension(in: finalURL) {
                return true
            }
        }

        // Dự phòng nếu máy chủ chặn HEAD: chỉ tải 1 byte đầu để kiểm tra header phản hồi
        var rangeRequest = URLRequest(url: url)
        rangeRequest.httpMethod = "GET"
        rangeRequest.timeoutInterval = 12
        rangeRequest.setValue("bytes=0-1", forHTTPHeaderField: "Range")
        rangeRequest.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15", forHTTPHeaderField: "User-Agent")

        if let (_, response) = try? await URLSession.shared.data(for: rangeRequest) {
            if let mime = response.mimeType?.lowercased(), mime.hasPrefix("video/") {
                return true
            }
            if let finalURL = response.url?.absoluteString.lowercased(),
               GuideParser.hasVideoExtension(in: finalURL) {
                return true
            }
        }

        return false
    }
}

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
        gradientLayer.colors = [
            SourcesCSSTheme.uiBgGradientStart.resolvedColor(with: traitCollection).cgColor,
            SourcesCSSTheme.uiBgGradientEnd.resolvedColor(with: traitCollection).cgColor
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
        gradientLayer.colors = [
            SourcesCSSTheme.blue.resolvedColor(with: traitCollection).cgColor,
            SourcesCSSTheme.purple.resolvedColor(with: traitCollection).cgColor
        ]
        gradientLayer.startPoint = CGPoint(x: 0.0, y: 0.5)
        gradientLayer.endPoint = CGPoint(x: 1.0, y: 0.5)
        layer.cornerRadius = 1.75
        clipsToBounds = true
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            setupGradient()
        }
    }
}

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
        let blueColor = SourcesCSSTheme.blue.resolvedColor(with: traitCollection)
        let purpleColor = SourcesCSSTheme.purple.resolvedColor(with: traitCollection)
        gradientLayer.colors = [
            blueColor.withAlphaComponent(0.85).cgColor,
            purpleColor.withAlphaComponent(0.75).cgColor,
            blueColor.withAlphaComponent(0.85).cgColor
        ]
        gradientLayer.locations = [0.0, 0.5, 1.0]
        gradientLayer.startPoint = CGPoint(x: 0.0, y: 0.0)
        gradientLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            setupGradientBorder()
        }
    }
}

@objc(SourcesFooterView)
private final class SourcesFooterView: TextCollectionReusableView {
    @IBOutlet var activityIndicatorView: UIActivityIndicatorView!
    @IBOutlet var textView: UITextView!
}

private struct GuideContentBlock: Hashable {
    enum BlockType: Hashable {
        case text(String)
        case image(URL)
        case youtube(String)
        case githubVideo(URL)
        case githubAttachment(URL)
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
            switch $0.type {
            case .youtube, .githubVideo:
                return true
            default:
                return false
            }
        }.count
    }

    var downloadCount: Int {
        return blocks.filter {
            if case .download = $0.type { return true }
            return false
        }.count
    }

    var attachmentCount: Int {
        return blocks.filter {
            if case .githubAttachment = $0.type { return true }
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
        return "• Nhấn để xem chi tiết hướng dẫn đầy đủ và hình ảnh minh họa..."
    }
}

private enum GuideParser {
    static let githubGuideURL = "https://ipaa.pages.dev/SiidaStore/huongdan.txt"

    private static let videoExtensions = [".mp4", ".mov", ".m4v", ".webm", ".mkv", ".avi", ".m3u8"]
    private static let imageExtensions = [".jpg", ".jpeg", ".png", ".gif", ".webp", ".heic", ".bmp", ".svg"]

    private enum DetectedLinkType {
        case githubImage(URL)
        case githubVideo(URL)
        case githubAttachment(URL)
        case youtubeVideo(String)
        case downloadLink(URL)
    }

    static func hasVideoExtension(in lowercasedURLString: String) -> Bool {
        return videoExtensions.contains { ext in
            lowercasedURLString.hasSuffix(ext)
                || lowercasedURLString.contains("\(ext)?")
                || lowercasedURLString.contains("\(ext)#")
                || lowercasedURLString.contains("\(ext)&")
        }
    }

    static func hasImageExtension(in lowercasedURLString: String) -> Bool {
        return imageExtensions.contains { ext in
            lowercasedURLString.hasSuffix(ext)
                || lowercasedURLString.contains("\(ext)?")
                || lowercasedURLString.contains("\(ext)#")
                || lowercasedURLString.contains("\(ext)&")
        }
    }

    static func stripLeadingNumberOrBullet(from line: String) -> String {
        var cleaned = line.trimmingCharacters(in: .whitespacesAndNewlines)
        let pattern = #"^(?:(?:\d+[\.\)\:\-]?)|(?:[•\-\*\+]))\s*"#
        if let range = cleaned.range(of: pattern, options: .regularExpression) {
            cleaned.removeSubrange(range)
        }
        return cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
    }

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

    static func convertToRawGitHubURL(_ urlString: String) -> URL? {
        var cleaned = cleanCandidateURLString(urlString)
        guard !cleaned.isEmpty else { return nil }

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

    static func extractGitHubVideoURL(from urlString: String) -> URL? {
        let cleaned = cleanCandidateURLString(urlString)
        guard cleaned.lowercased().hasPrefix("http://") || cleaned.lowercased().hasPrefix("https://"),
              !cleaned.contains(" ") else {
            return nil
        }

        let lower = cleaned.lowercased()
        let isCloudSharePortal = lower.contains("drive.google.com")
            || lower.contains("mega.nz")
            || lower.contains("mediafire.com")
            || lower.contains("icloud.com")
            || lower.contains("1drv.ms")
            || lower.contains("dropbox.com")
        guard !isCloudSharePortal else { return nil }

        if hasVideoExtension(in: lower) {
            return convertToRawGitHubURL(cleaned)
        }

        if (lower.contains("cloudflarestream.com/") || lower.contains("videodelivery.net/")),
           let url = URL(string: cleaned) {
            let comps = url.pathComponents.filter { $0 != "/" && !$0.isEmpty }
            if let videoID = comps.first, videoID.count >= 16, !lower.contains(".m3u8") {
                let rawHost = (url.host ?? "videodelivery.net").lowercased()
                let manifestHost = rawHost.hasPrefix("customer-") ? rawHost : "videodelivery.net"
                return URL(string: "https://\(manifestHost)/\(videoID)/manifest/video.m3u8")
            }
        }

        return nil
    }

    static func extractGitHubImageURL(from urlString: String) -> URL? {
        let cleaned = cleanCandidateURLString(urlString)
        guard cleaned.lowercased().hasPrefix("http://") || cleaned.lowercased().hasPrefix("https://"),
              !cleaned.contains(" ") else {
            return nil
        }

        let lower = cleaned.lowercased()
        let isCloudSharePortal = lower.contains("drive.google.com")
            || lower.contains("mega.nz")
            || lower.contains("mediafire.com")
            || lower.contains("icloud.com")
            || lower.contains("1drv.ms")
            || lower.contains("dropbox.com")
        guard !isCloudSharePortal else { return nil }

        if hasImageExtension(in: lower) {
            return convertToRawGitHubURL(cleaned)
        }
        return nil
    }

    static func extractGitHubUserAttachmentURL(from urlString: String) -> URL? {
        let cleaned = cleanCandidateURLString(urlString)
        guard cleaned.lowercased().hasPrefix("http://") || cleaned.lowercased().hasPrefix("https://"),
              !cleaned.contains(" ") else {
            return nil
        }

        let lower = cleaned.lowercased()
        if lower.contains("github.com/user-attachments/assets/") {
            return URL(string: cleaned)
        }
        return nil
    }

    private static func classifyURL(from rawCandidate: String) -> DetectedLinkType? {
        let cleaned = cleanCandidateURLString(rawCandidate)
        guard cleaned.lowercased().hasPrefix("http://") || cleaned.lowercased().hasPrefix("https://"),
              !cleaned.contains(" ") else {
            return nil
        }

        if let ytID = extractYouTubeVideoID(from: cleaned) {
            return .youtubeVideo(ytID)
        }

        if let ghVideoURL = extractGitHubVideoURL(from: cleaned) {
            return .githubVideo(ghVideoURL)
        }

        if let ghImageURL = extractGitHubImageURL(from: cleaned) {
            return .githubImage(ghImageURL)
        }

        if let ghAttachmentURL = extractGitHubUserAttachmentURL(from: cleaned) {
            return .githubAttachment(ghAttachmentURL)
        }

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

    static func parse(_ rawText: String) -> [GuideArticle] {
        let normalized = rawText
            .replacingOccurrences(of: "\u{FEFF}", with: "")
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        let lines = normalized.components(separatedBy: "\n")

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
                if !trimmed.isEmpty && trimmed.range(of: #"^[.,…\s]+$"#, options: .regularExpression) != nil {
                    continue
                }
                if currentNumber != nil {
                    currentLines.append(line)
                }
            }
        }

        finalizeCurrentArticle()

        return articles.sorted { $0.orderNumber > $1.orderNumber }
    }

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
            case .githubVideo(let videoURL):
                blocks.append(GuideContentBlock(type: .githubVideo(videoURL)))
            case .githubAttachment(let attURL):
                blocks.append(GuideContentBlock(type: .githubAttachment(attURL)))
            case .youtubeVideo(let videoID):
                blocks.append(GuideContentBlock(type: .youtube(videoID)))
            case .downloadLink(let dlURL):
                blocks.append(GuideContentBlock(type: .download(dlURL)))
            }
        }

        for line in lines {
            let strippedLine = stripLeadingNumberOrBullet(from: line)

            if let directLink = classifyURL(from: strippedLine) {
                flushTextBuffer()
                appendDetectedLink(directLink)
                continue
            }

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

// MARK: - 🏷️ HEADER ĐẦU TRANG CHUẨN
private final class GuidesHeroHeaderView: UIView {
    private let heroCard = UIView()
    private let heroClipView = UIView()
    private let heroGradient = CAGradientLayer()
    private let decorCircle = UIView()
    private let heroIconBadge = UIView()
    private let heroIconGradient = CAGradientLayer()
    private let heroIconView = UIImageView()

    private let sectionIconBox = UIView()
    private let sectionIconView = UIImageView()
    private let sectionTitleLabel = UILabel()
    private let underlineView = SourcesAccentUnderlineView()
    private let countBadgeButton = UIButton(type: .system)
    private let countBadgeGradient = CAGradientLayer()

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

        decorCircle.translatesAutoresizingMaskIntoConstraints = false
        decorCircle.backgroundColor = UIColor.white.withAlphaComponent(0.12)
        decorCircle.layer.cornerRadius = 60
        decorCircle.isUserInteractionEnabled = false
        heroClipView.addSubview(decorCircle)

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

        let titleLabel = UILabel()
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = "Tin tức & Sửa lỗi"
        if let roundedDesc = UIFont.systemFont(ofSize: 23, weight: .heavy).fontDescriptor.withDesign(.rounded) {
            titleLabel.font = UIFont(descriptor: roundedDesc, size: 23)
        } else {
            titleLabel.font = UIFont.systemFont(ofSize: 23, weight: .heavy)
        }
        titleLabel.textColor = SourcesCSSTheme.white
        titleLabel.textAlignment = .center
        titleLabel.layer.shadowColor = UIColor.black.cgColor
        titleLabel.layer.shadowOffset = CGSize(width: 0, height: 2)
        titleLabel.layer.shadowRadius = 4
        titleLabel.layer.shadowOpacity = 0.28

        titleStack.addArrangedSubview(heroIconBadge)
        titleStack.addArrangedSubview(titleLabel)

        let subLabel = UILabel()
        subLabel.translatesAutoresizingMaskIntoConstraints = false
        subLabel.text = "Cẩm nang khắc phục sự cố do cộng đồng mạng chia sẻ"
        subLabel.font = UIFont.systemFont(ofSize: 13.5, weight: .semibold)
        subLabel.textColor = SourcesCSSTheme.white.withAlphaComponent(0.96)
        subLabel.textAlignment = .center
        subLabel.numberOfLines = 2

        heroClipView.addSubview(titleStack)
        heroClipView.addSubview(subLabel)
        heroCard.addSubview(heroClipView)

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
        sectionTitleLabel.text = "TỔNG HỢP CÁC DANH MỤC"
        sectionTitleLabel.textColor = SourcesCSSTheme.blue
        if let roundedSecDesc = UIFont.systemFont(ofSize: 15, weight: .heavy).fontDescriptor.withDesign(.rounded) {
            sectionTitleLabel.font = UIFont(descriptor: roundedSecDesc, size: 15)
        } else {
            sectionTitleLabel.font = UIFont.systemFont(ofSize: 15, weight: .heavy)
        }

        underlineView.translatesAutoresizingMaskIntoConstraints = false

        countBadgeButton.translatesAutoresizingMaskIntoConstraints = false
        countBadgeButton.setTitle("  Mới nhất ▲  ", for: .normal)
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

            subLabel.topAnchor.constraint(equalTo: titleStack.bottomAnchor, constant: 6),
            subLabel.leadingAnchor.constraint(equalTo: heroClipView.leadingAnchor, constant: 14),
            subLabel.trailingAnchor.constraint(equalTo: heroClipView.trailingAnchor, constant: -14),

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
    }

    func updateCount(_ count: Int) {
        if count > 0 {
            countBadgeButton.setTitle("  \(count) bài viết  ", for: .normal)
            countBadgeButton.isHidden = false
            setNeedsLayout()
            layoutIfNeeded()
        } else {
            countBadgeButton.isHidden = true
        }
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            heroCard.layer.shadowColor = SourcesCSSTheme.blue.resolvedColor(with: traitCollection).cgColor
            countBadgeGradient.colors = [
                SourcesCSSTheme.blue.resolvedColor(with: traitCollection).cgColor,
                SourcesCSSTheme.purple.resolvedColor(with: traitCollection).cgColor
            ]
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

// MARK: - 🗂️ NHÃN TAG PILL GỌN ĐẸP CÓ PADDING CHUẨN (CÁCH 1)
private final class GuidePillTagLabel: UILabel {
    var textInsets = UIEdgeInsets(top: 3.5, left: 7.5, bottom: 3.5, right: 7.5)

    override func drawText(in rect: CGRect) {
        super.drawText(in: rect.inset(by: textInsets))
    }

    override var intrinsicContentSize: CGSize {
        let size = super.intrinsicContentSize
        guard size.width > 0 else { return .zero }
        return CGSize(
            width: ceil(size.width + textInsets.left + textInsets.right),
            height: ceil(size.height + textInsets.top + textInsets.bottom)
        )
    }
}

// MARK: - 🗂️ THANH TIÊU ĐỀ HƯỚNG DẪN (ĐÃ TỐI ƯU GỌN ICON + SỐ & KHÓA CHỐNG TRÀN KHUNG)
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
    private let priorityTagLabel = GuidePillTagLabel()
    private let stepsTagLabel = GuidePillTagLabel()
    private let imagesTagLabel = GuidePillTagLabel()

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

        cardView.translatesAutoresizingMaskIntoConstraints = false
        SourcesCSSTheme.applyCardStyle(to: cardView, cornerRadius: SourcesCSSTheme.cornerRadius)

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

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = UIFont.systemFont(ofSize: 14.6, weight: .semibold)
        titleLabel.textColor = SourcesCSSTheme.pureBlack
        titleLabel.numberOfLines = 2

        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false
        subtitleLabel.font = UIFont.systemFont(ofSize: 12.6, weight: .medium)
        subtitleLabel.textColor = SourcesCSSTheme.subText
        subtitleLabel.numberOfLines = 1

        metaStackView.translatesAutoresizingMaskIntoConstraints = false
        metaStackView.axis = .horizontal
        metaStackView.spacing = 6
        metaStackView.alignment = .center
        metaStackView.distribution = .fill

        styleTagLabel(priorityTagLabel, bgColor: SourcesCSSTheme.magenta.withAlphaComponent(0.13), textColor: SourcesCSSTheme.magenta)
        styleTagLabel(stepsTagLabel, bgColor: SourcesCSSTheme.blue.withAlphaComponent(0.12), textColor: SourcesCSSTheme.blue)
        styleTagLabel(imagesTagLabel, bgColor: SourcesCSSTheme.purple.withAlphaComponent(0.12), textColor: SourcesCSSTheme.purple)

        // Ưu tiên giữ nguyên chữ của Mới và Bước, cho phép thẻ Media co nhẹ chữ nếu màn hình quá hẹp
        priorityTagLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        stepsTagLabel.setContentCompressionResistancePriority(.defaultHigh, for: .horizontal)
        imagesTagLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        imagesTagLabel.adjustsFontSizeToFitWidth = true
        imagesTagLabel.minimumScaleFactor = 0.82

        priorityTagLabel.setContentHuggingPriority(.required, for: .horizontal)
        stepsTagLabel.setContentHuggingPriority(.required, for: .horizontal)
        imagesTagLabel.setContentHuggingPriority(.required, for: .horizontal)

        metaStackView.addArrangedSubview(priorityTagLabel)
        metaStackView.addArrangedSubview(stepsTagLabel)
        metaStackView.addArrangedSubview(imagesTagLabel)

        cardView.addSubview(badgeContainer)
        cardView.addSubview(titleLabel)
        cardView.addSubview(subtitleLabel)
        cardView.addSubview(metaStackView)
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

            titleLabel.leadingAnchor.constraint(equalTo: badgeContainer.trailingAnchor, constant: 13),
            titleLabel.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -14),
            titleLabel.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 14),

            subtitleLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            subtitleLabel.trailingAnchor.constraint(equalTo: titleLabel.trailingAnchor),
            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 4),

            metaStackView.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            metaStackView.trailingAnchor.constraint(lessThanOrEqualTo: cardView.trailingAnchor, constant: -14),
            metaStackView.topAnchor.constraint(equalTo: subtitleLabel.bottomAnchor, constant: 8),
            metaStackView.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -13)
        ])
    }

    private func styleTagLabel(_ label: GuidePillTagLabel, bgColor: UIColor, textColor: UIColor) {
        label.font = UIFont.systemFont(ofSize: 11, weight: .heavy)
        label.textColor = textColor
        label.backgroundColor = bgColor
        label.numberOfLines = 1
        label.lineBreakMode = .byTruncatingTail
        label.layer.cornerRadius = 7.5
        if #available(iOS 13.0, tvOS 13.0, *) {
            label.layer.cornerCurve = .continuous
        }
        label.layer.masksToBounds = true
    }

    func configure(with article: GuideArticle, isTopPriority: Bool) {
        badgeNumberLabel.text = "#\(article.orderNumber)"
        titleLabel.text = article.title
        subtitleLabel.text = article.previewSubtitle

        if isTopPriority {
            priorityTagLabel.text = "★ Mới"
            priorityTagLabel.isHidden = false
        } else {
            priorityTagLabel.isHidden = true
        }

        let steps = article.stepCount
        stepsTagLabel.text = steps > 0 ? "\(steps) bước" : "Chi tiết"

        // Gộp ảnh + đính kèm thành con số gọn gàng theo Cách 1: [🖼 1  🎬 2  ⬇️ 1]
        let imgs = article.imageCount + article.attachmentCount
        let vids = article.videoCount
        let dls = article.downloadCount

        var mediaParts: [String] = []
        if imgs > 0 { mediaParts.append("🖼 \(imgs)") }
        if vids > 0 { mediaParts.append("🎬 \(vids)") }
        if dls > 0 { mediaParts.append("⬇️ \(dls)") }

        if !mediaParts.isEmpty {
            imagesTagLabel.text = mediaParts.joined(separator: "  ")
            imagesTagLabel.isHidden = false
        } else {
            imagesTagLabel.isHidden = true
        }
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            SourcesCSSTheme.applyCardStyle(to: cardView, cornerRadius: SourcesCSSTheme.cornerRadius, traitCollection: traitCollection)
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

// MARK: - 📱 KHUNG HIỂN THỊ ẢNH VIỀN ĐẬM GRADIENT BAO TRỌN 100% 4 CẠNH ẢNH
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
        innerClipContainer.backgroundColor = SourcesCSSTheme.cardBackground
        innerClipContainer.layer.cornerRadius = innerRadius
        if #available(iOS 13.0, tvOS 13.0, *) {
            innerClipContainer.layer.cornerCurve = .continuous
        }
        innerClipContainer.clipsToBounds = true

        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.contentMode = .scaleAspectFill
        imageView.backgroundColor = SourcesCSSTheme.cardBackground
        imageView.clipsToBounds = true
        imageView.isUserInteractionEnabled = true

        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(handleImageTap))
        imageView.addGestureRecognizer(tapGesture)

        shimmerActivity.translatesAutoresizingMaskIntoConstraints = false
        shimmerActivity.color = SourcesCSSTheme.blue
        shimmerActivity.hidesWhenStopped = true

        errorLabel.translatesAutoresizingMaskIntoConstraints = false
        errorLabel.text = "Không thể tải hình ảnh minh họa"
        errorLabel.font = UIFont.systemFont(ofSize: 13.5, weight: .semibold)
        errorLabel.textColor = SourcesCSSTheme.pureBlack
        errorLabel.textAlignment = .center
        errorLabel.isHidden = true

        retryButton.translatesAutoresizingMaskIntoConstraints = false
        retryButton.setTitle("  Thử tải lại ảnh  ", for: .normal)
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

// MARK: - ⬇️ NÚT TẢI NỔI KHỐI RÕ NÉT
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

        titleLabel.text = "Nhấn Vào Đây Để Tải Về"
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
        if isLoading {
            iconImageView.isHidden = true
            spinner.startAnimating()
            titleLabel.text = "Đang Tải Về"
            gradientLayer.colors = [
                SourcesCSSTheme.purple.cgColor,
                SourcesCSSTheme.blue.cgColor
            ]
        } else {
            spinner.stopAnimating()
            iconImageView.isHidden = false
            titleLabel.text = "Nhấn Vào Đây Để Tải Về"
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

// MARK: - ⬇️ KHUNG TẢI VỀ
private final class GuideDownloadActionCardView: UIView {
    private let downloadURL: URL
    private weak var hostViewController: UIViewController?

    private let cardContainer = SourcesThemedCardView()
    private let mainStack = UIStackView()

    private let noticeBannerView = UIView()
    private let noticeIconView = UIImageView()
    private let noticeTextLabel = UILabel()

    private let downloadButton = ProminentGradientDownloadButton()

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            noticeBannerView.layer.borderColor = SourcesCSSTheme.blue.resolvedColor(with: traitCollection).withAlphaComponent(0.35).cgColor
        }
    }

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

        noticeBannerView.translatesAutoresizingMaskIntoConstraints = false
        noticeBannerView.backgroundColor = SourcesCSSTheme.light
        noticeBannerView.layer.cornerRadius = SourcesCSSTheme.innerCornerRadius
        if #available(iOS 13.0, tvOS 13.0, *) {
            noticeBannerView.layer.cornerCurve = .continuous
        }
        noticeBannerView.layer.borderWidth = 1.2
        noticeBannerView.layer.borderColor = SourcesCSSTheme.blue.resolvedColor(with: traitCollection).withAlphaComponent(0.35).cgColor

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
        let mainText = "Chờ tải xong bạn chọn Lưu Vào Tệp để lưu file"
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
        let highlightRange = nsMain.range(of: "Lưu Vào Tệp", options: .caseInsensitive)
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

// MARK: - 🔍 TRÌNH XEM ẢNH PHÓNG TO TOÀN MÀN HÌNH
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

// MARK: - 📖 TRANG CHI TIẾT BÀI HƯỚNG DẪN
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
        return self.traitCollection.userInterfaceStyle == .dark ? .lightContent : .darkContent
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

        let directVideoURLs = article.blocks.compactMap { block -> URL? in
            if case .githubVideo(let url) = block.type { return url }
            return nil
        }
        if !directVideoURLs.isEmpty {
            OverviewVideoPosterCacheManager.shared.prefetchVideoPosters(for: directVideoURLs)
        }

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

    private func setupHeroHeader() {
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
        badgePill.text = "  ✦ CHỦ ĐỀ #\(article.orderNumber)  "
        badgePill.font = UIFont.systemFont(ofSize: 11.5, weight: .heavy)
        badgePill.textColor = SourcesCSSTheme.heroBlue
        badgePill.backgroundColor = SourcesCSSTheme.heroPillBg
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
        subLabel.text = "Mọi cách khắc phục không đảm bảo thành công 100%, bạn cần kiên nhẫn và thực hiện lại nhiều lần."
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
        primaryLabel.text = "HƯỚNG DẪN & KHẮC PHỤC SỰ CỐ"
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
            let emptyCard = makeTextCardView(for: "Nội dung hướng dẫn đang được cập nhật.")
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
                let overviewVideoView = OverviewHostedVideoSectionView(videoID: videoID, parentViewController: self)
                contentStackView.addArrangedSubview(overviewVideoView)

            case .githubVideo(let videoURL):
                let overviewGitHubVideoView = OverviewHostedVideoSectionView(videoURL: videoURL, parentViewController: self)
                contentStackView.addArrangedSubview(overviewGitHubVideoView)

            case .githubAttachment(let attachmentURL):
                let dynamicMediaView = GuideGitHubAttachmentDynamicView(
                    url: attachmentURL,
                    parentViewController: self,
                    onTapImage: { [weak self] tappedImage in
                        let previewVC = GuideImagePreviewController(image: tappedImage)
                        self?.present(previewVC, animated: true)
                    }
                )
                contentStackView.addArrangedSubview(dynamicMediaView)

            case .download(let downloadURL):
                let downloadCard = GuideDownloadActionCardView(url: downloadURL, hostViewController: self)
                contentStackView.addArrangedSubview(downloadCard)
            }
        }
    }

    private func makeTextCardView(for rawText: String) -> UIView {
        let card = SourcesThemedCardView()
        card.translatesAutoresizingMaskIntoConstraints = false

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
        let row = SourcesThemedInnerRowView()
        row.translatesAutoresizingMaskIntoConstraints = false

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

    private func setupFloatingBackButton() {
        let btn = UIButton(type: .system)
        btn.translatesAutoresizingMaskIntoConstraints = false

        let config = UIImage.SymbolConfiguration(pointSize: 15, weight: .bold)
        btn.setImage(UIImage(systemName: "chevron.left", withConfiguration: config), for: .normal)
        btn.tintColor = SourcesCSSTheme.blue
        btn.backgroundColor = SourcesCSSTheme.cardBackground.withAlphaComponent(0.95)

        btn.layer.cornerRadius = 18
        btn.layer.borderWidth = 1.0
        btn.layer.borderColor = SourcesCSSTheme.border.resolvedColor(with: traitCollection).cgColor
        btn.layer.shadowColor = UIColor.black.cgColor
        btn.layer.shadowOffset = CGSize(width: 0, height: 2)
        btn.layer.shadowRadius = 6
        btn.layer.shadowOpacity = 0.16

        btn.addTarget(self, action: #selector(handleBackButtonTap), for: .touchUpInside)
        view.addSubview(btn)

        NSLayoutConstraint.activate([
            btn.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 16),
            btn.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 6),
            btn.widthAnchor.constraint(equalToConstant: 36),
            btn.heightAnchor.constraint(equalToConstant: 36)
        ])

        self.floatingBackButton = btn
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            floatingBackButton?.layer.borderColor = SourcesCSSTheme.border.resolvedColor(with: traitCollection).cgColor
            heroCard.layer.shadowColor = SourcesCSSTheme.blue.resolvedColor(with: traitCollection).cgColor
        }
    }

    @objc private func handleBackButtonTap() {
        if let nav = navigationController, nav.viewControllers.count > 1 {
            nav.popViewController(animated: true)
        } else {
            dismiss(animated: true)
        }
    }
}

// MARK: - 🚀 CONTROLLER CHÍNH: SOURCESVIEWCONTROLLER
final class SourcesViewController: UICollectionViewController {
    var deepLinkSourceURL: URL? {
        didSet {
            self.handleAddSourceDeepLink()
        }
    }

    private var articles: [GuideArticle] = []
    private var isLoadingGuides = false
    private var fetchTask: Task<Void, Never>?

    private let guidesTableView = UITableView(frame: .zero, style: .plain)
    private let heroHeaderView = GuidesHeroHeaderView(frame: CGRect(x: 0, y: 0, width: 375, height: 158))
    #if !os(tvOS)
    private let refreshControl = UIRefreshControl()
    #endif

    private let stateCardView = SourcesThemedCardView()
    private let stateActivityIndicator = UIActivityIndicatorView(style: .large)
    private let stateTitleLabel = UILabel()
    private let stateSubtitleLabel = UILabel()
    private let stateRetryButton = UIButton(type: .system)

    #if !os(tvOS)
    override var preferredStatusBarStyle: UIStatusBarStyle {
        return self.traitCollection.userInterfaceStyle == .dark ? .lightContent : .darkContent
    }
    #endif

    deinit {
        fetchTask?.cancel()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        _ = OverviewWebKitWarmupPool.shared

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

        setupGuidesTableViewInterface()
        setupStateOverlayCard()
        setupTableFooterInfo()

        fetchGuidesFromGitHub(showLoadingCard: true)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        self.navigationController?.setNavigationBarHidden(true, animated: animated)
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

    @IBSegueAction
    func makeSourceDetailViewController(_ coder: NSCoder, sender: Any?) -> UIViewController? {
        guard let source = sender as? Source else { return nil }
        return SourceDetailViewController(source: source, coder: coder)
    }

    @IBAction
    func unwindFromAddSource(_ segue: UIStoryboardSegue) {
    }
}

// MARK: - 🎨 THIẾT LẬP GIAO DIỆN & TẢI DỮ LIỆU GITHUB
private extension SourcesViewController {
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

        let allGitHubVideoURLs = articlesList.flatMap { article in
            article.blocks.compactMap { block -> URL? in
                if case .githubVideo(let url) = block.type { return url }
                return nil
            }
        }
        if !allGitHubVideoURLs.isEmpty {
            OverviewVideoPosterCacheManager.shared.warmCachedDiskPosters(for: allGitHubVideoURLs)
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
        infoLabel.text = "Dữ liệu hướng dẫn được đồng bộ trực tiếp từ hệ thống máy chủ\nKéo xuống để cập nhật các hướng dẫn mới nhất"
        infoLabel.font = UIFont.systemFont(ofSize: 12.5, weight: .semibold)
        infoLabel.textColor = SourcesCSSTheme.subText
        infoLabel.numberOfLines = 2
        infoLabel.textAlignment = .center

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
        stateRetryButton.setTitle("  Tải Lại Hướng Dẫn  ", for: .normal)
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

        let cacheKey = "CachedSiidaStoreGuidesText"

        if articles.isEmpty, let cachedText = UserDefaults.standard.string(forKey: cacheKey) {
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
            stateTitleLabel.text = "Đang tải danh sách hướng dẫn..."
            stateSubtitleLabel.text = "Vui lòng chờ trong giây lát khi hệ thống đồng bộ nội dung mới nhất."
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

            guard let rawURL = GuideParser.convertToRawGitHubURL(GuideParser.githubGuideURL) else {
                if self.articles.isEmpty {
                    self.showErrorState(message: "Đường dẫn cấu hình hướng dẫn không hợp lệ.")
                }
                return
            }

            do {
                var request = URLRequest(url: rawURL)
                request.cachePolicy = .reloadIgnoringLocalCacheData
                request.timeoutInterval = 20
                request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15", forHTTPHeaderField: "User-Agent")

                let (data, response) = try await URLSession.shared.data(for: request)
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
                    self.articles = parsedArticles
                    self.heroHeaderView.updateCount(parsedArticles.count)
                    self.guidesTableView.reloadData()
                    self.stateCardView.isHidden = true
                    self.stateActivityIndicator.stopAnimating()
                    self.prefetchAllArticleVideoThumbnails(parsedArticles)
                } else if self.articles.isEmpty {
                    self.showErrorState(message: "Hiện chưa có bài viết hướng dẫn nào trong tệp cấu hình.")
                }
            } catch {
                if self.articles.isEmpty {
                    self.showErrorState(message: "Không thể kết nối tới máy chủ. Vui lòng kiểm tra kết nối mạng và thử lại.")
                }
            }
        }
    }

    func showErrorState(message: String) {
        stateCardView.isHidden = false
        stateActivityIndicator.stopAnimating()
        stateTitleLabel.text = "Chưa tải được dữ liệu"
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