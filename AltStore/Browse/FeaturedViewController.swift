
//
//  FeaturedViewController.swift
//  AltStore
//

@preconcurrency import UIKit
import CoreData
@preconcurrency import Nuke

private enum FeaturedThemeManager {
    static let modeKey = "SideStore.AppThemeMode"
    static let didChangeNotification = Notification.Name("SideStore.AppThemeModeDidChange")

    static var currentInterfaceStyle: UIUserInterfaceStyle {
        let raw = UserDefaults.standard.integer(forKey: modeKey)
        switch raw {
        case 1: return .light
        case 2: return .dark
        default: return .unspecified
        }
    }

    static func isDark(for traitCollection: UITraitCollection? = nil) -> Bool {
        let mode = currentInterfaceStyle
        if mode == .dark { return true }
        if mode == .light { return false }
        let style = traitCollection?.userInterfaceStyle ?? UIScreen.main.traitCollection.userInterfaceStyle
        return style == .dark
    }
}

private struct FeaturedCSSTheme {
    private static func dynamic(light: UIColor, dark: UIColor) -> UIColor {
        UIColor { traits in
            FeaturedThemeManager.isDark(for: traits) ? dark : light
        }
    }

    static var isDark: Bool {
        FeaturedThemeManager.isDark()
    }

    static let pureWhite = UIColor.white

    static let primary = dynamic(
        light: UIColor(red: 44/255, green: 62/255, blue: 80/255, alpha: 1.0),
        dark: UIColor(red: 222/255, green: 232/255, blue: 250/255, alpha: 1.0)
    )
    static let secondary = dynamic(
        light: UIColor(red: 52/255, green: 73/255, blue: 94/255, alpha: 1.0),
        dark: UIColor(red: 176/255, green: 190/255, blue: 216/255, alpha: 1.0)
    )
    static let white = dynamic(
        light: UIColor.white,
        dark: UIColor(red: 22/255, green: 27/255, blue: 40/255, alpha: 0.95)
    )
    static let floatingBg = dynamic(
        light: UIColor.white.withAlphaComponent(0.96),
        dark: UIColor(red: 25/255, green: 32/255, blue: 48/255, alpha: 0.96)
    )
    static let pureBlack = dynamic(
        light: UIColor(red: 18/255, green: 24/255, blue: 34/255, alpha: 1.0),
        dark: UIColor(red: 242/255, green: 246/255, blue: 255/255, alpha: 1.0)
    )
    static let darkGray = dynamic(
        light: UIColor(red: 55/255, green: 65/255, blue: 81/255, alpha: 1.0),
        dark: UIColor(red: 158/255, green: 172/255, blue: 199/255, alpha: 1.0)
    )
    static let light = dynamic(
        light: UIColor(red: 245/255, green: 248/255, blue: 255/255, alpha: 1.0),
        dark: UIColor(red: 31/255, green: 38/255, blue: 56/255, alpha: 1.0)
    )
    static let border = dynamic(
        light: UIColor(red: 220/255, green: 226/255, blue: 236/255, alpha: 1.0),
        dark: UIColor(red: 58/255, green: 71/255, blue: 102/255, alpha: 0.72)
    )
    static let cardBorder = dynamic(
        light: UIColor(red: 230/255, green: 235/255, blue: 242/255, alpha: 1.0),
        dark: UIColor(red: 58/255, green: 71/255, blue: 102/255, alpha: 0.68)
    )
    static let innerBorder = dynamic(
        light: UIColor(red: 222/255, green: 229/255, blue: 240/255, alpha: 1.0),
        dark: UIColor(red: 66/255, green: 80/255, blue: 114/255, alpha: 0.62)
    )
    static let blue = dynamic(
        light: UIColor(red: 0/255, green: 123/255, blue: 255/255, alpha: 1.0),
        dark: UIColor(red: 64/255, green: 156/255, blue: 255/255, alpha: 1.0)
    )
    static let purple = dynamic(
        light: UIColor(red: 111/255, green: 66/255, blue: 193/255, alpha: 1.0),
        dark: UIColor(red: 175/255, green: 135/255, blue: 255/255, alpha: 1.0)
    )
    static let green = dynamic(
        light: UIColor(red: 40/255, green: 167/255, blue: 69/255, alpha: 1.0),
        dark: UIColor(red: 46/255, green: 196/255, blue: 98/255, alpha: 1.0)
    )
    static let red = dynamic(
        light: UIColor(red: 220/255, green: 53/255, blue: 69/255, alpha: 1.0),
        dark: UIColor(red: 248/255, green: 81/255, blue: 96/255, alpha: 1.0)
    )
    static let infoBg = dynamic(
        light: UIColor(red: 238/255, green: 245/255, blue: 255/255, alpha: 1.0),
        dark: UIColor(red: 26/255, green: 44/255, blue: 78/255, alpha: 0.90)
    )
    static let purplePillBg = dynamic(
        light: UIColor(red: 243/255, green: 232/255, blue: 255/255, alpha: 1.0),
        dark: UIColor(red: 46/255, green: 34/255, blue: 78/255, alpha: 0.92)
    )

    static var heroPillBg: UIColor {
        isDark
            ? UIColor(red: 16/255, green: 24/255, blue: 42/255, alpha: 0.92)
            : UIColor.white
    }

    static var heroPillText: UIColor {
        isDark
            ? UIColor(red: 112/255, green: 186/255, blue: 255/255, alpha: 1.0)
            : UIColor(red: 0/255, green: 123/255, blue: 255/255, alpha: 1.0)
    }

    static let pinkGradientStart = UIColor(red: 255/255, green: 90/255, blue: 165/255, alpha: 1.0).cgColor
    static let pinkGradientEnd = UIColor(red: 236/255, green: 38/255, blue: 143/255, alpha: 1.0).cgColor

    static var bgGradientColors: [CGColor] {
        if isDark {
            return [
                UIColor(red: 11/255, green: 14/255, blue: 23/255, alpha: 1.0).cgColor,
                UIColor(red: 17/255, green: 23/255, blue: 39/255, alpha: 1.0).cgColor,
                UIColor(red: 13/255, green: 18/255, blue: 31/255, alpha: 1.0).cgColor
            ]
        } else {
            return [
                UIColor(red: 243/255, green: 224/255, blue: 255/255, alpha: 1.0).cgColor,
                UIColor(red: 224/255, green: 247/255, blue: 255/255, alpha: 1.0).cgColor
            ]
        }
    }

    static var heroGradientColors: [CGColor] {
        if isDark {
            return [
                UIColor(red: 18/255, green: 84/255, blue: 204/255, alpha: 0.96).cgColor,
                UIColor(red: 88/255, green: 44/255, blue: 176/255, alpha: 0.94).cgColor
            ]
        } else {
            return [
                UIColor(red: 0/255, green: 123/255, blue: 255/255, alpha: 0.92).cgColor,
                UIColor(red: 111/255, green: 66/255, blue: 193/255, alpha: 0.90).cgColor
            ]
        }
    }
}

private final class FeaturedPinkGradientIconBadgeView: UIView {
    private let gradientLayer = CAGradientLayer()
    private let iconImageView = UIImageView()
    private let badgeSize: CGFloat

    init(symbolName: String, badgeSize: CGFloat = 30, symbolSize: CGFloat = 14) {
        self.badgeSize = badgeSize
        super.init(frame: CGRect(x: 0, y: 0, width: badgeSize, height: badgeSize))
        setupBadge(symbolName: symbolName, symbolSize: symbolSize)
    }

    required init?(coder: NSCoder) {
        self.badgeSize = 30
        super.init(coder: coder)
        setupBadge(symbolName: "gamecontroller.fill", symbolSize: 14)
    }

    private func setupBadge(symbolName: String, symbolSize: CGFloat) {
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = .clear

        gradientLayer.colors = [FeaturedCSSTheme.pinkGradientStart, FeaturedCSSTheme.pinkGradientEnd]
        gradientLayer.startPoint = CGPoint(x: 0.0, y: 0.0)
        gradientLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
        gradientLayer.cornerRadius = badgeSize / 2.0
        layer.insertSublayer(gradientLayer, at: 0)

        layer.cornerRadius = badgeSize / 2.0
        layer.borderWidth = 1.2
        layer.borderColor = UIColor.white.withAlphaComponent(0.65).cgColor
        layer.masksToBounds = true

        iconImageView.translatesAutoresizingMaskIntoConstraints = false
        let config = UIImage.SymbolConfiguration(pointSize: symbolSize, weight: .bold)
        iconImageView.image = UIImage(systemName: symbolName, withConfiguration: config)
        iconImageView.tintColor = .white
        iconImageView.contentMode = .scaleAspectFit
        addSubview(iconImageView)

        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: badgeSize),
            heightAnchor.constraint(equalToConstant: badgeSize),
            iconImageView.centerXAnchor.constraint(equalTo: centerXAnchor),
            iconImageView.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        gradientLayer.frame = bounds
        gradientLayer.cornerRadius = bounds.width / 2.0
        layer.cornerRadius = bounds.width / 2.0
        CATransaction.commit()
    }
}

private final class FeaturedGradientBackgroundView: UIView {
    override class var layerClass: AnyClass { CAGradientLayer.self }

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
        gradientLayer.startPoint = CGPoint(x: 0.0, y: 0.0)
        gradientLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
        refreshColors()
    }

    func refreshColors() {
        self.overrideUserInterfaceStyle = FeaturedThemeManager.currentInterfaceStyle
        guard let gradientLayer = self.layer as? CAGradientLayer else { return }
        gradientLayer.colors = FeaturedCSSTheme.bgGradientColors
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if previousTraitCollection?.userInterfaceStyle != traitCollection.userInterfaceStyle {
            refreshColors()
        }
    }
}

private struct FeaturedRepoSource: Codable, Equatable, Sendable {
    let urlString: String
    var displayName: String
    var subtitle: String
    var iconURLString: String?
    var isEnabledInAllTab: Bool
    var isBuiltIn: Bool

    var normalizedID: String {
        Self.cleanURLString(urlString).lowercased()
    }

    static func cleanURLString(_ raw: String) -> String {
        var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let invisibleChars: [Character] = ["\u{2060}", "\u{fffc}", "\u{200b}", "\u{200c}", "\u{200d}", "\u{feff}"]
        cleaned.removeAll { invisibleChars.contains($0) }
        return cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

private struct FeaturedAppItem: Codable, Equatable, Sendable {
    let uniqueKey: String
    let name: String
    let bundleIdentifier: String
    let developerName: String
    let version: String
    let versionDateString: String
    let downloadURL: URL
    let iconURL: URL?
    let sizeBytes: Int64
    let subtitle: String
    let localizedDescription: String
    let sourceName: String
    let sourceURLString: String
    let tintHex: String?

    let formattedSize: String
    let safeFileName: String
    let cleanSummary: String
    let searchableText: String

    private enum CodingKeys: String, CodingKey {
        case uniqueKey, name, bundleIdentifier, developerName, version, versionDateString
        case downloadURL, iconURL, sizeBytes, subtitle, localizedDescription
        case sourceName, sourceURLString, tintHex
        case formattedSize, safeFileName, cleanSummary
    }

    init(
        uniqueKey: String,
        name: String,
        bundleIdentifier: String,
        developerName: String,
        version: String,
        versionDateString: String,
        downloadURL: URL,
        iconURL: URL?,
        sizeBytes: Int64,
        subtitle: String,
        localizedDescription: String,
        sourceName: String,
        sourceURLString: String,
        tintHex: String?
    ) {
        self.uniqueKey = uniqueKey
        self.name = name
        self.bundleIdentifier = bundleIdentifier
        self.developerName = developerName
        self.version = version
        self.versionDateString = versionDateString
        self.downloadURL = downloadURL
        self.iconURL = iconURL
        self.sizeBytes = sizeBytes
        self.subtitle = subtitle
        self.localizedDescription = localizedDescription
        self.sourceName = sourceName
        self.sourceURLString = sourceURLString
        self.tintHex = tintHex

        self.formattedSize = Self.makeFormattedSize(sizeBytes: sizeBytes)
        self.safeFileName = Self.makeSafeFileName(name: name, version: version, bundleID: bundleIdentifier, uniqueKey: uniqueKey)
        let summary = Self.makeCleanSummary(description: localizedDescription, sourceName: sourceName)
        self.cleanSummary = summary
        self.searchableText = Self.makeSearchableText(
            name: name,
            bundleID: bundleIdentifier,
            developer: developerName,
            sourceName: sourceName,
            summary: summary
        )
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let uniqueKey = try container.decode(String.self, forKey: .uniqueKey)
        let name = try container.decode(String.self, forKey: .name)
        let bundleIdentifier = try container.decode(String.self, forKey: .bundleIdentifier)
        let developerName = try container.decode(String.self, forKey: .developerName)
        let version = try container.decode(String.self, forKey: .version)
        let versionDateString = try container.decode(String.self, forKey: .versionDateString)
        let downloadURL = try container.decode(URL.self, forKey: .downloadURL)
        let iconURL = try container.decodeIfPresent(URL.self, forKey: .iconURL)
        let sizeBytes = try container.decode(Int64.self, forKey: .sizeBytes)
        let subtitle = try container.decode(String.self, forKey: .subtitle)
        let localizedDescription = try container.decode(String.self, forKey: .localizedDescription)
        let sourceName = try container.decode(String.self, forKey: .sourceName)
        let sourceURLString = try container.decode(String.self, forKey: .sourceURLString)
        let tintHex = try container.decodeIfPresent(String.self, forKey: .tintHex)

        self.uniqueKey = uniqueKey
        self.name = name
        self.bundleIdentifier = bundleIdentifier
        self.developerName = developerName
        self.version = version
        self.versionDateString = versionDateString
        self.downloadURL = downloadURL
        self.iconURL = iconURL
        self.sizeBytes = sizeBytes
        self.subtitle = subtitle
        self.localizedDescription = localizedDescription
        self.sourceName = sourceName
        self.sourceURLString = sourceURLString
        self.tintHex = tintHex

        self.formattedSize = try container.decodeIfPresent(String.self, forKey: .formattedSize)
            ?? Self.makeFormattedSize(sizeBytes: sizeBytes)
        self.safeFileName = try container.decodeIfPresent(String.self, forKey: .safeFileName)
            ?? Self.makeSafeFileName(name: name, version: version, bundleID: bundleIdentifier, uniqueKey: uniqueKey)
        let summary = try container.decodeIfPresent(String.self, forKey: .cleanSummary)
            ?? Self.makeCleanSummary(description: localizedDescription, sourceName: sourceName)
        self.cleanSummary = summary
        self.searchableText = Self.makeSearchableText(
            name: name,
            bundleID: bundleIdentifier,
            developer: developerName,
            sourceName: sourceName,
            summary: summary
        )
    }

    private static func makeFormattedSize(sizeBytes: Int64) -> String {
        guard sizeBytes > 0 else { return "IPA" }
        let mb = Double(sizeBytes) / (1024.0 * 1024.0)
        if mb >= 1024.0 {
            return String(format: "%.2f GB", mb / 1024.0)
        } else if mb >= 10.0 {
            return String(format: "%.1f MB", mb)
        } else {
            return String(format: "%.2f MB", mb)
        }
    }

    private static func makeSafeFileName(name: String, version: String, bundleID: String, uniqueKey: String) -> String {
        let rawName = "\(name)_\(version)_\(bundleID)"
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "._-"))
        let sanitized = rawName.components(separatedBy: allowed.inverted).joined(separator: "_")
        let trimmed = String(sanitized.prefix(90))
        return trimmed.isEmpty ? "App_\(abs(uniqueKey.hashValue)).ipa" : "\(trimmed).ipa"
    }

    private static func makeCleanSummary(description: String, sourceName: String) -> String {
        let sliced = description.prefix(360)
        var result = ""
        result.reserveCapacity(min(sliced.count, 240))
        var lastWasSpace = true
        for ch in sliced {
            if ch == "#" { continue }
            if ch.isWhitespace || ch.isNewline {
                if !lastWasSpace {
                    result.append(" ")
                    lastWasSpace = true
                }
            } else {
                result.append(ch)
                lastWasSpace = false
            }
            if result.count >= 220 { break }
        }
        let trimmed = result.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? "Ứng dụng từ nguồn \(sourceName)" : trimmed
    }

    private static func makeSearchableText(
        name: String,
        bundleID: String,
        developer: String,
        sourceName: String,
        summary: String
    ) -> String {
        return "\(name)\n\(bundleID)\n\(developer)\n\(sourceName)\n\(summary)".lowercased()
    }
}

private struct FeaturedDownloadedIPAEntry: Codable, Equatable, Sendable {
    let fileName: String
    let appName: String
    let bundleIdentifier: String
    let version: String
    let sourceName: String
    let downloadURLString: String
    let fileSize: Int64
    let downloadedDate: Date
    let iconURLString: String?

    var formattedSize: String {
        let bytes = max(fileSize, 1024)
        let mb = Double(bytes) / (1024.0 * 1024.0)
        if mb >= 1024.0 {
            return String(format: "%.2f GB", mb / 1024.0)
        } else if mb >= 1.0 {
            return String(format: "%.1f MB", mb)
        } else {
            return String(format: "%.0f KB", Double(bytes) / 1024.0)
        }
    }
}

private enum FeaturedUniversalRepoParser {
    static func parse(data: Data, fallbackSource: FeaturedRepoSource) -> (repoName: String, repoIcon: String?, apps: [FeaturedAppItem]) {
        guard !Task.isCancelled else {
            return (fallbackSource.displayName, fallbackSource.iconURLString, [])
        }

        return autoreleasepool {
            guard let jsonObject = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]),
                  let rootDict = jsonObject as? [String: Any] else {
                return (fallbackSource.displayName, fallbackSource.iconURLString, [])
            }

            let metaDict = rootDict["META"] as? [String: Any]
            let rawRepoName = (rootDict["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                ?? (metaDict?["repoName"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                ?? (rootDict["identifier"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                ?? fallbackSource.displayName
            let repoName = rawRepoName.isEmpty ? fallbackSource.displayName : rawRepoName

            let repoIcon = Self.cleanLink(rootDict["iconURL"] as? String)
                ?? Self.cleanLink(metaDict?["repoIcon"] as? String)
                ?? Self.cleanLink(rootDict["icon"] as? String)
                ?? Self.cleanLink(rootDict["headerURL"] as? String)
                ?? fallbackSource.iconURLString

            let repoTint = rootDict["tintColor"] as? String

            guard let rawApps = rootDict["apps"] as? [[String: Any]] else {
                return (repoName, repoIcon, [])
            }

            var parsedApps: [FeaturedAppItem] = []
            parsedApps.reserveCapacity(min(rawApps.count, 1500))
            let normalizedSourceID = fallbackSource.normalizedID

            for (idx, dict) in rawApps.enumerated() {
                if idx % 150 == 0 && Task.isCancelled {
                    return (repoName, repoIcon, [])
                }

                let versionsArray = dict["versions"] as? [[String: Any]]
                let latestVersionDict = versionsArray?.first

                let rawDownloadURL = Self.cleanLink(dict["downloadURL"] as? String)
                    ?? Self.cleanLink(latestVersionDict?["downloadURL"] as? String)
                    ?? Self.cleanLink(dict["down"] as? String)
                    ?? Self.cleanLink(latestVersionDict?["down"] as? String)
                    ?? Self.cleanLink(dict["url"] as? String)

                guard let downloadStr = rawDownloadURL, let downloadURL = Self.makeSafeURL(from: downloadStr) else {
                    continue
                }

                let rawBundleID = (dict["bundleIdentifier"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                    ?? (dict["bundleID"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                    ?? (dict["appID"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                    ?? ""
                let bundleID = rawBundleID.isEmpty ? "app.sidestore.item.\(idx)" : rawBundleID

                var appName = (dict["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                if appName.isEmpty {
                    let lastComponent = downloadURL.deletingPathExtension().lastPathComponent.removingPercentEncoding ?? ""
                    let cleanedComponent = lastComponent
                        .replacingOccurrences(of: "_", with: " ")
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    if !cleanedComponent.isEmpty {
                        appName = cleanedComponent
                    } else {
                        appName = bundleID.components(separatedBy: ".").last ?? bundleID
                    }
                }

                let version = (dict["version"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                    ?? (latestVersionDict?["version"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                    ?? (dict["absoluteVersion"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                    ?? (latestVersionDict?["absoluteVersion"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                    ?? "1.0"

                let dateStr = (dict["versionDate"] as? String)
                    ?? (latestVersionDict?["date"] as? String)
                    ?? (dict["fullDate"] as? String)
                    ?? (dict["date"] as? String)
                    ?? ""

                let sizeBytes: Int64 = Self.parseInt64(dict["size"])
                    ?? Self.parseInt64(latestVersionDict?["size"])
                    ?? 0

                let rawIcon = Self.cleanLink(dict["iconURL"] as? String)
                    ?? Self.cleanLink(dict["icon"] as? String)
                    ?? repoIcon
                let iconURL = rawIcon != nil ? Self.makeSafeURL(from: rawIcon!) : nil

                let devNameRaw = (dict["developerName"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                    ?? (dict["author"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                    ?? ""
                let developerName = devNameRaw.isEmpty ? repoName : devNameRaw

                let subtitle = (dict["subtitle"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                let rawDesc = (dict["localizedDescription"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                    ?? (latestVersionDict?["localizedDescription"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                    ?? (dict["versionDescription"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                    ?? subtitle
                let desc = rawDesc.count > 4000 ? String(rawDesc.prefix(4000)) : rawDesc

                let tintHex = (dict["tintColor"] as? String) ?? repoTint
                let uniqueKey = "\(normalizedSourceID)|\(bundleID)|\(version)|\(downloadURL.absoluteString)"

                let item = FeaturedAppItem(
                    uniqueKey: uniqueKey,
                    name: appName,
                    bundleIdentifier: bundleID,
                    developerName: developerName,
                    version: version,
                    versionDateString: dateStr,
                    downloadURL: downloadURL,
                    iconURL: iconURL,
                    sizeBytes: sizeBytes,
                    subtitle: subtitle,
                    localizedDescription: desc,
                    sourceName: repoName,
                    sourceURLString: fallbackSource.urlString,
                    tintHex: tintHex
                )
                parsedApps.append(item)
            }

            return (repoName, repoIcon, parsedApps)
        }
    }

    private static func cleanLink(_ raw: String?) -> String? {
        guard let raw = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else { return nil }
        return FeaturedRepoSource.cleanURLString(raw.replacingOccurrences(of: "\\/", with: "/"))
    }

    private static func makeSafeURL(from raw: String) -> URL? {
        if let url = URL(string: raw) { return url }
        if let encoded = raw.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
           let url = URL(string: encoded) {
            return url
        }
        return nil
    }

    private static func parseInt64(_ anyVal: Any?) -> Int64? {
        if let int64Val = anyVal as? Int64 { return int64Val }
        if let intVal = anyVal as? Int { return Int64(intVal) }
        if let numVal = anyVal as? NSNumber { return numVal.int64Value }
        if let strVal = anyVal as? String, let parsed = Int64(strVal.trimmingCharacters(in: .whitespacesAndNewlines)) {
            return parsed
        }
        return nil
    }
}

@MainActor
private final class FeaturedIPADownloadCenter: NSObject, URLSessionDownloadDelegate {
    static let shared = FeaturedIPADownloadCenter()

    static let stateDidChangeNotification = Notification.Name("SideStoreFeaturedIPADownloadStateDidChange")
    static let progressDidChangeNotification = Notification.Name("SideStoreFeaturedIPADownloadProgressDidChange")

    struct ActiveDownload {
        let app: FeaturedAppItem
        let task: URLSessionDownloadTask
        var progress: Double
        var receivedBytes: Int64
        var totalBytes: Int64
        var lastNotifiedProgress: Double
        var lastNotifiedTimestamp: TimeInterval
    }

    private(set) var activeDownloads: [String: ActiveDownload] = [:]
    private var taskKeyMap: [Int: String] = [:]
    private(set) var downloadedEntries: [FeaturedDownloadedIPAEntry] = []

    // Fast O(1) lookup caches to avoid FileManager.fileExists on Main Thread during scroll
    private var downloadedURLKeySet: Set<String> = []
    private var downloadedFileNameSet: Set<String> = []
    private var downloadedIdentitySet: Set<String> = []

    private let metadataStorageKey = "SideStore_Hub_DownloadedIPAs_v2"
    private lazy var urlSession: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 3600
        return URLSession(configuration: config, delegate: self, delegateQueue: nil)
    }()

    lazy var downloadsDirectoryURL: URL = {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let dir = docs.appendingPathComponent("DownloadedIPAs", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }()

    private override init() {
        super.init()
        reloadDownloadedFiles()
    }

    private func rebuildFastLookupSets() {
        var urlKeys = Set<String>(minimumCapacity: downloadedEntries.count)
        var fileNames = Set<String>(minimumCapacity: downloadedEntries.count)
        var identities = Set<String>(minimumCapacity: downloadedEntries.count)

        for entry in downloadedEntries {
            urlKeys.insert(entry.downloadURLString)
            fileNames.insert(entry.fileName)
            identities.insert("\(entry.bundleIdentifier)|\(entry.version)|\(entry.appName)")
        }

        self.downloadedURLKeySet = urlKeys
        self.downloadedFileNameSet = fileNames
        self.downloadedIdentitySet = identities
    }

    func reloadDownloadedFiles() {
        let fm = FileManager.default
        let dir = downloadsDirectoryURL
        var savedEntries: [FeaturedDownloadedIPAEntry] = []
        if let data = UserDefaults.standard.data(forKey: metadataStorageKey),
           let decoded = try? JSONDecoder().decode([FeaturedDownloadedIPAEntry].self, from: data) {
            savedEntries = decoded
        }

        var existingIPAFiles: [String: URL] = [:]
        if let fileURLs = try? fm.contentsOfDirectory(
            at: dir,
            includingPropertiesForKeys: [.fileSizeKey, .creationDateKey],
            options: [.skipsHiddenFiles]
        ) {
            for url in fileURLs where url.pathExtension.lowercased() == "ipa" {
                existingIPAFiles[url.lastPathComponent] = url
            }
        }

        var validEntries: [FeaturedDownloadedIPAEntry] = []
        var seenFileNames = Set<String>()

        for entry in savedEntries {
            if existingIPAFiles[entry.fileName] != nil && !seenFileNames.contains(entry.fileName) {
                validEntries.append(entry)
                seenFileNames.insert(entry.fileName)
            }
        }

        for (fileName, url) in existingIPAFiles where !seenFileNames.contains(fileName) {
            let resourceValues = try? url.resourceValues(forKeys: [.fileSizeKey, .creationDateKey])
            let size = Int64(resourceValues?.fileSize ?? 0)
            let date = resourceValues?.creationDate ?? Date()
            let fallbackName = url.deletingPathExtension().lastPathComponent
            validEntries.append(
                FeaturedDownloadedIPAEntry(
                    fileName: fileName,
                    appName: fallbackName,
                    bundleIdentifier: "unknown.bundle.id",
                    version: "1.0",
                    sourceName: "File IPA Đã Tải",
                    downloadURLString: fileName,
                    fileSize: size,
                    downloadedDate: date,
                    iconURLString: nil
                )
            )
            seenFileNames.insert(fileName)
        }

        validEntries.sort { $0.downloadedDate > $1.downloadedDate }
        self.downloadedEntries = validEntries
        rebuildFastLookupSets()
        saveMetadata()
    }

    private func saveMetadata() {
        let snapshot = downloadedEntries
        let key = metadataStorageKey
        Task.detached(priority: .utility) {
            if let encoded = try? JSONEncoder().encode(snapshot) {
                UserDefaults.standard.set(encoded, forKey: key)
            }
        }
    }

    func isDownloadedFast(for app: FeaturedAppItem) -> Bool {
        if downloadedURLKeySet.contains(app.downloadURL.absoluteString) {
            return true
        }
        if downloadedFileNameSet.contains(app.safeFileName) {
            return true
        }
        return downloadedIdentitySet.contains("\(app.bundleIdentifier)|\(app.version)|\(app.name)")
    }

    func localFileURL(for app: FeaturedAppItem) -> URL? {
        guard isDownloadedFast(for: app) else { return nil }
        let key = app.downloadURL.absoluteString
        if let entry = downloadedEntries.first(where: {
            $0.downloadURLString == key ||
            ($0.bundleIdentifier == app.bundleIdentifier && $0.version == app.version && $0.appName == app.name)
        }) {
            let url = downloadsDirectoryURL.appendingPathComponent(entry.fileName)
            if FileManager.default.fileExists(atPath: url.path) {
                return url
            }
        }
        let defaultURL = downloadsDirectoryURL.appendingPathComponent(app.safeFileName)
        if FileManager.default.fileExists(atPath: defaultURL.path) {
            return defaultURL
        }
        return nil
    }

    func localFileURL(for entry: FeaturedDownloadedIPAEntry) -> URL {
        downloadsDirectoryURL.appendingPathComponent(entry.fileName)
    }

    func activeProgress(for app: FeaturedAppItem) -> Double? {
        activeDownloads[app.downloadURL.absoluteString]?.progress
    }

    func startDownload(for app: FeaturedAppItem) {
        let key = app.downloadURL.absoluteString
        guard activeDownloads[key] == nil else { return }

        var request = URLRequest(url: app.downloadURL)
        request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15", forHTTPHeaderField: "User-Agent")

        let task = urlSession.downloadTask(with: request)
        taskKeyMap[task.taskIdentifier] = key
        activeDownloads[key] = ActiveDownload(
            app: app,
            task: task,
            progress: 0.01,
            receivedBytes: 0,
            totalBytes: max(app.sizeBytes, 0),
            lastNotifiedProgress: 0.0,
            lastNotifiedTimestamp: 0.0
        )
        task.resume()

        NotificationCenter.default.post(name: Self.stateDidChangeNotification, object: nil, userInfo: ["key": key])
    }

    func cancelDownload(for app: FeaturedAppItem) {
        let key = app.downloadURL.absoluteString
        guard let active = activeDownloads.removeValue(forKey: key) else { return }
        taskKeyMap.removeValue(forKey: active.task.taskIdentifier)
        active.task.cancel()
        NotificationCenter.default.post(name: Self.stateDidChangeNotification, object: nil, userInfo: ["key": key])
    }

    func deleteDownloadedFile(entry: FeaturedDownloadedIPAEntry) {
        let url = localFileURL(for: entry)
        try? FileManager.default.removeItem(at: url)
        downloadedEntries.removeAll { $0.fileName == entry.fileName }
        rebuildFastLookupSets()
        saveMetadata()
        NotificationCenter.default.post(name: Self.stateDidChangeNotification, object: nil)
    }

    func deleteAllDownloadedFiles() {
        let urlsToDelete = downloadedEntries.map { localFileURL(for: $0) }
        downloadedEntries.removeAll()
        rebuildFastLookupSets()
        saveMetadata()
        NotificationCenter.default.post(name: Self.stateDidChangeNotification, object: nil)

        Task.detached(priority: .utility) {
            for url in urlsToDelete {
                try? FileManager.default.removeItem(at: url)
            }
        }
    }

    nonisolated func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64
    ) {
        let taskID = downloadTask.taskIdentifier
        let now = CACurrentMediaTime()

        Task { @MainActor in
            guard let key = self.taskKeyMap[taskID], var active = self.activeDownloads[key] else { return }
            let expected = totalBytesExpectedToWrite > 0 ? totalBytesExpectedToWrite : active.app.sizeBytes
            let ratio: Double
            if expected > 0 {
                ratio = min(max(Double(totalBytesWritten) / Double(expected), 0.01), 0.99)
            } else {
                ratio = min(Double(totalBytesWritten) / Double(60 * 1024 * 1024), 0.95)
            }

            active.progress = ratio
            active.receivedBytes = totalBytesWritten
            active.totalBytes = expected

            let progressDelta = abs(ratio - active.lastNotifiedProgress)
            let timeDelta = now - active.lastNotifiedTimestamp
            let shouldNotify = progressDelta >= 0.01 || timeDelta >= 0.12

            if shouldNotify {
                active.lastNotifiedProgress = ratio
                active.lastNotifiedTimestamp = now
            }
            self.activeDownloads[key] = active

            if shouldNotify {
                NotificationCenter.default.post(
                    name: Self.progressDidChangeNotification,
                    object: nil,
                    userInfo: ["key": key, "progress": ratio]
                )
            }
        }
    }

    nonisolated func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        let taskID = downloadTask.taskIdentifier
        let fm = FileManager.default
        let tempSavedURL = fm.temporaryDirectory.appendingPathComponent("sidestore_dl_\(UUID().uuidString).ipa")
        try? fm.removeItem(at: tempSavedURL)
        do {
            try fm.moveItem(at: location, to: tempSavedURL)
        } catch {
            return
        }

        Task { @MainActor in
            guard let key = self.taskKeyMap.removeValue(forKey: taskID),
                  let active = self.activeDownloads.removeValue(forKey: key) else {
                try? fm.removeItem(at: tempSavedURL)
                return
            }

            let app = active.app
            let destinationURL = self.downloadsDirectoryURL.appendingPathComponent(app.safeFileName)
            try? fm.removeItem(at: destinationURL)

            do {
                try fm.moveItem(at: tempSavedURL, to: destinationURL)
                let attrs = try? fm.attributesOfItem(atPath: destinationURL.path)
                let actualSize = (attrs?[.size] as? NSNumber)?.int64Value ?? app.sizeBytes

                let newEntry = FeaturedDownloadedIPAEntry(
                    fileName: app.safeFileName,
                    appName: app.name,
                    bundleIdentifier: app.bundleIdentifier,
                    version: app.version,
                    sourceName: app.sourceName,
                    downloadURLString: key,
                    fileSize: actualSize,
                    downloadedDate: Date(),
                    iconURLString: app.iconURL?.absoluteString
                )

                self.downloadedEntries.removeAll { $0.fileName == newEntry.fileName || $0.downloadURLString == key }
                self.downloadedEntries.insert(newEntry, at: 0)
                self.rebuildFastLookupSets()
                self.saveMetadata()

                let generator = UINotificationFeedbackGenerator()
                generator.notificationOccurred(.success)
            } catch {
                try? fm.removeItem(at: tempSavedURL)
            }

            NotificationCenter.default.post(name: Self.stateDidChangeNotification, object: nil, userInfo: ["key": key])
        }
    }

    nonisolated func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let error = error else { return }
        let taskID = task.taskIdentifier
        Task { @MainActor in
            guard let key = self.taskKeyMap.removeValue(forKey: taskID) else { return }
            self.activeDownloads.removeValue(forKey: key)
            if (error as NSError).code != NSURLErrorCancelled {
                NotificationCenter.default.post(
                    name: Self.stateDidChangeNotification,
                    object: nil,
                    userInfo: ["key": key, "error": error.localizedDescription]
                )
            } else {
                NotificationCenter.default.post(name: Self.stateDidChangeNotification, object: nil, userInfo: ["key": key])
            }
        }
    }
}

@MainActor
private final class FeaturedSmartRepoStoreManager {
    static let shared = FeaturedSmartRepoStoreManager()

    private let sourcesStorageKey = "SideStore_VNSourcesOnly_v6"
    private(set) var sources: [FeaturedRepoSource] = []
    private var memoryCache: [String: [FeaturedAppItem]] = [:]
    private var diskCachePreloadTask: Task<Void, Never>?
    private(set) var didFinishDiskPreload: Bool = false

    private lazy var diskCacheDirectoryURL: URL = {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!
        let dir = caches.appendingPathComponent("SideStoreRepoDiskCache_v2", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }()

    static let defaultLightSources: [FeaturedRepoSource] = [
        FeaturedRepoSource(
            urlString: "https://raw.githubusercontent.com/dvntm0/AltStore/main/repo.json",
            displayName: "Kho App & Game (dvntm0)",
            subtitle: "https://raw.githubusercontent.com/dvntm0/AltStore/main/repo.json",
            iconURLString: nil,
            isEnabledInAllTab: true,
            isBuiltIn: true
        ),
        FeaturedRepoSource(
            urlString: "https://community-apps.sidestore.io/sidecommunity.json",
            displayName: "Kho Giả Lập & Công Cụ (SideStore)",
            subtitle: "https://community-apps.sidestore.io/sidecommunity.json",
            iconURLString: "https://sidestore.io/assets/icon.png",
            isEnabledInAllTab: true,
            isBuiltIn: true
        ),
        FeaturedRepoSource(
            urlString: "https://wuxu1.github.io/wuxu-complete-plus.json",
            displayName: "Kho App Tổng Hợp (WuXu++)",
            subtitle: "https://wuxu1.github.io/wuxu-complete-plus.json",
            iconURLString: "https://i.imgur.com/stTk5jP.jpeg",
            isEnabledInAllTab: true,
            isBuiltIn: true
        ),
        FeaturedRepoSource(
            urlString: "https://repo.apptesters.org",
            displayName: "Kho IPA AppTesters",
            subtitle: "https://repo.apptesters.org",
            iconURLString: nil,
            isEnabledInAllTab: true,
            isBuiltIn: true
        ),
        FeaturedRepoSource(
            urlString: "https://ipa.cypwn.xyz/cypwn.json",
            displayName: "Kho App & Game Lớn (CyPwn IPA)",
            subtitle: "https://ipa.cypwn.xyz/cypwn.json",
            iconURLString: nil,
            isEnabledInAllTab: true,
            isBuiltIn: true
        ),
        FeaturedRepoSource(
            urlString: "https://raw.githubusercontent.com/swaggyP36000/TrollStore-IPAs/main/apps_esign.json",
            displayName: "Kho TrollStore IPAs (SwaggyP36000)",
            subtitle: "https://raw.githubusercontent.com/swaggyP36000/TrollStore-IPAs/main/apps_esign.json",
            iconURLString: nil,
            isEnabledInAllTab: true,
            isBuiltIn: true
        ),
        FeaturedRepoSource(
            urlString: "https://raw.githubusercontent.com/khcrysalis/Feather/main/app-repo.json",
            displayName: "Kho Ứng Dụng Feather Repo",
            subtitle: "https://raw.githubusercontent.com/khcrysalis/Feather/main/app-repo.json",
            iconURLString: nil,
            isEnabledInAllTab: true,
            isBuiltIn: true
        ),
        FeaturedRepoSource(
            urlString: "https://raw.githubusercontent.com/Neoncat-OG/TrollStore-IPAs/main/apps_esign.json",
            displayName: "Kho TrollStore IPAs (Neoncat-OG)",
            subtitle: "https://raw.githubusercontent.com/Neoncat-OG/TrollStore-IPAs/main/apps_esign.json",
            iconURLString: nil,
            isEnabledInAllTab: true,
            isBuiltIn: true
        ),
        FeaturedRepoSource(
            urlString: "https://fastsign.dev/repo.lite.json",
            displayName: "Kho App FastSign Lite",
            subtitle: "https://fastsign.dev/repo.lite.json",
            iconURLString: nil,
            isEnabledInAllTab: true,
            isBuiltIn: true
        ),
        FeaturedRepoSource(
            urlString: "https://raw.githubusercontent.com/vizunchik/AltStoreRus/master/apps.json",
            displayName: "Kho App & Game (AltStoreRus)",
            subtitle: "https://raw.githubusercontent.com/vizunchik/AltStoreRus/master/apps.json",
            iconURLString: nil,
            isEnabledInAllTab: true,
            isBuiltIn: true
        ),
        FeaturedRepoSource(
            urlString: "https://driftywinds.github.io/repos/esign.json",
            displayName: "Kho IPA DriftyWinds",
            subtitle: "https://driftywinds.github.io/repos/esign.json",
            iconURLString: nil,
            isEnabledInAllTab: true,
            isBuiltIn: true
        ),
        FeaturedRepoSource(
            urlString: "https://quarksources.github.io/quantumsource%2B%2B.json",
            displayName: "Kho Game & Tweaked (Quantum++)",
            subtitle: "https://quarksources.github.io/quantumsource%2B%2B.json",
            iconURLString: "https://quarksources.github.io/assets/ElementQ-Circled.png",
            isEnabledInAllTab: true,
            isBuiltIn: true
        ),
        FeaturedRepoSource(
            urlString: "https://wuxu1.github.io/wuxu-complete.json",
            displayName: "Kho Ứng Dụng Mở Rộng (WuXu Complete)",
            subtitle: "https://wuxu1.github.io/wuxu-complete.json",
            iconURLString: "https://i.imgur.com/stTk5jP.jpeg",
            isEnabledInAllTab: true,
            isBuiltIn: true
        ),
        FeaturedRepoSource(
            urlString: "https://burritosoftware.github.io/altstore/channels/burritosource.json",
            displayName: "Kho App Tweaked & Mod (Burrito)",
            subtitle: "https://burritosoftware.github.io/altstore/channels/burritosource.json",
            iconURLString: nil,
            isEnabledInAllTab: true,
            isBuiltIn: true
        )
    ]

    private static let instantBootstrapApps: [FeaturedAppItem] = [
        FeaturedAppItem(
            uniqueKey: "seed|com.rileytestut.Delta|1.6",
            name: "Delta - Game Emulator",
            bundleIdentifier: "com.rileytestut.Delta",
            developerName: "Riley Testut",
            version: "1.6",
            versionDateString: "2024-10-01",
            downloadURL: URL(string: "https://github.com/rileytestut/Delta/releases/download/v1.6/Delta.ipa")!,
            iconURL: URL(string: "https://f000.backblazeb2.com/file/altstore/apps/delta/icon.png"),
            sizeBytes: 33_554_432,
            subtitle: "Giả lập GBA, NDS, N64, SNES, NES trên iOS",
            localizedDescription: "Trình giả lập hệ máy Nintendo đa năng (GBA, GBC, NES, SNES, N64, NDS) hỗ trợ tay cầm và Cheat Codes.",
            sourceName: "Kho Giả Lập & Công Cụ (SideStore)",
            sourceURLString: "https://community-apps.sidestore.io/sidecommunity.json",
            tintHex: "#8A2BE2"
        ),
        FeaturedAppItem(
            uniqueKey: "seed|org.ppsspp.ppsspp|1.17.1",
            name: "PPSSPP - PSP Emulator",
            bundleIdentifier: "org.ppsspp.ppsspp",
            developerName: "Henrik Rydgård",
            version: "1.17.1",
            versionDateString: "2024-09-15",
            downloadURL: URL(string: "https://github.com/hrydgard/ppsspp/releases/download/v1.17.1/PPSSPP.ipa")!,
            iconURL: URL(string: "https://www.ppsspp.org/static/img/platform/ios-icon.png"),
            sizeBytes: 28_311_552,
            subtitle: "Giả lập PlayStation Portable (PSP) mượt mà",
            localizedDescription: "Chơi mọi tựa game PSP tốc độ cao với độ phân giải Full HD/4K ngay trên iPhone & iPad.",
            sourceName: "Kho Giả Lập & Công Cụ (SideStore)",
            sourceURLString: "https://community-apps.sidestore.io/sidecommunity.json",
            tintHex: "#007BFF"
        ),
        FeaturedAppItem(
            uniqueKey: "seed|com.utmapp.UTM-SE|4.5.4",
            name: "UTM SE - PC Virtual Machine",
            bundleIdentifier: "com.utmapp.UTM-SE",
            developerName: "Turing Software",
            version: "4.5.4",
            versionDateString: "2024-08-20",
            downloadURL: URL(string: "https://github.com/utmapp/UTM/releases/download/v4.5.4/UTM.SE.ipa")!,
            iconURL: URL(string: "https://raw.githubusercontent.com/utmapp/UTM/main/Platform/Assets.xcassets/AppIcon.appiconset/Icon-1024.png"),
            sizeBytes: 115_343_360,
            subtitle: "Máy ảo chạy Windows & Linux không cần JIT",
            localizedDescription: "Giả lập hệ điều hành máy tính (Windows XP/7/10, Linux) trực tiếp trên iOS thông qua kiến trúc QEMU.",
            sourceName: "Kho Giả Lập & Công Cụ (SideStore)",
            sourceURLString: "https://community-apps.sidestore.io/sidecommunity.json",
            tintHex: "#2c3e50"
        ),
        FeaturedAppItem(
            uniqueKey: "seed|kh.crysalis.feather|1.1.2",
            name: "Feather App Manager",
            bundleIdentifier: "kh.crysalis.feather",
            developerName: "khcrysalis",
            version: "1.1.2",
            versionDateString: "2024-11-01",
            downloadURL: URL(string: "https://github.com/khcrysalis/Feather/releases/latest/download/Feather.ipa")!,
            iconURL: URL(string: "https://raw.githubusercontent.com/khcrysalis/Feather/main/iOS/Resources/Assets.xcassets/AppIcon.appiconset/Feather_1024.png"),
            sizeBytes: 16_777_216,
            subtitle: "Quản lý kho Repo & xử lý gói IPA tốc độ cao",
            localizedDescription: "Công cụ quản lý gói IPA, chỉnh sửa thông tin Bundle ID và kho nguồn AltStore/ESign chuyên nghiệp.",
            sourceName: "Kho Ứng Dụng Feather Repo",
            sourceURLString: "https://raw.githubusercontent.com/khcrysalis/Feather/main/app-repo.json",
            tintHex: "#6f42c1"
        ),
        FeaturedAppItem(
            uniqueKey: "seed|com.burbn.instagram|350.0",
            name: "Instagram Rocket / Plus",
            bundleIdentifier: "com.burbn.instagram",
            developerName: "Kho App Tổng Hợp (WuXu++)",
            version: "350.0",
            versionDateString: "2024-11-10",
            downloadURL: URL(string: "https://github.com/SideStore/SideStore/releases/latest/download/SideStore.ipa")!,
            iconURL: URL(string: "https://is1-ssl.mzstatic.com/image/thumb/Purple221/v4/1c/9c/88/1c9c8812-307e-5662-6375-032db2da70e4/Prod-0-0-1x_U007emarketing-0-7-0-85-220.png/512x512bb.jpg"),
            sizeBytes: 148_897_792,
            subtitle: "Tải ảnh, Reels, Story chất lượng gốc & ẩn đã xem",
            localizedDescription: "Bản mở rộng hỗ trợ tải video Reels, Story, ảnh chất lượng cao và xem tin nhắn ẩn danh.",
            sourceName: "Kho App Tổng Hợp (WuXu++)",
            sourceURLString: "https://wuxu1.github.io/wuxu-complete-plus.json",
            tintHex: "#E1306C"
        ),
        FeaturedAppItem(
            uniqueKey: "seed|com.google.ios.youtube|19.45.1",
            name: "YouTube uYouEnhanced",
            bundleIdentifier: "com.google.ios.youtube",
            developerName: "Kho App & Game (dvntm0)",
            version: "19.45.1",
            versionDateString: "2024-11-12",
            downloadURL: URL(string: "https://github.com/SideStore/SideStore/releases/latest/download/SideStore.ipa")!,
            iconURL: URL(string: "https://is1-ssl.mzstatic.com/image/thumb/Purple211/v4/68/74/33/68743375-50b4-2a0e-6902-2f0e3a2d4e8c/logo_youtube_color-0-0-1x_U007emarketing-0-0-0-7-0-0-sRGB-85-220.png/512x512bb.jpg"),
            sizeBytes: 162_529_280,
            subtitle: "Chặn quảng cáo, phát nhạc tắt màn hình, SponsorBlock",
            localizedDescription: "Trải nghiệm YouTube không quảng cáo, phát trong nền (PiP), tự động bỏ qua đoạn giới thiệu SponsorBlock và tải video.",
            sourceName: "Kho App & Game (dvntm0)",
            sourceURLString: "https://raw.githubusercontent.com/dvntm0/AltStore/main/repo.json",
            tintHex: "#FF0000"
        )
    ]

    private init() {
        loadSavedSources()
        startBackgroundDiskCachePreload()
    }

    private func loadSavedSources() {
        if let data = UserDefaults.standard.data(forKey: sourcesStorageKey),
           let decoded = try? JSONDecoder().decode([FeaturedRepoSource].self, from: data),
           !decoded.isEmpty {
            self.sources = decoded
        } else {
            self.sources = Self.defaultLightSources
            saveSources()
        }
    }

    private nonisolated static func makeDiskCacheFileURL(in directoryURL: URL, normalizedID: String) -> URL {
        var hash: UInt64 = 5381
        for byte in normalizedID.utf8 {
            hash = ((hash << 5) &+ hash) &+ UInt64(byte)
        }
        return directoryURL.appendingPathComponent("repo_cache_\(hash).json")
    }

    private func diskCacheFileURL(for normalizedID: String) -> URL {
        Self.makeDiskCacheFileURL(in: diskCacheDirectoryURL, normalizedID: normalizedID)
    }

    private func startBackgroundDiskCachePreload() {
        guard diskCachePreloadTask == nil else { return }
        let sourceIDs = sources.map { $0.normalizedID }
        let cacheDir = diskCacheDirectoryURL

        diskCachePreloadTask = Task { @MainActor [weak self] in
            let loadedMap: [String: [FeaturedAppItem]] = await Task.detached(priority: .userInitiated) {
                var result: [String: [FeaturedAppItem]] = [:]
                let decoder = JSONDecoder()
                for id in sourceIDs {
                    if Task.isCancelled { break }
                    autoreleasepool {
                        let fileURL = Self.makeDiskCacheFileURL(in: cacheDir, normalizedID: id)
                        if let data = try? Data(contentsOf: fileURL, options: [.mappedIfSafe]),
                           let cachedItems = try? decoder.decode([FeaturedAppItem].self, from: data),
                           !cachedItems.isEmpty {
                            result[id] = cachedItems
                        }
                    }
                }
                return result
            }.value

            guard let self else { return }
            for (id, items) in loadedMap {
                // Only populate if live network hasn't already written newer items
                if self.memoryCache[id] == nil {
                    self.memoryCache[id] = items
                }
            }
            self.didFinishDiskPreload = true
        }
    }

    func ensureDiskCachePreloaded() async {
        if let task = diskCachePreloadTask {
            await task.value
        }
    }

    private func saveSourceAppsToDiskCache(normalizedID: String, apps: [FeaturedAppItem]) {
        let fileURL = diskCacheFileURL(for: normalizedID)
        Task.detached(priority: .utility) {
            guard !Task.isCancelled else { return }
            autoreleasepool {
                if let encoded = try? JSONEncoder().encode(apps) {
                    try? encoded.write(to: fileURL, options: .atomic)
                }
            }
        }
    }

    func saveSources() {
        let snapshot = sources
        let key = sourcesStorageKey
        Task.detached(priority: .utility) {
            if let data = try? JSONEncoder().encode(snapshot) {
                UserDefaults.standard.set(data, forKey: key)
            }
        }
    }

    func instantCachedAppsForEnabledSources() -> [FeaturedAppItem] {
        let enabledSources = sources.filter { $0.isEnabledInAllTab }
        var totalCapacity = 0
        for src in enabledSources {
            totalCapacity += memoryCache[src.normalizedID]?.count ?? 0
        }
        if totalCapacity > 0 {
            var combined: [FeaturedAppItem] = []
            combined.reserveCapacity(totalCapacity)
            for src in enabledSources {
                if let apps = memoryCache[src.normalizedID], !apps.isEmpty {
                    combined.append(contentsOf: apps)
                }
            }
            return combined
        }
        if !enabledSources.isEmpty {
            return Self.instantBootstrapApps
        }
        return []
    }

    func instantCachedApps(for source: FeaturedRepoSource) -> [FeaturedAppItem] {
        let id = source.normalizedID
        if let cached = memoryCache[id], !cached.isEmpty {
            return cached
        }
        return Self.instantBootstrapApps.filter {
            $0.sourceURLString.lowercased() == id
        }
    }

    func cachedApps(for source: FeaturedRepoSource) -> [FeaturedAppItem]? {
        memoryCache[source.normalizedID]
    }

    func toggleSourceInAllTab(at index: Int, enabled: Bool) {
        guard index >= 0 && index < sources.count else { return }
        sources[index].isEnabledInAllTab = enabled
        saveSources()
    }

    func removeSource(at index: Int) {
        guard index >= 0 && index < sources.count else { return }
        let removed = sources.remove(at: index)
        let id = removed.normalizedID
        memoryCache.removeValue(forKey: id)
        let cacheURL = diskCacheFileURL(for: id)
        Task.detached(priority: .utility) {
            try? FileManager.default.removeItem(at: cacheURL)
        }
        saveSources()
    }

    func addAndVerifyCustomSource(rawURLString: String) async -> Result<FeaturedRepoSource, Error> {
        let cleaned = FeaturedRepoSource.cleanURLString(rawURLString)
        guard let url = URL(string: cleaned), let scheme = url.scheme?.lowercased(), (scheme == "http" || scheme == "https") else {
            return .failure(NSError(domain: "SmartRepo", code: 400, userInfo: [NSLocalizedDescriptionKey: "Địa chỉ URL không hợp lệ. Hãy nhập link bắt đầu bằng https://"]))
        }

        if let existingIndex = sources.firstIndex(where: { $0.normalizedID == cleaned.lowercased() }) {
            sources[existingIndex].isEnabledInAllTab = true
            saveSources()
            let existing = sources[existingIndex]
            _ = await fetchApps(for: existing, forceRefresh: true)
            return .success(existing)
        }

        let tempSource = FeaturedRepoSource(
            urlString: cleaned,
            displayName: url.host ?? "Nguồn Mới",
            subtitle: cleaned,
            iconURLString: nil,
            isEnabledInAllTab: true,
            isBuiltIn: false
        )

        do {
            var request = URLRequest(url: url)
            request.timeoutInterval = 20
            request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X)", forHTTPHeaderField: "User-Agent")
            let (data, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                throw NSError(domain: "SmartRepo", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: "Máy chủ phản hồi lỗi HTTP \(http.statusCode)"])
            }

            let parsed = await Task.detached(priority: .userInitiated) {
                FeaturedUniversalRepoParser.parse(data: data, fallbackSource: tempSource)
            }.value

            guard !parsed.apps.isEmpty else {
                throw NSError(domain: "SmartRepo", code: 422, userInfo: [NSLocalizedDescriptionKey: "Không tìm thấy ứng dụng hợp lệ trong đường dẫn JSON này."])
            }

            let finalSource = FeaturedRepoSource(
                urlString: cleaned,
                displayName: parsed.repoName,
                subtitle: "\(parsed.apps.count) ứng dụng • \(url.host ?? "Custom Repo")",
                iconURLString: parsed.repoIcon,
                isEnabledInAllTab: true,
                isBuiltIn: false
            )

            memoryCache[finalSource.normalizedID] = parsed.apps
            saveSourceAppsToDiskCache(normalizedID: finalSource.normalizedID, apps: parsed.apps)
            sources.insert(finalSource, at: 0)
            saveSources()
            return .success(finalSource)
        } catch {
            return .failure(error)
        }
    }

    func fetchApps(for source: FeaturedRepoSource, forceRefresh: Bool = false) async -> [FeaturedAppItem] {
        let id = source.normalizedID
        if Task.isCancelled {
            return memoryCache[id] ?? []
        }

        if !forceRefresh {
            if let cached = memoryCache[id], !cached.isEmpty {
                return cached
            }
            if !didFinishDiskPreload {
                await ensureDiskCachePreloaded()
                if let cached = memoryCache[id], !cached.isEmpty {
                    return cached
                }
            }
        }

        let cleaned = FeaturedRepoSource.cleanURLString(source.urlString)
        guard let url = URL(string: cleaned) else { return memoryCache[id] ?? [] }

        do {
            var request = URLRequest(url: url)
            request.timeoutInterval = 22
            request.cachePolicy = forceRefresh ? .reloadIgnoringLocalCacheData : .useProtocolCachePolicy
            request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X)", forHTTPHeaderField: "User-Agent")

            let (data, response) = try await URLSession.shared.data(for: request)
            if Task.isCancelled {
                return memoryCache[id] ?? []
            }
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                return memoryCache[id] ?? []
            }

            let parseTask = Task.detached(priority: .utility) {
                FeaturedUniversalRepoParser.parse(data: data, fallbackSource: source)
            }
            let parsed = await withTaskCancellationHandler {
                await parseTask.value
            } onCancel: {
                parseTask.cancel()
            }

            if Task.isCancelled {
                return memoryCache[id] ?? []
            }

            if !parsed.apps.isEmpty {
                memoryCache[id] = parsed.apps
                saveSourceAppsToDiskCache(normalizedID: id, apps: parsed.apps)

                if let idx = sources.firstIndex(where: { $0.normalizedID == id }) {
                    var didMutate = false
                    if !parsed.repoName.isEmpty && sources[idx].displayName != parsed.repoName {
                        sources[idx].displayName = parsed.repoName
                        didMutate = true
                    }
                    let newSubtitle = "\(parsed.apps.count) ứng dụng • \(url.host ?? "Repo")"
                    if sources[idx].subtitle != newSubtitle {
                        sources[idx].subtitle = newSubtitle
                        didMutate = true
                    }
                    if let icon = parsed.repoIcon, sources[idx].iconURLString == nil {
                        sources[idx].iconURLString = icon
                        didMutate = true
                    }
                    if didMutate {
                        saveSources()
                    }
                }
                return parsed.apps
            }
            return memoryCache[id] ?? []
        } catch {
            return memoryCache[id] ?? []
        }
    }
}

private final class FeaturedWebScrollHeaderView: UIView, UITextFieldDelegate {
    private let heroCard = UIView()
    private let heroGradient = CAGradientLayer()

    private let downloadedPillButton = UIButton(type: .system)
    private let sourcesPillButton = UIButton(type: .system)

    private let centerTitleStack = UIStackView()
    private let heroIconBadgeView = FeaturedPinkGradientIconBadgeView(
        symbolName: "gamecontroller.fill",
        badgeSize: 30,
        symbolSize: 13.5
    )
    private let heroTitleLabel = UILabel()
    private let loadingSpinner = UIActivityIndicatorView(style: .medium)

    private let filterStatusPillButton = UIButton(type: .system)

    private let searchBoxView = UIView()
    private let searchIconView = UIImageView()
    let searchTextField = UITextField()

    private let sectionRowStack = UIStackView()
    private let sectionLeftTitleStack = UIStackView()
    private let sectionIconBox = UIView()
    private let sectionIconImageView = UIImageView()
    private let sectionTitleLabel = UILabel()
    private let quickSwitchSourceButton = UIButton(type: .system)

    var onOpenDownloadsTapped: (() -> Void)?
    var onOpenSourcesTapped: (() -> Void)?
    var onFilterPillTapped: (() -> Void)?
    var onSearchTextChanged: ((String) -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupViews()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupViews()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        heroGradient.frame = heroCard.bounds
        heroCard.layer.shadowPath = UIBezierPath(roundedRect: heroCard.bounds, cornerRadius: 16).cgPath
        searchBoxView.layer.shadowPath = UIBezierPath(roundedRect: searchBoxView.bounds, cornerRadius: 11).cgPath
        CATransaction.commit()
    }

    private func setupViews() {
        backgroundColor = .clear

        heroCard.translatesAutoresizingMaskIntoConstraints = false
        heroCard.layer.cornerRadius = 16
        heroCard.layer.shadowColor = FeaturedCSSTheme.blue.cgColor
        heroCard.layer.shadowOffset = CGSize(width: 0, height: 6)
        heroCard.layer.shadowRadius = 14
        heroCard.layer.shadowOpacity = 0.22

        heroGradient.colors = FeaturedCSSTheme.heroGradientColors
        heroGradient.startPoint = CGPoint(x: 0.0, y: 0.0)
        heroGradient.endPoint = CGPoint(x: 1.0, y: 1.0)
        heroGradient.cornerRadius = 16
        heroGradient.borderWidth = 1.1
        heroGradient.borderColor = UIColor.white.withAlphaComponent(FeaturedCSSTheme.isDark ? 0.24 : 0.34).cgColor
        heroCard.layer.insertSublayer(heroGradient, at: 0)
        addSubview(heroCard)

        downloadedPillButton.translatesAutoresizingMaskIntoConstraints = false
        downloadedPillButton.setTitle("📥 Đã tải", for: .normal)
        downloadedPillButton.setTitleColor(FeaturedCSSTheme.heroPillText, for: .normal)
        downloadedPillButton.titleLabel?.font = UIFont.systemFont(ofSize: 12.5, weight: .heavy)
        downloadedPillButton.titleLabel?.lineBreakMode = .byClipping
        downloadedPillButton.backgroundColor = FeaturedCSSTheme.heroPillBg
        downloadedPillButton.layer.cornerRadius = 15
        downloadedPillButton.contentEdgeInsets = UIEdgeInsets(top: 5, left: 10, bottom: 5, right: 10)
        downloadedPillButton.setContentCompressionResistancePriority(.required, for: .horizontal)
        downloadedPillButton.setContentHuggingPriority(.required, for: .horizontal)
        downloadedPillButton.addTarget(self, action: #selector(handleDownloadsTap), for: .touchUpInside)
        heroCard.addSubview(downloadedPillButton)

        sourcesPillButton.translatesAutoresizingMaskIntoConstraints = false
        sourcesPillButton.setTitle("➕ Nguồn", for: .normal)
        sourcesPillButton.setTitleColor(FeaturedCSSTheme.heroPillText, for: .normal)
        sourcesPillButton.titleLabel?.font = UIFont.systemFont(ofSize: 12.5, weight: .heavy)
        sourcesPillButton.titleLabel?.lineBreakMode = .byClipping
        sourcesPillButton.backgroundColor = FeaturedCSSTheme.heroPillBg
        sourcesPillButton.layer.cornerRadius = 15
        sourcesPillButton.contentEdgeInsets = UIEdgeInsets(top: 5, left: 10, bottom: 5, right: 10)
        sourcesPillButton.setContentCompressionResistancePriority(.required, for: .horizontal)
        sourcesPillButton.setContentHuggingPriority(.required, for: .horizontal)
        sourcesPillButton.addTarget(self, action: #selector(handleSourcesTap), for: .touchUpInside)
        heroCard.addSubview(sourcesPillButton)

        centerTitleStack.translatesAutoresizingMaskIntoConstraints = false
        centerTitleStack.axis = .horizontal
        centerTitleStack.alignment = .center
        centerTitleStack.spacing = 8
        heroCard.addSubview(centerTitleStack)

        centerTitleStack.addArrangedSubview(heroIconBadgeView)

        heroTitleLabel.text = "Kho App Game"
        heroTitleLabel.font = UIFont.systemFont(ofSize: 17.5, weight: .heavy)
        heroTitleLabel.textColor = .white
        heroTitleLabel.adjustsFontSizeToFitWidth = true
        heroTitleLabel.minimumScaleFactor = 0.78
        heroTitleLabel.layer.shadowColor = UIColor.black.cgColor
        heroTitleLabel.layer.shadowOffset = CGSize(width: 0, height: 2)
        heroTitleLabel.layer.shadowRadius = 4
        heroTitleLabel.layer.shadowOpacity = 0.28
        centerTitleStack.addArrangedSubview(heroTitleLabel)

        loadingSpinner.color = .white
        loadingSpinner.transform = CGAffineTransform(scaleX: 0.78, y: 0.78)
        loadingSpinner.hidesWhenStopped = true
        centerTitleStack.addArrangedSubview(loadingSpinner)

        filterStatusPillButton.translatesAutoresizingMaskIntoConstraints = false
        filterStatusPillButton.setTitle("🌐 Tất cả nguồn • Chạm để lọc nguồn", for: .normal)
        filterStatusPillButton.setTitleColor(.white, for: .normal)
        filterStatusPillButton.titleLabel?.font = UIFont.systemFont(ofSize: 12, weight: .bold)
        filterStatusPillButton.backgroundColor = UIColor.white.withAlphaComponent(0.18)
        filterStatusPillButton.layer.cornerRadius = 13
        filterStatusPillButton.layer.borderWidth = 1.0
        filterStatusPillButton.layer.borderColor = UIColor.white.withAlphaComponent(0.35).cgColor
        filterStatusPillButton.contentEdgeInsets = UIEdgeInsets(top: 4, left: 12, bottom: 4, right: 12)
        filterStatusPillButton.addTarget(self, action: #selector(handleFilterPillTap), for: .touchUpInside)
        heroCard.addSubview(filterStatusPillButton)

        searchBoxView.translatesAutoresizingMaskIntoConstraints = false
        searchBoxView.backgroundColor = FeaturedCSSTheme.white
        searchBoxView.layer.cornerRadius = 11
        searchBoxView.layer.borderWidth = 1.0
        searchBoxView.layer.borderColor = FeaturedCSSTheme.cardBorder.cgColor
        searchBoxView.layer.shadowColor = FeaturedCSSTheme.blue.cgColor
        searchBoxView.layer.shadowOffset = CGSize(width: 0, height: 2)
        searchBoxView.layer.shadowRadius = 6
        searchBoxView.layer.shadowOpacity = 0.04
        addSubview(searchBoxView)

        searchIconView.translatesAutoresizingMaskIntoConstraints = false
        searchIconView.image = UIImage(systemName: "magnifyingglass")
        searchIconView.tintColor = FeaturedCSSTheme.blue
        searchIconView.contentMode = .scaleAspectFit
        searchBoxView.addSubview(searchIconView)

        searchTextField.translatesAutoresizingMaskIntoConstraints = false
        searchTextField.font = UIFont.systemFont(ofSize: 13.5, weight: .medium)
        searchTextField.textColor = FeaturedCSSTheme.pureBlack
        searchTextField.clearButtonMode = .whileEditing
        searchTextField.returnKeyType = .done
        searchTextField.autocorrectionType = .no
        searchTextField.spellCheckingType = .no
        searchTextField.smartQuotesType = .no
        searchTextField.smartDashesType = .no
        searchTextField.autocapitalizationType = .none
        searchTextField.attributedPlaceholder = NSAttributedString(
            string: "Tìm tên App, Game, tác giả, Bundle ID...",
            attributes: [.foregroundColor: FeaturedCSSTheme.darkGray.withAlphaComponent(0.6)]
        )
        searchTextField.delegate = self
        searchTextField.addTarget(self, action: #selector(handleTextFieldEditingChanged(_:)), for: .editingChanged)
        searchBoxView.addSubview(searchTextField)

        sectionRowStack.translatesAutoresizingMaskIntoConstraints = false
        sectionRowStack.axis = .horizontal
        sectionRowStack.alignment = .center
        sectionRowStack.distribution = .equalSpacing
        addSubview(sectionRowStack)

        sectionLeftTitleStack.axis = .horizontal
        sectionLeftTitleStack.alignment = .center
        sectionLeftTitleStack.spacing = 7

        sectionIconBox.translatesAutoresizingMaskIntoConstraints = false
        sectionIconBox.backgroundColor = FeaturedCSSTheme.blue.withAlphaComponent(0.14)
        sectionIconBox.layer.cornerRadius = 7
        sectionIconBox.layer.cornerCurve = .continuous

        sectionIconImageView.translatesAutoresizingMaskIntoConstraints = false
        let sectionIconCfg = UIImage.SymbolConfiguration(pointSize: 12.5, weight: .heavy)
        sectionIconImageView.image = UIImage(systemName: "square.grid.2x2.fill", withConfiguration: sectionIconCfg)
        sectionIconImageView.tintColor = FeaturedCSSTheme.blue
        sectionIconImageView.contentMode = .scaleAspectFit
        sectionIconBox.addSubview(sectionIconImageView)

        NSLayoutConstraint.activate([
            sectionIconBox.widthAnchor.constraint(equalToConstant: 24),
            sectionIconBox.heightAnchor.constraint(equalToConstant: 24),
            sectionIconImageView.centerXAnchor.constraint(equalTo: sectionIconBox.centerXAnchor),
            sectionIconImageView.centerYAnchor.constraint(equalTo: sectionIconBox.centerYAnchor)
        ])

        sectionLeftTitleStack.addArrangedSubview(sectionIconBox)

        sectionTitleLabel.font = UIFont.systemFont(ofSize: 13.5, weight: .heavy)
        sectionTitleLabel.textColor = FeaturedCSSTheme.blue
        sectionTitleLabel.text = "DANH SÁCH APP & GAME"
        sectionLeftTitleStack.addArrangedSubview(sectionTitleLabel)

        sectionRowStack.addArrangedSubview(sectionLeftTitleStack)

        quickSwitchSourceButton.setTitle("🗂️ Chọn nguồn", for: .normal)
        quickSwitchSourceButton.setTitleColor(FeaturedCSSTheme.purple, for: .normal)
        quickSwitchSourceButton.titleLabel?.font = UIFont.systemFont(ofSize: 12, weight: .bold)
        quickSwitchSourceButton.backgroundColor = FeaturedCSSTheme.purplePillBg
        quickSwitchSourceButton.layer.cornerRadius = 12
        quickSwitchSourceButton.layer.borderWidth = 0.8
        quickSwitchSourceButton.layer.borderColor = FeaturedCSSTheme.purple.withAlphaComponent(0.28).cgColor
        quickSwitchSourceButton.contentEdgeInsets = UIEdgeInsets(top: 4, left: 10, bottom: 4, right: 10)
        quickSwitchSourceButton.addTarget(self, action: #selector(handleFilterPillTap), for: .touchUpInside)
        sectionRowStack.addArrangedSubview(quickSwitchSourceButton)

        NSLayoutConstraint.activate([
            heroCard.topAnchor.constraint(equalTo: topAnchor, constant: 6),
            heroCard.leadingAnchor.constraint(equalTo: leadingAnchor),
            heroCard.trailingAnchor.constraint(equalTo: trailingAnchor),
            heroCard.heightAnchor.constraint(equalToConstant: 86),

            downloadedPillButton.leadingAnchor.constraint(equalTo: heroCard.leadingAnchor, constant: 10),
            downloadedPillButton.topAnchor.constraint(equalTo: heroCard.topAnchor, constant: 10),
            downloadedPillButton.heightAnchor.constraint(equalToConstant: 30),

            sourcesPillButton.trailingAnchor.constraint(equalTo: heroCard.trailingAnchor, constant: -10),
            sourcesPillButton.centerYAnchor.constraint(equalTo: downloadedPillButton.centerYAnchor),
            sourcesPillButton.heightAnchor.constraint(equalToConstant: 30),

            centerTitleStack.centerXAnchor.constraint(equalTo: heroCard.centerXAnchor),
            centerTitleStack.centerYAnchor.constraint(equalTo: downloadedPillButton.centerYAnchor),
            centerTitleStack.leadingAnchor.constraint(greaterThanOrEqualTo: downloadedPillButton.trailingAnchor, constant: 6),
            centerTitleStack.trailingAnchor.constraint(lessThanOrEqualTo: sourcesPillButton.leadingAnchor, constant: -6),

            filterStatusPillButton.centerXAnchor.constraint(equalTo: heroCard.centerXAnchor),
            filterStatusPillButton.bottomAnchor.constraint(equalTo: heroCard.bottomAnchor, constant: -9),
            filterStatusPillButton.heightAnchor.constraint(equalToConstant: 26),
            filterStatusPillButton.leadingAnchor.constraint(greaterThanOrEqualTo: heroCard.leadingAnchor, constant: 12),
            filterStatusPillButton.trailingAnchor.constraint(lessThanOrEqualTo: heroCard.trailingAnchor, constant: -12),

            searchBoxView.topAnchor.constraint(equalTo: heroCard.bottomAnchor, constant: 8),
            searchBoxView.leadingAnchor.constraint(equalTo: leadingAnchor),
            searchBoxView.trailingAnchor.constraint(equalTo: trailingAnchor),
            searchBoxView.heightAnchor.constraint(equalToConstant: 36),

            searchIconView.leadingAnchor.constraint(equalTo: searchBoxView.leadingAnchor, constant: 11),
            searchIconView.centerYAnchor.constraint(equalTo: searchBoxView.centerYAnchor),
            searchIconView.widthAnchor.constraint(equalToConstant: 15),
            searchIconView.heightAnchor.constraint(equalToConstant: 15),

            searchTextField.leadingAnchor.constraint(equalTo: searchIconView.trailingAnchor, constant: 8),
            searchTextField.trailingAnchor.constraint(equalTo: searchBoxView.trailingAnchor, constant: -8),
            searchTextField.topAnchor.constraint(equalTo: searchBoxView.topAnchor),
            searchTextField.bottomAnchor.constraint(equalTo: searchBoxView.bottomAnchor),

            sectionRowStack.topAnchor.constraint(equalTo: searchBoxView.bottomAnchor, constant: 8),
            sectionRowStack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
            sectionRowStack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
            sectionRowStack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4)
        ])
    }

    func updateHeaderState(
        isLoading: Bool,
        filterText: String,
        totalAppsCount: Int,
        downloadedCount: Int
    ) {
        if isLoading {
            if !loadingSpinner.isAnimating {
                loadingSpinner.startAnimating()
            }
        } else if loadingSpinner.isAnimating {
            loadingSpinner.stopAnimating()
        }

        let dlTitle = downloadedCount > 0 ? "📥 (\(downloadedCount))" : "📥 Đã tải"
        if downloadedPillButton.title(for: .normal) != dlTitle {
            downloadedPillButton.setTitle(dlTitle, for: .normal)
        }

        if filterStatusPillButton.title(for: .normal) != filterText {
            filterStatusPillButton.setTitle(filterText, for: .normal)
        }
        let sectionText = "DANH SÁCH APP & GAME (\(totalAppsCount))"
        if sectionTitleLabel.text != sectionText {
            sectionTitleLabel.text = sectionText
        }
    }

    @objc private func handleTextFieldEditingChanged(_ sender: UITextField) {
        onSearchTextChanged?(sender.text ?? "")
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }

    @objc private func handleDownloadsTap() {
        onOpenDownloadsTapped?()
    }

    @objc private func handleSourcesTap() {
        onOpenSourcesTapped?()
    }

    func refreshTheme() {
        let style = FeaturedThemeManager.currentInterfaceStyle
        let isDark = FeaturedCSSTheme.isDark
        self.overrideUserInterfaceStyle = style

        heroGradient.colors = FeaturedCSSTheme.heroGradientColors
        heroGradient.borderColor = UIColor.white.withAlphaComponent(isDark ? 0.24 : 0.34).cgColor
        heroCard.layer.shadowColor = (isDark ? UIColor.black : FeaturedCSSTheme.blue).cgColor
        heroCard.layer.shadowOpacity = isDark ? 0.45 : 0.22

        for pill in [downloadedPillButton, sourcesPillButton] {
            pill.backgroundColor = FeaturedCSSTheme.heroPillBg
            pill.setTitleColor(FeaturedCSSTheme.heroPillText, for: .normal)
            pill.layer.borderWidth = isDark ? 1.0 : 0.0
            pill.layer.borderColor = UIColor.white.withAlphaComponent(0.24).cgColor
        }

        filterStatusPillButton.backgroundColor = UIColor.white.withAlphaComponent(isDark ? 0.14 : 0.18)
        filterStatusPillButton.layer.borderColor = UIColor.white.withAlphaComponent(isDark ? 0.30 : 0.35).cgColor

        searchBoxView.backgroundColor = FeaturedCSSTheme.white
        searchBoxView.layer.borderColor = FeaturedCSSTheme.cardBorder.cgColor
        searchBoxView.layer.shadowColor = (isDark ? UIColor.black : FeaturedCSSTheme.blue).cgColor
        searchBoxView.layer.shadowOpacity = isDark ? 0.28 : 0.04

        searchTextField.textColor = FeaturedCSSTheme.pureBlack
        searchTextField.keyboardAppearance = isDark ? .dark : .default
        searchTextField.attributedPlaceholder = NSAttributedString(
            string: "Tìm tên App, Game, tác giả, Bundle ID...",
            attributes: [.foregroundColor: FeaturedCSSTheme.darkGray.withAlphaComponent(isDark ? 0.72 : 0.6)]
        )

        sectionIconBox.backgroundColor = FeaturedCSSTheme.blue.withAlphaComponent(isDark ? 0.18 : 0.14)
        sectionIconImageView.tintColor = FeaturedCSSTheme.blue
        sectionTitleLabel.textColor = FeaturedCSSTheme.blue

        quickSwitchSourceButton.setTitleColor(FeaturedCSSTheme.purple, for: .normal)
        quickSwitchSourceButton.backgroundColor = FeaturedCSSTheme.purplePillBg
        quickSwitchSourceButton.layer.borderColor = FeaturedCSSTheme.purple.withAlphaComponent(isDark ? 0.42 : 0.28).cgColor
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if previousTraitCollection?.userInterfaceStyle != traitCollection.userInterfaceStyle {
            refreshTheme()
        }
    }

    @objc private func handleFilterPillTap() {
        onFilterPillTapped?()
    }
}

private final class FeaturedCompactFloatingBarView: UIView, UITextFieldDelegate {
    private let downloadButtonContainer = UIView()
    private let downloadIconButton = UIButton(type: .system)
    private let badgeLabel = UILabel()

    private let searchButtonContainer = UIView()
    private let searchIconButton = UIButton(type: .system)
    private let activeQueryDot = UIView()

    private let searchContainer = UIView()
    private let searchIconView = UIImageView()
    let searchTextField = UITextField()

    private var searchExpandedLeadingConstraint: NSLayoutConstraint!
    private var searchCollapsedWidthConstraint: NSLayoutConstraint!
    private(set) var isSearchExpanded: Bool = false

    var onOpenDownloadsTapped: (() -> Void)?
    var onSearchTextChanged: ((String) -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupViews()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupViews()
    }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard !isHidden, alpha > 0.01 else { return nil }

        let downloadPoint = convert(point, to: downloadButtonContainer)
        if downloadButtonContainer.bounds.insetBy(dx: -6, dy: -6).contains(downloadPoint) {
            return super.hitTest(point, with: event) ?? downloadIconButton
        }

        if isSearchExpanded {
            let searchBoxPoint = convert(point, to: searchContainer)
            if searchContainer.bounds.insetBy(dx: -4, dy: -4).contains(searchBoxPoint) {
                return super.hitTest(point, with: event)
            }
        } else {
            let searchBtnPoint = convert(point, to: searchButtonContainer)
            if searchButtonContainer.bounds.insetBy(dx: -6, dy: -6).contains(searchBtnPoint) {
                return super.hitTest(point, with: event) ?? searchIconButton
            }
        }

        return nil
    }

    private func setupViews() {
        backgroundColor = .clear

        downloadButtonContainer.translatesAutoresizingMaskIntoConstraints = false
        downloadButtonContainer.backgroundColor = FeaturedCSSTheme.white.withAlphaComponent(0.96)
        downloadButtonContainer.layer.cornerRadius = 19
        downloadButtonContainer.layer.borderWidth = 1.0
        downloadButtonContainer.layer.borderColor = FeaturedCSSTheme.cardBorder.cgColor
        downloadButtonContainer.layer.shadowColor = FeaturedCSSTheme.primary.cgColor
        downloadButtonContainer.layer.shadowOffset = CGSize(width: 0, height: 4)
        downloadButtonContainer.layer.shadowRadius = 10
        downloadButtonContainer.layer.shadowOpacity = 0.14
        addSubview(downloadButtonContainer)

        downloadIconButton.translatesAutoresizingMaskIntoConstraints = false
        let iconConfig = UIImage.SymbolConfiguration(pointSize: 16, weight: .bold)
        downloadIconButton.setImage(UIImage(systemName: "tray.and.arrow.down.fill", withConfiguration: iconConfig), for: .normal)
        downloadIconButton.tintColor = FeaturedCSSTheme.blue
        downloadIconButton.addTarget(self, action: #selector(handleDownloadTap), for: .touchUpInside)
        downloadButtonContainer.addSubview(downloadIconButton)

        badgeLabel.translatesAutoresizingMaskIntoConstraints = false
        badgeLabel.backgroundColor = FeaturedCSSTheme.blue
        badgeLabel.textColor = .white
        badgeLabel.font = UIFont.systemFont(ofSize: 10, weight: .heavy)
        badgeLabel.textAlignment = .center
        badgeLabel.layer.cornerRadius = 8.5
        badgeLabel.layer.masksToBounds = true
        badgeLabel.layer.borderWidth = 1.5
        badgeLabel.layer.borderColor = UIColor.white.cgColor
        badgeLabel.isHidden = true
        downloadButtonContainer.addSubview(badgeLabel)

        searchButtonContainer.translatesAutoresizingMaskIntoConstraints = false
        searchButtonContainer.backgroundColor = FeaturedCSSTheme.white.withAlphaComponent(0.96)
        searchButtonContainer.layer.cornerRadius = 19
        searchButtonContainer.layer.borderWidth = 1.0
        searchButtonContainer.layer.borderColor = FeaturedCSSTheme.cardBorder.cgColor
        searchButtonContainer.layer.shadowColor = FeaturedCSSTheme.primary.cgColor
        searchButtonContainer.layer.shadowOffset = CGSize(width: 0, height: 4)
        searchButtonContainer.layer.shadowRadius = 10
        searchButtonContainer.layer.shadowOpacity = 0.14
        addSubview(searchButtonContainer)

        searchIconButton.translatesAutoresizingMaskIntoConstraints = false
        searchIconButton.setImage(UIImage(systemName: "magnifyingglass", withConfiguration: iconConfig), for: .normal)
        searchIconButton.tintColor = FeaturedCSSTheme.blue
        searchIconButton.addTarget(self, action: #selector(handleSearchIconTap), for: .touchUpInside)
        searchButtonContainer.addSubview(searchIconButton)

        activeQueryDot.translatesAutoresizingMaskIntoConstraints = false
        activeQueryDot.backgroundColor = FeaturedCSSTheme.blue
        activeQueryDot.layer.cornerRadius = 5
        activeQueryDot.layer.borderWidth = 1.5
        activeQueryDot.layer.borderColor = UIColor.white.cgColor
        activeQueryDot.isHidden = true
        activeQueryDot.isUserInteractionEnabled = false
        searchButtonContainer.addSubview(activeQueryDot)

        searchContainer.translatesAutoresizingMaskIntoConstraints = false
        searchContainer.backgroundColor = FeaturedCSSTheme.white.withAlphaComponent(0.96)
        searchContainer.layer.cornerRadius = 19
        searchContainer.layer.borderWidth = 1.0
        searchContainer.layer.borderColor = FeaturedCSSTheme.cardBorder.cgColor
        searchContainer.layer.shadowColor = FeaturedCSSTheme.primary.cgColor
        searchContainer.layer.shadowOffset = CGSize(width: 0, height: 4)
        searchContainer.layer.shadowRadius = 10
        searchContainer.layer.shadowOpacity = 0.14
        searchContainer.alpha = 0.0
        searchContainer.isHidden = true
        addSubview(searchContainer)

        searchIconView.translatesAutoresizingMaskIntoConstraints = false
        let searchSymbolCfg = UIImage.SymbolConfiguration(pointSize: 15, weight: .bold)
        searchIconView.image = UIImage(systemName: "magnifyingglass", withConfiguration: searchSymbolCfg)
        searchIconView.tintColor = FeaturedCSSTheme.blue
        searchIconView.contentMode = .scaleAspectFit
        searchContainer.addSubview(searchIconView)

        searchTextField.translatesAutoresizingMaskIntoConstraints = false
        searchTextField.font = UIFont.systemFont(ofSize: 13.5, weight: .semibold)
        searchTextField.textColor = FeaturedCSSTheme.pureBlack
        searchTextField.clearButtonMode = .whileEditing
        searchTextField.returnKeyType = .done
        searchTextField.autocorrectionType = .no
        searchTextField.spellCheckingType = .no
        searchTextField.smartQuotesType = .no
        searchTextField.smartDashesType = .no
        searchTextField.autocapitalizationType = .none
        searchTextField.attributedPlaceholder = NSAttributedString(
            string: "Tìm tên App, Game, tác giả, Bundle ID...",
            attributes: [.foregroundColor: FeaturedCSSTheme.darkGray.withAlphaComponent(0.6)]
        )
        searchTextField.delegate = self
        searchTextField.addTarget(self, action: #selector(handleTextChanged(_:)), for: .editingChanged)
        searchContainer.addSubview(searchTextField)

        searchExpandedLeadingConstraint = searchContainer.leadingAnchor.constraint(equalTo: downloadButtonContainer.trailingAnchor, constant: 8)
        searchCollapsedWidthConstraint = searchContainer.widthAnchor.constraint(equalToConstant: 38)

        NSLayoutConstraint.activate([
            downloadButtonContainer.leadingAnchor.constraint(equalTo: leadingAnchor),
            downloadButtonContainer.centerYAnchor.constraint(equalTo: centerYAnchor),
            downloadButtonContainer.widthAnchor.constraint(equalToConstant: 38),
            downloadButtonContainer.heightAnchor.constraint(equalToConstant: 38),

            downloadIconButton.topAnchor.constraint(equalTo: downloadButtonContainer.topAnchor),
            downloadIconButton.leadingAnchor.constraint(equalTo: downloadButtonContainer.leadingAnchor),
            downloadIconButton.trailingAnchor.constraint(equalTo: downloadButtonContainer.trailingAnchor),
            downloadIconButton.bottomAnchor.constraint(equalTo: downloadButtonContainer.bottomAnchor),

            badgeLabel.topAnchor.constraint(equalTo: downloadButtonContainer.topAnchor, constant: -3),
            badgeLabel.trailingAnchor.constraint(equalTo: downloadButtonContainer.trailingAnchor, constant: 4),
            badgeLabel.heightAnchor.constraint(equalToConstant: 17),
            badgeLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 17),

            searchButtonContainer.trailingAnchor.constraint(equalTo: trailingAnchor),
            searchButtonContainer.centerYAnchor.constraint(equalTo: centerYAnchor),
            searchButtonContainer.widthAnchor.constraint(equalToConstant: 38),
            searchButtonContainer.heightAnchor.constraint(equalToConstant: 38),

            searchIconButton.topAnchor.constraint(equalTo: searchButtonContainer.topAnchor),
            searchIconButton.leadingAnchor.constraint(equalTo: searchButtonContainer.leadingAnchor),
            searchIconButton.trailingAnchor.constraint(equalTo: searchButtonContainer.trailingAnchor),
            searchIconButton.bottomAnchor.constraint(equalTo: searchButtonContainer.bottomAnchor),

            activeQueryDot.topAnchor.constraint(equalTo: searchButtonContainer.topAnchor, constant: 2),
            activeQueryDot.trailingAnchor.constraint(equalTo: searchButtonContainer.trailingAnchor, constant: -2),
            activeQueryDot.widthAnchor.constraint(equalToConstant: 10),
            activeQueryDot.heightAnchor.constraint(equalToConstant: 10),

            searchContainer.trailingAnchor.constraint(equalTo: trailingAnchor),
            searchContainer.centerYAnchor.constraint(equalTo: centerYAnchor),
            searchContainer.heightAnchor.constraint(equalToConstant: 38),
            searchCollapsedWidthConstraint,

            searchIconView.leadingAnchor.constraint(equalTo: searchContainer.leadingAnchor, constant: 13),
            searchIconView.centerYAnchor.constraint(equalTo: searchContainer.centerYAnchor),
            searchIconView.widthAnchor.constraint(equalToConstant: 16),
            searchIconView.heightAnchor.constraint(equalToConstant: 16),

            searchTextField.leadingAnchor.constraint(equalTo: searchIconView.trailingAnchor, constant: 8),
            searchTextField.trailingAnchor.constraint(equalTo: searchContainer.trailingAnchor, constant: -10),
            searchTextField.topAnchor.constraint(equalTo: searchContainer.topAnchor),
            searchTextField.bottomAnchor.constraint(equalTo: searchContainer.bottomAnchor)
        ])
    }

    func updateDownloadedCount(_ count: Int) {
        if count > 0 {
            badgeLabel.isHidden = false
            badgeLabel.text = count > 99 ? "99+" : "\(count)"
        } else {
            badgeLabel.isHidden = true
        }
    }

    private func refreshActiveQueryDot() {
        let hasQuery = !(searchTextField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        activeQueryDot.isHidden = !hasQuery
    }

    func expandSearchBox(animated: Bool = true, focusKeyboard: Bool = true) {
        guard !isSearchExpanded else {
            if focusKeyboard && !searchTextField.isFirstResponder {
                searchTextField.becomeFirstResponder()
            }
            return
        }
        isSearchExpanded = true
        searchContainer.isHidden = false

        searchCollapsedWidthConstraint.isActive = false
        searchExpandedLeadingConstraint.isActive = true

        let updates = {
            self.searchButtonContainer.alpha = 0.0
            self.searchButtonContainer.transform = CGAffineTransform(scaleX: 0.85, y: 0.85)
            self.searchContainer.alpha = 1.0
            self.layoutIfNeeded()
        }

        if animated {
            UIView.animate(withDuration: 0.22, delay: 0, options: [.curveEaseOut, .beginFromCurrentState], animations: updates) { _ in
                if self.isSearchExpanded {
                    self.searchButtonContainer.isHidden = true
                }
            }
        } else {
            updates()
            searchButtonContainer.isHidden = true
        }

        if focusKeyboard {
            searchTextField.becomeFirstResponder()
        }
    }

    func collapseToIconsOnly(animated: Bool = true) {
        refreshActiveQueryDot()
        if searchTextField.isFirstResponder {
            searchTextField.resignFirstResponder()
        }
        guard isSearchExpanded else { return }
        isSearchExpanded = false

        searchButtonContainer.isHidden = false
        searchExpandedLeadingConstraint.isActive = false
        searchCollapsedWidthConstraint.isActive = true

        let updates = {
            self.searchContainer.alpha = 0.0
            self.searchButtonContainer.alpha = 1.0
            self.searchButtonContainer.transform = .identity
            self.layoutIfNeeded()
        }

        if animated {
            UIView.animate(withDuration: 0.20, delay: 0, options: [.curveEaseInOut, .beginFromCurrentState], animations: updates) { _ in
                if !self.isSearchExpanded {
                    self.searchContainer.isHidden = true
                }
            }
        } else {
            updates()
            searchContainer.isHidden = true
        }
    }

    @objc private func handleDownloadTap() {
        UIView.animate(withDuration: 0.1, animations: {
            self.downloadButtonContainer.transform = CGAffineTransform(scaleX: 0.92, y: 0.92)
        }) { _ in
            UIView.animate(withDuration: 0.15) {
                self.downloadButtonContainer.transform = .identity
            }
        }
        onOpenDownloadsTapped?()
    }

    @objc private func handleSearchIconTap() {
        UIView.animate(withDuration: 0.1, animations: {
            self.searchButtonContainer.transform = CGAffineTransform(scaleX: 0.92, y: 0.92)
        }) { _ in
            self.expandSearchBox(animated: true, focusKeyboard: true)
        }
    }

    @objc private func handleTextChanged(_ sender: UITextField) {
        refreshActiveQueryDot()
        onSearchTextChanged?(sender.text ?? "")
    }

    func syncTextSilently(_ text: String) {
        if searchTextField.text != text {
            searchTextField.text = text
        }
        refreshActiveQueryDot()
    }

    func refreshTheme() {
        let style = FeaturedThemeManager.currentInterfaceStyle
        let isDark = FeaturedCSSTheme.isDark
        self.overrideUserInterfaceStyle = style

        for container in [downloadButtonContainer, searchButtonContainer, searchContainer] {
            container.backgroundColor = FeaturedCSSTheme.floatingBg
            container.layer.borderColor = FeaturedCSSTheme.cardBorder.cgColor
            container.layer.shadowColor = (isDark ? UIColor.black : FeaturedCSSTheme.primary).cgColor
            container.layer.shadowOpacity = isDark ? 0.38 : 0.14
        }

        downloadIconButton.tintColor = FeaturedCSSTheme.blue
        searchIconButton.tintColor = FeaturedCSSTheme.blue
        searchIconView.tintColor = FeaturedCSSTheme.blue

        badgeLabel.backgroundColor = FeaturedCSSTheme.blue
        badgeLabel.layer.borderColor = FeaturedCSSTheme.white.cgColor
        activeQueryDot.backgroundColor = FeaturedCSSTheme.blue
        activeQueryDot.layer.borderColor = FeaturedCSSTheme.white.cgColor

        searchTextField.textColor = FeaturedCSSTheme.pureBlack
        searchTextField.keyboardAppearance = isDark ? .dark : .default
        searchTextField.attributedPlaceholder = NSAttributedString(
            string: "Tìm tên App, Game, tác giả, Bundle ID...",
            attributes: [.foregroundColor: FeaturedCSSTheme.darkGray.withAlphaComponent(isDark ? 0.72 : 0.6)]
        )
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if previousTraitCollection?.userInterfaceStyle != traitCollection.userInterfaceStyle {
            refreshTheme()
        }
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }
}

private final class FeaturedHubAppCollectionViewCell: UICollectionViewCell {
    static let reuseIdentifier = "FeaturedHubAppCollectionViewCell"

    private static var placeholderIconImage: UIImage? {
        UIImage(systemName: "app.badge.fill")?.withTintColor(
            FeaturedCSSTheme.blue.withAlphaComponent(FeaturedCSSTheme.isDark ? 0.50 : 0.35),
            renderingMode: .alwaysOriginal
        )
    }

    private static let summaryAttributes: [NSAttributedString.Key: Any] = {
        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.lineSpacing = 1.5
        paragraphStyle.lineBreakMode = .byTruncatingTail
        return [
            .font: UIFont.systemFont(ofSize: 12, weight: .regular),
            .foregroundColor: FeaturedCSSTheme.darkGray,
            .paragraphStyle: paragraphStyle
        ]
    }()

    private let cardView = UIView()
    private let iconImageView = UIImageView()
    private let nameLabel = UILabel()
    private let bundleIDLabel = UILabel()
    private let metaLabel = UILabel()
    private let sourceBadgeView = UIView()
    private let sourceBadgeLabel = UILabel()
    private let descLabel = UILabel()
    private let actionButton = UIButton(type: .system)
    private let progressBarBg = UIView()
    private let progressBarFill = UIView()
    private var progressWidthConstraint: NSLayoutConstraint!

    private var currentDownloadKey: String?
    private var imageLoadTask: Task<Void, Never>?
    var onActionTapped: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupViews()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupViews()
    }

    deinit {
        imageLoadTask?.cancel()
    }

    private func setupViews() {
        backgroundColor = .clear
        contentView.backgroundColor = .clear

        cardView.translatesAutoresizingMaskIntoConstraints = false
        cardView.backgroundColor = FeaturedCSSTheme.white
        cardView.layer.cornerRadius = 16
        cardView.layer.borderWidth = 1.0
        cardView.layer.borderColor = FeaturedCSSTheme.cardBorder.cgColor
        cardView.clipsToBounds = true
        contentView.addSubview(cardView)

        iconImageView.translatesAutoresizingMaskIntoConstraints = false
        iconImageView.backgroundColor = FeaturedCSSTheme.light
        iconImageView.contentMode = .scaleAspectFill
        iconImageView.layer.cornerRadius = 13
        iconImageView.layer.borderWidth = 0.8
        iconImageView.layer.borderColor = FeaturedCSSTheme.innerBorder.cgColor
        iconImageView.clipsToBounds = true
        cardView.addSubview(iconImageView)

        nameLabel.translatesAutoresizingMaskIntoConstraints = false
        nameLabel.font = UIFont.systemFont(ofSize: 15, weight: .bold)
        nameLabel.textColor = FeaturedCSSTheme.pureBlack
        nameLabel.numberOfLines = 1
        cardView.addSubview(nameLabel)

        bundleIDLabel.translatesAutoresizingMaskIntoConstraints = false
        bundleIDLabel.font = UIFont.monospacedSystemFont(ofSize: 11, weight: .semibold)
        bundleIDLabel.textColor = FeaturedCSSTheme.blue
        bundleIDLabel.numberOfLines = 1
        bundleIDLabel.lineBreakMode = .byTruncatingMiddle
        cardView.addSubview(bundleIDLabel)

        metaLabel.translatesAutoresizingMaskIntoConstraints = false
        metaLabel.font = UIFont.systemFont(ofSize: 11.5, weight: .semibold)
        metaLabel.textColor = FeaturedCSSTheme.darkGray
        metaLabel.numberOfLines = 1
        cardView.addSubview(metaLabel)

        sourceBadgeView.translatesAutoresizingMaskIntoConstraints = false
        sourceBadgeView.backgroundColor = FeaturedCSSTheme.infoBg
        sourceBadgeView.layer.cornerRadius = 6
        sourceBadgeView.layer.borderWidth = 0.7
        sourceBadgeView.layer.borderColor = FeaturedCSSTheme.blue.withAlphaComponent(0.22).cgColor
        cardView.addSubview(sourceBadgeView)

        sourceBadgeLabel.translatesAutoresizingMaskIntoConstraints = false
        sourceBadgeLabel.font = UIFont.systemFont(ofSize: 10.5, weight: .bold)
        sourceBadgeLabel.textColor = FeaturedCSSTheme.blue
        sourceBadgeLabel.numberOfLines = 1
        sourceBadgeView.addSubview(sourceBadgeLabel)

        descLabel.translatesAutoresizingMaskIntoConstraints = false
        descLabel.font = UIFont.systemFont(ofSize: 12, weight: .regular)
        descLabel.textColor = FeaturedCSSTheme.darkGray
        descLabel.numberOfLines = 2
        descLabel.lineBreakMode = .byTruncatingTail
        descLabel.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        cardView.addSubview(descLabel)

        actionButton.translatesAutoresizingMaskIntoConstraints = false
        actionButton.titleLabel?.font = UIFont.systemFont(ofSize: 12, weight: .heavy)
        actionButton.layer.cornerRadius = 15
        actionButton.contentEdgeInsets = UIEdgeInsets(top: 6, left: 12, bottom: 6, right: 12)
        actionButton.addTarget(self, action: #selector(handleActionButtonTapped), for: .touchUpInside)
        cardView.addSubview(actionButton)

        progressBarBg.translatesAutoresizingMaskIntoConstraints = false
        progressBarBg.backgroundColor = FeaturedCSSTheme.blue.withAlphaComponent(0.12)
        progressBarBg.layer.cornerRadius = 2.0
        progressBarBg.clipsToBounds = true
        progressBarBg.isHidden = true
        cardView.addSubview(progressBarBg)

        progressBarFill.translatesAutoresizingMaskIntoConstraints = false
        progressBarFill.backgroundColor = FeaturedCSSTheme.blue
        progressBarFill.layer.cornerRadius = 2.0
        progressBarBg.addSubview(progressBarFill)

        progressWidthConstraint = progressBarFill.widthAnchor.constraint(equalToConstant: 0)

        NSLayoutConstraint.activate([
            cardView.topAnchor.constraint(equalTo: contentView.topAnchor),
            cardView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            cardView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            cardView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),

            iconImageView.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 12),
            iconImageView.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 10),
            iconImageView.widthAnchor.constraint(equalToConstant: 52),
            iconImageView.heightAnchor.constraint(equalToConstant: 52),

            actionButton.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -12),
            actionButton.centerYAnchor.constraint(equalTo: iconImageView.centerYAnchor),
            actionButton.heightAnchor.constraint(equalToConstant: 30),
            actionButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 92),

            nameLabel.topAnchor.constraint(equalTo: iconImageView.topAnchor, constant: -1),
            nameLabel.leadingAnchor.constraint(equalTo: iconImageView.trailingAnchor, constant: 10),
            nameLabel.trailingAnchor.constraint(lessThanOrEqualTo: actionButton.leadingAnchor, constant: -8),

            bundleIDLabel.topAnchor.constraint(equalTo: nameLabel.bottomAnchor, constant: 1),
            bundleIDLabel.leadingAnchor.constraint(equalTo: nameLabel.leadingAnchor),
            bundleIDLabel.trailingAnchor.constraint(lessThanOrEqualTo: actionButton.leadingAnchor, constant: -8),

            metaLabel.topAnchor.constraint(equalTo: bundleIDLabel.bottomAnchor, constant: 1),
            metaLabel.leadingAnchor.constraint(equalTo: nameLabel.leadingAnchor),
            metaLabel.trailingAnchor.constraint(lessThanOrEqualTo: actionButton.leadingAnchor, constant: -8),

            sourceBadgeView.topAnchor.constraint(equalTo: iconImageView.bottomAnchor, constant: 6),
            sourceBadgeView.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 12),
            sourceBadgeView.trailingAnchor.constraint(lessThanOrEqualTo: cardView.trailingAnchor, constant: -12),
            sourceBadgeView.heightAnchor.constraint(equalToConstant: 18),

            sourceBadgeLabel.leadingAnchor.constraint(equalTo: sourceBadgeView.leadingAnchor, constant: 6),
            sourceBadgeLabel.trailingAnchor.constraint(equalTo: sourceBadgeView.trailingAnchor, constant: -6),
            sourceBadgeLabel.centerYAnchor.constraint(equalTo: sourceBadgeView.centerYAnchor),

            descLabel.topAnchor.constraint(equalTo: sourceBadgeView.bottomAnchor, constant: 5),
            descLabel.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 12),
            descLabel.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -12),
            descLabel.bottomAnchor.constraint(lessThanOrEqualTo: cardView.bottomAnchor, constant: -10),

            progressBarBg.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 12),
            progressBarBg.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -12),
            progressBarBg.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -4),
            progressBarBg.heightAnchor.constraint(equalToConstant: 3.5),

            progressBarFill.leadingAnchor.constraint(equalTo: progressBarBg.leadingAnchor),
            progressBarFill.topAnchor.constraint(equalTo: progressBarBg.topAnchor),
            progressBarFill.bottomAnchor.constraint(equalTo: progressBarBg.bottomAnchor),
            progressWidthConstraint
        ])
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        imageLoadTask?.cancel()
        imageLoadTask = nil
        iconImageView.image = Self.placeholderIconImage
        currentDownloadKey = nil
    }

    @objc private func handleActionButtonTapped() {
        UIView.animate(withDuration: 0.1, animations: {
            self.actionButton.transform = CGAffineTransform(scaleX: 0.94, y: 0.94)
        }) { _ in
            UIView.animate(withDuration: 0.15) {
                self.actionButton.transform = .identity
            }
        }
        onActionTapped?()
    }

    private func refreshCardDynamicLayers() {
        let style = FeaturedThemeManager.currentInterfaceStyle
        let isDark = FeaturedCSSTheme.isDark
        self.overrideUserInterfaceStyle = style
        self.contentView.overrideUserInterfaceStyle = style

        cardView.backgroundColor = FeaturedCSSTheme.white
        cardView.layer.borderColor = FeaturedCSSTheme.cardBorder.cgColor

        iconImageView.backgroundColor = FeaturedCSSTheme.light
        iconImageView.layer.borderColor = FeaturedCSSTheme.innerBorder.cgColor

        sourceBadgeView.backgroundColor = FeaturedCSSTheme.infoBg
        sourceBadgeView.layer.borderColor = FeaturedCSSTheme.blue.withAlphaComponent(isDark ? 0.36 : 0.22).cgColor
        sourceBadgeLabel.textColor = FeaturedCSSTheme.blue

        nameLabel.textColor = FeaturedCSSTheme.pureBlack
        bundleIDLabel.textColor = FeaturedCSSTheme.blue
        metaLabel.textColor = FeaturedCSSTheme.darkGray

        progressBarBg.backgroundColor = FeaturedCSSTheme.blue.withAlphaComponent(isDark ? 0.20 : 0.12)
        progressBarFill.backgroundColor = FeaturedCSSTheme.blue
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if previousTraitCollection?.userInterfaceStyle != traitCollection.userInterfaceStyle {
            refreshCardDynamicLayers()
        }
    }

    func configure(with app: FeaturedAppItem, isDownloaded: Bool, activeProgress: Double?) {
        refreshCardDynamicLayers()
        imageLoadTask?.cancel()
        let targetKey = app.downloadURL.absoluteString
        currentDownloadKey = targetKey
        nameLabel.text = app.name
        bundleIDLabel.text = app.bundleIdentifier
        metaLabel.text = "v\(app.version) • \(app.formattedSize) • \(app.developerName)"
        sourceBadgeLabel.text = "📦 \(app.sourceName)"

        descLabel.attributedText = NSAttributedString(
            string: app.cleanSummary,
            attributes: Self.summaryAttributes
        )

        iconImageView.image = Self.placeholderIconImage
        if let iconURL = app.iconURL {
            let request = ImageRequest(
                url: iconURL,
                processors: [.resize(size: CGSize(width: 52, height: 52), contentMode: .aspectFill)]
            )
            if let cachedContainer = ImagePipeline.shared.cache[request] {
                iconImageView.image = cachedContainer.image
            } else {
                imageLoadTask = Task { @MainActor [weak self] in
                    guard let self, !Task.isCancelled else { return }
                    if let image = try? await ImagePipeline.shared.image(for: request) {
                        if !Task.isCancelled && self.currentDownloadKey == targetKey {
                            self.iconImageView.image = image
                        }
                    }
                }
            }
        }

        updateDownloadState(isDownloaded: isDownloaded, activeProgress: activeProgress)
    }

    func updateDownloadState(isDownloaded: Bool, activeProgress: Double?) {
        let isDark = FeaturedCSSTheme.isDark
        if let progress = activeProgress {
            let percent = Int((progress * 100).rounded())
            actionButton.setTitle("⏳ \(percent)%", for: .normal)
            actionButton.setTitleColor(FeaturedCSSTheme.blue, for: .normal)
            actionButton.backgroundColor = FeaturedCSSTheme.blue.withAlphaComponent(isDark ? 0.20 : 0.14)
            actionButton.layer.borderWidth = 1.2
            actionButton.layer.borderColor = FeaturedCSSTheme.blue.withAlphaComponent(0.45).cgColor

            progressBarBg.isHidden = false
            let maxWidth = max(bounds.width - 24, 100)
            progressWidthConstraint.constant = maxWidth * CGFloat(min(max(progress, 0.03), 1.0))
        } else if isDownloaded {
            actionButton.setTitle("✍️ KÝ APP", for: .normal)
            actionButton.setTitleColor(FeaturedCSSTheme.pureWhite, for: .normal)
            actionButton.backgroundColor = FeaturedCSSTheme.green
            actionButton.layer.borderWidth = isDark ? 0.8 : 0
            actionButton.layer.borderColor = UIColor.white.withAlphaComponent(0.18).cgColor
            progressBarBg.isHidden = true
        } else {
            actionButton.setTitle("⬇️ TẢI VỀ", for: .normal)
            actionButton.setTitleColor(FeaturedCSSTheme.pureWhite, for: .normal)
            actionButton.backgroundColor = FeaturedCSSTheme.blue
            actionButton.layer.borderWidth = isDark ? 0.8 : 0
            actionButton.layer.borderColor = UIColor.white.withAlphaComponent(0.18).cgColor
            progressBarBg.isHidden = true
        }
    }
}

@MainActor
private final class FeaturedSmartHubDataSource: NSObject, UICollectionViewDataSource {
    var items: [FeaturedAppItem] = []
    var onActionTapped: ((FeaturedAppItem) -> Void)?

    func numberOfSections(in collectionView: UICollectionView) -> Int {
        return 1
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return items.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(
            withReuseIdentifier: FeaturedHubAppCollectionViewCell.reuseIdentifier,
            for: indexPath
        ) as! FeaturedHubAppCollectionViewCell

        let app = items[indexPath.item]
        let isDownloaded = FeaturedIPADownloadCenter.shared.isDownloadedFast(for: app)
        let progress = FeaturedIPADownloadCenter.shared.activeProgress(for: app)

        cell.configure(with: app, isDownloaded: isDownloaded, activeProgress: progress)
        cell.onActionTapped = { [weak self] in
            self?.onActionTapped?(app)
        }
        return cell
    }
}

@MainActor
private final class FeaturedAppFullInfoPopupViewController: UIViewController {
    private let app: FeaturedAppItem
    private let onPrimaryAction: () -> Void

    private let dimView = UIView()
    private let containerCard = UIView()
    private let iconImageView = UIImageView()
    private let nameLabel = UILabel()
    private let versionBadgeLabel = UILabel()
    private let infoBoxView = UIView()
    private let infoLabel = UILabel()
    private let descriptionTextView = UITextView()
    private let buttonStack = UIStackView()
    private let closeButton = UIButton(type: .system)
    private let actionButton = UIButton(type: .system)
    private var iconLoadTask: Task<Void, Never>?

    init(app: FeaturedAppItem, onPrimaryAction: @escaping () -> Void) {
        self.app = app
        self.onPrimaryAction = onPrimaryAction
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .overFullScreen
        modalTransitionStyle = .crossDissolve
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
        iconLoadTask?.cancel()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        overrideUserInterfaceStyle = FeaturedThemeManager.currentInterfaceStyle
        setupViews()
        populateAppData()
        applyPopupTheme()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handlePopupThemeChanged),
            name: FeaturedThemeManager.didChangeNotification,
            object: nil
        )
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if previousTraitCollection?.userInterfaceStyle != traitCollection.userInterfaceStyle {
            applyPopupTheme()
        }
    }

    @objc private func handlePopupThemeChanged() {
        applyPopupTheme()
    }

    private func applyPopupTheme() {
        let isDark = FeaturedCSSTheme.isDark
        overrideUserInterfaceStyle = FeaturedThemeManager.currentInterfaceStyle
        dimView.backgroundColor = UIColor.black.withAlphaComponent(isDark ? 0.65 : 0.45)
        containerCard.backgroundColor = FeaturedCSSTheme.white
        containerCard.layer.borderColor = FeaturedCSSTheme.cardBorder.cgColor
        containerCard.layer.shadowOpacity = isDark ? 0.50 : 0.22
        iconImageView.backgroundColor = FeaturedCSSTheme.light
        iconImageView.layer.borderColor = FeaturedCSSTheme.innerBorder.cgColor
        infoBoxView.backgroundColor = FeaturedCSSTheme.light
        infoBoxView.layer.borderColor = FeaturedCSSTheme.innerBorder.cgColor
        descriptionTextView.backgroundColor = FeaturedCSSTheme.infoBg.withAlphaComponent(isDark ? 0.72 : 0.55)
        descriptionTextView.layer.borderColor = FeaturedCSSTheme.innerBorder.cgColor
        descriptionTextView.textColor = FeaturedCSSTheme.darkGray
        closeButton.backgroundColor = FeaturedCSSTheme.light
        closeButton.setTitleColor(FeaturedCSSTheme.darkGray, for: .normal)
        closeButton.layer.borderColor = FeaturedCSSTheme.border.cgColor
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        iconLoadTask?.cancel()
        iconLoadTask = nil
    }

    private func setupViews() {
        view.backgroundColor = .clear

        dimView.translatesAutoresizingMaskIntoConstraints = false
        dimView.backgroundColor = UIColor.black.withAlphaComponent(0.45)
        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(closeTapped))
        dimView.addGestureRecognizer(tapGesture)
        view.addSubview(dimView)

        containerCard.translatesAutoresizingMaskIntoConstraints = false
        containerCard.backgroundColor = FeaturedCSSTheme.white
        containerCard.layer.cornerRadius = 20
        containerCard.layer.borderWidth = 1.0
        containerCard.layer.borderColor = FeaturedCSSTheme.cardBorder.cgColor
        containerCard.layer.shadowColor = UIColor.black.cgColor
        containerCard.layer.shadowOffset = CGSize(width: 0, height: 10)
        containerCard.layer.shadowRadius = 24
        containerCard.layer.shadowOpacity = 0.22
        view.addSubview(containerCard)

        iconImageView.translatesAutoresizingMaskIntoConstraints = false
        iconImageView.backgroundColor = FeaturedCSSTheme.light
        iconImageView.contentMode = .scaleAspectFill
        iconImageView.layer.cornerRadius = 15
        iconImageView.layer.borderWidth = 1.0
        iconImageView.layer.borderColor = FeaturedCSSTheme.innerBorder.cgColor
        iconImageView.clipsToBounds = true
        containerCard.addSubview(iconImageView)

        nameLabel.translatesAutoresizingMaskIntoConstraints = false
        nameLabel.font = UIFont.systemFont(ofSize: 17, weight: .heavy)
        nameLabel.textColor = FeaturedCSSTheme.pureBlack
        nameLabel.numberOfLines = 2
        containerCard.addSubview(nameLabel)

        versionBadgeLabel.translatesAutoresizingMaskIntoConstraints = false
        versionBadgeLabel.font = UIFont.systemFont(ofSize: 12.5, weight: .bold)
        versionBadgeLabel.textColor = FeaturedCSSTheme.blue
        containerCard.addSubview(versionBadgeLabel)

        infoBoxView.translatesAutoresizingMaskIntoConstraints = false
        infoBoxView.backgroundColor = FeaturedCSSTheme.light
        infoBoxView.layer.cornerRadius = 12
        infoBoxView.layer.borderWidth = 1.0
        infoBoxView.layer.borderColor = FeaturedCSSTheme.innerBorder.cgColor
        containerCard.addSubview(infoBoxView)

        infoLabel.translatesAutoresizingMaskIntoConstraints = false
        infoLabel.numberOfLines = 0
        infoBoxView.addSubview(infoLabel)

        descriptionTextView.translatesAutoresizingMaskIntoConstraints = false
        descriptionTextView.isEditable = false
        descriptionTextView.isSelectable = true
        descriptionTextView.backgroundColor = FeaturedCSSTheme.infoBg.withAlphaComponent(0.55)
        descriptionTextView.layer.cornerRadius = 12
        descriptionTextView.layer.borderWidth = 0.8
        descriptionTextView.layer.borderColor = FeaturedCSSTheme.innerBorder.cgColor
        descriptionTextView.textContainerInset = UIEdgeInsets(top: 10, left: 10, bottom: 10, right: 10)
        descriptionTextView.font = UIFont.systemFont(ofSize: 13.5, weight: .regular)
        descriptionTextView.textColor = FeaturedCSSTheme.darkGray
        containerCard.addSubview(descriptionTextView)

        buttonStack.translatesAutoresizingMaskIntoConstraints = false
        buttonStack.axis = .horizontal
        buttonStack.spacing = 10
        buttonStack.distribution = .fillEqually
        containerCard.addSubview(buttonStack)

        closeButton.setTitle("Đóng", for: .normal)
        closeButton.setTitleColor(FeaturedCSSTheme.darkGray, for: .normal)
        closeButton.titleLabel?.font = UIFont.systemFont(ofSize: 14, weight: .bold)
        closeButton.backgroundColor = FeaturedCSSTheme.light
        closeButton.layer.cornerRadius = 12
        closeButton.layer.borderWidth = 1.0
        closeButton.layer.borderColor = FeaturedCSSTheme.border.cgColor
        closeButton.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        buttonStack.addArrangedSubview(closeButton)

        actionButton.titleLabel?.font = UIFont.systemFont(ofSize: 14, weight: .heavy)
        actionButton.setTitleColor(.white, for: .normal)
        actionButton.layer.cornerRadius = 12
        actionButton.addTarget(self, action: #selector(primaryActionTapped), for: .touchUpInside)
        buttonStack.addArrangedSubview(actionButton)

        NSLayoutConstraint.activate([
            dimView.topAnchor.constraint(equalTo: view.topAnchor),
            dimView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            dimView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            dimView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            containerCard.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            containerCard.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            containerCard.widthAnchor.constraint(equalTo: view.widthAnchor, multiplier: 0.90),
            containerCard.heightAnchor.constraint(lessThanOrEqualTo: view.heightAnchor, multiplier: 0.82),

            iconImageView.topAnchor.constraint(equalTo: containerCard.topAnchor, constant: 16),
            iconImageView.leadingAnchor.constraint(equalTo: containerCard.leadingAnchor, constant: 16),
            iconImageView.widthAnchor.constraint(equalToConstant: 62),
            iconImageView.heightAnchor.constraint(equalToConstant: 62),

            nameLabel.topAnchor.constraint(equalTo: iconImageView.topAnchor, constant: 2),
            nameLabel.leadingAnchor.constraint(equalTo: iconImageView.trailingAnchor, constant: 12),
            nameLabel.trailingAnchor.constraint(equalTo: containerCard.trailingAnchor, constant: -16),

            versionBadgeLabel.topAnchor.constraint(equalTo: nameLabel.bottomAnchor, constant: 4),
            versionBadgeLabel.leadingAnchor.constraint(equalTo: nameLabel.leadingAnchor),
            versionBadgeLabel.trailingAnchor.constraint(equalTo: nameLabel.trailingAnchor),

            infoBoxView.topAnchor.constraint(equalTo: iconImageView.bottomAnchor, constant: 14),
            infoBoxView.leadingAnchor.constraint(equalTo: containerCard.leadingAnchor, constant: 16),
            infoBoxView.trailingAnchor.constraint(equalTo: containerCard.trailingAnchor, constant: -16),

            infoLabel.topAnchor.constraint(equalTo: infoBoxView.topAnchor, constant: 10),
            infoLabel.leadingAnchor.constraint(equalTo: infoBoxView.leadingAnchor, constant: 12),
            infoLabel.trailingAnchor.constraint(equalTo: infoBoxView.trailingAnchor, constant: -12),
            infoLabel.bottomAnchor.constraint(equalTo: infoBoxView.bottomAnchor, constant: -10),

            descriptionTextView.topAnchor.constraint(equalTo: infoBoxView.bottomAnchor, constant: 12),
            descriptionTextView.leadingAnchor.constraint(equalTo: containerCard.leadingAnchor, constant: 16),
            descriptionTextView.trailingAnchor.constraint(equalTo: containerCard.trailingAnchor, constant: -16),
            descriptionTextView.heightAnchor.constraint(equalToConstant: 165),

            buttonStack.topAnchor.constraint(equalTo: descriptionTextView.bottomAnchor, constant: 14),
            buttonStack.leadingAnchor.constraint(equalTo: containerCard.leadingAnchor, constant: 16),
            buttonStack.trailingAnchor.constraint(equalTo: containerCard.trailingAnchor, constant: -16),
            buttonStack.bottomAnchor.constraint(equalTo: containerCard.bottomAnchor, constant: -16),
            buttonStack.heightAnchor.constraint(equalToConstant: 42)
        ])
    }

    private func populateAppData() {
        nameLabel.text = app.name
        versionBadgeLabel.text = "Phiên bản v\(app.version) • \(app.formattedSize)"

        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 4

        let infoText = """
        👤 Tác giả: \(app.developerName)
        🆔 Bundle ID: \(app.bundleIdentifier)
        💾 Dung lượng: \(app.formattedSize)
        📦 Nguồn: \(app.sourceName)
        """
        infoLabel.attributedText = NSAttributedString(
            string: infoText,
            attributes: [
                .font: UIFont.systemFont(ofSize: 13, weight: .semibold),
                .foregroundColor: FeaturedCSSTheme.primary,
                .paragraphStyle: paragraph
            ]
        )

        let cleanDescription = app.localizedDescription
            .replacingOccurrences(of: "\r\n", with: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        descriptionTextView.text = cleanDescription.isEmpty
            ? "Ứng dụng được cung cấp bởi nguồn \(app.sourceName)."
            : cleanDescription

        iconImageView.image = UIImage(systemName: "app.badge.fill")?.withTintColor(FeaturedCSSTheme.blue.withAlphaComponent(0.35), renderingMode: .alwaysOriginal)
        if let iconURL = app.iconURL {
            iconLoadTask = Task { @MainActor [weak self] in
                guard let self, !Task.isCancelled else { return }
                if let image = try? await ImagePipeline.shared.image(for: iconURL) {
                    if !Task.isCancelled {
                        self.iconImageView.image = image
                    }
                }
            }
        }

        let isDownloaded = FeaturedIPADownloadCenter.shared.isDownloadedFast(for: app)
        if isDownloaded {
            actionButton.setTitle("✍️ KÝ APP NGAY", for: .normal)
            actionButton.backgroundColor = FeaturedCSSTheme.green
        } else {
            actionButton.setTitle("⬇️ TẢI VỀ IPA", for: .normal)
            actionButton.backgroundColor = FeaturedCSSTheme.blue
        }
    }

    @objc private func closeTapped() {
        dismiss(animated: true)
    }

    @objc private func primaryActionTapped() {
        dismiss(animated: true) { [weak self] in
            self?.onPrimaryAction()
        }
    }
}

@MainActor
private final class FeaturedDownloadedIPAsManagerViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    var onSelectSignIPA: ((FeaturedDownloadedIPAEntry) -> Void)?

    private let backgroundView = FeaturedGradientBackgroundView(frame: .zero)
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let emptyLabel = UILabel()
    private let heroGradientLayer = CAGradientLayer()
    private weak var heroCardRef: UIView?
    private weak var closeBtnRef: UIButton?
    private weak var clearAllBtnRef: UIButton?
    private var entries: [FeaturedDownloadedIPAEntry] = []

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        overrideUserInterfaceStyle = FeaturedThemeManager.currentInterfaceStyle
        navigationController?.overrideUserInterfaceStyle = FeaturedThemeManager.currentInterfaceStyle
        navigationController?.setNavigationBarHidden(true, animated: false)

        backgroundView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(backgroundView)

        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.backgroundColor = .clear
        tableView.dataSource = self
        tableView.delegate = self
        tableView.rowHeight = 68
        if #available(iOS 15.0, *) {
            tableView.sectionHeaderTopPadding = 6
        }
        tableView.contentInset = UIEdgeInsets(top: 6, left: 0, bottom: 24, right: 0)
        view.addSubview(tableView)

        setupScrollableHeroHeader()

        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        emptyLabel.text = "Chưa có file IPA nào được tải về.\nHãy bấm “⬇️ TẢI VỀ” ở ngoài để lưu IPA vào đây!"
        emptyLabel.font = UIFont.systemFont(ofSize: 14, weight: .medium)
        emptyLabel.textColor = FeaturedCSSTheme.darkGray
        emptyLabel.textAlignment = .center
        emptyLabel.numberOfLines = 0
        view.addSubview(emptyLabel)

        NSLayoutConstraint.activate([
            backgroundView.topAnchor.constraint(equalTo: view.topAnchor),
            backgroundView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            backgroundView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            backgroundView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            tableView.topAnchor.constraint(equalTo: view.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            emptyLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: 20),
            emptyLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 28),
            emptyLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -28)
        ])

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(reloadDataEntries),
            name: FeaturedIPADownloadCenter.stateDidChangeNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(refreshModalTheme),
            name: FeaturedThemeManager.didChangeNotification,
            object: nil
        )
        refreshModalTheme()
        reloadDataEntries()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if previousTraitCollection?.userInterfaceStyle != traitCollection.userInterfaceStyle {
            refreshModalTheme()
        }
    }

    @objc private func refreshModalTheme() {
        let style = FeaturedThemeManager.currentInterfaceStyle
        let isDark = FeaturedCSSTheme.isDark
        overrideUserInterfaceStyle = style
        navigationController?.overrideUserInterfaceStyle = style
        backgroundView.refreshColors()
        heroGradientLayer.colors = FeaturedCSSTheme.heroGradientColors
        heroGradientLayer.borderWidth = 1.1
        heroGradientLayer.borderColor = UIColor.white.withAlphaComponent(isDark ? 0.24 : 0.34).cgColor
        heroCardRef?.layer.shadowColor = (isDark ? UIColor.black : FeaturedCSSTheme.blue).cgColor
        heroCardRef?.layer.shadowOpacity = isDark ? 0.42 : 0.20
        closeBtnRef?.backgroundColor = FeaturedCSSTheme.heroPillBg
        closeBtnRef?.setTitleColor(FeaturedCSSTheme.heroPillText, for: .normal)
        closeBtnRef?.layer.borderWidth = isDark ? 1.0 : 0.0
        closeBtnRef?.layer.borderColor = UIColor.white.withAlphaComponent(0.24).cgColor
        emptyLabel.textColor = FeaturedCSSTheme.darkGray
        tableView.reloadData()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if let card = heroCardRef {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            heroGradientLayer.frame = card.bounds
            CATransaction.commit()
        }
    }

    private func setupScrollableHeroHeader() {
        let headerContainer = UIView(frame: CGRect(x: 0, y: 0, width: view.bounds.width, height: 70))
        headerContainer.backgroundColor = .clear

        let heroCard = UIView()
        heroCard.translatesAutoresizingMaskIntoConstraints = false
        heroCard.layer.cornerRadius = 16
        heroCard.layer.shadowColor = FeaturedCSSTheme.blue.cgColor
        heroCard.layer.shadowOffset = CGSize(width: 0, height: 5)
        heroCard.layer.shadowRadius = 12
        heroCard.layer.shadowOpacity = 0.20

        heroGradientLayer.colors = FeaturedCSSTheme.heroGradientColors
        heroGradientLayer.startPoint = CGPoint(x: 0, y: 0)
        heroGradientLayer.endPoint = CGPoint(x: 1, y: 1)
        heroGradientLayer.cornerRadius = 16
        heroCard.layer.insertSublayer(heroGradientLayer, at: 0)
        headerContainer.addSubview(heroCard)
        self.heroCardRef = heroCard

        let closeBtn = UIButton(type: .system)
        closeBtn.translatesAutoresizingMaskIntoConstraints = false
        closeBtn.setTitle("Đóng", for: .normal)
        closeBtn.setTitleColor(FeaturedCSSTheme.heroPillText, for: .normal)
        closeBtn.titleLabel?.font = UIFont.systemFont(ofSize: 13, weight: .bold)
        closeBtn.backgroundColor = FeaturedCSSTheme.heroPillBg
        closeBtn.layer.cornerRadius = 14
        closeBtn.contentEdgeInsets = UIEdgeInsets(top: 5, left: 12, bottom: 5, right: 12)
        closeBtn.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        heroCard.addSubview(closeBtn)
        self.closeBtnRef = closeBtn

        let titleStack = UIStackView()
        titleStack.translatesAutoresizingMaskIntoConstraints = false
        titleStack.axis = .horizontal
        titleStack.alignment = .center
        titleStack.spacing = 7
        heroCard.addSubview(titleStack)

        let iconBadge = FeaturedPinkGradientIconBadgeView(
            symbolName: "tray.and.arrow.down.fill",
            badgeSize: 28,
            symbolSize: 12.5
        )
        titleStack.addArrangedSubview(iconBadge)

        let titleLabel = UILabel()
        titleLabel.text = "File IPA Đã Tải"
        titleLabel.font = UIFont.systemFont(ofSize: 16.5, weight: .heavy)
        titleLabel.textColor = .white
        titleLabel.textAlignment = .center
        titleStack.addArrangedSubview(titleLabel)

        let clearBtn = UIButton(type: .system)
        clearBtn.translatesAutoresizingMaskIntoConstraints = false
        clearBtn.setTitle("Xóa hết", for: .normal)
        clearBtn.setTitleColor(.white, for: .normal)
        clearBtn.titleLabel?.font = UIFont.systemFont(ofSize: 12.5, weight: .bold)
        clearBtn.backgroundColor = FeaturedCSSTheme.red.withAlphaComponent(0.85)
        clearBtn.layer.cornerRadius = 14
        clearBtn.contentEdgeInsets = UIEdgeInsets(top: 5, left: 10, bottom: 5, right: 10)
        clearBtn.addTarget(self, action: #selector(clearAllTapped), for: .touchUpInside)
        heroCard.addSubview(clearBtn)
        self.clearAllBtnRef = clearBtn

        NSLayoutConstraint.activate([
            heroCard.topAnchor.constraint(equalTo: headerContainer.topAnchor, constant: 8),
            heroCard.leadingAnchor.constraint(equalTo: headerContainer.leadingAnchor, constant: 16),
            heroCard.trailingAnchor.constraint(equalTo: headerContainer.trailingAnchor, constant: -16),
            heroCard.bottomAnchor.constraint(equalTo: headerContainer.bottomAnchor, constant: -6),

            closeBtn.leadingAnchor.constraint(equalTo: heroCard.leadingAnchor, constant: 12),
            closeBtn.centerYAnchor.constraint(equalTo: heroCard.centerYAnchor),
            closeBtn.heightAnchor.constraint(equalToConstant: 28),

            clearBtn.trailingAnchor.constraint(equalTo: heroCard.trailingAnchor, constant: -12),
            clearBtn.centerYAnchor.constraint(equalTo: heroCard.centerYAnchor),
            clearBtn.heightAnchor.constraint(equalToConstant: 28),

            titleStack.centerXAnchor.constraint(equalTo: heroCard.centerXAnchor),
            titleStack.centerYAnchor.constraint(equalTo: heroCard.centerYAnchor),
            titleStack.leadingAnchor.constraint(greaterThanOrEqualTo: closeBtn.trailingAnchor, constant: 8),
            titleStack.trailingAnchor.constraint(lessThanOrEqualTo: clearBtn.leadingAnchor, constant: -8)
        ])

        tableView.tableHeaderView = headerContainer
    }

    @objc private func reloadDataEntries() {
        FeaturedIPADownloadCenter.shared.reloadDownloadedFiles()
        entries = FeaturedIPADownloadCenter.shared.downloadedEntries
        emptyLabel.isHidden = !entries.isEmpty
        clearAllBtnRef?.isEnabled = !entries.isEmpty
        clearAllBtnRef?.alpha = entries.isEmpty ? 0.4 : 1.0
        tableView.reloadData()
    }

    @objc private func closeTapped() {
        dismiss(animated: true)
    }

    @objc private func clearAllTapped() {
        let alert = UIAlertController(
            title: "Xóa tất cả file IPA?",
            message: "Toàn bộ các file .ipa đã tải trong bộ nhớ sẽ bị xóa để giải phóng dung lượng.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        alert.addAction(UIAlertAction(title: "Xóa tất cả", style: .destructive) { _ in
            FeaturedIPADownloadCenter.shared.deleteAllDownloadedFiles()
        })
        present(alert, animated: true)
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        entries.count
    }

    func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        guard !entries.isEmpty else { return nil }
        let totalBytes = entries.reduce(Int64(0)) { $0 + $1.fileSize }
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useGB]
        formatter.countStyle = .file

        let container = UIView()
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.text = "ĐÃ LƯU \(entries.count) FILE IPA • TỔNG DUNG LƯỢNG: \(formatter.string(fromByteCount: totalBytes).uppercased())"
        label.font = UIFont.systemFont(ofSize: 12, weight: .heavy)
        label.textColor = FeaturedCSSTheme.primary
        container.addSubview(label)

        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 6),
            label.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -6),
            label.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -4),
            label.topAnchor.constraint(equalTo: container.topAnchor, constant: 4)
        ])
        return container
    }

    func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        entries.isEmpty ? 0.01 : 28
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cellId = "FeaturedDownloadedIPACell"
        let cell = tableView.dequeueReusableCell(withIdentifier: cellId) ?? UITableViewCell(style: .subtitle, reuseIdentifier: cellId)
        let entry = entries[indexPath.row]

        cell.backgroundColor = FeaturedCSSTheme.white
        cell.textLabel?.text = "\(entry.appName) (v\(entry.version))"
        cell.textLabel?.font = UIFont.systemFont(ofSize: 15, weight: .bold)
        cell.textLabel?.textColor = FeaturedCSSTheme.pureBlack

        cell.detailTextLabel?.text = "\(entry.formattedSize) • \(entry.bundleIdentifier)"
        cell.detailTextLabel?.font = UIFont.monospacedSystemFont(ofSize: 11.5, weight: .semibold)
        cell.detailTextLabel?.textColor = FeaturedCSSTheme.blue
        cell.imageView?.image = UIImage(systemName: "doc.zipper")?.withTintColor(FeaturedCSSTheme.blue, renderingMode: .alwaysOriginal)

        let signBtn = UIButton(type: .system)
        signBtn.setTitle("✍️ KÝ APP", for: .normal)
        signBtn.titleLabel?.font = UIFont.systemFont(ofSize: 12, weight: .heavy)
        signBtn.setTitleColor(.white, for: .normal)
        signBtn.backgroundColor = FeaturedCSSTheme.green
        signBtn.layer.cornerRadius = 14
        signBtn.frame = CGRect(x: 0, y: 0, width: 90, height: 30)
        signBtn.tag = indexPath.row
        signBtn.addTarget(self, action: #selector(signButtonTapped(_:)), for: .touchUpInside)
        cell.accessoryView = signBtn

        return cell
    }

    @objc private func signButtonTapped(_ sender: UIButton) {
        let row = sender.tag
        guard row >= 0 && row < entries.count else { return }
        let entry = entries[row]
        dismiss(animated: true) { [weak self] in
            self?.onSelectSignIPA?(entry)
        }
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let entry = entries[indexPath.row]
        presentCompactFileActionsModal(for: entry)
    }

    private func presentCompactFileActionsModal(for entry: FeaturedDownloadedIPAEntry) {
        let fileURL = FeaturedIPADownloadCenter.shared.localFileURL(for: entry)

        let modalVC = UIViewController()
        modalVC.overrideUserInterfaceStyle = FeaturedThemeManager.currentInterfaceStyle
        modalVC.modalPresentationStyle = .overFullScreen
        modalVC.modalTransitionStyle = .crossDissolve

        let dim = UIView()
        dim.translatesAutoresizingMaskIntoConstraints = false
        dim.backgroundColor = UIColor.black.withAlphaComponent(FeaturedCSSTheme.isDark ? 0.65 : 0.40)
        modalVC.view.addSubview(dim)

        let card = UIView()
        card.translatesAutoresizingMaskIntoConstraints = false
        card.backgroundColor = FeaturedCSSTheme.white
        card.layer.cornerRadius = 18
        card.layer.borderWidth = 1.0
        card.layer.borderColor = FeaturedCSSTheme.cardBorder.cgColor
        modalVC.view.addSubview(card)

        let titleLbl = UILabel()
        titleLbl.translatesAutoresizingMaskIntoConstraints = false
        titleLbl.text = "\(entry.appName) (v\(entry.version))"
        titleLbl.font = UIFont.systemFont(ofSize: 15, weight: .bold)
        titleLbl.textColor = FeaturedCSSTheme.pureBlack
        titleLbl.textAlignment = .center
        titleLbl.numberOfLines = 2
        card.addSubview(titleLbl)

        let subLbl = UILabel()
        subLbl.translatesAutoresizingMaskIntoConstraints = false
        subLbl.text = "Dung lượng: \(entry.formattedSize)\n\(entry.fileName)"
        subLbl.font = UIFont.systemFont(ofSize: 12, weight: .medium)
        subLbl.textColor = FeaturedCSSTheme.darkGray
        subLbl.textAlignment = .center
        subLbl.numberOfLines = 2
        card.addSubview(subLbl)

        let shareBtn = UIButton(type: .system)
        shareBtn.translatesAutoresizingMaskIntoConstraints = false
        shareBtn.setTitle("📤 Chia sẻ / Lưu vào Tệp (Files)", for: .normal)
        shareBtn.titleLabel?.font = UIFont.systemFont(ofSize: 13.5, weight: .semibold)
        shareBtn.setTitleColor(FeaturedCSSTheme.blue, for: .normal)
        shareBtn.backgroundColor = FeaturedCSSTheme.infoBg
        shareBtn.layer.cornerRadius = 11
        card.addSubview(shareBtn)

        let deleteBtn = UIButton(type: .system)
        deleteBtn.translatesAutoresizingMaskIntoConstraints = false
        deleteBtn.setTitle("🗑️ Xóa file IPA này", for: .normal)
        deleteBtn.titleLabel?.font = UIFont.systemFont(ofSize: 13.5, weight: .semibold)
        deleteBtn.setTitleColor(FeaturedCSSTheme.red, for: .normal)
        deleteBtn.backgroundColor = FeaturedCSSTheme.red.withAlphaComponent(0.1)
        deleteBtn.layer.cornerRadius = 11
        card.addSubview(deleteBtn)

        let cancelBtn = UIButton(type: .system)
        cancelBtn.translatesAutoresizingMaskIntoConstraints = false
        cancelBtn.setTitle("Đóng", for: .normal)
        cancelBtn.titleLabel?.font = UIFont.systemFont(ofSize: 13.5, weight: .bold)
        cancelBtn.setTitleColor(FeaturedCSSTheme.darkGray, for: .normal)
        cancelBtn.backgroundColor = FeaturedCSSTheme.light
        cancelBtn.layer.cornerRadius = 11
        card.addSubview(cancelBtn)

        shareBtn.addAction(UIAction { [weak self, weak modalVC] _ in
            modalVC?.dismiss(animated: true) {
                guard let self else { return }
                let activityVC = UIActivityViewController(activityItems: [fileURL], applicationActivities: nil)
                if let popover = activityVC.popoverPresentationController {
                    popover.sourceView = self.view
                    popover.sourceRect = CGRect(x: self.view.bounds.midX, y: self.view.bounds.midY, width: 1, height: 1)
                }
                self.present(activityVC, animated: true)
            }
        }, for: .touchUpInside)

        deleteBtn.addAction(UIAction { [weak modalVC] _ in
            modalVC?.dismiss(animated: true) {
                FeaturedIPADownloadCenter.shared.deleteDownloadedFile(entry: entry)
            }
        }, for: .touchUpInside)

        cancelBtn.addAction(UIAction { [weak modalVC] _ in
            modalVC?.dismiss(animated: true)
        }, for: .touchUpInside)

        NSLayoutConstraint.activate([
            dim.topAnchor.constraint(equalTo: modalVC.view.topAnchor),
            dim.leadingAnchor.constraint(equalTo: modalVC.view.leadingAnchor),
            dim.trailingAnchor.constraint(equalTo: modalVC.view.trailingAnchor),
            dim.bottomAnchor.constraint(equalTo: modalVC.view.bottomAnchor),

            card.centerXAnchor.constraint(equalTo: modalVC.view.centerXAnchor),
            card.centerYAnchor.constraint(equalTo: modalVC.view.centerYAnchor),
            card.widthAnchor.constraint(equalTo: modalVC.view.widthAnchor, multiplier: 0.86),

            titleLbl.topAnchor.constraint(equalTo: card.topAnchor, constant: 16),
            titleLbl.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            titleLbl.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),

            subLbl.topAnchor.constraint(equalTo: titleLbl.bottomAnchor, constant: 4),
            subLbl.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            subLbl.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),

            shareBtn.topAnchor.constraint(equalTo: subLbl.bottomAnchor, constant: 14),
            shareBtn.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            shareBtn.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            shareBtn.heightAnchor.constraint(equalToConstant: 38),

            deleteBtn.topAnchor.constraint(equalTo: shareBtn.bottomAnchor, constant: 8),
            deleteBtn.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            deleteBtn.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            deleteBtn.heightAnchor.constraint(equalToConstant: 38),

            cancelBtn.topAnchor.constraint(equalTo: deleteBtn.bottomAnchor, constant: 8),
            cancelBtn.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            cancelBtn.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            cancelBtn.heightAnchor.constraint(equalToConstant: 38),
            cancelBtn.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14)
        ])

        present(modalVC, animated: true)
    }

    func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        let entry = entries[indexPath.row]
        let deleteAction = UIContextualAction(style: .destructive, title: "Xóa") { _, _, completion in
            FeaturedIPADownloadCenter.shared.deleteDownloadedFile(entry: entry)
            completion(true)
        }
        return UISwipeActionsConfiguration(actions: [deleteAction])
    }
}

@MainActor
private final class FeaturedSourcesHubManagerViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    var onSourcesChanged: ((FeaturedRepoSource?) -> Void)?

    private let backgroundView = FeaturedGradientBackgroundView(frame: .zero)
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let heroGradientLayer = CAGradientLayer()
    private weak var heroCardRef: UIView?

    override func viewDidLoad() {
        super.viewDidLoad()
        overrideUserInterfaceStyle = .light
        navigationController?.setNavigationBarHidden(true, animated: false)

        backgroundView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(backgroundView)

        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.backgroundColor = .clear
        tableView.dataSource = self
        tableView.delegate = self
        tableView.rowHeight = 66
        if #available(iOS 15.0, *) {
            tableView.sectionHeaderTopPadding = 6
        }
        tableView.contentInset = UIEdgeInsets(top: 6, left: 0, bottom: 24, right: 0)
        view.addSubview(tableView)

        setupScrollableHeroHeader()

        NSLayoutConstraint.activate([
            backgroundView.topAnchor.constraint(equalTo: view.topAnchor),
            backgroundView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            backgroundView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            backgroundView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            tableView.topAnchor.constraint(equalTo: view.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if let card = heroCardRef {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            heroGradientLayer.frame = card.bounds
            CATransaction.commit()
        }
    }

    private func setupScrollableHeroHeader() {
        let headerContainer = UIView(frame: CGRect(x: 0, y: 0, width: view.bounds.width, height: 70))
        headerContainer.backgroundColor = .clear

        let heroCard = UIView()
        heroCard.translatesAutoresizingMaskIntoConstraints = false
        heroCard.layer.cornerRadius = 16
        heroCard.layer.shadowColor = FeaturedCSSTheme.blue.cgColor
        heroCard.layer.shadowOffset = CGSize(width: 0, height: 5)
        heroCard.layer.shadowRadius = 12
        heroCard.layer.shadowOpacity = 0.20

        heroGradientLayer.colors = [FeaturedCSSTheme.heroStart, FeaturedCSSTheme.heroEnd]
        heroGradientLayer.startPoint = CGPoint(x: 0, y: 0)
        heroGradientLayer.endPoint = CGPoint(x: 1, y: 1)
        heroGradientLayer.cornerRadius = 16
        heroCard.layer.insertSublayer(heroGradientLayer, at: 0)
        headerContainer.addSubview(heroCard)
        self.heroCardRef = heroCard

        let closeBtn = UIButton(type: .system)
        closeBtn.translatesAutoresizingMaskIntoConstraints = false
        closeBtn.setTitle("Đóng", for: .normal)
        closeBtn.setTitleColor(FeaturedCSSTheme.blue, for: .normal)
        closeBtn.titleLabel?.font = UIFont.systemFont(ofSize: 13, weight: .bold)
        closeBtn.backgroundColor = FeaturedCSSTheme.white
        closeBtn.layer.cornerRadius = 14
        closeBtn.contentEdgeInsets = UIEdgeInsets(top: 5, left: 12, bottom: 5, right: 12)
        closeBtn.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        heroCard.addSubview(closeBtn)

        let titleStack = UIStackView()
        titleStack.translatesAutoresizingMaskIntoConstraints = false
        titleStack.axis = .horizontal
        titleStack.alignment = .center
        titleStack.spacing = 7
        heroCard.addSubview(titleStack)

        let iconBadge = FeaturedPinkGradientIconBadgeView(
            symbolName: "server.rack",
            badgeSize: 28,
            symbolSize: 12.5
        )
        titleStack.addArrangedSubview(iconBadge)

        let titleLabel = UILabel()
        titleLabel.text = "Quản Lý Nguồn App"
        titleLabel.font = UIFont.systemFont(ofSize: 16.5, weight: .heavy)
        titleLabel.textColor = .white
        titleLabel.textAlignment = .center
        titleStack.addArrangedSubview(titleLabel)

        let addBtn = UIButton(type: .system)
        addBtn.translatesAutoresizingMaskIntoConstraints = false
        addBtn.setTitle("+", for: .normal)
        addBtn.setTitleColor(FeaturedCSSTheme.blue, for: .normal)
        addBtn.titleLabel?.font = UIFont.systemFont(ofSize: 18, weight: .heavy)
        addBtn.backgroundColor = FeaturedCSSTheme.white
        addBtn.layer.cornerRadius = 14
        addBtn.addTarget(self, action: #selector(promptAddSourceURL), for: .touchUpInside)
        heroCard.addSubview(addBtn)

        NSLayoutConstraint.activate([
            heroCard.topAnchor.constraint(equalTo: headerContainer.topAnchor, constant: 8),
            heroCard.leadingAnchor.constraint(equalTo: headerContainer.leadingAnchor, constant: 16),
            heroCard.trailingAnchor.constraint(equalTo: headerContainer.trailingAnchor, constant: -16),
            heroCard.bottomAnchor.constraint(equalTo: headerContainer.bottomAnchor, constant: -6),

            closeBtn.leadingAnchor.constraint(equalTo: heroCard.leadingAnchor, constant: 12),
            closeBtn.centerYAnchor.constraint(equalTo: heroCard.centerYAnchor),
            closeBtn.heightAnchor.constraint(equalToConstant: 28),

            addBtn.trailingAnchor.constraint(equalTo: heroCard.trailingAnchor, constant: -12),
            addBtn.centerYAnchor.constraint(equalTo: heroCard.centerYAnchor),
            addBtn.widthAnchor.constraint(equalToConstant: 28),
            addBtn.heightAnchor.constraint(equalToConstant: 28),

            titleStack.centerXAnchor.constraint(equalTo: heroCard.centerXAnchor),
            titleStack.centerYAnchor.constraint(equalTo: heroCard.centerYAnchor),
            titleStack.leadingAnchor.constraint(greaterThanOrEqualTo: closeBtn.trailingAnchor, constant: 8),
            titleStack.trailingAnchor.constraint(lessThanOrEqualTo: addBtn.leadingAnchor, constant: -8)
        ])

        tableView.tableHeaderView = headerContainer
    }

    @objc private func closeTapped() {
        dismiss(animated: true)
    }

    @objc private func promptAddSourceURL() {
        let alert = UIAlertController(
            title: "➕ Thêm Nguồn JSON Mới",
            message: "Nhập hoặc dán đường dẫn nguồn .json bạn muốn thêm:",
            preferredStyle: .alert
        )
        alert.addTextField { tf in
            tf.placeholder = "https://example.com/repo.json"
            tf.keyboardType = .URL
            tf.autocapitalizationType = .none
            tf.autocorrectionType = .no
            if let clip = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
               clip.lowercased().hasPrefix("http") {
                tf.text = clip
            }
        }
        alert.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        alert.addAction(UIAlertAction(title: "Thêm Nguồn", style: .default) { [weak self] _ in
            guard let self, let raw = alert.textFields?.first?.text, !raw.isEmpty else { return }
            self.performAddSource(rawURL: raw)
        })
        present(alert, animated: true)
    }

    private func performAddSource(rawURL: String) {
        let loadingAlert = UIAlertController(title: "⏳ Đang kiểm tra nguồn...", message: rawURL, preferredStyle: .alert)
        present(loadingAlert, animated: true)

        Task { @MainActor in
            let result = await FeaturedSmartRepoStoreManager.shared.addAndVerifyCustomSource(rawURLString: rawURL)
            loadingAlert.dismiss(animated: true) { [weak self] in
                guard let self else { return }
                switch result {
                case .success(let addedSource):
                    self.tableView.reloadData()
                    self.onSourcesChanged?(addedSource)
                    let ok = UIAlertController(
                        title: "✅ Đã thêm nguồn thành công!",
                        message: "Đã nạp nguồn “\(addedSource.displayName)”.",
                        preferredStyle: .alert
                    )
                    ok.addAction(UIAlertAction(title: "Xem ngay", style: .default) { _ in
                        self.dismiss(animated: true)
                    })
                    self.present(ok, animated: true)
                case .failure(let error):
                    let err = UIAlertController(title: "Không thể thêm nguồn", message: error.localizedDescription, preferredStyle: .alert)
                    err.addAction(UIAlertAction(title: "Đóng", style: .cancel))
                    self.present(err, animated: true)
                }
            }
        }
    }

    func numberOfSections(in tableView: UITableView) -> Int {
        1
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        FeaturedSmartRepoStoreManager.shared.sources.count
    }

    func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        let container = UIView()
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.text = "CHẠM ĐỂ XEM RIÊNG • BẬT CÔNG TẮC ĐỂ GỘP CHUNG"
        label.font = UIFont.systemFont(ofSize: 12, weight: .heavy)
        label.textColor = FeaturedCSSTheme.primary
        container.addSubview(label)

        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 6),
            label.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -6),
            label.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -4),
            label.topAnchor.constraint(equalTo: container.topAnchor, constant: 4)
        ])
        return container
    }

    func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        28
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cellId = "FeaturedRepoSourceCell"
        let cell = tableView.dequeueReusableCell(withIdentifier: cellId) ?? UITableViewCell(style: .subtitle, reuseIdentifier: cellId)
        let source = FeaturedSmartRepoStoreManager.shared.sources[indexPath.row]

        cell.backgroundColor = FeaturedCSSTheme.white
        cell.textLabel?.text = source.displayName
        cell.textLabel?.font = UIFont.systemFont(ofSize: 15, weight: .bold)
        cell.textLabel?.textColor = FeaturedCSSTheme.pureBlack

        cell.detailTextLabel?.text = source.subtitle
        cell.detailTextLabel?.font = UIFont.systemFont(ofSize: 12.5, weight: .regular)
        cell.detailTextLabel?.textColor = FeaturedCSSTheme.darkGray

        let toggle = UISwitch()
        toggle.isOn = source.isEnabledInAllTab
        toggle.onTintColor = FeaturedCSSTheme.blue
        toggle.transform = CGAffineTransform(scaleX: 0.9, y: 0.9)
        toggle.tag = indexPath.row
        toggle.addTarget(self, action: #selector(sourceSwitchChanged(_:)), for: .valueChanged)
        cell.accessoryView = toggle

        return cell
    }

    @objc private func sourceSwitchChanged(_ sender: UISwitch) {
        FeaturedSmartRepoStoreManager.shared.toggleSourceInAllTab(at: sender.tag, enabled: sender.isOn)
        onSourcesChanged?(nil)
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let source = FeaturedSmartRepoStoreManager.shared.sources[indexPath.row]
        dismiss(animated: true) { [weak self] in
            self?.onSourcesChanged?(source)
        }
    }

    func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        let deleteAction = UIContextualAction(style: .destructive, title: "Xóa") { [weak self] _, _, completion in
            FeaturedSmartRepoStoreManager.shared.removeSource(at: indexPath.row)
            tableView.deleteRows(at: [indexPath], with: .automatic)
            self?.onSourcesChanged?(nil)
            completion(true)
        }
        return UISwipeActionsConfiguration(actions: [deleteAction])
    }
}


class FeaturedViewController: UICollectionViewController, UICollectionViewDelegateFlowLayout
{
    private enum HubFilterSelection: Equatable {
        case allEnabled
        case specificSource(FeaturedRepoSource)
    }

    private lazy var smartHubDataSource: FeaturedSmartHubDataSource = {
        let ds = FeaturedSmartHubDataSource()
        ds.onActionTapped = { [weak self] app in
            self?.handleHubAppPrimaryAction(for: app)
        }
        return ds
    }()

    private var currentFilter: HubFilterSelection = .allEnabled
    private var allLoadedHubApps: [FeaturedAppItem] = []
    private var filteredHubApps: [FeaturedAppItem] = []
    private var displayedHubApps: [FeaturedAppItem] = []
    private let pageSize: Int = 60
    private var currentDisplayLimit: Int = 60
    private var currentSearchText: String = ""
    private var isFetchingSources: Bool = false
    private var isPaginatingMore: Bool = false

    private var backgroundSyncTask: Task<Void, Never>?
    private var searchDebounceTask: Task<Void, Never>?
    private var searchGeneration: UInt64 = 0

    // Maximum simultaneous large JSON downloads/parses to prevent RAM OOM spikes
    private let maxConcurrentSourceSyncs: Int = 3

    private let hubBackgroundView = FeaturedGradientBackgroundView(frame: .zero)

    private let persistentHeaderView = FeaturedWebScrollHeaderView(frame: .zero)
    private let headerHeight: CGFloat = 168

    private let compactFloatingBar = FeaturedCompactFloatingBarView(frame: .zero)
    private var isFloatingBarVisible: Bool = false


    deinit
    {
        self.backgroundSyncTask?.cancel()
        self.searchDebounceTask?.cancel()
        NotificationCenter.default.removeObserver(self)
    }

    override func viewDidLoad()
    {
        super.viewDidLoad()
        self.overrideUserInterfaceStyle = .light
        self.setupSmartHubMode()
    }

    override func viewWillAppear(_ animated: Bool)
    {
        super.viewWillAppear(animated)
        self.overrideUserInterfaceStyle = .light
        self.navigationController?.setNavigationBarHidden(true, animated: false)
        self.configureCompactNavigationTitle()
        self.refreshVisibleHeaderState()
        self.refreshVisibleCellsDownloadStateOnly()

        self.resumeSyncIfAnySourceUncached()
    }

    override func viewDidAppear(_ animated: Bool) 
    {
        super.viewDidAppear(animated)
        self.navigationController?.setNavigationBarHidden(true, animated: false)
    }

    override func viewWillDisappear(_ animated: Bool)
    {
        super.viewWillDisappear(animated)
        self.dismissActiveKeyboards()

        if self.presentedViewController == nil {
            self.pauseBackgroundSyncIfNeeded()
        }
    }

    override func viewDidLayoutSubviews()
    {
        super.viewDidLayoutSubviews()
        let targetWidth = max(self.collectionView.bounds.width - 28, 280)
        let targetFrame = CGRect(x: 14, y: 0, width: targetWidth, height: self.headerHeight)
        if self.persistentHeaderView.frame != targetFrame {
            self.persistentHeaderView.frame = targetFrame
        }
    }
}


private extension FeaturedViewController
{
    func configureCompactNavigationTitle()
    {
        self.title = "Kho App Game"
        self.navigationItem.title = "Kho App Game"
        self.tabBarItem.title = "Kho App"
    }

    func setupSmartHubMode()
    {
        configureCompactNavigationTitle()
        self.navigationController?.setNavigationBarHidden(true, animated: false)

        #if !os(tvOS)
        self.navigationItem.searchController = nil
        self.navigationItem.largeTitleDisplayMode = .never
        #endif

        let flowLayout = UICollectionViewFlowLayout()
        flowLayout.scrollDirection = .vertical
        flowLayout.minimumLineSpacing = 10
        flowLayout.sectionHeadersPinToVisibleBounds = false
        flowLayout.sectionInset = UIEdgeInsets(top: self.headerHeight + 4, left: 14, bottom: 28, right: 14)
        self.collectionView.setCollectionViewLayout(flowLayout, animated: false)

        self.collectionView.backgroundView = self.hubBackgroundView
        self.collectionView.backgroundColor = .clear
        self.collectionView.alwaysBounceVertical = true
        self.collectionView.keyboardDismissMode = .none

        self.collectionView.register(
            FeaturedHubAppCollectionViewCell.self,
            forCellWithReuseIdentifier: FeaturedHubAppCollectionViewCell.reuseIdentifier
        )

        self.collectionView.addSubview(self.persistentHeaderView)
        self.bindPersistentHeaderView()

        self.setupCompactFloatingBar()

        self.collectionView.dataSource = self.smartHubDataSource
        self.collectionView.delegate = self
        self.collectionView.prefetchDataSource = nil

        #if !os(tvOS)
        let refreshControl = UIRefreshControl(frame: .zero, primaryAction: UIAction { [weak self] _ in
            self?.forceRefreshCurrentSelection()
        })
        self.collectionView.refreshControl = refreshControl
        #endif

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleDownloadStateChanged(_:)),
            name: FeaturedIPADownloadCenter.stateDidChangeNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleDownloadProgressChanged(_:)),
            name: FeaturedIPADownloadCenter.progressDidChangeNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAppDidEnterBackground),
            name: UIApplication.didEnterBackgroundNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAppWillEnterForeground),
            name: UIApplication.willEnterForegroundNotification,
            object: nil
        )

        loadAppsForCurrentFilter(forceRefresh: false)
    }

    func refreshVisibleCellsDownloadStateOnly()
    {
        for indexPath in collectionView.indexPathsForVisibleItems {
            guard indexPath.item < displayedHubApps.count,
                  let cell = collectionView.cellForItem(at: indexPath) as? FeaturedHubAppCollectionViewCell else {
                continue
            }
            let app = displayedHubApps[indexPath.item]
            let isDownloaded = FeaturedIPADownloadCenter.shared.isDownloadedFast(for: app)
            let progress = FeaturedIPADownloadCenter.shared.activeProgress(for: app)
            cell.updateDownloadState(isDownloaded: isDownloaded, activeProgress: progress)
        }
    }

    @objc func handleAppDidEnterBackground()
    {
        pauseBackgroundSyncIfNeeded()
    }

    @objc func handleAppWillEnterForeground()
    {
        guard self.isViewLoaded && self.view.window != nil else { return }
        resumeSyncIfAnySourceUncached()
    }

    func pauseBackgroundSyncIfNeeded()
    {
        self.backgroundSyncTask?.cancel()
        self.backgroundSyncTask = nil
        if self.isFetchingSources {
            self.isFetchingSources = false
            #if !os(tvOS)
            self.collectionView.refreshControl?.endRefreshing()
            #endif
            self.refreshVisibleHeaderState()
        }
    }

    func resumeSyncIfAnySourceUncached()
    {
        guard !self.isFetchingSources, self.backgroundSyncTask == nil else { return }

        switch self.currentFilter {
        case .allEnabled:
            let enabledSources = FeaturedSmartRepoStoreManager.shared.sources.filter { $0.isEnabledInAllTab }
            let hasUncachedSource = enabledSources.contains {
                (FeaturedSmartRepoStoreManager.shared.cachedApps(for: $0)?.isEmpty ?? true)
            }
            if hasUncachedSource {
                self.loadAppsForCurrentFilter(forceRefresh: false)
            }
        case .specificSource(let source):
            if FeaturedSmartRepoStoreManager.shared.cachedApps(for: source)?.isEmpty ?? true {
                self.loadAppsForCurrentFilter(forceRefresh: false)
            }
        }
    }

    func setupCompactFloatingBar()
    {
        compactFloatingBar.translatesAutoresizingMaskIntoConstraints = false
        compactFloatingBar.alpha = 0
        compactFloatingBar.isHidden = true
        compactFloatingBar.transform = CGAffineTransform(translationX: 0, y: -14)
        self.view.addSubview(compactFloatingBar)

        NSLayoutConstraint.activate([
            compactFloatingBar.topAnchor.constraint(equalTo: self.view.safeAreaLayoutGuide.topAnchor, constant: 4),
            compactFloatingBar.leadingAnchor.constraint(equalTo: self.view.leadingAnchor, constant: 14),
            compactFloatingBar.trailingAnchor.constraint(equalTo: self.view.trailingAnchor, constant: -14),
            compactFloatingBar.heightAnchor.constraint(equalToConstant: 42)
        ])

        compactFloatingBar.onOpenDownloadsTapped = { [weak self] in
            self?.dismissActiveKeyboards()
            self?.openDownloadedIPAsManager()
        }

        compactFloatingBar.onSearchTextChanged = { [weak self] newText in
            guard let self else { return }
            if self.persistentHeaderView.searchTextField.text != newText {
                self.persistentHeaderView.searchTextField.text = newText
            }
            self.scheduleDebouncedSearch(with: newText)
        }
    }

    func bindPersistentHeaderView()
    {
        self.persistentHeaderView.onSearchTextChanged = { [weak self] newText in
            guard let self else { return }
            self.compactFloatingBar.syncTextSilently(newText)
            self.scheduleDebouncedSearch(with: newText)
        }

        self.persistentHeaderView.onOpenDownloadsTapped = { [weak self] in
            self?.dismissActiveKeyboards()
            self?.openDownloadedIPAsManager()
        }
        self.persistentHeaderView.onOpenSourcesTapped = { [weak self] in
            self?.dismissActiveKeyboards()
            self?.openSourcesHubManager()
        }
        self.persistentHeaderView.onFilterPillTapped = { [weak self] in
            self?.dismissActiveKeyboards()
            self?.presentQuickSourcePickerSheet()
        }

        refreshVisibleHeaderState()
    }

    func scheduleDebouncedSearch(with newText: String)
    {
        self.currentSearchText = newText
        self.currentDisplayLimit = self.pageSize
        self.searchDebounceTask?.cancel()

        let trimmed = newText.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            applySearchAndPagination(immediate: true)
            return
        }

        self.searchDebounceTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 180_000_000)
            guard let self, !Task.isCancelled else { return }
            self.applySearchAndPagination(immediate: false)
        }
    }

    func dismissActiveKeyboards()
    {
        if self.persistentHeaderView.searchTextField.isFirstResponder {
            self.persistentHeaderView.searchTextField.resignFirstResponder()
        }
        if self.compactFloatingBar.searchTextField.isFirstResponder {
            self.compactFloatingBar.searchTextField.resignFirstResponder()
        }
    }

    func updateFloatingBarVisibility(for scrollView: UIScrollView)
    {
        let topInset = scrollView.adjustedContentInset.top
        let offsetY = scrollView.contentOffset.y + topInset

        let shouldShowFloating = offsetY > 115

        guard shouldShowFloating != isFloatingBarVisible else { return }
        isFloatingBarVisible = shouldShowFloating

        if shouldShowFloating {
            if self.persistentHeaderView.searchTextField.isFirstResponder {
                self.persistentHeaderView.searchTextField.resignFirstResponder()
            }
            self.compactFloatingBar.collapseToIconsOnly(animated: false)
            self.compactFloatingBar.isHidden = false

            UIView.animate(withDuration: 0.22, delay: 0, options: [.curveEaseOut, .beginFromCurrentState]) {
                self.compactFloatingBar.alpha = 1.0
                self.compactFloatingBar.transform = .identity
                self.persistentHeaderView.alpha = 0.0
            }
        } else {
            self.compactFloatingBar.collapseToIconsOnly(animated: false)

            UIView.animate(withDuration: 0.20, delay: 0, options: [.curveEaseIn, .beginFromCurrentState], animations: {
                self.compactFloatingBar.alpha = 0.0
                self.compactFloatingBar.transform = CGAffineTransform(translationX: 0, y: -14)
                self.persistentHeaderView.alpha = 1.0
            }) { finished in
                if finished && !self.isFloatingBarVisible {
                    self.compactFloatingBar.isHidden = true
                }
            }
        }
    }

    func refreshVisibleHeaderState()
    {
        let dlCount = FeaturedIPADownloadCenter.shared.downloadedEntries.count
        let filterText: String
        switch currentFilter {
        case .allEnabled:
            let enabledCount = FeaturedSmartRepoStoreManager.shared.sources.filter { $0.isEnabledInAllTab }.count
            if isFetchingSources {
                filterText = "🔄 Đang đồng bộ ngầm \(enabledCount) nguồn • Đã hiện \(filteredHubApps.count) App"
            } else {
                filterText = "🌐 Đang gộp \(enabledCount) nguồn lớn • \(filteredHubApps.count) App/Game"
            }
        case .specificSource(let source):
            if isFetchingSources {
                filterText = "🔄 Đang cập nhật: \(source.displayName)..."
            } else {
                filterText = "📌 Nguồn: \(source.displayName) (Chạm để đổi)"
            }
        }

        persistentHeaderView.updateHeaderState(
            isLoading: isFetchingSources,
            filterText: filterText,
            totalAppsCount: filteredHubApps.count,
            downloadedCount: dlCount
        )
        compactFloatingBar.updateDownloadedCount(dlCount)
    }

    func presentQuickSourcePickerSheet()
    {
        let sheet = UIAlertController(
            title: "🗂️ Chế Độ Hiển Thị Nguồn App",
            message: "Chọn xem gộp tất cả các nguồn hoặc lọc riêng từng kho ứng dụng:",
            preferredStyle: .actionSheet
        )
        sheet.view.tintColor = FeaturedCSSTheme.blue

        sheet.addAction(UIAlertAction(title: "🌐 Tất cả nguồn đang bật (Gộp chung)", style: .default) { [weak self] _ in
            guard let self else { return }
            self.currentFilter = .allEnabled
            self.currentDisplayLimit = self.pageSize
            self.loadAppsForCurrentFilter(forceRefresh: false)
        })

        for src in FeaturedSmartRepoStoreManager.shared.sources {
            let prefix = (currentFilter == .specificSource(src)) ? "✅ " : "📦 "
            sheet.addAction(UIAlertAction(title: "\(prefix)\(src.displayName)", style: .default) { [weak self] _ in
                guard let self else { return }
                self.currentFilter = .specificSource(src)
                self.currentDisplayLimit = self.pageSize
                self.loadAppsForCurrentFilter(forceRefresh: false)
            })
        }

        sheet.addAction(UIAlertAction(title: "➕ Quản lý / Thêm nguồn JSON mới...", style: .default) { [weak self] _ in
            self?.openSourcesHubManager()
        })

        sheet.addAction(UIAlertAction(title: "Đóng", style: .cancel))
        if let popover = sheet.popoverPresentationController {
            popover.sourceView = self.view
            popover.sourceRect = CGRect(x: self.view.bounds.midX, y: 100, width: 1, height: 1)
        }
        present(sheet, animated: true)
    }

    @objc func forceRefreshCurrentSelection()
    {
        loadAppsForCurrentFilter(forceRefresh: true)
    }

    func loadAppsForCurrentFilter(forceRefresh: Bool)
    {
        backgroundSyncTask?.cancel()
        backgroundSyncTask = nil

        switch currentFilter {
        case .allEnabled:
            let instantApps = FeaturedSmartRepoStoreManager.shared.instantCachedAppsForEnabledSources()
            if !instantApps.isEmpty {
                self.allLoadedHubApps = instantApps
                self.applySearchAndPagination(immediate: true)
            }

            let enabledSources = FeaturedSmartRepoStoreManager.shared.sources.filter { $0.isEnabledInAllTab }
            guard !enabledSources.isEmpty else {
                self.isFetchingSources = false
                #if !os(tvOS)
                self.collectionView.refreshControl?.endRefreshing()
                #endif
                self.refreshVisibleHeaderState()
                return
            }

            self.isFetchingSources = true
            self.refreshVisibleHeaderState()

            let concurrencyLimit = self.maxConcurrentSourceSyncs

            backgroundSyncTask = Task { @MainActor [weak self] in
                guard let self, !Task.isCancelled else { return }

                // Wait for async disk cache preload first so we don't hit network needlessly
                if !FeaturedSmartRepoStoreManager.shared.didFinishDiskPreload {
                    await FeaturedSmartRepoStoreManager.shared.ensureDiskCachePreloaded()
                    if Task.isCancelled { return }
                    let preloadedApps = FeaturedSmartRepoStoreManager.shared.instantCachedAppsForEnabledSources()
                    if !preloadedApps.isEmpty {
                        self.allLoadedHubApps = preloadedApps
                        self.applySearchAndPagination(immediate: false)
                    }
                }

                let needsNetworkSync = forceRefresh || enabledSources.contains {
                    FeaturedSmartRepoStoreManager.shared.cachedApps(for: $0)?.isEmpty ?? true
                }
                guard needsNetworkSync else {
                    self.isFetchingSources = false
                    self.backgroundSyncTask = nil
                    #if !os(tvOS)
                    self.collectionView.refreshControl?.endRefreshing()
                    #endif
                    self.refreshVisibleHeaderState()
                    return
                }

                var sourceBuckets: [String: [FeaturedAppItem]] = [:]
                for src in enabledSources {
                    if let cached = FeaturedSmartRepoStoreManager.shared.cachedApps(for: src), !cached.isEmpty {
                        sourceBuckets[src.normalizedID] = cached
                    }
                }

                // Sliding-window TaskGroup: max 3 sources downloaded/parsed simultaneously
                await withTaskGroup(of: (String, [FeaturedAppItem]).self) { group in
                    var nextIndex = 0
                    let initialBatch = min(concurrencyLimit, enabledSources.count)

                    while nextIndex < initialBatch {
                        let src = enabledSources[nextIndex]
                        nextIndex += 1
                        let shouldRefreshNetwork = forceRefresh || (FeaturedSmartRepoStoreManager.shared.cachedApps(for: src)?.isEmpty ?? true)
                        group.addTask {
                            if Task.isCancelled { return (src.normalizedID, []) }
                            let fetched = await FeaturedSmartRepoStoreManager.shared.fetchApps(for: src, forceRefresh: shouldRefreshNetwork)
                            return (src.normalizedID, fetched)
                        }
                    }

                    var lastUIRefreshTime = CACurrentMediaTime()
                    for await (normalizedID, fetchedApps) in group {
                        if Task.isCancelled {
                            group.cancelAll()
                            return
                        }

                        if nextIndex < enabledSources.count {
                            let src = enabledSources[nextIndex]
                            nextIndex += 1
                            let shouldRefreshNetwork = forceRefresh || (FeaturedSmartRepoStoreManager.shared.cachedApps(for: src)?.isEmpty ?? true)
                            group.addTask {
                                if Task.isCancelled { return (src.normalizedID, []) }
                                let fetched = await FeaturedSmartRepoStoreManager.shared.fetchApps(for: src, forceRefresh: shouldRefreshNetwork)
                                return (src.normalizedID, fetched)
                            }
                        }

                        guard !fetchedApps.isEmpty else { continue }
                        let previousCount = sourceBuckets[normalizedID]?.count ?? 0
                        sourceBuckets[normalizedID] = fetchedApps

                        let now = CACurrentMediaTime()
                        if previousCount != fetchedApps.count && (now - lastUIRefreshTime) > 0.45 {
                            lastUIRefreshTime = now
                            var combined: [FeaturedAppItem] = []
                            let totalCap = sourceBuckets.values.reduce(0) { $0 + $1.count }
                            combined.reserveCapacity(totalCap)
                            for src in enabledSources {
                                if let list = sourceBuckets[src.normalizedID] {
                                    combined.append(contentsOf: list)
                                }
                            }
                            if !combined.isEmpty {
                                self.allLoadedHubApps = combined
                                self.applySearchAndPagination(immediate: false)
                            }
                        }
                    }
                }

                if Task.isCancelled { return }

                var finalCombined: [FeaturedAppItem] = []
                let totalCap = sourceBuckets.values.reduce(0) { $0 + $1.count }
                finalCombined.reserveCapacity(totalCap)
                for src in enabledSources {
                    if let list = sourceBuckets[src.normalizedID] {
                        finalCombined.append(contentsOf: list)
                    }
                }
                if !finalCombined.isEmpty {
                    self.allLoadedHubApps = finalCombined
                }

                self.isFetchingSources = false
                self.backgroundSyncTask = nil
                #if !os(tvOS)
                self.collectionView.refreshControl?.endRefreshing()
                #endif
                self.applySearchAndPagination(immediate: false)
            }

        case .specificSource(let source):
            let instantApps = FeaturedSmartRepoStoreManager.shared.instantCachedApps(for: source)
            self.allLoadedHubApps = instantApps
            self.applySearchAndPagination(immediate: true)

            self.isFetchingSources = true
            self.refreshVisibleHeaderState()

            backgroundSyncTask = Task { @MainActor [weak self] in
                guard let self, !Task.isCancelled else { return }

                if !FeaturedSmartRepoStoreManager.shared.didFinishDiskPreload {
                    await FeaturedSmartRepoStoreManager.shared.ensureDiskCachePreloaded()
                    if Task.isCancelled { return }
                }

                let shouldRefreshNetwork = forceRefresh || (FeaturedSmartRepoStoreManager.shared.cachedApps(for: source)?.isEmpty ?? true)
                if !shouldRefreshNetwork, let cached = FeaturedSmartRepoStoreManager.shared.cachedApps(for: source), !cached.isEmpty {
                    self.allLoadedHubApps = cached
                    self.isFetchingSources = false
                    self.backgroundSyncTask = nil
                    #if !os(tvOS)
                    self.collectionView.refreshControl?.endRefreshing()
                    #endif
                    self.applySearchAndPagination(immediate: false)
                    return
                }

                let apps = await FeaturedSmartRepoStoreManager.shared.fetchApps(for: source, forceRefresh: shouldRefreshNetwork)
                if Task.isCancelled { return }

                if !apps.isEmpty {
                    self.allLoadedHubApps = apps
                }
                self.isFetchingSources = false
                self.backgroundSyncTask = nil
                #if !os(tvOS)
                self.collectionView.refreshControl?.endRefreshing()
                #endif
                self.applySearchAndPagination(immediate: false)
            }
        }
    }

    func applySearchAndPagination(immediate: Bool = false)
    {
        searchGeneration &+= 1
        let currentGen = searchGeneration
        let query = currentSearchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let snapshot = allLoadedHubApps

        if query.isEmpty || immediate || snapshot.count < 400 {
            let matched: [FeaturedAppItem]
            if query.isEmpty {
                matched = snapshot
            } else {
                matched = snapshot.filter { $0.searchableText.contains(query) }
            }
            commitFilteredResults(matched)
            return
        }

        Task.detached(priority: .userInitiated) { [weak self] in
            let matched = snapshot.filter { item in
                item.searchableText.contains(query)
            }
            await MainActor.run {
                guard let self, self.searchGeneration == currentGen else { return }
                self.commitFilteredResults(matched)
            }
        }
    }

    func commitFilteredResults(_ matched: [FeaturedAppItem])
    {
        self.isPaginatingMore = false
        self.filteredHubApps = matched
        let count = min(self.currentDisplayLimit, matched.count)
        self.displayedHubApps = Array(matched.prefix(count))
        self.smartHubDataSource.items = self.displayedHubApps
        self.refreshVisibleHeaderState()

        UIView.performWithoutAnimation {
            self.collectionView.reloadData()
        }
    }

    @objc func handleDownloadStateChanged(_ notification: Notification)
    {
        if let errorMsg = notification.userInfo?["error"] as? String,
           self.isViewLoaded && self.view.window != nil {
            let alert = UIAlertController(title: "Lỗi tải file IPA", message: errorMsg, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "Đóng", style: .cancel))
            present(alert, animated: true)
        }
        refreshVisibleHeaderState()
        if self.isViewLoaded && self.view.window != nil {
            refreshVisibleCellsDownloadStateOnly()
        }
    }

    @objc func handleDownloadProgressChanged(_ notification: Notification)
    {
        guard self.isViewLoaded && self.view.window != nil,
              let key = notification.userInfo?["key"] as? String,
              let progress = notification.userInfo?["progress"] as? Double else { return }

        for indexPath in collectionView.indexPathsForVisibleItems {
            guard indexPath.item < displayedHubApps.count else { continue }
            let app = displayedHubApps[indexPath.item]
            if app.downloadURL.absoluteString == key,
               let cell = collectionView.cellForItem(at: indexPath) as? FeaturedHubAppCollectionViewCell {
                cell.updateDownloadState(isDownloaded: false, activeProgress: progress)
            }
        }
    }

    @objc func openDownloadedIPAsManager()
    {
        let vc = FeaturedDownloadedIPAsManagerViewController()
        vc.onSelectSignIPA = { [weak self] entry in
            guard let self else { return }
            let fileURL = FeaturedIPADownloadCenter.shared.localFileURL(for: entry)
            self.switchToMyAppsAndSignIPA(fileURL: fileURL, appName: entry.appName)
        }
        let nav = UINavigationController(rootViewController: vc)
        nav.overrideUserInterfaceStyle = .light
        present(nav, animated: true)
    }

    @objc func openSourcesHubManager()
    {
        let vc = FeaturedSourcesHubManagerViewController()
        vc.onSourcesChanged = { [weak self] selectedOrAddedSource in
            guard let self else { return }
            if let source = selectedOrAddedSource {
                self.currentFilter = .specificSource(source)
            } else {
                self.currentFilter = .allEnabled
            }
            self.currentDisplayLimit = self.pageSize
            self.loadAppsForCurrentFilter(forceRefresh: false)
        }
        let nav = UINavigationController(rootViewController: vc)
        nav.overrideUserInterfaceStyle = .light
        present(nav, animated: true)
    }

    func handleHubAppPrimaryAction(for app: FeaturedAppItem)
    {
        if FeaturedIPADownloadCenter.shared.activeProgress(for: app) != nil {
            let alert = UIAlertController(
                title: "Đang tải \(app.name)",
                message: "Bạn có muốn hủy tải file IPA này không?",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "Tiếp tục tải", style: .cancel))
            alert.addAction(UIAlertAction(title: "Hủy tải", style: .destructive) { _ in
                FeaturedIPADownloadCenter.shared.cancelDownload(for: app)
            })
            present(alert, animated: true)
            return
        }

        if let localURL = FeaturedIPADownloadCenter.shared.localFileURL(for: app) {
            switchToMyAppsAndSignIPA(fileURL: localURL, appName: app.name)
            return
        }

        FeaturedIPADownloadCenter.shared.startDownload(for: app)
    }

    func switchToMyAppsAndSignIPA(fileURL: URL, appName: String)
    {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            FeaturedIPADownloadCenter.shared.reloadDownloadedFiles()
            let alert = UIAlertController(title: "Không tìm thấy file IPA", message: "File IPA đã bị xóa. Vui lòng tải lại.", preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "Đóng", style: .cancel))
            present(alert, animated: true)
            refreshVisibleCellsDownloadStateOnly()
            return
        }

        let tempInstallURL = FileManager.default.temporaryDirectory.appendingPathComponent(fileURL.lastPathComponent)
        try? FileManager.default.removeItem(at: tempInstallURL)
        try? FileManager.default.copyItem(at: fileURL, to: tempInstallURL)
        let targetURL = FileManager.default.fileExists(atPath: tempInstallURL.path) ? tempInstallURL : fileURL

        self.tabBarController?.selectedIndex = 3
        NotificationCenter.default.post(name: AppDelegate.importAppDeepLinkNotification, object: nil)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            if let appDelegate = UIApplication.shared.delegate {
                _ = appDelegate.application?(UIApplication.shared, open: targetURL, options: [:])
            }
        }
    }
}


extension FeaturedViewController
{
    override func scrollViewDidScroll(_ scrollView: UIScrollView)
    {
        if scrollView.isTracking && self.compactFloatingBar.isSearchExpanded {
            self.compactFloatingBar.collapseToIconsOnly(animated: true)
        }
        updateFloatingBarVisibility(for: scrollView)
    }

    override func scrollViewWillBeginDragging(_ scrollView: UIScrollView)
    {
        if scrollView.isTracking {
            dismissActiveKeyboards()
            if self.compactFloatingBar.isSearchExpanded {
                self.compactFloatingBar.collapseToIconsOnly(animated: true)
            }
        }
    }

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize
    {
        let width = max(collectionView.bounds.width - 28, 280)
        return CGSize(width: width, height: 132)
    }

    override func collectionView(_ collectionView: UICollectionView, willDisplay cell: UICollectionViewCell, forItemAt indexPath: IndexPath)
    {
        guard !self.isPaginatingMore,
              indexPath.item >= self.displayedHubApps.count - 8,
              self.displayedHubApps.count < self.filteredHubApps.count else {
            return
        }

        self.isPaginatingMore = true
        let oldCount = self.displayedHubApps.count
        self.currentDisplayLimit += self.pageSize
        let newCount = min(self.currentDisplayLimit, self.filteredHubApps.count)

        guard newCount > oldCount else {
            self.isPaginatingMore = false
            return
        }

        let appendedSlice = self.filteredHubApps[oldCount..<newCount]
        let newIndexPaths = (oldCount..<newCount).map { IndexPath(item: $0, section: 0) }

        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            defer { self.isPaginatingMore = false }

            guard self.displayedHubApps.count == oldCount,
                  newCount <= self.filteredHubApps.count else {
                return
            }

            self.displayedHubApps.append(contentsOf: appendedSlice)
            self.smartHubDataSource.items = self.displayedHubApps

            UIView.performWithoutAnimation {
                self.collectionView.performBatchUpdates({
                    self.collectionView.insertItems(at: newIndexPaths)
                }, completion: nil)
            }
        }
    }

    override func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath)
    {
        guard indexPath.item < self.displayedHubApps.count else { return }
        self.dismissActiveKeyboards()
        if self.compactFloatingBar.isSearchExpanded {
            self.compactFloatingBar.collapseToIconsOnly(animated: true)
        }
        let app = self.displayedHubApps[indexPath.item]

        let popupVC = FeaturedAppFullInfoPopupViewController(app: app) { [weak self] in
            self?.handleHubAppPrimaryAction(for: app)
        }
        present(popupVC, animated: true)
    }
}


private extension FeaturedViewController
{
    @IBSegueAction
    func makeBrowseViewController(_ coder: NSCoder, sender: Any) -> UIViewController?
    {
        if let category = sender as? StoreCategory
        {
            let browseViewController = BrowseViewController(category: category, coder: coder)
            return browseViewController
        }
        else if let source = sender as? Source
        {
            let browseViewController = BrowseViewController(source: source, coder: coder)
            return browseViewController
        }
        else
        {
            let browseViewController = BrowseViewController(coder: coder)
            return browseViewController
        }
    }

    @IBSegueAction
    func makeSourceDetailViewController(_ coder: NSCoder, sender: Any?) -> UIViewController?
    {
        guard let source = sender as? Source else { return nil }
        
        let sourceDetailViewController = SourceDetailViewController(source: source, coder: coder)
        return sourceDetailViewController
    }
}
