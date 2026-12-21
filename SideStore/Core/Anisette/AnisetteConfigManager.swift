//  AnisetteConfigManager.swift
//  SideStore
//
//  Created by Magesh K on 31/7/26.

import Foundation
import AnisetteKit
import SideSign

public struct AnisetteConfig: Codable, Equatable {
    public var clientInfo: String
    public var userAgent: String
    public var customDeviceID: String?
    public var customLocalUserID: String?
    public var customLocale: String?
    public var customTimeZone: String?
    public var customXcodeVersion: String?
    public var customSerialNumber: String?
    public var customRoutingInfo: String?
    
    public init(
        clientInfo: String,
        userAgent: String,
        customDeviceID: String? = nil,
        customLocalUserID: String? = nil,
        customLocale: String? = nil,
        customTimeZone: String? = nil,
        customXcodeVersion: String? = nil,
        customSerialNumber: String? = nil,
        customRoutingInfo: String? = nil
    ) {
        self.clientInfo = clientInfo
        self.userAgent = userAgent
        self.customDeviceID = customDeviceID
        self.customLocalUserID = customLocalUserID
        self.customLocale = customLocale
        self.customTimeZone = customTimeZone
        self.customXcodeVersion = customXcodeVersion
        self.customSerialNumber = customSerialNumber
        self.customRoutingInfo = customRoutingInfo
    }
}

public enum GoldenAnisetteSlot: String, Codable, Sendable, CaseIterable {
    case primary
    case backup
}

public struct CachedV3ServerClientMeta: Codable, Sendable, Equatable {
    public var clientInfo: String
    public var userAgent: String
    public var updatedAt: Date

    public init(clientInfo: String, userAgent: String, updatedAt: Date = Date()) {
        self.clientInfo = clientInfo
        self.userAgent = userAgent
        self.updatedAt = updatedAt
    }
}

public struct PortableGoldenIdentity: Codable, Sendable, Equatable {
    public var identifier: String
    public var adiBlob: String
    public var clientInfoSignature: String
    public var sourceServerKey: String?
    public var updatedAt: Date
    public var lastAppleVerifiedAt: Date?
    public var temporaryCooldownUntil: Date?

    public var parsedUUID: UUID? {
        UUID(uuidString: identifier)
    }

    public var decodedAdiData: Data? {
        Data(base64Encoded: adiBlob)
    }

    public var isInAppleCooldown: Bool {
        guard let until = temporaryCooldownUntil else { return false }
        return until > Date()
    }
}

public struct PersistentServerScoreRecord: Codable, Sendable, Equatable {
    public var detectedProtocol: String? // "v3" hoặc "v1" (không khai tử v1, chỉ xếp cuối)
    public var ewmaLatencyMs: Double?
    public var reliabilityScore: Double // 0.0 ... 100.0
    public var appleApprovedCount: Int
    public var lastSuccessAt: Date?
    public var lastAppleVerifiedAt: Date?
    public var lastTransientFailureAt: Date?
    public var shortAppleCooldownUntil: Date?
    public var lastRealOTPProbeAlive: Bool?
    public var lastRealOTPProbeAt: Date?
    public var lastRealOTPProbeReason: String?

    public init(
        detectedProtocol: String? = nil,
        ewmaLatencyMs: Double? = nil,
        reliabilityScore: Double = 50.0,
        appleApprovedCount: Int = 0,
        lastSuccessAt: Date? = nil,
        lastAppleVerifiedAt: Date? = nil,
        lastTransientFailureAt: Date? = nil,
        shortAppleCooldownUntil: Date? = nil,
        lastRealOTPProbeAlive: Bool? = nil,
        lastRealOTPProbeAt: Date? = nil,
        lastRealOTPProbeReason: String? = nil
    ) {
        self.detectedProtocol = detectedProtocol
        self.ewmaLatencyMs = ewmaLatencyMs
        self.reliabilityScore = reliabilityScore
        self.appleApprovedCount = appleApprovedCount
        self.lastSuccessAt = lastSuccessAt
        self.lastAppleVerifiedAt = lastAppleVerifiedAt
        self.lastTransientFailureAt = lastTransientFailureAt
        self.shortAppleCooldownUntil = shortAppleCooldownUntil
        self.lastRealOTPProbeAlive = lastRealOTPProbeAlive
        self.lastRealOTPProbeAt = lastRealOTPProbeAt
        self.lastRealOTPProbeReason = lastRealOTPProbeReason
    }

    public var isCurrentlyLegacyV1: Bool {
        detectedProtocol == "v1"
    }

    public var isInShortAppleCooldown: Bool {
        guard let until = shortAppleCooldownUntil else { return false }
        return until > Date()
    }
}

public struct ServerAnisetteIdentitySummary: Sendable, Equatable {
    public let normalizedServerURL: String
    public let identifier: UUID
    public let hasAdiBlob: Bool
    public let updatedAt: Date?
    public let lastAppleVerifiedAt: Date?
    public let temporaryCooldownUntil: Date?

    public var isInAppleCooldown: Bool {
        guard let until = temporaryCooldownUntil else { return false }
        return until > Date()
    }
}

public enum AnisetteServerHealthTier: String, Codable, Sendable, Equatable {
    case good
    case degraded
    case bad
    case unknown
}

public struct RemoteAnisetteServerEntry: Codable, Sendable, Equatable {
    public var name: String?
    public var url: String

    public init(name: String? = nil, url: String) {
        self.name = name
        self.url = url
    }
}

public struct AnisetteServerHealthReport: Sendable, Equatable {
    public let rawURL: String
    public let normalizedKey: String
    public let displayName: String?
    public let isFromRemoteCatalog: Bool
    public let tier: AnisetteServerHealthTier
    public let detectedProtocol: String?
    public let latencyMs: Int?
    public let reliabilityScore: Double
    public let isInCooldown: Bool
    public let statusText: String

    public init(
        rawURL: String,
        normalizedKey: String,
        displayName: String?,
        isFromRemoteCatalog: Bool,
        tier: AnisetteServerHealthTier,
        detectedProtocol: String?,
        latencyMs: Int?,
        reliabilityScore: Double,
        isInCooldown: Bool,
        statusText: String
    ) {
        self.rawURL = rawURL
        self.normalizedKey = normalizedKey
        self.displayName = displayName
        self.isFromRemoteCatalog = isFromRemoteCatalog
        self.tier = tier
        self.detectedProtocol = detectedProtocol
        self.latencyMs = latencyMs
        self.reliabilityScore = reliabilityScore
        self.isInCooldown = isInCooldown
        self.statusText = statusText
    }
}

private final class RemoteAnisetteServerCatalogCache: @unchecked Sendable {
    static let shared = RemoteAnisetteServerCatalogCache()

    static let githubBlobURLString = "https://github.com/Nguyenhuyhoan/Config/blob/main/maychu.json"
    static let githubRawURLString = "https://raw.githubusercontent.com/Nguyenhuyhoan/Config/main/maychu.json"
    // Chống gọi trùng lặp trong vài giây cùng 1 phiên mở app, còn mỗi lần mở app đều tải mới từ GitHub
    private static let autoRefreshIntervalSeconds: TimeInterval = 8.0

    private struct StoredCatalogPayload: Codable {
        var updatedAt: Date
        var sourceURL: String
        var entries: [RemoteAnisetteServerEntry]
    }

    private let lock = NSLock()
    private var memoryCache: StoredCatalogPayload?
    private var lastForegroundSyncAttemptAt: Date?
    private var inFlightFetchTask: Task<[RemoteAnisetteServerEntry], Never>?

    private var catalogFileURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("SideStore", isDirectory: true)
        AnisetteBackgroundFileProtection.ensureUnlockedAccessibleDirectory(dir)
        return dir.appendingPathComponent("anisette-remote-maychu-cache.json")
    }

    private func loadUnlocked() -> StoredCatalogPayload? {
        if let cached = memoryCache {
            return cached
        }
        let url = catalogFileURL
        guard let data = try? Data(contentsOf: url),
              let decoded = try? Foundation.JSONDecoder().decode(StoredCatalogPayload.self, from: data) else {
            return nil
        }
        memoryCache = decoded
        return decoded
    }

    private func persistUnlocked(_ payload: StoredCatalogPayload) {
        memoryCache = payload
        guard let data = try? Foundation.JSONEncoder().encode(payload) else { return }
        let url = catalogFileURL
        try? data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        try? FileManager.default.setAttributes(
            [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
            ofItemAtPath: url.path
        )
    }

    func cachedEntries() -> [RemoteAnisetteServerEntry] {
        lock.lock()
        defer { lock.unlock() }
        return loadUnlocked()?.entries ?? []
    }

    func cachedURLs() -> [String] {
        return cachedEntries().map(\.url)
    }

    func lastUpdatedAt() -> Date? {
        lock.lock()
        defer { lock.unlock() }
        return loadUnlocked()?.updatedAt
    }

    func displayNameMapByNormalizedKey() -> [String: String] {
        let entries = cachedEntries()
        var result: [String: String] = [:]
        for item in entries {
            guard let key = OvernightAnisetteIdentityVault.normalizeServerKey(item.url),
                  let name = item.name?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !name.isEmpty else { continue }
            result[key] = name
        }
        return result
    }

    func remoteNormalizedKeySet() -> Set<String> {
        var set = Set<String>()
        for item in cachedEntries() {
            if let key = OvernightAnisetteIdentityVault.normalizeServerKey(item.url) {
                set.insert(key)
            }
        }
        return set
    }

    func shouldAutoRefreshNow() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        if inFlightFetchTask != nil { return true }
        guard let payload = loadUnlocked(), !payload.entries.isEmpty else {
            return true
        }
        guard let lastAttempt = lastForegroundSyncAttemptAt else {
            // Chưa cập nhật lần nào kể từ khi mở App -> Bắt buộc tải lại maychu.json mới nhất từ GitHub
            return true
        }
        return Date().timeIntervalSince(lastAttempt) >= Self.autoRefreshIntervalSeconds
    }

    static func convertToRawGitHubURLIfNeeded(_ urlString: String) -> String {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.contains("github.com/"), trimmed.contains("/blob/") {
            return trimmed
                .replacingOccurrences(of: "https://github.com/", with: "https://raw.githubusercontent.com/")
                .replacingOccurrences(of: "/blob/", with: "/")
        }
        return trimmed
    }

    private static func sanitizeCandidateEntry(rawURL: String, rawName: String?) -> RemoteAnisetteServerEntry? {
        var cleaned = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return nil }
        while cleaned.hasSuffix("/") && cleaned.count > "https://a".count {
            cleaned.removeLast()
        }
        guard let comps = URLComponents(string: cleaned),
              let scheme = comps.scheme?.lowercased(),
              (scheme == "https" || scheme == "http"),
              let host = comps.host, !host.isEmpty else {
            return nil
        }
        let cleanedName = rawName?.trimmingCharacters(in: .whitespacesAndNewlines)
        return RemoteAnisetteServerEntry(
            name: (cleanedName?.isEmpty == false) ? cleanedName : nil,
            url: cleaned
        )
    }

    static func parseFlexibleCatalogJSON(_ data: Data) -> [RemoteAnisetteServerEntry] {
        guard let root = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) else {
            if let text = String(data: data, encoding: .utf8) {
                var lineEntries: [RemoteAnisetteServerEntry] = []
                var seen = Set<String>()
                for line in text.components(separatedBy: .newlines) {
                    if let entry = sanitizeCandidateEntry(rawURL: line, rawName: nil),
                       let key = OvernightAnisetteIdentityVault.normalizeServerKey(entry.url),
                       !seen.contains(key) {
                        seen.insert(key)
                        lineEntries.append(entry)
                    }
                }
                return lineEntries
            }
            return []
        }

        var collected: [RemoteAnisetteServerEntry] = []
        var seenKeys = Set<String>()

        func appendIfValid(url: String, name: String?) {
            guard let entry = sanitizeCandidateEntry(rawURL: url, rawName: name),
                  let key = OvernightAnisetteIdentityVault.normalizeServerKey(entry.url),
                  !seenKeys.contains(key) else { return }
            seenKeys.insert(key)
            collected.append(entry)
        }

        func walk(_ node: Any) {
            if let str = node as? String {
                appendIfValid(url: str, name: nil)
                return
            }
            if let arr = node as? [Any] {
                for element in arr {
                    walk(element)
                }
                return
            }
            if let dict = node as? [String: Any] {
                let directURLKeys = ["url", "address", "server", "endpoint", "link", "host", "uri", "anisette", "anisetteURL"]
                let directNameKeys = ["name", "title", "label", "ten", "note", "description"]
                var matchedDirectURL: String?
                for k in directURLKeys {
                    if let val = dict[k] as? String, !val.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        matchedDirectURL = val
                        break
                    }
                }
                if let urlVal = matchedDirectURL {
                    var matchedName: String?
                    for nk in directNameKeys {
                        if let nv = dict[nk] as? String, !nv.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            matchedName = nv
                            break
                        }
                    }
                    appendIfValid(url: urlVal, name: matchedName)
                    return
                }

                let containerKeys = ["servers", "maychu", "data", "list", "items", "urls", "anisetteServers", "endpoints"]
                var walkedKnownContainer = false
                for ck in containerKeys {
                    if let child = dict[ck] {
                        walkedKnownContainer = true
                        walk(child)
                    }
                }
                if !walkedKnownContainer {
                    for (k, v) in dict {
                        if let vStr = v as? String {
                            if vStr.lowercased().hasPrefix("http://") || vStr.lowercased().hasPrefix("https://") {
                                appendIfValid(url: vStr, name: k)
                            } else if k.lowercased().hasPrefix("http://") || k.lowercased().hasPrefix("https://") {
                                appendIfValid(url: k, name: vStr)
                            }
                        } else {
                            walk(v)
                        }
                    }
                }
            }
        }

        walk(root)
        return collected
    }

    @discardableResult
    func refreshFromGitHubForegroundOnly(force: Bool) async -> [RemoteAnisetteServerEntry] {
        // Tuyệt đối KHÔNG tải mạng khi đang trong phiên làm mới ngầm ban đêm / Phím tắt
        if OvernightRefreshBudgetClock.shared.isActive {
            return cachedEntries()
        }
        if !force && !shouldAutoRefreshNow() {
            return cachedEntries()
        }

        let taskToAwait: Task<[RemoteAnisetteServerEntry], Never> = {
            lock.lock()
            defer { lock.unlock() }
            if let existing = inFlightFetchTask {
                return existing
            }
            let task = Task<[RemoteAnisetteServerEntry], Never> {
                defer {
                    self.lock.lock()
                    self.inFlightFetchTask = nil
                    self.lock.unlock()
                }

                let cacheBuster = Int(Date().timeIntervalSince1970)
                let rawTarget = Self.convertToRawGitHubURLIfNeeded(Self.githubBlobURLString)
                let candidateEndpoints = [
                    "\(Self.githubRawURLString)?cb=\(cacheBuster)",
                    rawTarget,
                    Self.githubRawURLString
                ]

                let config = URLSessionConfiguration.ephemeral
                config.timeoutIntervalForRequest = 7.5
                config.timeoutIntervalForResource = 10.0
                config.waitsForConnectivity = false
                config.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
                let session = URLSession(configuration: config)
                defer { session.invalidateAndCancel() }

                for endpoint in candidateEndpoints {
                    guard let url = URL(string: endpoint) else { continue }
                    var req = URLRequest(url: url)
                    req.httpMethod = "GET"
                    req.timeoutInterval = 7.5
                    req.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
                    req.setValue("application/json, text/plain;q=0.9, */*;q=0.8", forHTTPHeaderField: "Accept")
                    req.setValue("no-cache, no-store, max-age=0", forHTTPHeaderField: "Cache-Control")
                    req.setValue("no-cache", forHTTPHeaderField: "Pragma")

                    do {
                        let (data, response) = try await session.data(for: req)
                        guard let http = response as? HTTPURLResponse,
                              (200...299).contains(http.statusCode),
                              !data.isEmpty else {
                            continue
                        }
                        let parsed = Self.parseFlexibleCatalogJSON(data)
                        guard !parsed.isEmpty else { continue }

                        let now = Date()
                        let payload = StoredCatalogPayload(
                            updatedAt: now,
                            sourceURL: Self.githubRawURLString,
                            entries: parsed
                        )
                        self.lock.lock()
                        self.lastForegroundSyncAttemptAt = now
                        self.persistUnlocked(payload)
                        self.lock.unlock()
                        return parsed
                    } catch {
                        continue
                    }
                }

                return self.cachedEntries()
            }
            inFlightFetchTask = task
            return task
        }()

        return await taskToAwait.value
    }
}

public final class OvernightRefreshBudgetClock: @unchecked Sendable {
    public static let shared = OvernightRefreshBudgetClock()

    public static let defaultStage1HardCeilingSeconds: TimeInterval = 23.2

    private let lock = NSLock()
    private var activeStartedAt: Date?
    private var activeDeadline: Date?

    private init() {}

    public func beginWindow(hardCeilingSeconds: TimeInterval = OvernightRefreshBudgetClock.defaultStage1HardCeilingSeconds) {
        let now = Date()
        lock.lock()
        activeStartedAt = now
        activeDeadline = now.addingTimeInterval(max(5.0, hardCeilingSeconds))
        lock.unlock()
    }

    public func endWindow() {
        lock.lock()
        activeStartedAt = nil
        activeDeadline = nil
        lock.unlock()
    }

    public func arm(budgetSeconds: TimeInterval = OvernightRefreshBudgetClock.defaultStage1HardCeilingSeconds) {
        beginWindow(hardCeilingSeconds: budgetSeconds)
    }

    public func disarm() {
        endWindow()
    }

    public var isActive: Bool {
        lock.lock()
        defer { lock.unlock() }
        guard let deadline = activeDeadline else { return false }
        return Date() < deadline.addingTimeInterval(10.0)
    }

    public var elapsedSeconds: TimeInterval? {
        lock.lock()
        defer { lock.unlock() }
        guard let started = activeStartedAt else { return nil }
        return max(0, Date().timeIntervalSince(started))
    }

    public var remainingSeconds: TimeInterval? {
        lock.lock()
        defer { lock.unlock() }
        guard let deadline = activeDeadline else { return nil }
        return deadline.timeIntervalSinceNow
    }

    public func hasAtLeast(_ minimumSeconds: TimeInterval) -> Bool {
        guard let remaining = remainingSeconds else { return true }
        return remaining >= minimumSeconds
    }

    public func clampedTimeout(_ preferred: TimeInterval, floor: TimeInterval = 0.75, safetyMargin: TimeInterval = 0.35) -> TimeInterval {
        let safeFloor = max(0.1, floor)
        guard let remaining = remainingSeconds else { return max(safeFloor, preferred) }
        let usable = max(safeFloor, remaining - safetyMargin)
        return max(safeFloor, min(preferred, usable))
    }

    public func clampedTimeout(ideal: TimeInterval, minimum: TimeInterval = 0.75, reserveAfter: TimeInterval = 0.35) -> TimeInterval {
        return clampedTimeout(ideal, floor: minimum, safetyMargin: reserveAfter)
    }
}

public enum AnisetteBackgroundFileProtection {
    public static func ensureUnlockedAccessibleDirectory(_ dirURL: URL) {
        let fm = FileManager.default
        if !fm.fileExists(atPath: dirURL.path) {
            try? fm.createDirectory(
                at: dirURL,
                withIntermediateDirectories: true,
                attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication]
            )
        } else {
            try? fm.setAttributes(
                [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
                ofItemAtPath: dirURL.path
            )
        }
    }

    public static func relaxProtectionRecursively(under rootURL: URL) {
        let fm = FileManager.default
        guard fm.fileExists(atPath: rootURL.path) else { return }
        try? fm.setAttributes(
            [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
            ofItemAtPath: rootURL.path
        )
        guard let enumerator = fm.enumerator(
            at: rootURL,
            includingPropertiesForKeys: [.isRegularFileKey, .isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else {
            return
        }
        for case let itemURL as URL in enumerator {
            try? fm.setAttributes(
                [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
                ofItemAtPath: itemURL.path
            )
        }
    }

    public static func relaxSideStoreIdentityDirectories() {
        let fm = FileManager.default
        if let appSupport = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first {
            ensureUnlockedAccessibleDirectory(appSupport)
            let sideStoreDir = appSupport.appendingPathComponent("SideStore", isDirectory: true)
            relaxProtectionRecursively(under: sideStoreDir)
        }
        if let docs = fm.urls(for: .documentDirectory, in: .userDomainMask).first {
            let sideSignCandidates = [
                docs.appendingPathComponent("SideSign", isDirectory: true),
                docs.appendingPathComponent("Anisette", isDirectory: true)
            ]
            for dir in sideSignCandidates where fm.fileExists(atPath: dir.path) {
                relaxProtectionRecursively(under: dir)
            }
        }
        if let library = fm.urls(for: .libraryDirectory, in: .userDomainMask).first {
            let candidates = [
                library.appendingPathComponent("SideSign", isDirectory: true),
                library.appendingPathComponent("Anisette", isDirectory: true),
                library.appendingPathComponent("Application Support", isDirectory: true)
            ]
            for dir in candidates where fm.fileExists(atPath: dir.path) {
                relaxProtectionRecursively(under: dir)
            }
        }
    }
}

private final class OvernightAnisetteIdentityVault: @unchecked Sendable {
    static let shared = OvernightAnisetteIdentityVault()

    struct ServerIdentityRecord: Codable, Equatable {
        var identifier: String
        var adiBlob: String?
        var updatedAt: Date?
        var lastAppleVerifiedAt: Date?
        var temporaryCooldownUntil: Date?
    }

    private struct Payload: Codable {
        var identifier: String?
        var adiBlob: String?
        var isVaultAuthoritative: Bool?
        var activeServerKey: String?
        var perServerRecords: [String: ServerIdentityRecord]?
        var hasMigratedLegacySingleSlot: Bool?
        var primaryGoldenByClientSig: [String: PortableGoldenIdentity]?
        var backupGoldenByClientSig: [String: PortableGoldenIdentity]?
        var cachedV3ClientMetaByServer: [String: CachedV3ServerClientMeta]?
        var serverScoresByServer: [String: PersistentServerScoreRecord]?
    }

    private let lock = NSLock()
    private var memoryCache: Payload?
    private let maxStoredServerRecords = 48

    static func normalizeServerKey(_ rawURL: String?) -> String? {
        guard let raw = rawURL?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty else {
            return nil
        }
        var lowered = raw.lowercased()
        while lowered.hasSuffix("/") && lowered.count > "https://a".count {
            lowered.removeLast()
        }
        if let comps = URLComponents(string: lowered),
           let scheme = comps.scheme,
           let host = comps.host {
            var rebuilt = "\(scheme)://\(host)"
            if let port = comps.port {
                let isDefaultPort = (scheme == "https" && port == 443) || (scheme == "http" && port == 80)
                if !isDefaultPort {
                    rebuilt += ":\(port)"
                }
            }
            let cleanedPath = comps.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            if !cleanedPath.isEmpty {
                rebuilt += "/\(cleanedPath)"
            }
            return rebuilt
        }
        return lowered
    }

    private var vaultURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("SideStore", isDirectory: true)
        AnisetteBackgroundFileProtection.ensureUnlockedAccessibleDirectory(dir)
        return dir.appendingPathComponent("anisette-identity-vault.json")
    }

    private func loadUnlocked() -> Payload {
        if let cached = memoryCache {
            return cached
        }
        let url = vaultURL
        guard let data = try? Data(contentsOf: url),
              let decoded = try? Foundation.JSONDecoder().decode(Payload.self, from: data) else {
            var empty = Payload()
            empty.perServerRecords = [:]
            memoryCache = empty
            return empty
        }
        var normalized = decoded
        if normalized.perServerRecords == nil {
            normalized.perServerRecords = [:]
        }
        if normalized.primaryGoldenByClientSig == nil {
            normalized.primaryGoldenByClientSig = [:]
        }
        if normalized.backupGoldenByClientSig == nil {
            normalized.backupGoldenByClientSig = [:]
        }
        if normalized.cachedV3ClientMetaByServer == nil {
            normalized.cachedV3ClientMetaByServer = [:]
        }
        if normalized.serverScoresByServer == nil {
            normalized.serverScoresByServer = [:]
        }
        if normalized.primaryGoldenByClientSig?.isEmpty == true,
           let records = normalized.perServerRecords {
            Self.seedGoldenPoolFromExistingRecordsUnlocked(&normalized, records: records)
        }
        memoryCache = normalized
        return normalized
    }

    static func normalizeClientSignature(_ rawClientInfo: String?) -> String {
        let trimmed = (rawClientInfo ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return "default-v3-client"
        }
        return trimmed.lowercased()
    }

    private static func seedGoldenPoolFromExistingRecordsUnlocked(
        _ payload: inout Payload,
        records: [String: ServerIdentityRecord]
    ) {
        let validEntries = records
            .compactMap { (serverKey, rec) -> (String, ServerIdentityRecord)? in
                guard let blob = rec.adiBlob, !blob.isEmpty, Self.parseUUID(rec.identifier) != nil else {
                    return nil
                }
                return (serverKey, rec)
            }
            .sorted { lhs, rhs in
                let lDate = lhs.1.lastAppleVerifiedAt ?? lhs.1.updatedAt ?? .distantPast
                let rDate = rhs.1.lastAppleVerifiedAt ?? rhs.1.updatedAt ?? .distantPast
                return lDate > rDate
            }

        guard let first = validEntries.first else { return }
        let firstSig = payload.cachedV3ClientMetaByServer?[first.0]
            .map { Self.normalizeClientSignature($0.clientInfo) } ?? "default-v3-client"

        var primaryMap = payload.primaryGoldenByClientSig ?? [:]
        primaryMap[firstSig] = PortableGoldenIdentity(
            identifier: first.1.identifier,
            adiBlob: first.1.adiBlob!,
            clientInfoSignature: firstSig,
            sourceServerKey: first.0,
            updatedAt: first.1.updatedAt ?? Date(),
            lastAppleVerifiedAt: first.1.lastAppleVerifiedAt,
            temporaryCooldownUntil: first.1.temporaryCooldownUntil
        )
        payload.primaryGoldenByClientSig = primaryMap

        if let second = validEntries.dropFirst().first(where: { $0.1.identifier.lowercased() != first.1.identifier.lowercased() }) {
            let secondSig = payload.cachedV3ClientMetaByServer?[second.0]
                .map { Self.normalizeClientSignature($0.clientInfo) } ?? firstSig
            var backupMap = payload.backupGoldenByClientSig ?? [:]
            backupMap[secondSig] = PortableGoldenIdentity(
                identifier: second.1.identifier,
                adiBlob: second.1.adiBlob!,
                clientInfoSignature: secondSig,
                sourceServerKey: second.0,
                updatedAt: second.1.updatedAt ?? Date(),
                lastAppleVerifiedAt: second.1.lastAppleVerifiedAt,
                temporaryCooldownUntil: second.1.temporaryCooldownUntil
            )
            payload.backupGoldenByClientSig = backupMap
        }
    }

    private func promoteBlobIntoGoldenPoolUnlocked(
        _ current: inout Payload,
        serverKey: String?,
        identifier: String,
        adiBlob: String,
        clientInfo: String?,
        appleVerified: Bool
    ) {
        guard !identifier.isEmpty, !adiBlob.isEmpty, Self.parseUUID(identifier) != nil else { return }
        let resolvedClientInfo = clientInfo ?? serverKey.flatMap { current.cachedV3ClientMetaByServer?[$0]?.clientInfo }
        let sig = Self.normalizeClientSignature(resolvedClientInfo)
        let now = Date()

        var primaryMap = current.primaryGoldenByClientSig ?? [:]
        var backupMap = current.backupGoldenByClientSig ?? [:]

        let candidate = PortableGoldenIdentity(
            identifier: identifier,
            adiBlob: adiBlob,
            clientInfoSignature: sig,
            sourceServerKey: serverKey,
            updatedAt: now,
            lastAppleVerifiedAt: appleVerified ? now : primaryMap[sig]?.lastAppleVerifiedAt,
            temporaryCooldownUntil: nil
        )

        if let existingPrimary = primaryMap[sig] {
            if existingPrimary.identifier.lowercased() == identifier.lowercased() {
                var updated = existingPrimary
                updated.adiBlob = adiBlob
                updated.updatedAt = now
                if let serverKey { updated.sourceServerKey = serverKey }
                if appleVerified {
                    updated.lastAppleVerifiedAt = now
                    updated.temporaryCooldownUntil = nil
                }
                primaryMap[sig] = updated
            } else if existingPrimary.isInAppleCooldown || appleVerified {
                if !existingPrimary.isInAppleCooldown {
                    backupMap[sig] = existingPrimary
                }
                primaryMap[sig] = candidate
            } else if backupMap[sig] == nil || backupMap[sig]?.isInAppleCooldown == true || backupMap[sig]?.identifier.lowercased() == identifier.lowercased() {
                backupMap[sig] = candidate
            }
        } else {
            primaryMap[sig] = candidate
        }

        current.primaryGoldenByClientSig = primaryMap
        current.backupGoldenByClientSig = backupMap
    }

    private func pruneRecordsIfNeeded(_ records: inout [String: ServerIdentityRecord], protectedKey: String?) {
        guard records.count > maxStoredServerRecords else { return }
        let sortedKeys = records.keys.sorted { lhs, rhs in
            if lhs == protectedKey { return false }
            if rhs == protectedKey { return true }
            let lRec = records[lhs]
            let rRec = records[rhs]
            let lHasBlob = (lRec?.adiBlob?.isEmpty == false)
            let rHasBlob = (rRec?.adiBlob?.isEmpty == false)
            if lHasBlob != rHasBlob {
                return !lHasBlob && rHasBlob
            }
            let lDate = lRec?.lastAppleVerifiedAt ?? lRec?.updatedAt ?? .distantPast
            let rDate = rRec?.lastAppleVerifiedAt ?? rRec?.updatedAt ?? .distantPast
            return lDate < rDate
        }
        let overflow = records.count - maxStoredServerRecords
        for key in sortedKeys.prefix(max(0, overflow)) where key != protectedKey {
            records.removeValue(forKey: key)
        }
    }

    private func persistUnlocked(_ payload: Payload) {
        memoryCache = payload
        guard let data = try? Foundation.JSONEncoder().encode(payload) else { return }
        let url = vaultURL
        try? data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        try? FileManager.default.setAttributes(
            [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
            ofItemAtPath: url.path
        )
    }

    private func migrateLegacySlotIfNeededUnlocked(
        _ current: inout Payload,
        fallbackServerURL: String?,
        keychainIdentifier: String?,
        keychainAdiBlob: String?
    ) -> Bool {
        guard current.hasMigratedLegacySingleSlot != true else { return false }
        let dirty = true
        current.hasMigratedLegacySingleSlot = true

        let legacyId: String? = {
            if let vId = current.identifier, !vId.isEmpty { return vId }
            if let kcId = keychainIdentifier, !kcId.isEmpty { return kcId }
            return nil
        }()

        let legacyBlob: String? = {
            if let vBlob = current.adiBlob, !vBlob.isEmpty { return vBlob }
            if current.isVaultAuthoritative != true, let kcBlob = keychainAdiBlob, !kcBlob.isEmpty {
                return kcBlob
            }
            return nil
        }()

        if let legacyId, Self.parseUUID(legacyId) != nil {
            if current.identifier == nil {
                current.identifier = legacyId
            }
            if current.adiBlob == nil, let legacyBlob {
                current.adiBlob = legacyBlob
            }
            if let serverKey = Self.normalizeServerKey(fallbackServerURL) ?? current.activeServerKey {
                var map = current.perServerRecords ?? [:]
                if map[serverKey] == nil {
                    map[serverKey] = ServerIdentityRecord(
                        identifier: legacyId,
                        adiBlob: legacyBlob,
                        updatedAt: Date(),
                        lastAppleVerifiedAt: legacyBlob != nil ? Date() : nil,
                        temporaryCooldownUntil: nil
                    )
                    current.perServerRecords = map
                }
                if current.activeServerKey == nil {
                    current.activeServerKey = serverKey
                }
            }
        }

        if current.isVaultAuthoritative != true {
            current.isVaultAuthoritative = true
        }
        return dirty
    }

    func readIdentifier(keychainValue: String?) -> String? {
        var healKeychainTo: String?
        let resolved: String? = {
            lock.lock()
            defer { lock.unlock() }
            var current = loadUnlocked()

            if let activeKey = current.activeServerKey,
               let rec = current.perServerRecords?[activeKey],
               !rec.identifier.isEmpty {
                if let kc = keychainValue, kc != rec.identifier {
                    healKeychainTo = rec.identifier
                }
                return rec.identifier
            }

            if let vaultId = current.identifier, !vaultId.isEmpty {
                if current.isVaultAuthoritative != true {
                    current.isVaultAuthoritative = true
                    persistUnlocked(current)
                }
                if let kc = keychainValue, kc != vaultId {
                    healKeychainTo = vaultId
                }
                return vaultId
            }

            if let kc = keychainValue, !kc.isEmpty {
                current.identifier = kc
                current.isVaultAuthoritative = true
                persistUnlocked(current)
                return kc
            }
            return nil
        }()

        if let target = healKeychainTo {
            Keychain.shared.identifier = target
        }
        return resolved
    }

    func writeIdentifier(_ newValue: String?) {
        lock.lock()
        defer { lock.unlock() }
        var current = loadUnlocked()
        var changed = false

        if current.identifier != newValue || current.isVaultAuthoritative != true {
            current.identifier = newValue
            current.isVaultAuthoritative = true
            changed = true
        }
        if let activeKey = current.activeServerKey,
           let newValue, !newValue.isEmpty {
            var map = current.perServerRecords ?? [:]
            var rec = map[activeKey] ?? ServerIdentityRecord(identifier: newValue, adiBlob: nil, updatedAt: Date(), lastAppleVerifiedAt: nil, temporaryCooldownUntil: nil)
            if rec.identifier != newValue {
                rec.identifier = newValue
                rec.updatedAt = Date()
                map[activeKey] = rec
                current.perServerRecords = map
                changed = true
            }
        }
        if changed {
            persistUnlocked(current)
        }
    }

    func readAdiBlob(keychainValue: String?) -> String? {
        var healKeychainTo: String?
        let resolved: String? = {
            lock.lock()
            defer { lock.unlock() }
            var current = loadUnlocked()

            if let activeKey = current.activeServerKey,
               let rec = current.perServerRecords?[activeKey] {
                if let blob = rec.adiBlob, !blob.isEmpty {
                    if let kc = keychainValue, kc != blob {
                        healKeychainTo = blob
                    }
                    return blob
                }
                return nil
            }

            if let vaultBlob = current.adiBlob, !vaultBlob.isEmpty {
                if current.isVaultAuthoritative != true {
                    current.isVaultAuthoritative = true
                    persistUnlocked(current)
                }
                if let kc = keychainValue, kc != vaultBlob {
                    healKeychainTo = vaultBlob
                }
                return vaultBlob
            }

            if current.isVaultAuthoritative == true {
                return nil
            }

            if let kc = keychainValue, !kc.isEmpty {
                current.adiBlob = kc
                current.isVaultAuthoritative = true
                persistUnlocked(current)
                return kc
            }
            return nil
        }()

        if let target = healKeychainTo {
            Keychain.shared.adiPb = target
        }
        return resolved
    }

    func writeAdiBlob(_ newValue: String?) {
        lock.lock()
        defer { lock.unlock() }
        var current = loadUnlocked()
        var changed = false

        if current.adiBlob != newValue || current.isVaultAuthoritative != true {
            current.adiBlob = newValue
            current.isVaultAuthoritative = true
            changed = true
        }
        if let activeKey = current.activeServerKey {
            var map = current.perServerRecords ?? [:]
            if var rec = map[activeKey] {
                if rec.adiBlob != newValue {
                    rec.adiBlob = newValue
                    rec.updatedAt = Date()
                    map[activeKey] = rec
                    current.perServerRecords = map
                    changed = true
                }
            } else if let newValue, !newValue.isEmpty {
                let idStr = current.identifier ?? UUID().uuidString
                map[activeKey] = ServerIdentityRecord(
                    identifier: idStr,
                    adiBlob: newValue,
                    updatedAt: Date(),
                    lastAppleVerifiedAt: nil,
                    temporaryCooldownUntil: nil
                )
                current.perServerRecords = map
                changed = true
            }
        }
        if changed {
            persistUnlocked(current)
        }
    }

    func atomicSnapshot(
        forServerURL rawServerURL: String?,
        activateAsCurrent: Bool,
        keychainIdentifier: String?,
        keychainAdiBlob: String?
    ) -> (identifier: UUID, adiBlob: Data?) {
        var syncKeychainId: String?
        var syncKeychainBlob: String??

        let pair: (UUID, Data?) = {
            lock.lock()
            defer { lock.unlock() }
            var current = loadUnlocked()
            let menuURL = UserDefaults.standard.menuAnisetteURL.trimmingCharacters(in: .whitespacesAndNewlines)
            let legacyDefaultServer = menuURL.isEmpty ? UserDefaults.standard.string(forKey: "anisetteServer") : menuURL
            var dirty = migrateLegacySlotIfNeededUnlocked(
                &current,
                fallbackServerURL: rawServerURL ?? legacyDefaultServer,
                keychainIdentifier: keychainIdentifier,
                keychainAdiBlob: keychainAdiBlob
            )

            let resolvedServerKey = Self.normalizeServerKey(rawServerURL) ?? current.activeServerKey

            if let serverKey = resolvedServerKey {
                var map = current.perServerRecords ?? [:]
                if let existing = map[serverKey],
                   let parsedUUID = Self.parseUUID(existing.identifier) {
                    if activateAsCurrent {
                        if current.activeServerKey != serverKey {
                            current.activeServerKey = serverKey
                            dirty = true
                        }
                        if current.identifier != existing.identifier {
                            current.identifier = existing.identifier
                            dirty = true
                        }
                        if current.adiBlob != existing.adiBlob {
                            current.adiBlob = existing.adiBlob
                            dirty = true
                        }
                        if keychainIdentifier != existing.identifier {
                            syncKeychainId = existing.identifier
                        }
                        if keychainAdiBlob != existing.adiBlob {
                            syncKeychainBlob = .some(existing.adiBlob)
                        }
                    }
                    if dirty {
                        persistUnlocked(current)
                    }
                    let blobData = existing.adiBlob.flatMap { Data(base64Encoded: $0) }
                    return (parsedUUID, blobData)
                } else {
                    let freshUUID = UUID()
                    let freshRecord = ServerIdentityRecord(
                        identifier: freshUUID.uuidString,
                        adiBlob: nil,
                        updatedAt: Date(),
                        lastAppleVerifiedAt: nil,
                        temporaryCooldownUntil: nil
                    )
                    map[serverKey] = freshRecord
                    pruneRecordsIfNeeded(&map, protectedKey: serverKey)
                    current.perServerRecords = map
                    if activateAsCurrent {
                        current.activeServerKey = serverKey
                        current.identifier = freshUUID.uuidString
                        current.adiBlob = nil
                        syncKeychainId = freshUUID.uuidString
                        syncKeychainBlob = .some(nil)
                    }
                    current.isVaultAuthoritative = true
                    persistUnlocked(current)
                    return (freshUUID, nil)
                }
            }

            let rawId: String?
            if let vId = current.identifier, !vId.isEmpty {
                rawId = vId
                if let kcId = keychainIdentifier, kcId != vId {
                    syncKeychainId = vId
                }
            } else if let kcId = keychainIdentifier, !kcId.isEmpty {
                current.identifier = kcId
                dirty = true
                rawId = kcId
            } else {
                rawId = nil
            }

            let resolvedUUID: UUID
            if let str = rawId, let parsed = Self.parseUUID(str) {
                resolvedUUID = parsed
            } else {
                let fresh = UUID()
                current.identifier = fresh.uuidString
                syncKeychainId = fresh.uuidString
                dirty = true
                resolvedUUID = fresh
            }

            let rawBlobString: String?
            if let vBlob = current.adiBlob, !vBlob.isEmpty {
                rawBlobString = vBlob
                if keychainAdiBlob != vBlob {
                    syncKeychainBlob = .some(vBlob)
                }
            } else if current.isVaultAuthoritative == true {
                rawBlobString = nil
            } else if let kcBlob = keychainAdiBlob, !kcBlob.isEmpty {
                current.adiBlob = kcBlob
                dirty = true
                rawBlobString = kcBlob
            } else {
                rawBlobString = nil
            }

            if current.isVaultAuthoritative != true {
                current.isVaultAuthoritative = true
                dirty = true
            }
            if dirty {
                persistUnlocked(current)
            }

            let blobData = rawBlobString.flatMap { Data(base64Encoded: $0) }
            return (resolvedUUID, blobData)
        }()

        if let targetId = syncKeychainId {
            Keychain.shared.identifier = targetId
        }
        if let wrappedBlob = syncKeychainBlob {
            Keychain.shared.adiPb = wrappedBlob
        }
        return pair
    }

    func atomicCommit(
        forServerURL rawServerURL: String?,
        identifier: UUID,
        newAdiBlob: Data?,
        clearExistingBlobIfNil: Bool,
        syncAsActiveLegacySlot: Bool
    ) {
        let idStr = identifier.uuidString
        let encodedBlob = newAdiBlob?.base64EncodedString()
        var finalBlobToSync: String?
        var shouldSyncBlob = false
        var shouldSyncIdentifier = false

        lock.lock()
        var current = loadUnlocked()
        var changed = false
        let resolvedServerKey = Self.normalizeServerKey(rawServerURL) ?? current.activeServerKey

        if let serverKey = resolvedServerKey {
            var map = current.perServerRecords ?? [:]
            var rec = map[serverKey] ?? ServerIdentityRecord(
                identifier: idStr,
                adiBlob: nil,
                updatedAt: Date(),
                lastAppleVerifiedAt: nil,
                temporaryCooldownUntil: nil
            )
            if rec.identifier != idStr {
                rec.identifier = idStr
                changed = true
            }
            if let blobStr = encodedBlob, !blobStr.isEmpty {
                if rec.adiBlob != blobStr {
                    rec.adiBlob = blobStr
                    changed = true
                }
            } else if clearExistingBlobIfNil {
                if rec.adiBlob != nil {
                    rec.adiBlob = nil
                    changed = true
                }
            }
            rec.updatedAt = Date()
            map[serverKey] = rec
            pruneRecordsIfNeeded(&map, protectedKey: serverKey)
            current.perServerRecords = map
            if let blobStr = encodedBlob, !blobStr.isEmpty {
                promoteBlobIntoGoldenPoolUnlocked(
                    &current,
                    serverKey: serverKey,
                    identifier: idStr,
                    adiBlob: blobStr,
                    clientInfo: nil,
                    appleVerified: false
                )
            }
            changed = true

            if syncAsActiveLegacySlot {
                current.activeServerKey = serverKey
                current.identifier = idStr
                current.adiBlob = rec.adiBlob
                shouldSyncIdentifier = true
                finalBlobToSync = rec.adiBlob
                shouldSyncBlob = true
            }
        } else {
            if current.identifier != idStr {
                current.identifier = idStr
                changed = true
            }
            shouldSyncIdentifier = true
            if let blobStr = encodedBlob {
                if current.adiBlob != blobStr {
                    current.adiBlob = blobStr
                    changed = true
                }
                finalBlobToSync = blobStr
                shouldSyncBlob = true
            } else if clearExistingBlobIfNil {
                if current.adiBlob != nil {
                    current.adiBlob = nil
                    changed = true
                }
                finalBlobToSync = nil
                shouldSyncBlob = true
            }
        }

        if current.isVaultAuthoritative != true {
            current.isVaultAuthoritative = true
            changed = true
        }
        if changed {
            persistUnlocked(current)
        }
        lock.unlock()

        if shouldSyncIdentifier {
            Keychain.shared.identifier = idStr
        }
        if shouldSyncBlob {
            Keychain.shared.adiPb = finalBlobToSync
        }
    }

    func hasProvisionedAdiBlob(forServerURL rawServerURL: String) -> Bool {
        guard let key = Self.normalizeServerKey(rawServerURL) else { return false }
        lock.lock()
        defer { lock.unlock() }
        var current = loadUnlocked()
        if current.hasMigratedLegacySingleSlot != true {
            let menuURL = UserDefaults.standard.menuAnisetteURL.trimmingCharacters(in: .whitespacesAndNewlines)
            let legacyDefaultServer = menuURL.isEmpty ? UserDefaults.standard.string(forKey: "anisetteServer") : menuURL
            let dirty = migrateLegacySlotIfNeededUnlocked(
                &current,
                fallbackServerURL: legacyDefaultServer,
                keychainIdentifier: Keychain.shared.identifier,
                keychainAdiBlob: Keychain.shared.adiPb
            )
            if dirty {
                persistUnlocked(current)
            }
        }
        guard let blob = current.perServerRecords?[key]?.adiBlob else { return false }
        return !blob.isEmpty
    }

    func summary(forServerURL rawServerURL: String) -> ServerAnisetteIdentitySummary? {
        guard let key = Self.normalizeServerKey(rawServerURL) else { return nil }
        lock.lock()
        defer { lock.unlock() }
        let current = loadUnlocked()
        guard let rec = current.perServerRecords?[key],
              let uuid = Self.parseUUID(rec.identifier) else {
            return nil
        }
        return ServerAnisetteIdentitySummary(
            normalizedServerURL: key,
            identifier: uuid,
            hasAdiBlob: (rec.adiBlob?.isEmpty == false),
            updatedAt: rec.updatedAt,
            lastAppleVerifiedAt: rec.lastAppleVerifiedAt,
            temporaryCooldownUntil: rec.temporaryCooldownUntil
        )
    }

    func allProvisionedServerSummaries() -> [ServerAnisetteIdentitySummary] {
        lock.lock()
        defer { lock.unlock() }
        let current = loadUnlocked()
        guard let map = current.perServerRecords else { return [] }
        var list: [ServerAnisetteIdentitySummary] = []
        list.reserveCapacity(map.count)
        for (key, rec) in map {
            guard let uuid = Self.parseUUID(rec.identifier) else { continue }
            list.append(
                ServerAnisetteIdentitySummary(
                    normalizedServerURL: key,
                    identifier: uuid,
                    hasAdiBlob: (rec.adiBlob?.isEmpty == false),
                    updatedAt: rec.updatedAt,
                    lastAppleVerifiedAt: rec.lastAppleVerifiedAt,
                    temporaryCooldownUntil: rec.temporaryCooldownUntil
                )
            )
        }
        return list
    }

    func markAppleVerified(forServerURL rawServerURL: String) {
        guard let key = Self.normalizeServerKey(rawServerURL) else { return }
        lock.lock()
        defer { lock.unlock() }
        var current = loadUnlocked()
        let now = Date()
        if var rec = current.perServerRecords?[key] {
            rec.lastAppleVerifiedAt = now
            rec.temporaryCooldownUntil = nil
            current.perServerRecords?[key] = rec
            if let blob = rec.adiBlob, !blob.isEmpty {
                promoteBlobIntoGoldenPoolUnlocked(
                    &current,
                    serverKey: key,
                    identifier: rec.identifier,
                    adiBlob: blob,
                    clientInfo: current.cachedV3ClientMetaByServer?[key]?.clientInfo,
                    appleVerified: true
                )
            }
        }
        var scores = current.serverScoresByServer ?? [:]
        var scoreRec = scores[key] ?? PersistentServerScoreRecord()
        scoreRec.detectedProtocol = "v3"
        scoreRec.appleApprovedCount += 1
        scoreRec.lastAppleVerifiedAt = now
        scoreRec.lastSuccessAt = now
        scoreRec.shortAppleCooldownUntil = nil
        scoreRec.lastRealOTPProbeAlive = true
        scoreRec.lastRealOTPProbeAt = now
        scoreRec.lastRealOTPProbeReason = nil
        scoreRec.reliabilityScore = min(100.0, max(65.0, scoreRec.reliabilityScore) + 18.0)
        scores[key] = scoreRec
        current.serverScoresByServer = scores
        persistUnlocked(current)
    }

    func markAppleCooldown(forServerURL rawServerURL: String, durationSeconds: TimeInterval) {
        guard let key = Self.normalizeServerKey(rawServerURL) else { return }
        lock.lock()
        defer { lock.unlock() }
        var current = loadUnlocked()
        let clampedCooldown = min(max(60, durationSeconds), 2700) // Tối đa 45 phút, KHÔNG giam qua ngày
        let until = Date().addingTimeInterval(clampedCooldown)
        if var rec = current.perServerRecords?[key] {
            rec.temporaryCooldownUntil = until
            current.perServerRecords?[key] = rec
        }
        var scores = current.serverScoresByServer ?? [:]
        var scoreRec = scores[key] ?? PersistentServerScoreRecord()
        scoreRec.shortAppleCooldownUntil = until
        scoreRec.reliabilityScore = max(12.0, scoreRec.reliabilityScore - 18.0)
        scores[key] = scoreRec
        current.serverScoresByServer = scores
        persistUnlocked(current)
    }

    func resolvePortableIdentity(
        forServerURL rawServerURL: String,
        clientInfo: String?,
        preferredSlot: GoldenAnisetteSlot
    ) -> (identifier: UUID, adiBlob: Data?, usedPortableGolden: Bool) {
        let serverKey = Self.normalizeServerKey(rawServerURL)
        let sig = Self.normalizeClientSignature(clientInfo)

        lock.lock()
        defer { lock.unlock() }
        var current = loadUnlocked()

        let pickFromGoldenMap: ([String: PortableGoldenIdentity]?) -> PortableGoldenIdentity? = { map in
            guard let map, !map.isEmpty else { return nil }
            if let exact = map[sig], !exact.isInAppleCooldown, exact.parsedUUID != nil, exact.decodedAdiData != nil {
                return exact
            }
            if let fallbackDefault = map["default-v3-client"], !fallbackDefault.isInAppleCooldown, fallbackDefault.parsedUUID != nil, fallbackDefault.decodedAdiData != nil {
                return fallbackDefault
            }
            return map.values
                .filter { !$0.isInAppleCooldown && $0.parsedUUID != nil && $0.decodedAdiData != nil }
                .sorted { ($0.lastAppleVerifiedAt ?? $0.updatedAt) > ($1.lastAppleVerifiedAt ?? $1.updatedAt) }
                .first
        }

        let now = Date()
        let coolingIdentifiersLower: Set<String> = {
            var set = Set<String>()
            for entry in (current.primaryGoldenByClientSig?.values.map { $0 } ?? []) where entry.isInAppleCooldown {
                set.insert(entry.identifier.lowercased())
            }
            for entry in (current.backupGoldenByClientSig?.values.map { $0 } ?? []) where entry.isInAppleCooldown {
                set.insert(entry.identifier.lowercased())
            }
            for rec in (current.perServerRecords?.values.map { $0 } ?? []) {
                if let until = rec.temporaryCooldownUntil, until > now {
                    set.insert(rec.identifier.lowercased())
                }
            }
            return set
        }()

        let primaryActiveIDLower = pickFromGoldenMap(current.primaryGoldenByClientSig)?.identifier.lowercased()

        if preferredSlot == .backup {
            if let backupHit = pickFromGoldenMap(current.backupGoldenByClientSig),
               backupHit.identifier.lowercased() != primaryActiveIDLower,
               !coolingIdentifiersLower.contains(backupHit.identifier.lowercased()),
               let uuid = backupHit.parsedUUID,
               let data = backupHit.decodedAdiData {
                return (uuid, data, true)
            }
            if let records = current.perServerRecords,
               let distinctDonor = records.values
                .filter({ rec in
                    guard rec.adiBlob?.isEmpty == false, Self.parseUUID(rec.identifier) != nil else { return false }
                    if let until = rec.temporaryCooldownUntil, until > now { return false }
                    let lower = rec.identifier.lowercased()
                    return lower != primaryActiveIDLower && !coolingIdentifiersLower.contains(lower)
                })
                .sorted(by: { ($0.lastAppleVerifiedAt ?? $0.updatedAt ?? .distantPast) > ($1.lastAppleVerifiedAt ?? $1.updatedAt ?? .distantPast) })
                .first,
               let uuid = Self.parseUUID(distinctDonor.identifier),
               let blobStr = distinctDonor.adiBlob,
               let data = Data(base64Encoded: blobStr) {
                return (uuid, data, true)
            }
            // Không có khóa backup độc lập sạch -> cấp UUID mới để không nạp trùng lại khóa .primary vừa bị từ chối!
            return (UUID(), nil, false)
        }

        // Ưu tiên 1: Chìa khóa Vàng dùng chung (Primary)
        if let primaryHit = pickFromGoldenMap(current.primaryGoldenByClientSig),
           !coolingIdentifiersLower.contains(primaryHit.identifier.lowercased()),
           let uuid = primaryHit.parsedUUID,
           let data = primaryHit.decodedAdiData {
            return (uuid, data, true)
        }

        // Ưu tiên 2: Nếu máy chủ này đã có sẵn adi.pb riêng hợp lệ (và không đang bị Apple phạt cooldown)
        if let serverKey,
           let rec = current.perServerRecords?[serverKey],
           (rec.temporaryCooldownUntil == nil || rec.temporaryCooldownUntil! <= now),
           !coolingIdentifiersLower.contains(rec.identifier.lowercased()),
           let uuid = Self.parseUUID(rec.identifier),
           let blobStr = rec.adiBlob,
           let blobData = Data(base64Encoded: blobStr) {
            return (uuid, blobData, false)
        }

        // Ưu tiên 3: Quét bất kỳ adi.pb sống nào chưa bị phạt từ 13 máy chủ để mượn làm Chìa khóa Vàng
        if let records = current.perServerRecords {
            if let donor = records.values
                .filter({ rec in
                    guard rec.adiBlob?.isEmpty == false, Self.parseUUID(rec.identifier) != nil else { return false }
                    if let until = rec.temporaryCooldownUntil, until > now { return false }
                    return !coolingIdentifiersLower.contains(rec.identifier.lowercased())
                })
                .sorted(by: { ($0.lastAppleVerifiedAt ?? $0.updatedAt ?? .distantPast) > ($1.lastAppleVerifiedAt ?? $1.updatedAt ?? .distantPast) })
                .first,
               let uuid = Self.parseUUID(donor.identifier),
               let blobStr = donor.adiBlob,
               let data = Data(base64Encoded: blobStr) {
                return (uuid, data, true)
            }
        }

        // Cuối cùng: Chưa có bất kỳ adi.pb nào trên máy -> cấp UUID để provision mới
        if let serverKey,
           let existing = current.perServerRecords?[serverKey],
           let uuid = Self.parseUUID(existing.identifier) {
            return (uuid, nil, false)
        }
        let freshUUID = UUID()
        if let serverKey {
            var map = current.perServerRecords ?? [:]
            map[serverKey] = ServerIdentityRecord(
                identifier: freshUUID.uuidString,
                adiBlob: nil,
                updatedAt: Date(),
                lastAppleVerifiedAt: nil,
                temporaryCooldownUntil: nil
            )
            current.perServerRecords = map
            persistUnlocked(current)
        }
        return (freshUUID, nil, false)
    }

    func storeGoldenIdentity(
        slot: GoldenAnisetteSlot,
        identifier: UUID,
        adiBlob: Data,
        clientInfo: String?,
        sourceServerURL: String?,
        appleVerified: Bool
    ) {
        let blobStr = adiBlob.base64EncodedString()
        guard !blobStr.isEmpty else { return }
        let sig = Self.normalizeClientSignature(clientInfo)
        let serverKey = Self.normalizeServerKey(sourceServerURL)
        let now = Date()

        lock.lock()
        defer { lock.unlock() }
        var current = loadUnlocked()

        let entry = PortableGoldenIdentity(
            identifier: identifier.uuidString,
            adiBlob: blobStr,
            clientInfoSignature: sig,
            sourceServerKey: serverKey,
            updatedAt: now,
            lastAppleVerifiedAt: appleVerified ? now : nil,
            temporaryCooldownUntil: nil
        )

        switch slot {
        case .primary:
            var primaryMap = current.primaryGoldenByClientSig ?? [:]
            if let old = primaryMap[sig],
               old.identifier.lowercased() != identifier.uuidString.lowercased(),
               !old.isInAppleCooldown {
                var backupMap = current.backupGoldenByClientSig ?? [:]
                if backupMap[sig] == nil {
                    backupMap[sig] = old
                    current.backupGoldenByClientSig = backupMap
                }
            }
            primaryMap[sig] = entry
            current.primaryGoldenByClientSig = primaryMap
        case .backup:
            var backupMap = current.backupGoldenByClientSig ?? [:]
            backupMap[sig] = entry
            current.backupGoldenByClientSig = backupMap
        }
        persistUnlocked(current)
    }

    func hasReadyGoldenIdentity(slot: GoldenAnisetteSlot, clientInfo: String? = nil) -> Bool {
        let sig = Self.normalizeClientSignature(clientInfo)
        lock.lock()
        defer { lock.unlock() }
        let current = loadUnlocked()
        if slot == .backup {
            let primaryIDs: Set<String> = {
                guard let primaryMap = current.primaryGoldenByClientSig else { return [] }
                return Set(primaryMap.values.map { $0.identifier.lowercased() })
            }()
            if let backupMap = current.backupGoldenByClientSig {
                if let exact = backupMap[sig],
                   !exact.isInAppleCooldown,
                   exact.decodedAdiData != nil,
                   !primaryIDs.contains(exact.identifier.lowercased()) {
                    return true
                }
                if backupMap.values.contains(where: {
                    !$0.isInAppleCooldown && $0.decodedAdiData != nil && !primaryIDs.contains($0.identifier.lowercased())
                }) {
                    return true
                }
            }
            let now = Date()
            guard let records = current.perServerRecords else { return false }
            return records.values.contains { rec in
                guard rec.adiBlob?.isEmpty == false, Self.parseUUID(rec.identifier) != nil else { return false }
                if let until = rec.temporaryCooldownUntil, until > now { return false }
                return !primaryIDs.contains(rec.identifier.lowercased())
            }
        }
        guard let map = current.primaryGoldenByClientSig, !map.isEmpty else { return false }
        if let exact = map[sig], !exact.isInAppleCooldown, exact.decodedAdiData != nil {
            return true
        }
        return map.values.contains { !$0.isInAppleCooldown && $0.decodedAdiData != nil }
    }

    func markGoldenSlotCooldownAndRotateIfPossible(slot: GoldenAnisetteSlot, clientInfo: String?, durationSeconds: TimeInterval = 1800) {
        let sig = Self.normalizeClientSignature(clientInfo)
        let until = Date().addingTimeInterval(min(max(60, durationSeconds), 2700))
        lock.lock()
        defer { lock.unlock() }
        var current = loadUnlocked()
        switch slot {
        case .primary:
            var primaryMap = current.primaryGoldenByClientSig ?? [:]
            if var target = primaryMap[sig] {
                target.temporaryCooldownUntil = until
                primaryMap[sig] = target
            } else {
                for key in primaryMap.keys {
                    primaryMap[key]?.temporaryCooldownUntil = until
                }
            }
            // Không tự chép đè backup sang primary tại đây để giữ nguyên 2 khoang độc lập cho Pha B xoay sang .backup sạch!
            current.primaryGoldenByClientSig = primaryMap
        case .backup:
            var backupMap = current.backupGoldenByClientSig ?? [:]
            if var target = backupMap[sig] {
                target.temporaryCooldownUntil = until
                backupMap[sig] = target
            } else {
                for key in backupMap.keys {
                    backupMap[key]?.temporaryCooldownUntil = until
                }
            }
            current.backupGoldenByClientSig = backupMap
        }
        persistUnlocked(current)
    }

    func cachedV3ClientMeta(forServerURL rawServerURL: String) -> CachedV3ServerClientMeta? {
        guard let key = Self.normalizeServerKey(rawServerURL) else { return nil }
        lock.lock()
        defer { lock.unlock() }
        let current = loadUnlocked()
        return current.cachedV3ClientMetaByServer?[key]
    }

    func saveCachedV3ClientMeta(_ meta: CachedV3ServerClientMeta, forServerURL rawServerURL: String) {
        guard let key = Self.normalizeServerKey(rawServerURL),
              !meta.clientInfo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        lock.lock()
        defer { lock.unlock() }
        var current = loadUnlocked()
        var metaMap = current.cachedV3ClientMetaByServer ?? [:]
        metaMap[key] = meta
        current.cachedV3ClientMetaByServer = metaMap

        // Hễ lấy được /v3/client_info -> Nếu trước đó là V1 thì tự động thăng hạng lên V3 ngay!
        var scores = current.serverScoresByServer ?? [:]
        var scoreRec = scores[key] ?? PersistentServerScoreRecord()
        if scoreRec.detectedProtocol == "v1" {
            scoreRec.reliabilityScore = max(55.0, scoreRec.reliabilityScore)
        }
        scoreRec.detectedProtocol = "v3"
        scores[key] = scoreRec
        current.serverScoresByServer = scores
        persistUnlocked(current)
    }

    func recordServerV3OTPResponse(forServerURL rawServerURL: String, latencySeconds: TimeInterval) {
        guard let key = Self.normalizeServerKey(rawServerURL) else { return }
        let ms = max(20.0, min(latencySeconds * 1000.0, 15_000.0))
        let now = Date()
        lock.lock()
        defer { lock.unlock() }
        var current = loadUnlocked()
        var scores = current.serverScoresByServer ?? [:]
        var rec = scores[key] ?? PersistentServerScoreRecord()
        rec.detectedProtocol = "v3"
        rec.lastSuccessAt = now
        rec.lastRealOTPProbeAlive = true
        rec.lastRealOTPProbeAt = now
        rec.lastRealOTPProbeReason = nil
        if let prev = rec.ewmaLatencyMs {
            rec.ewmaLatencyMs = (prev * 0.55) + (ms * 0.45)
        } else {
            rec.ewmaLatencyMs = ms
        }
        rec.reliabilityScore = min(100.0, max(rec.reliabilityScore, 55.0) + 8.0)
        scores[key] = rec
        current.serverScoresByServer = scores
        persistUnlocked(current)
    }

    func recordServerTransientNetworkFailure(forServerURL rawServerURL: String) {
        guard let key = Self.normalizeServerKey(rawServerURL) else { return }
        lock.lock()
        defer { lock.unlock() }
        var current = loadUnlocked()
        var scores = current.serverScoresByServer ?? [:]
        var rec = scores[key] ?? PersistentServerScoreRecord()
        rec.lastTransientFailureAt = Date()
        // Chỉ giảm nhẹ điểm ưu tiên để nhường Top 4 cho máy nhạy hơn, KHÔNG khóa qua ngày!
        rec.reliabilityScore = max(18.0, rec.reliabilityScore - 6.0)
        if let prev = rec.ewmaLatencyMs {
            rec.ewmaLatencyMs = min(12_000.0, prev * 1.25 + 250.0)
        }
        scores[key] = rec
        current.serverScoresByServer = scores
        persistUnlocked(current)
    }

    func recordActiveHealthProbeFailure(forServerURL rawServerURL: String, reason: String = "Không lấy được OTP") {
        guard let key = Self.normalizeServerKey(rawServerURL) else { return }
        let now = Date()
        lock.lock()
        defer { lock.unlock() }
        var current = loadUnlocked()
        var scores = current.serverScoresByServer ?? [:]
        var rec = scores[key] ?? PersistentServerScoreRecord()
        rec.lastTransientFailureAt = now
        rec.lastRealOTPProbeAlive = false
        rec.lastRealOTPProbeAt = now
        rec.lastRealOTPProbeReason = reason
        rec.reliabilityScore = min(rec.reliabilityScore, 16.0)
        if let prev = rec.ewmaLatencyMs {
            rec.ewmaLatencyMs = min(12_000.0, max(prev, 2_800.0))
        }
        scores[key] = rec
        current.serverScoresByServer = scores
        persistUnlocked(current)
    }

    func recordActiveLegacyV1ProbeSuccess(forServerURL rawServerURL: String, latencySeconds: TimeInterval) {
        guard let key = Self.normalizeServerKey(rawServerURL) else { return }
        let ms = max(20.0, min(latencySeconds * 1000.0, 15_000.0))
        let now = Date()
        lock.lock()
        defer { lock.unlock() }
        var current = loadUnlocked()
        var scores = current.serverScoresByServer ?? [:]
        var rec = scores[key] ?? PersistentServerScoreRecord()
        rec.detectedProtocol = "v1"
        rec.lastSuccessAt = now
        rec.lastRealOTPProbeAlive = true
        rec.lastRealOTPProbeAt = now
        rec.lastRealOTPProbeReason = nil
        if let prev = rec.ewmaLatencyMs {
            rec.ewmaLatencyMs = (prev * 0.55) + (ms * 0.45)
        } else {
            rec.ewmaLatencyMs = ms
        }
        rec.reliabilityScore = min(max(rec.reliabilityScore, 20.0), 30.0)
        scores[key] = rec
        current.serverScoresByServer = scores
        persistUnlocked(current)
    }

    func markServerCurrentlyLegacyV1(forServerURL rawServerURL: String) {
        guard let key = Self.normalizeServerKey(rawServerURL) else { return }
        lock.lock()
        defer { lock.unlock() }
        var current = loadUnlocked()
        var scores = current.serverScoresByServer ?? [:]
        var rec = scores[key] ?? PersistentServerScoreRecord()
        // Không khai tử V1: chỉ ghi nhận đang là V1 để đẩy xuống đợt cuối (900ms)
        rec.detectedProtocol = "v1"
        rec.reliabilityScore = min(rec.reliabilityScore, 15.0)
        scores[key] = rec
        current.serverScoresByServer = scores
        persistUnlocked(current)
    }

    func serverScoreSnapshot() -> [String: PersistentServerScoreRecord] {
        lock.lock()
        defer { lock.unlock() }
        return loadUnlocked().serverScoresByServer ?? [:]
    }

    func rankServersForHedgedV3Stream(_ rawURLs: [String], preferredCurrentURL: String?) -> [String] {
        lock.lock()
        let current = loadUnlocked()
        lock.unlock()

        let scores = current.serverScoresByServer ?? [:]
        let metaMap = current.cachedV3ClientMetaByServer ?? [:]
        let records = current.perServerRecords ?? [:]
        let preferredKey = Self.normalizeServerKey(preferredCurrentURL)

        var seen = Set<String>()
        var uniqueInputs: [(raw: String, key: String)] = []
        for raw in rawURLs {
            guard let key = Self.normalizeServerKey(raw), !seen.contains(key) else { continue }
            seen.insert(key)
            uniqueInputs.append((raw, key))
        }

        let compositeScore: (String) -> Double = { key in
            let s = scores[key]
            // Nhóm cuối bảng (900ms): Máy đang là V1 (vẫn giữ lại để lỡ lên V3 thì tự cứu)
            if s?.isCurrentlyLegacyV1 == true {
                return -5_000.0 + (s?.reliabilityScore ?? 0.0)
            }
            var total = s?.reliabilityScore ?? 50.0
            if s?.lastRealOTPProbeAlive == false {
                total -= 900.0
            } else if s?.lastRealOTPProbeAlive == true {
                total += 25.0
            }
            if s?.isInShortAppleCooldown == true {
                total -= 1_200.0
            } else if let rec = records[key], let until = rec.temporaryCooldownUntil, until > Date() {
                total -= 1_200.0
            }
            if key == preferredKey {
                total += 28.0
            }
            if s?.detectedProtocol == "v3" || metaMap[key] != nil {
                total += 22.0
            }
            if let approved = s?.appleApprovedCount, approved > 0 {
                total += min(35.0, Double(approved) * 7.0)
            }
            if let verifiedAt = s?.lastAppleVerifiedAt ?? records[key]?.lastAppleVerifiedAt {
                let hoursAgo = max(0.0, Date().timeIntervalSince(verifiedAt) / 3600.0)
                if hoursAgo < 48.0 {
                    total += max(0.0, 25.0 - hoursAgo * 0.4)
                }
            }
            if let latency = s?.ewmaLatencyMs {
                // Máy trả lời càng nhanh (200ms vs 3000ms) điểm càng cao để vào Top 4 (0ms)
                total += max(-18.0, 20.0 - (latency / 180.0))
            }
            return total
        }

        return uniqueInputs
            .sorted { compositeScore($0.key) > compositeScore($1.key) }
            .map(\.raw)
    }

    fileprivate static func parseUUID(_ storedId: String) -> UUID? {
        if let parsed = UUID(uuidString: storedId) {
            return parsed
        }
        if let data = Data(base64Encoded: storedId), data.count == 16 {
            return data.withUnsafeBytes { UUID(uuid: $0.load(as: uuid_t.self)) }
        }
        return nil
    }
}

public actor AnisetteConfigManager {
    public static let shared = AnisetteConfigManager()
    
    public nonisolated var anisetteIdentifier: String? {
        get { OvernightAnisetteIdentityVault.shared.readIdentifier(keychainValue: Keychain.shared.identifier) }
        set {
            Keychain.shared.identifier = newValue
            OvernightAnisetteIdentityVault.shared.writeIdentifier(newValue)
        }
    }
    
    public nonisolated var anisetteAdiBlob: String? {
        get { OvernightAnisetteIdentityVault.shared.readAdiBlob(keychainValue: Keychain.shared.adiPb) }
        set {
            Keychain.shared.adiPb = newValue
            OvernightAnisetteIdentityVault.shared.writeAdiBlob(newValue)
        }
    }

    public nonisolated func currentIdentitySnapshot() -> (identifier: UUID, adiBlob: Data?) {
        return OvernightAnisetteIdentityVault.shared.atomicSnapshot(
            forServerURL: nil,
            activateAsCurrent: true,
            keychainIdentifier: Keychain.shared.identifier,
            keychainAdiBlob: Keychain.shared.adiPb
        )
    }

    public nonisolated func identitySnapshot(
        forServerURL serverURL: String,
        activateAsCurrent: Bool = true
    ) -> (identifier: UUID, adiBlob: Data?) {
        return OvernightAnisetteIdentityVault.shared.atomicSnapshot(
            forServerURL: serverURL,
            activateAsCurrent: activateAsCurrent,
            keychainIdentifier: Keychain.shared.identifier,
            keychainAdiBlob: Keychain.shared.adiPb
        )
    }

    public nonisolated func commitIdentity(
        identifier: UUID,
        newAdiBlob: Data?,
        clearExistingBlobIfNil: Bool = false
    ) {
        OvernightAnisetteIdentityVault.shared.atomicCommit(
            forServerURL: nil,
            identifier: identifier,
            newAdiBlob: newAdiBlob,
            clearExistingBlobIfNil: clearExistingBlobIfNil,
            syncAsActiveLegacySlot: true
        )
    }

    public nonisolated func commitIdentity(
        forServerURL serverURL: String,
        identifier: UUID,
        newAdiBlob: Data?,
        clearExistingBlobIfNil: Bool = false,
        syncAsActiveLegacySlot: Bool = true
    ) {
        OvernightAnisetteIdentityVault.shared.atomicCommit(
            forServerURL: serverURL,
            identifier: identifier,
            newAdiBlob: newAdiBlob,
            clearExistingBlobIfNil: clearExistingBlobIfNil,
            syncAsActiveLegacySlot: syncAsActiveLegacySlot
        )
    }

    public nonisolated func hasProvisionedAdiBlob(forServerURL serverURL: String) -> Bool {
        return OvernightAnisetteIdentityVault.shared.hasProvisionedAdiBlob(forServerURL: serverURL)
    }

    public nonisolated func identitySummary(forServerURL serverURL: String) -> ServerAnisetteIdentitySummary? {
        return OvernightAnisetteIdentityVault.shared.summary(forServerURL: serverURL)
    }

    public nonisolated func allServerIdentitySummaries() -> [ServerAnisetteIdentitySummary] {
        return OvernightAnisetteIdentityVault.shared.allProvisionedServerSummaries()
    }

    public nonisolated func markServerAppleVerified(_ serverURL: String) {
        OvernightAnisetteIdentityVault.shared.markAppleVerified(forServerURL: serverURL)
    }

    public nonisolated func markServerAppleCooldown(_ serverURL: String, durationSeconds: TimeInterval = 1800) {
        OvernightAnisetteIdentityVault.shared.markAppleCooldown(forServerURL: serverURL, durationSeconds: durationSeconds)
    }

    public nonisolated func resolvePortableIdentity(
        forServerURL serverURL: String,
        clientInfo: String?,
        preferredSlot: GoldenAnisetteSlot = .primary
    ) -> (identifier: UUID, adiBlob: Data?, usedPortableGolden: Bool) {
        return OvernightAnisetteIdentityVault.shared.resolvePortableIdentity(
            forServerURL: serverURL,
            clientInfo: clientInfo,
            preferredSlot: preferredSlot
        )
    }

    public nonisolated func storeGoldenIdentity(
        slot: GoldenAnisetteSlot,
        identifier: UUID,
        adiBlob: Data,
        clientInfo: String?,
        sourceServerURL: String?,
        appleVerified: Bool = false
    ) {
        OvernightAnisetteIdentityVault.shared.storeGoldenIdentity(
            slot: slot,
            identifier: identifier,
            adiBlob: adiBlob,
            clientInfo: clientInfo,
            sourceServerURL: sourceServerURL,
            appleVerified: appleVerified
        )
    }

    public nonisolated func hasReadyGoldenIdentity(slot: GoldenAnisetteSlot, clientInfo: String? = nil) -> Bool {
        return OvernightAnisetteIdentityVault.shared.hasReadyGoldenIdentity(slot: slot, clientInfo: clientInfo)
    }

    public nonisolated func markGoldenSlotCooldownAndRotateIfPossible(
        slot: GoldenAnisetteSlot,
        clientInfo: String? = nil,
        durationSeconds: TimeInterval = 1800
    ) {
        OvernightAnisetteIdentityVault.shared.markGoldenSlotCooldownAndRotateIfPossible(
            slot: slot,
            clientInfo: clientInfo,
            durationSeconds: durationSeconds
        )
    }

    public nonisolated func cachedV3ClientMeta(forServerURL serverURL: String) -> CachedV3ServerClientMeta? {
        return OvernightAnisetteIdentityVault.shared.cachedV3ClientMeta(forServerURL: serverURL)
    }

    public nonisolated func saveCachedV3ClientMeta(_ meta: CachedV3ServerClientMeta, forServerURL serverURL: String) {
        OvernightAnisetteIdentityVault.shared.saveCachedV3ClientMeta(meta, forServerURL: serverURL)
    }

    public nonisolated func recordServerV3OTPResponse(forServerURL serverURL: String, latencySeconds: TimeInterval) {
        OvernightAnisetteIdentityVault.shared.recordServerV3OTPResponse(forServerURL: serverURL, latencySeconds: latencySeconds)
    }

    public nonisolated func recordServerTransientNetworkFailure(forServerURL serverURL: String) {
        OvernightAnisetteIdentityVault.shared.recordServerTransientNetworkFailure(forServerURL: serverURL)
    }

    public nonisolated func markServerCurrentlyLegacyV1(forServerURL serverURL: String) {
        OvernightAnisetteIdentityVault.shared.markServerCurrentlyLegacyV1(forServerURL: serverURL)
    }

    public nonisolated func serverScoreSnapshot() -> [String: PersistentServerScoreRecord] {
        return OvernightAnisetteIdentityVault.shared.serverScoreSnapshot()
    }

    public nonisolated func rankServersForHedgedV3Stream(_ rawURLs: [String], preferredCurrentURL: String? = nil) -> [String] {
        return OvernightAnisetteIdentityVault.shared.rankServersForHedgedV3Stream(rawURLs, preferredCurrentURL: preferredCurrentURL)
    }

    public nonisolated static func normalizeServerKey(_ rawURL: String?) -> String? {
        return OvernightAnisetteIdentityVault.normalizeServerKey(rawURL)
    }

    // MARK: - Kho máy chủ phụ từ GitHub (maychu.json) - Lưu sẵn dùng ngay cho 4G + Phím tắt

    public nonisolated func cachedRemoteServerEntries() -> [RemoteAnisetteServerEntry] {
        return RemoteAnisetteServerCatalogCache.shared.cachedEntries()
    }

    public nonisolated func cachedRemoteServerURLs() -> [String] {
        return RemoteAnisetteServerCatalogCache.shared.cachedURLs()
    }

    public nonisolated func remoteCatalogLastUpdatedAt() -> Date? {
        return RemoteAnisetteServerCatalogCache.shared.lastUpdatedAt()
    }

    public nonisolated func mergedServerURLs(baseURLs: [String], extraURLs: [String] = []) -> [String] {
        let remoteCached = RemoteAnisetteServerCatalogCache.shared.cachedURLs()
        var seenKeys = Set<String>()
        var merged: [String] = []
        merged.reserveCapacity(baseURLs.count + extraURLs.count + remoteCached.count)

        for raw in (baseURLs + extraURLs + remoteCached) {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty,
                  let key = Self.normalizeServerKey(trimmed),
                  !seenKeys.contains(key) else {
                continue
            }
            seenKeys.insert(key)
            merged.append(trimmed)
        }
        return merged
    }

    @discardableResult
    public nonisolated func preloadRemoteServerCatalogIfPossible(force: Bool = false) async -> [RemoteAnisetteServerEntry] {
        return await RemoteAnisetteServerCatalogCache.shared.refreshFromGitHubForegroundOnly(force: force)
    }

    // MARK: - Đánh giá & Kiểm tra Máy chủ SỐNG / CHẾT (Thử sinh OTP cài IPA & làm mới thật, bất chấp ping cao hay thấp)

    public nonisolated func serverHealthReport(for rawURL: String) -> AnisetteServerHealthReport {
        let trimmed = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let key = Self.normalizeServerKey(trimmed) ?? trimmed.lowercased()
        let scores = OvernightAnisetteIdentityVault.shared.serverScoreSnapshot()
        let score = scores[key]
        let summary = OvernightAnisetteIdentityVault.shared.summary(forServerURL: trimmed)
        let cachedMeta = OvernightAnisetteIdentityVault.shared.cachedV3ClientMeta(forServerURL: trimmed)
        let remoteNames = RemoteAnisetteServerCatalogCache.shared.displayNameMapByNormalizedKey()
        let remoteSet = RemoteAnisetteServerCatalogCache.shared.remoteNormalizedKeySet()

        let isFromRemote = remoteSet.contains(key)
        let displayName = remoteNames[key]
        let inCooldown = (score?.isInShortAppleCooldown == true) || (summary?.isInAppleCooldown == true)
        let latencyInt = score?.ewmaLatencyMs.map { max(1, Int($0.rounded())) }
        let proto: String? = score?.detectedProtocol ?? (cachedMeta != nil ? "v3" : nil)
        let rel = score?.reliabilityScore ?? 50.0
        let protoBadge = (proto?.uppercased() ?? "V3")
        let msSuffix = latencyInt.map { " • \($0)ms" } ?? ""

        // 1. Bị Apple tạm từ chối (Cooldown) -> Không thể cài IPA / làm mới ngay lúc này -> CHẾT
        if inCooldown {
            return AnisetteServerHealthReport(
                rawURL: trimmed,
                normalizedKey: key,
                displayName: displayName,
                isFromRemoteCatalog: isFromRemote,
                tier: .bad,
                detectedProtocol: proto,
                latencyMs: latencyInt,
                reliabilityScore: rel,
                isInCooldown: true,
                statusText: "CHẾT • Apple tạm chặn (Cooldown)"
            )
        }

        // 2. Kết quả kiểm tra sinh OTP thật gần nhất -> Phân định rõ SỐNG / CHẾT bất chấp ping cao hay thấp
        if let realAlive = score?.lastRealOTPProbeAlive {
            if realAlive {
                return AnisetteServerHealthReport(
                    rawURL: trimmed,
                    normalizedKey: key,
                    displayName: displayName,
                    isFromRemoteCatalog: isFromRemote,
                    tier: .good,
                    detectedProtocol: proto ?? "v3",
                    latencyMs: latencyInt,
                    reliabilityScore: rel,
                    isInCooldown: false,
                    statusText: "SỐNG (Cài/Làm mới OK) • \(protoBadge)\(msSuffix)"
                )
            } else {
                let failDetail = score?.lastRealOTPProbeReason ?? "Không cấp được OTP"
                return AnisetteServerHealthReport(
                    rawURL: trimmed,
                    normalizedKey: key,
                    displayName: displayName,
                    isFromRemoteCatalog: isFromRemote,
                    tier: .bad,
                    detectedProtocol: proto,
                    latencyMs: latencyInt,
                    reliabilityScore: rel,
                    isInCooldown: false,
                    statusText: "CHẾT • \(failDetail)"
                )
            }
        }

        // 3. Nếu chưa bấm đo chủ động nhưng đã từng cài / làm mới thành công với Apple trước đó
        if let okAt = score?.lastSuccessAt {
            if let failAt = score?.lastTransientFailureAt, failAt > okAt, rel <= 24.0 {
                return AnisetteServerHealthReport(
                    rawURL: trimmed,
                    normalizedKey: key,
                    displayName: displayName,
                    isFromRemoteCatalog: isFromRemote,
                    tier: .bad,
                    detectedProtocol: proto,
                    latencyMs: latencyInt,
                    reliabilityScore: rel,
                    isInCooldown: false,
                    statusText: "CHẾT • Mất kết nối"
                )
            }
            return AnisetteServerHealthReport(
                rawURL: trimmed,
                normalizedKey: key,
                displayName: displayName,
                isFromRemoteCatalog: isFromRemote,
                tier: .good,
                detectedProtocol: proto ?? "v3",
                latencyMs: latencyInt,
                reliabilityScore: rel,
                isInCooldown: false,
                statusText: "SỐNG (Cài/Làm mới OK) • \(protoBadge)\(msSuffix)"
            )
        }

        return AnisetteServerHealthReport(
            rawURL: trimmed,
            normalizedKey: key,
            displayName: displayName,
            isFromRemoteCatalog: isFromRemote,
            tier: .unknown,
            detectedProtocol: proto,
            latencyMs: latencyInt,
            reliabilityScore: 50.0,
            isInCooldown: false,
            statusText: "Chưa kiểm tra"
        )
    }

    public nonisolated func allServerHealthReports(for rawURLs: [String]) -> [String: AnisetteServerHealthReport] {
        var map: [String: AnisetteServerHealthReport] = [:]
        for raw in rawURLs {
            let report = serverHealthReport(for: raw)
            map[report.normalizedKey] = report
            map[raw] = report
        }
        return map
    }

    private static func parseHTTPDateSkewSeconds(from httpResponse: HTTPURLResponse) -> TimeInterval? {
        guard let rawDate = httpResponse.value(forHTTPHeaderField: "Date"), !rawDate.isEmpty else {
            return nil
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        if let serverDate = formatter.date(from: rawDate) {
            return abs(Date().timeIntervalSince(serverDate))
        }
        return nil
    }

    private static func hasValidRealOTPHeaders(in json: [String: Any]) -> Bool {
        let nestedHeaders = json["headers"] as? [String: Any]
        let otp = ((json["X-Apple-I-MD"] as? String)
            ?? (json["oneTimePassword"] as? String)
            ?? (nestedHeaders?["X-Apple-I-MD"] as? String)
            ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let mid = ((json["X-Apple-I-MD-M"] as? String)
            ?? (json["machineID"] as? String)
            ?? (nestedHeaders?["X-Apple-I-MD-M"] as? String)
            ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return otp.count >= 12 && mid.count >= 12
    }

    private static func verifyV3RealOTPCapability(
        cleanBase: String,
        clientInfo: String,
        session: URLSession,
        timeoutSeconds: TimeInterval
    ) async -> (alive: Bool, failReason: String?) {
        guard let getHeadersURL = URL(string: "\(cleanBase)/v3/get_headers") else {
            return (false, "URL không hợp lệ")
        }

        // Lấy adi.pb thật trên máy (nếu có) để thử lấy OTP thật giống hệt lúc cài IPA / làm mới
        let resolved = OvernightAnisetteIdentityVault.shared.resolvePortableIdentity(
            forServerURL: cleanBase,
            clientInfo: clientInfo,
            preferredSlot: .primary
        )

        if let adiData = resolved.adiBlob {
            // Chuẩn Anisette V3: identifier bắt buộc là 16 raw bytes của UUID mã hóa Base64
            let idBase64 = withUnsafeBytes(of: resolved.identifier.uuid) { Data($0) }.base64EncodedString()
            let adiBase64 = adiData.base64EncodedString()

            var postReq = URLRequest(url: getHeadersURL)
            postReq.httpMethod = "POST"
            postReq.timeoutInterval = timeoutSeconds
            postReq.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
            postReq.setValue("application/json", forHTTPHeaderField: "Content-Type")
            postReq.setValue("application/json", forHTTPHeaderField: "Accept")

            let payload: [String: String] = [
                "identifier": idBase64,
                "adi_pb": adiBase64
            ]
            postReq.httpBody = try? JSONSerialization.data(withJSONObject: payload)

            do {
                let (data, resp) = try await session.data(for: postReq)
                guard let http = resp as? HTTPURLResponse else {
                    return (false, "Phản hồi rỗng")
                }
                if let skew = parseHTTPDateSkewSeconds(from: http), skew > 120.0 {
                    return (false, "Lệch đồng hồ >2p")
                }
                if http.statusCode == 404 || http.statusCode >= 500 {
                    return (false, "Lỗi máy chủ (\(http.statusCode))")
                }
                if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                    if hasValidRealOTPHeaders(in: json) {
                        // Có đầy đủ X-Apple-I-MD & X-Apple-I-MD-M thật -> Chắc chắn cài IPA & làm mới được!
                        return (true, nil)
                    }
                    let combinedMsg = "\((json["result"] as? String) ?? "") \((json["message"] as? String) ?? "")".lowercased()
                    // Nếu nhân coreadi của máy chủ phản hồi mã lỗi chưa provision (-45061 / GetHeadersError) do khác khoang adi.pb -> Động cơ V3 vẫn đang sống!
                    if combinedMsg.contains("-45061")
                        || combinedMsg.contains("provision")
                        || combinedMsg.contains("getheaderserror")
                        || combinedMsg.contains("adi") {
                        return (true, nil)
                    }
                    if (200...299).contains(http.statusCode) {
                        return (false, "Thiếu OTP thật")
                    }
                } else {
                    return (false, "Phản hồi JSON hỏng")
                }
            } catch {
                return (false, "Quá hạn / Mất mạng")
            }
        }

        // Trường hợp máy mới cài chưa có adi.pb: Gửi cặp Base64 16-byte hợp lệ để kiểm tra nhân coreadi tại /v3/get_headers
        let dummy16Base64 = Data(repeating: 0x41, count: 16).base64EncodedString()
        var dryReq = URLRequest(url: getHeadersURL)
        dryReq.httpMethod = "POST"
        dryReq.timeoutInterval = min(6.0, timeoutSeconds)
        dryReq.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        dryReq.setValue("application/json", forHTTPHeaderField: "Content-Type")
        dryReq.setValue("application/json", forHTTPHeaderField: "Accept")
        dryReq.httpBody = try? JSONSerialization.data(withJSONObject: [
            "identifier": dummy16Base64,
            "adi_pb": dummy16Base64
        ])

        guard let (dryData, dryResp) = try? await session.data(for: dryReq),
              let dryHTTP = dryResp as? HTTPURLResponse else {
            return (false, "Cổng OTP không phản hồi")
        }
        if let skew = parseHTTPDateSkewSeconds(from: dryHTTP), skew > 120.0 {
            return (false, "Lệch đồng hồ >2p")
        }
        if dryHTTP.statusCode == 404 || dryHTTP.statusCode >= 500 {
            return (false, "Hỏng cổng OTP (\(dryHTTP.statusCode))")
        }
        guard let dryJSON = try? JSONSerialization.jsonObject(with: dryData) as? [String: Any] else {
            return (false, "Cổng OTP trả HTML rác")
        }
        if hasValidRealOTPHeaders(in: dryJSON) {
            return (true, nil)
        }
        let dryMsg = "\((dryJSON["result"] as? String) ?? "") \((dryJSON["message"] as? String) ?? "")".lowercased()
        if dryMsg.contains("error") || dryMsg.contains("-45061") || dryMsg.contains("provision") || dryMsg.contains("adi") {
            return (true, nil)
        }
        return (false, "Không cấp được OTP")
    }

    @discardableResult
    public nonisolated func probeSingleServerHealth(_ rawURL: String, timeoutSeconds: TimeInterval = 8.5) async -> AnisetteServerHealthReport {
        let trimmed = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return serverHealthReport(for: rawURL)
        }
        var cleanBase = trimmed
        while cleanBase.hasSuffix("/") && cleanBase.count > "https://a".count {
            cleanBase.removeLast()
        }

        // Cho phép timeout rộng rãi (8.5s) để máy chủ ở xa ping cao (2000ms - 5000ms) vẫn chứng minh được là SỐNG!
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = timeoutSeconds
        config.timeoutIntervalForResource = timeoutSeconds + 2.5
        config.waitsForConnectivity = false
        config.allowsCellularAccess = true
        config.allowsExpensiveNetworkAccess = true
        config.allowsConstrainedNetworkAccess = true
        config.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        let session = URLSession(configuration: config)
        defer { session.invalidateAndCancel() }

        var lastFailReason = "Không phản hồi"

        // Bước 1: Kiểm tra chuẩn V3 (/v3/client_info + thử lấy OTP thật tại /v3/get_headers)
        if let v3URL = URL(string: "\(cleanBase)/v3/client_info") {
            var req = URLRequest(url: v3URL)
            req.httpMethod = "GET"
            req.timeoutInterval = timeoutSeconds
            req.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
            req.setValue("application/json", forHTTPHeaderField: "Accept")

            let overallStart = Date()
            do {
                let (data, resp) = try await session.data(for: req)
                if let http = resp as? HTTPURLResponse {
                    if let skew = Self.parseHTTPDateSkewSeconds(from: http), skew > 120.0 {
                        OvernightAnisetteIdentityVault.shared.recordActiveHealthProbeFailure(
                            forServerURL: cleanBase,
                            reason: "Lệch đồng hồ >2p"
                        )
                        return serverHealthReport(for: rawURL)
                    }

                    if (200...299).contains(http.statusCode),
                       let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                        let clientInfo = ((json["client_info"] as? String) ?? (json["clientInfo"] as? String) ?? "")
                            .trimmingCharacters(in: .whitespacesAndNewlines)
                        let userAgent = (json["user_agent"] as? String)
                            ?? (json["userAgent"] as? String)
                            ?? AppConstants.Anisette.defaultUserAgent

                        if !clientInfo.isEmpty {
                            OvernightAnisetteIdentityVault.shared.saveCachedV3ClientMeta(
                                CachedV3ServerClientMeta(clientInfo: clientInfo, userAgent: userAgent, updatedAt: Date()),
                                forServerURL: cleanBase
                            )

                            let otpCheck = await Self.verifyV3RealOTPCapability(
                                cleanBase: cleanBase,
                                clientInfo: clientInfo,
                                session: session,
                                timeoutSeconds: timeoutSeconds
                            )
                            let totalElapsed = Date().timeIntervalSince(overallStart)

                            if otpCheck.alive {
                                OvernightAnisetteIdentityVault.shared.recordServerV3OTPResponse(
                                    forServerURL: cleanBase,
                                    latencySeconds: totalElapsed
                                )
                                return serverHealthReport(for: rawURL)
                            } else {
                                lastFailReason = otpCheck.failReason ?? "Lỗi sinh OTP V3"
                            }
                        }
                    } else if http.statusCode >= 500 {
                        lastFailReason = "Lỗi máy chủ (\(http.statusCode))"
                    }
                }
            } catch {
                lastFailReason = "Mất kết nối / Timeout"
            }
        }

        // Bước 2: Thử kiểm tra chuẩn V1 tại gốc "/" xem có nhả đủ X-Apple-I-MD & X-Apple-I-MD-M thật hay không
        if let v1URL = URL(string: cleanBase) {
            var req = URLRequest(url: v1URL)
            req.httpMethod = "GET"
            req.timeoutInterval = min(6.5, timeoutSeconds)
            req.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
            req.setValue("application/json", forHTTPHeaderField: "Accept")

            let start = Date()
            if let (data, resp) = try? await session.data(for: req),
               let http = resp as? HTTPURLResponse {
                if let skew = Self.parseHTTPDateSkewSeconds(from: http), skew > 120.0 {
                    OvernightAnisetteIdentityVault.shared.recordActiveHealthProbeFailure(
                        forServerURL: cleanBase,
                        reason: "Lệch đồng hồ >2p"
                    )
                    return serverHealthReport(for: rawURL)
                }
                if (200...299).contains(http.statusCode),
                   let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                   Self.hasValidRealOTPHeaders(in: json) {
                    let elapsed = Date().timeIntervalSince(start)
                    OvernightAnisetteIdentityVault.shared.recordActiveLegacyV1ProbeSuccess(
                        forServerURL: cleanBase,
                        latencySeconds: elapsed
                    )
                    return serverHealthReport(for: rawURL)
                }
            }
        }

        OvernightAnisetteIdentityVault.shared.recordActiveHealthProbeFailure(
            forServerURL: cleanBase,
            reason: lastFailReason
        )
        return serverHealthReport(for: rawURL)
    }

    @discardableResult
    public nonisolated func probeAllServersHealth(_ rawURLs: [String]) async -> [String: AnisetteServerHealthReport] {
        // Đảm bảo nếu trên máy chưa có sẵn adi.pb nào thì ủ nhanh 1 khóa trước hoặc kiểm tra song song ngay
        var seen = Set<String>()
        var uniqueURLs: [String] = []
        for raw in rawURLs {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty,
                  let key = Self.normalizeServerKey(trimmed),
                  !seen.contains(key) else { continue }
            seen.insert(key)
            uniqueURLs.append(trimmed)
        }

        await withTaskGroup(of: Void.self) { group in
            for urlStr in uniqueURLs {
                group.addTask {
                    _ = await self.probeSingleServerHealth(urlStr)
                }
            }
        }
        return allServerHealthReports(for: rawURLs)
    }
    
    public func resolveDeviceIdentifier() -> UUID {
        return currentIdentitySnapshot().identifier
    }
    
    private nonisolated var configFileURL: URL {
        let libraryDirectory = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask).first!
        return libraryDirectory.appendingPathComponent("anisette-config.json")
    }
    
    private nonisolated var serverHeadersFileURL: URL {
        let libraryDirectory = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask).first!
        return libraryDirectory.appendingPathComponent("anisette-server-headers.json")
    }
    
    public func saveServerHeaders(_ headers: [String: String]) {
        var existing = loadServerHeaders()
        for (key, val) in headers {
            existing[key] = val
        }
        let encoder = Foundation.JSONEncoder()
        encoder.outputFormatting = .prettyPrinted
        if let data = try? encoder.encode(existing) {
            try? data.write(to: serverHeadersFileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        }
    }
    
    public func loadServerHeaders() -> [String: String] {
        if let data = try? Data(contentsOf: serverHeadersFileURL),
           let headers = try? Foundation.JSONDecoder().decode([String: String].self, from: data) {
            return headers
        }
        return [:]
    }
    
    public nonisolated var isOfflineMode: Bool {
        get {
            UserDefaults.standard.isAnisetteOfflineMode
        }
        set {
            UserDefaults.standard.isAnisetteOfflineMode = newValue
        }
    }
    
    public func loadConfig() -> AnisetteConfig {
        let ud = UserDefaults.standard
        let udClientInfo   = ud.customAnisetteClientInfo
        let udUserAgent    = ud.customAnisetteUserAgent
        let udDeviceID     = ud.customAnisetteDeviceID
        let udLocalUserID  = ud.customAnisetteLocalUserID
        let udLocale       = ud.customAnisetteLocale
        let udTimeZone     = ud.customAnisetteTimeZone
        let udXcodeVersion = ud.customAnisetteXcodeVersion
        let udSerialNumber = ud.customAnisetteSerialNumber
        let udRoutingInfo  = ud.customAnisetteRoutingInfo

        let fileConfig: AnisetteConfig? = {
            guard let data = try? Data(contentsOf: configFileURL),
                  let config = try? Foundation.JSONDecoder().decode(AnisetteConfig.self, from: data) else {
                return nil
            }
            return config
        }()

        let resolvedClientInfo   = (udClientInfo?.isEmpty == false ? udClientInfo : fileConfig?.clientInfo) ?? AppConstants.Anisette.defaultClientInfo
        let resolvedUserAgent    = (udUserAgent?.isEmpty == false ? udUserAgent : fileConfig?.userAgent) ?? AppConstants.Anisette.defaultUserAgent
        let resolvedDeviceID     = (udDeviceID?.isEmpty == false ? udDeviceID : fileConfig?.customDeviceID)
        let resolvedLocalUserID  = (udLocalUserID?.isEmpty == false ? udLocalUserID : fileConfig?.customLocalUserID)
        let resolvedLocale       = (udLocale?.isEmpty == false ? udLocale : fileConfig?.customLocale)
        let resolvedTimeZone     = (udTimeZone?.isEmpty == false ? udTimeZone : fileConfig?.customTimeZone)
        let resolvedXcode        = (udXcodeVersion?.isEmpty == false ? udXcodeVersion : fileConfig?.customXcodeVersion)
        let resolvedSerialNumber = (udSerialNumber?.isEmpty == false ? udSerialNumber : fileConfig?.customSerialNumber)
        let resolvedRoutingInfo  = (udRoutingInfo?.isEmpty == false ? udRoutingInfo : fileConfig?.customRoutingInfo)

        return AnisetteConfig(
            clientInfo: resolvedClientInfo,
            userAgent: resolvedUserAgent,
            customDeviceID: resolvedDeviceID,
            customLocalUserID: resolvedLocalUserID,
            customLocale: resolvedLocale,
            customTimeZone: resolvedTimeZone,
            customXcodeVersion: resolvedXcode,
            customSerialNumber: resolvedSerialNumber,
            customRoutingInfo: resolvedRoutingInfo
        )
    }

    public func makeRequestHeaders() -> AnisetteRequestHeaders {
        let config = loadConfig()
        return AnisetteRequestHeaders().with {
            $0.clientInfo = config.clientInfo.isEmpty ? AppConstants.Anisette.defaultClientInfo : config.clientInfo
            $0.userAgent  = config.userAgent.isEmpty ? AppConstants.Anisette.defaultUserAgent : config.userAgent
            if let customLU = config.customLocalUserID, !customLU.isEmpty { $0.localUserID = customLU }
            if let customDev = config.customDeviceID, !customDev.isEmpty { $0.deviceID = customDev }
            if let loc = config.customLocale, !loc.isEmpty { $0.locale = loc }
            if let tz = config.customTimeZone, !tz.isEmpty { $0.timeZone = tz }
            if let serial = config.customSerialNumber, !serial.isEmpty { $0.serialNumber = serial }
            if let routing = config.customRoutingInfo, !routing.isEmpty { $0.routingInfo = routing }
        }
    }

    public func resolvedXcodeVersion() async -> String {
        return loadConfig().customXcodeVersion ?? "26.0 (26A242)"
    }
    
    public func saveConfig(_ config: AnisetteConfig) {
        let encoder = Foundation.JSONEncoder()
        encoder.outputFormatting = .prettyPrinted
        if let data = try? encoder.encode(config) {
            try? data.write(to: configFileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        }
        let ud = UserDefaults.standard
        ud.customAnisetteClientInfo   = config.clientInfo
        ud.customAnisetteUserAgent    = config.userAgent
        ud.customAnisetteDeviceID     = config.customDeviceID
        ud.customAnisetteLocalUserID  = config.customLocalUserID
        ud.customAnisetteLocale       = config.customLocale
        ud.customAnisetteTimeZone     = config.customTimeZone
        ud.customAnisetteXcodeVersion = config.customXcodeVersion
        ud.customAnisetteSerialNumber = config.customSerialNumber
        ud.customAnisetteRoutingInfo  = config.customRoutingInfo
    }
    
    public func importFromFile(url: URL) throws -> AnisetteConfig {
        let data = try Data(contentsOf: url)
        
        let config: AnisetteConfig
        if let direct = try? Foundation.JSONDecoder().decode(AnisetteConfig.self, from: data) {
            config = direct
        } else {
            let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
            guard let json = json else {
                throw NSError(domain: "AnisetteConfigManager", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid JSON format."])
            }
            
            let clientInfo = (json["clientInfo"] as? String) ?? (json["client_info"] as? String)
            let userAgent = (json["userAgent"] as? String) ?? (json["user_agent"] as? String)
            
            let customDeviceID = (json["customDeviceID"] as? String) ?? (json["custom_device_id"] as? String) ?? (json["deviceUniqueIdentifier"] as? String)
            let customLocalUserID = (json["customLocalUserID"] as? String) ?? (json["custom_local_user_id"] as? String) ?? (json["localUserID"] as? String)
            let customLocale = (json["customLocale"] as? String) ?? (json["custom_locale"] as? String) ?? (json["locale"] as? String)
            let customTimeZone = (json["customTimeZone"] as? String) ?? (json["custom_time_zone"] as? String) ?? (json["timeZone"] as? String)
            
            let customSerialNumber = (json["customSerialNumber"] as? String) ?? (json["custom_serial_number"] as? String) ?? (json["serialNumber"] as? String)
            let customRoutingInfo = (json["customRoutingInfo"] as? String) ?? (json["custom_routing_info"] as? String) ?? (json["routingInfo"] as? String)
            let customXcodeVersion = (json["customXcodeVersion"] as? String) ?? (json["custom_xcode_version"] as? String) ?? (json["xcodeVersion"] as? String)
            
            guard let finalClientInfo = clientInfo, !finalClientInfo.isEmpty,
                  let finalUserAgent = userAgent, !finalUserAgent.isEmpty else {
                throw NSError(domain: "AnisetteConfigManager", code: -2, userInfo: [NSLocalizedDescriptionKey: "Missing or empty required keys (clientInfo, userAgent)."])
            }
            
            config = AnisetteConfig(
                clientInfo: finalClientInfo,
                userAgent: finalUserAgent,
                customDeviceID: customDeviceID,
                customLocalUserID: customLocalUserID,
                customLocale: customLocale,
                customTimeZone: customTimeZone,
                customXcodeVersion: customXcodeVersion,
                customSerialNumber: customSerialNumber,
                customRoutingInfo: customRoutingInfo
            )
        }
        
        saveConfig(config)
        return config
    }
    
    public func exportConfigData() -> Data? {
        let config = loadConfig()
        let encoder = Foundation.JSONEncoder()
        encoder.outputFormatting = .prettyPrinted
        return try? encoder.encode(config)
    }
    
    @discardableResult
    public nonisolated func resetToDefaults() -> AnisetteConfig {
        let ud = UserDefaults.standard
        ud.customAnisetteClientInfo   = nil
        ud.customAnisetteUserAgent    = nil
        ud.customAnisetteDeviceID     = nil
        ud.customAnisetteLocalUserID  = nil
        ud.customAnisetteLocale       = nil
        ud.customAnisetteTimeZone     = nil
        ud.customAnisetteXcodeVersion = nil
        ud.customAnisetteSerialNumber = nil
        ud.customAnisetteRoutingInfo  = nil
        deleteConfigFile()


        let config = AnisetteConfig(
            clientInfo: AppConstants.Anisette.defaultClientInfo,
            userAgent: AppConstants.Anisette.defaultUserAgent
        )
        return config
    }
    
    public nonisolated func deleteConfigFile() {
        try? FileManager.default.removeItem(at: configFileURL)
    }
    
    public nonisolated func hasConfigFile() -> Bool {
        return FileManager.default.fileExists(atPath: configFileURL.path)
    }
}