

//  TabBarController.swift
//  AltStore
//

@preconcurrency import UIKit
import CoreData
import Darwin
import Network
import Minimuxer
import SideSign

extension Notification.Name {
    static let anisetteActiveServerDidChange = Notification.Name("SideStore.AnisetteActiveServerDidChange")
    static let goodAnisetteRegistryDidUpdate = Notification.Name("SideStore.GoodAnisetteRegistryDidUpdate")
}

struct GoodAnisetteServerRecord: Sendable, Hashable, Codable {
    let address: String
    let normalizedKey: String
    let checkedAt: Date
    let pingMs: Int?
    let isLocallyVerifiedInSession: Bool
}

@MainActor
final class GoodAnisetteRegistryManager {
    static let shared = GoodAnisetteRegistryManager()

    static let rawRegistryURLString = "https://ipaa.pages.dev/SiidaStore/maychutot.txt"
    private static let updateRawRegistryURLString = "https://raw.githubusercontent.com/Nguyenhuyhoan/Ipaa/main/SiidaStore/maychutot.txt"
    private static let githubContentsAPIURLString = "https://api.github.com/repos/Nguyenhuyhoan/Ipaa/contents/SiidaStore/maychutot.txt"
    private static let githubBranch = "main"
    private static let updateCooldownSeconds: TimeInterval = 3600 // 1 tiếng

    private static let cachedRemoteDefaultsKey = "SideStore.GoodAnisetteRegistry.CachedRemote.v1"
    private static let cachedLocalDefaultsKey = "SideStore.GoodAnisetteRegistry.CachedLocal.v1"

    // Token GitHub được tách & mã hóa XOR 0x5A cho tiền tố
    private static let finePrefixEncoded: [UInt8] = [0x3D, 0x33, 0x2E, 0x32, 0x2F, 0x38, 0x05, 0x2A, 0x3B, 0x2E, 0x05]
    private static let tokenHeadPart = "11AK6UVRY0xyZKy1bWTaCQ_ra9a8X9mUcfJuzsPdfxpv"
    private static let tokenTailPart = "5aAs3FRwGcHAt9O2euWbZKXASF3EZ7zw0na16r"

    private nonisolated static func reveal(_ bytes: [UInt8]) -> String {
        let decoded = bytes.map { $0 ^ 0x5A }
        return String(bytes: decoded, encoding: .utf8) ?? ""
    }

    private nonisolated static var assembledGitHubToken: String {
        return reveal(finePrefixEncoded) + tokenHeadPart + tokenTailPart
    }

    private static let registrySession: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 10.0
        config.timeoutIntervalForResource = 15.0
        config.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        config.urlCache = nil
        config.httpCookieStorage = nil
        return URLSession(configuration: config)
    }()

    private struct GitHubContentsResponse: Decodable {
        let sha: String
        let content: String?
        let encoding: String?
    }

    private(set) var remoteRecords: [String: GoodAnisetteServerRecord] = [:]
    private(set) var localSessionRecords: [String: GoodAnisetteServerRecord] = [:]
    private(set) var lastRemoteFetchDate: Date?
    private(set) var isRefreshingRemote: Bool = false

    private var inFlightSyncKeys = Set<String>()

    private init() {
        loadCachedRecords()
    }

    nonisolated static func normalizeServerKey(_ raw: String) -> String {
        var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        while cleaned.hasSuffix("/") {
            cleaned.removeLast()
        }
        return cleaned
    }

    func allMergedGoodRecords() -> [String: GoodAnisetteServerRecord] {
        var merged = remoteRecords
        for (key, localRec) in localSessionRecords {
            if let remoteRec = merged[key] {
                if localRec.checkedAt >= remoteRec.checkedAt {
                    merged[key] = GoodAnisetteServerRecord(
                        address: localRec.address,
                        normalizedKey: key,
                        checkedAt: localRec.checkedAt,
                        pingMs: localRec.pingMs ?? remoteRec.pingMs,
                        isLocallyVerifiedInSession: localRec.isLocallyVerifiedInSession
                    )
                } else {
                    merged[key] = GoodAnisetteServerRecord(
                        address: remoteRec.address,
                        normalizedKey: key,
                        checkedAt: remoteRec.checkedAt,
                        pingMs: localRec.pingMs ?? remoteRec.pingMs,
                        isLocallyVerifiedInSession: localRec.isLocallyVerifiedInSession
                    )
                }
            } else {
                merged[key] = localRec
            }
        }
        return merged
    }

    func record(forServerAddress address: String) -> GoodAnisetteServerRecord? {
        let key = Self.normalizeServerKey(address)
        guard !key.isEmpty else { return nil }
        return allMergedGoodRecords()[key]
    }

    nonisolated static func formatVietnameseStatus(for record: GoodAnisetteServerRecord?, now: Date = Date()) -> String {
        guard let record else {
            return "Chưa có dữ liệu"
        }

        if record.checkedAt == .distantPast {
            return "Máy chủ tốt"
        }

        let elapsed = Int(now.timeIntervalSince(record.checkedAt))
        if elapsed < 60 {
            return "Máy chủ tốt, vừa kiểm tra xong"
        }

        if elapsed < 3600 {
            let mins = max(1, elapsed / 60)
            return "Máy chủ tốt, kiểm tra \(mins) phút trước"
        }

        if elapsed < 86400 {
            let hours = elapsed / 3600
            let remMins = (elapsed % 3600) / 60
            if remMins > 0 {
                return "Máy chủ tốt, kiểm tra \(hours) tiếng \(remMins) phút trước"
            } else {
                return "Máy chủ tốt, kiểm tra \(hours) tiếng trước"
            }
        }

        if elapsed < 86400 * 30 {
            let days = elapsed / 86400
            let remHours = (elapsed % 86400) / 3600
            if days == 1 && remHours > 0 {
                return "Máy chủ tốt, kiểm tra 1 ngày \(remHours) tiếng trước"
            }
            return "Máy chủ tốt, kiểm tra \(days) ngày trước"
        }

        let months = max(1, elapsed / (86400 * 30))
        return "Máy chủ tốt, kiểm tra \(months) tháng trước"
    }

    nonisolated static func quickPingV3(address: String, timeout: TimeInterval = 4.0) async -> Int? {
        var cleaned = address.trimmingCharacters(in: .whitespacesAndNewlines)
        while cleaned.hasSuffix("/") {
            cleaned.removeLast()
        }
        guard !cleaned.isEmpty else { return nil }
        let v3String = cleaned.lowercased().hasSuffix("/v3/client_info") ? cleaned : "\(cleaned)/v3/client_info"
        guard let url = URL(string: v3String) else { return nil }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = timeout
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let start = CFAbsoluteTimeGetCurrent()
        do {
            let (data, response) = try await DiagnosticNetworkProbe.session.data(for: request)
            let ms = max(1, Int((CFAbsoluteTimeGetCurrent() - start) * 1000))
            guard let http = response as? HTTPURLResponse,
                  http.statusCode == 200,
                  let raw = String(data: data, encoding: .utf8),
                  raw.contains("client_info") else {
                return nil
            }
            return ms
        } catch {
            return nil
        }
    }

    @discardableResult
    func refreshFromRawRemote() async -> [String: GoodAnisetteServerRecord] {
        if isRefreshingRemote {
            return allMergedGoodRecords()
        }
        isRefreshingRemote = true
        defer { isRefreshingRemote = false }

        if let rawText = await Self.fetchRawRegistryText() {
            let parsed = Self.parseRegistryText(rawText)
            self.remoteRecords = parsed
            self.lastRemoteFetchDate = Date()
            self.saveCachedRecords()
            NotificationCenter.default.post(name: .goodAnisetteRegistryDidUpdate, object: nil)
        }
        return allMergedGoodRecords()
    }

    func recordVerifiedGoodServerAndSyncToGitHub(address: String, serverName: String? = nil, pingMs: Int?) {
        let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
        let key = Self.normalizeServerKey(trimmed)
        guard !trimmed.isEmpty, !key.isEmpty else { return }

        let now = Date()
        let localRecord = GoodAnisetteServerRecord(
            address: trimmed,
            normalizedKey: key,
            checkedAt: now,
            pingMs: pingMs,
            isLocallyVerifiedInSession: true
        )
        localSessionRecords[key] = localRecord
        saveCachedRecords()
        NotificationCenter.default.post(name: .goodAnisetteRegistryDidUpdate, object: nil)

        guard !inFlightSyncKeys.contains(key) else { return }
        inFlightSyncKeys.insert(key)

        Task { @MainActor [weak self] in
            guard let self else { return }
            defer { self.inFlightSyncKeys.remove(key) }
            await self.syncServerToGitHubIfNeeded(address: trimmed, normalizedKey: key, serverName: serverName, pingMs: pingMs, verifiedAt: now)
        }
    }

    private func syncServerToGitHubIfNeeded(
        address: String,
        normalizedKey: String,
        serverName: String?,
        pingMs: Int?,
        verifiedAt: Date
    ) async {
        // Bước 1: Lấy dữ liệu maychutot.txt từ Raw URL và kiểm tra quy tắc 1 tiếng
        if let rawText = await Self.fetchRawRegistryText(from: Self.updateRawRegistryURLString) {
            let parsedRaw = Self.parseRegistryText(rawText)
            self.remoteRecords = parsedRaw
            self.lastRemoteFetchDate = Date()
            self.saveCachedRecords()
            NotificationCenter.default.post(name: .goodAnisetteRegistryDidUpdate, object: nil)

            if let existing = parsedRaw[normalizedKey], existing.checkedAt != .distantPast {
                let elapsed = verifiedAt.timeIntervalSince(existing.checkedAt)
                if elapsed > -300 && elapsed < Self.updateCooldownSeconds {
                    debugLog("[GoodRegistry] Máy chủ \(address) mới cập nhật \(Int(max(0, elapsed)))s trước (< 1 tiếng) — bỏ qua ghi GitHub.")
                    return
                }
            }
        }

        // Bước 2: Lấy bản mới nhất + SHA trực tiếp từ GitHub Contents API để tránh ghi đè & mất dữ liệu máy chủ khác
        for attempt in 0..<2 {
            let apiFetch = await Self.fetchGitHubFileContentAndSHA()
            guard let fetchResult = apiFetch else {
                debugLog("[GoodRegistry] Không thể đọc GitHub Contents API (lần \(attempt + 1)).")
                return
            }

            let latestText = fetchResult.contentText
            let parsedLatest = Self.parseRegistryText(latestText)
            self.remoteRecords = parsedLatest
            self.lastRemoteFetchDate = Date()
            self.saveCachedRecords()
            NotificationCenter.default.post(name: .goodAnisetteRegistryDidUpdate, object: nil)

            // Kiểm tra lại quy tắc 1 tiếng trên dữ liệu mới nhất từ API
            if let existing = parsedLatest[normalizedKey], existing.checkedAt != .distantPast {
                let elapsed = verifiedAt.timeIntervalSince(existing.checkedAt)
                if elapsed > -300 && elapsed < Self.updateCooldownSeconds {
                    debugLog("[GoodRegistry] API xác nhận \(address) vừa được cập nhật \(Int(max(0, elapsed)))s trước (< 1 tiếng) — bỏ qua.")
                    return
                }
            }

            // Gộp máy chủ này vào nội dung cũ (giữ nguyên 100% các máy chủ khác)
            let mergedText = Self.mergeServerIntoRawText(
                existingText: latestText,
                address: address,
                date: verifiedAt,
                pingMs: pingMs
            )

            let hostLabel = URL(string: address)?.host ?? serverName ?? address
            let commitMessage = parsedLatest[normalizedKey] == nil
                ? "Add good Anisette server: \(hostLabel)"
                : "Update good Anisette server: \(hostLabel)"

            let statusCode = await Self.uploadGitHubFileContent(
                mergedText: mergedText,
                sha: fetchResult.sha,
                commitMessage: commitMessage
            )

            if statusCode == 200 || statusCode == 201 {
                self.remoteRecords = Self.parseRegistryText(mergedText)
                self.lastRemoteFetchDate = Date()
                self.saveCachedRecords()
                NotificationCenter.default.post(name: .goodAnisetteRegistryDidUpdate, object: nil)
                debugLog("[GoodRegistry] Đã cập nhật máy chủ tốt \(address) lên maychutot.txt thành công.")
                return
            } else if statusCode == 409 {
                debugLog("[GoodRegistry] Xung đột SHA (409) khi ghi maychutot.txt — thử lại...")
                continue
            } else {
                debugLog("[GoodRegistry] Ghi maychutot.txt thất bại với HTTP \(statusCode).")
                return
            }
        }
    }

    private nonisolated static func fetchRawRegistryText(from urlString: String = rawRegistryURLString) async -> String? {
        let cacheBust = Int(Date().timeIntervalSince1970)
        guard let url = URL(string: "\(urlString)?t=\(cacheBust)") else { return nil }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 8.0
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await registrySession.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                return nil
            }
            return String(data: data, encoding: .utf8)
        } catch {
            return nil
        }
    }

    private nonisolated static func fetchGitHubFileContentAndSHA() async -> (contentText: String, sha: String?)? {
        guard let url = URL(string: "\(githubContentsAPIURLString)?ref=\(githubBranch)") else { return nil }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 10.0
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        request.setValue("Bearer \(assembledGitHubToken)", forHTTPHeaderField: "Authorization")
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
        request.setValue("SideStore-Anisette-Registry", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await registrySession.data(for: request)
            guard let http = response as? HTTPURLResponse else { return nil }
            if http.statusCode == 404 {
                return (contentText: "", sha: nil)
            }
            guard http.statusCode == 200 else { return nil }
            let decoded = try JSONDecoder().decode(GitHubContentsResponse.self, from: data)
            let rawBase64 = (decoded.content ?? "").components(separatedBy: .whitespacesAndNewlines).joined()
            let contentText: String
            if let fileData = Data(base64Encoded: rawBase64), let str = String(data: fileData, encoding: .utf8) {
                contentText = str
            } else {
                contentText = ""
            }
            return (contentText: contentText, sha: decoded.sha)
        } catch {
            return nil
        }
    }

    private nonisolated static func uploadGitHubFileContent(
        mergedText: String,
        sha: String?,
        commitMessage: String
    ) async -> Int {
        guard let url = URL(string: githubContentsAPIURLString),
              let contentData = mergedText.data(using: .utf8) else { return -1 }

        var body: [String: Any] = [
            "message": commitMessage,
            "content": contentData.base64EncodedString(),
            "branch": githubBranch
        ]
        if let sha, !sha.isEmpty {
            body["sha"] = sha
        }

        guard let jsonData = try? JSONSerialization.data(withJSONObject: body) else { return -1 }

        var request = URLRequest(url: url)
        request.httpMethod = "PUT"
        request.timeoutInterval = 12.0
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        request.setValue("Bearer \(assembledGitHubToken)", forHTTPHeaderField: "Authorization")
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("SideStore-Anisette-Registry", forHTTPHeaderField: "User-Agent")
        request.httpBody = jsonData

        do {
            let (_, response) = try await registrySession.data(for: request)
            return (response as? HTTPURLResponse)?.statusCode ?? -1
        } catch {
            return -1
        }
    }

    private nonisolated static func formatRegistryLine(address: String, date: Date, pingMs: Int?) -> String {
        let iso = ISO8601DateFormatter()
        iso.timeZone = TimeZone(secondsFromGMT: 7 * 3600) ?? .current
        iso.formatOptions = [.withInternetDateTime]
        let timeStr = iso.string(from: date)
        if let pingMs, pingMs > 0 {
            return "\(address) | \(timeStr) | \(pingMs)ms"
        }
        return "\(address) | \(timeStr)"
    }

    private nonisolated static func parseDateToken(_ raw: String) -> Date? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let isoFrac = ISO8601DateFormatter()
        isoFrac.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = isoFrac.date(from: trimmed) { return d }

        let isoPlain = ISO8601DateFormatter()
        isoPlain.formatOptions = [.withInternetDateTime]
        if let d = isoPlain.date(from: trimmed) { return d }

        if let epoch = Double(trimmed), epoch > 1_000_000_000 {
            let seconds = epoch > 1_000_000_000_000 ? (epoch / 1000.0) : epoch
            return Date(timeIntervalSince1970: seconds)
        }

        let formats = [
            "yyyy-MM-dd HH:mm:ss ZZZZZ",
            "yyyy-MM-dd HH:mm:ss",
            "yyyy/MM/dd HH:mm:ss",
            "dd/MM/yyyy HH:mm:ss",
            "dd/MM/yyyy HH:mm",
            "dd-MM-yyyy HH:mm:ss",
            "dd-MM-yyyy HH:mm"
        ]
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = TimeZone(secondsFromGMT: 7 * 3600) ?? .current
        for fmt in formats {
            df.dateFormat = fmt
            if let d = df.date(from: trimmed) { return d }
        }
        return nil
    }

    private nonisolated static func parseRegistryLine(_ rawLine: String) -> GoodAnisetteServerRecord? {
        let trimmed = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.hasPrefix("#"), !trimmed.hasPrefix("//") else {
            return nil
        }

        let parts: [String]
        if trimmed.contains("|") {
            parts = trimmed.components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        } else if trimmed.contains(",") {
            parts = trimmed.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        } else if trimmed.contains(";") {
            parts = trimmed.components(separatedBy: ";").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        } else {
            parts = trimmed.components(separatedBy: .whitespaces).filter { !$0.isEmpty }
        }

        guard let first = parts.first, !first.isEmpty else { return nil }
        let address: String
        if first.lowercased().hasPrefix("http://") || first.lowercased().hasPrefix("https://") {
            address = first
        } else if first.contains(".") {
            address = "https://\(first)"
        } else {
            return nil
        }

        let key = normalizeServerKey(address)
        guard !key.isEmpty else { return nil }

        var parsedDate: Date = .distantPast
        if parts.count >= 2 {
            if let d = parseDateToken(parts[1]) {
                parsedDate = d
            } else if parts.count >= 3, let d = parseDateToken("\(parts[1]) \(parts[2])") {
                parsedDate = d
            }
        }

        var pingMs: Int? = nil
        if parts.count >= 3 {
            let lastDigits = parts.last?.filter { $0.isNumber } ?? ""
            if let parsedPing = Int(lastDigits), parsedPing > 0, parsedPing < 60_000 {
                pingMs = parsedPing
            }
        }

        return GoodAnisetteServerRecord(
            address: address,
            normalizedKey: key,
            checkedAt: parsedDate,
            pingMs: pingMs,
            isLocallyVerifiedInSession: false
        )
    }

    private nonisolated static func parseRegistryText(_ text: String) -> [String: GoodAnisetteServerRecord] {
        let normalizedNewlines = text
            .replacingOccurrences(of: "\u{FEFF}", with: "")
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        var map: [String: GoodAnisetteServerRecord] = [:]
        for line in normalizedNewlines.components(separatedBy: "\n") {
            if let rec = parseRegistryLine(line) {
                if let existing = map[rec.normalizedKey] {
                    if rec.checkedAt >= existing.checkedAt {
                        map[rec.normalizedKey] = rec
                    }
                } else {
                    map[rec.normalizedKey] = rec
                }
            }
        }
        return map
    }

    private nonisolated static func mergeServerIntoRawText(
        existingText: String,
        address: String,
        date: Date,
        pingMs: Int?
    ) -> String {
        let normalizedTarget = normalizeServerKey(address)
        let cleanAddress = address.trimmingCharacters(in: .whitespacesAndNewlines)
        let newLine = formatRegistryLine(address: cleanAddress, date: date, pingMs: pingMs)

        let normalizedNewlines = existingText
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")

        var lines = normalizedNewlines.isEmpty ? [] : normalizedNewlines.components(separatedBy: "\n")
        while lines.last?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == true {
            lines.removeLast()
        }

        var didReplace = false
        for idx in lines.indices {
            if let parsed = parseRegistryLine(lines[idx]), parsed.normalizedKey == normalizedTarget {
                if !didReplace {
                    lines[idx] = newLine
                    didReplace = true
                }
            }
        }

        if !didReplace {
            lines.append(newLine)
        }

        return lines.joined(separator: "\n") + "\n"
    }

    private func loadCachedRecords() {
        let ud = UserDefaults.standard
        if let data = ud.data(forKey: Self.cachedRemoteDefaultsKey),
           let decoded = try? JSONDecoder().decode([String: GoodAnisetteServerRecord].self, from: data) {
            self.remoteRecords = decoded
        }
        if let data = ud.data(forKey: Self.cachedLocalDefaultsKey),
           let decoded = try? JSONDecoder().decode([String: GoodAnisetteServerRecord].self, from: data) {
            // Dữ liệu phiên trước giữ lại nhưng đánh dấu không phải phiên hiện tại
            var migrated: [String: GoodAnisetteServerRecord] = [:]
            for (k, v) in decoded {
                migrated[k] = GoodAnisetteServerRecord(
                    address: v.address,
                    normalizedKey: v.normalizedKey,
                    checkedAt: v.checkedAt,
                    pingMs: v.pingMs,
                    isLocallyVerifiedInSession: false
                )
            }
            self.localSessionRecords = migrated
        }
    }

    private func saveCachedRecords() {
        let ud = UserDefaults.standard
        if let data = try? JSONEncoder().encode(remoteRecords) {
            ud.set(data, forKey: Self.cachedRemoteDefaultsKey)
        }
        if let data = try? JSONEncoder().encode(localSessionRecords) {
            ud.set(data, forKey: Self.cachedLocalDefaultsKey)
        }
    }
}

private enum DiagnosticSerialHelper {
    static func normalize(_ raw: String?) -> String {
        guard let raw else { return "" }
        var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .replacingOccurrences(of: ":", with: "")
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "-", with: "")
        if cleaned.hasPrefix("0x") {
            cleaned = String(cleaned.dropFirst(2))
        }
        while cleaned.count > 1 && cleaned.first == "0" {
            cleaned.removeFirst()
        }
        return cleaned
    }

    static func conciseServerName(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.lowercased().hasPrefix("sidestore ") {
            let dropped = String(trimmed.dropFirst("SideStore ".count)).trimmingCharacters(in: .whitespacesAndNewlines)
            if !dropped.isEmpty {
                return dropped
            }
        }
        return trimmed
    }
}

private enum DiagnosticNetworkProbe {
    static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 5.0
        config.timeoutIntervalForResource = 5.2
        config.waitsForConnectivity = false
        config.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        config.urlCache = nil
        config.httpCookieStorage = nil
        config.httpMaximumConnectionsPerHost = 6
        return URLSession(configuration: config)
    }()

    /// Kiểm tra nhanh thiết bị có mạng Internet hay đang Mất mạng / Chế độ máy bay
    static func hasActiveInternetConnection() async -> Bool {
        if !hasExternalNetworkInterface() {
            return false
        }

        return await withCheckedContinuation { continuation in
            let monitor = NWPathMonitor()
            let queue = DispatchQueue(label: "SideStore.DiagnosticNetworkCheck")
            final class ResumeGate: @unchecked Sendable {
                private let lock = NSLock()
                private var resumed = false
                func tryEnter() -> Bool {
                    lock.lock()
                    defer { lock.unlock() }
                    if resumed { return false }
                    resumed = true
                    return true
                }
            }
            let gate = ResumeGate()

            monitor.pathUpdateHandler = { path in
                guard gate.tryEnter() else { return }
                monitor.cancel()
                let satisfied = (path.status == .satisfied) && (
                    path.usesInterfaceType(.wifi) ||
                    path.usesInterfaceType(.cellular) ||
                    path.usesInterfaceType(.wiredEthernet)
                )
                continuation.resume(returning: satisfied)
            }
            monitor.start(queue: queue)

            queue.asyncAfter(deadline: .now() + 0.6) {
                guard gate.tryEnter() else { return }
                let currentPath = monitor.currentPath
                monitor.cancel()
                let satisfied = (currentPath.status == .satisfied) && (
                    currentPath.usesInterfaceType(.wifi) ||
                    currentPath.usesInterfaceType(.cellular) ||
                    currentPath.usesInterfaceType(.wiredEthernet)
                )
                continuation.resume(returning: satisfied)
            }
        }
    }

    private static func hasExternalNetworkInterface() -> Bool {
        #if targetEnvironment(simulator)
        return true
        #else
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let firstAddr = ifaddr else { return false }
        defer { freeifaddrs(ifaddr) }

        var ptr: UnsafeMutablePointer<ifaddrs>? = firstAddr
        while let current = ptr {
            let flags = Int32(current.pointee.ifa_flags)
            let isUp = (flags & IFF_UP) != 0 && (flags & IFF_RUNNING) != 0
            let isLoopback = (flags & IFF_LOOPBACK) != 0

            if isUp && !isLoopback,
               let namePtr = current.pointee.ifa_name,
               let addr = current.pointee.ifa_addr {
                let name = String(cString: namePtr)
                if name.hasPrefix("en") || name.hasPrefix("pdp_ip") || name.hasPrefix("bridge") {
                    let family = Int32(addr.pointee.sa_family)
                    if family == AF_INET {
                        let sin = addr.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { $0.pointee }
                        var buffer = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
                        var addrCopy = sin.sin_addr
                        inet_ntop(AF_INET, &addrCopy, &buffer, socklen_t(INET_ADDRSTRLEN))
                        let ip = String(cString: buffer)
                        if !ip.isEmpty && !ip.hasPrefix("169.254.") && ip != "0.0.0.0" {
                            return true
                        }
                    } else if family == AF_INET6 {
                        let sin6 = addr.withMemoryRebound(to: sockaddr_in6.self, capacity: 1) { $0.pointee }
                        var buffer = [CChar](repeating: 0, count: Int(INET6_ADDRSTRLEN))
                        var addr6Copy = sin6.sin6_addr
                        inet_ntop(AF_INET6, &addr6Copy, &buffer, socklen_t(INET6_ADDRSTRLEN))
                        let ip6 = String(cString: buffer).lowercased()
                        if !ip6.isEmpty && !ip6.hasPrefix("fe80:") && ip6 != "::1" {
                            return true
                        }
                    }
                }
            }
            ptr = current.pointee.ifa_next
        }
        return false
        #endif
    }
}

private struct ServerCheckTimeoutError: LocalizedError, Sendable {
    var errorDescription: String? {
        return "Quá thời gian phản hồi"
    }
}

@MainActor
private final class MainActorBox<Value> {
    var value: Value?
}

private struct DiagnosticCSSTheme {
    static let white = UIColor.white
    static let cardBackground = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 27/255, green: 31/255, blue: 48/255, alpha: 1.0)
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
    static let popupBorder = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(white: 1.0, alpha: 0.16)
            : UIColor.white.withAlphaComponent(0.88)
    }
    static let cardShadow = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor.black.withAlphaComponent(0.32)
            : UIColor(red: 0/255, green: 123/255, blue: 255/255, alpha: 0.09)
    }
    static let dimBackdrop = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor.black.withAlphaComponent(0.65)
            : UIColor.black.withAlphaComponent(0.48)
    }
    static let blue = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 64/255, green: 156/255, blue: 255/255, alpha: 1.0)
            : UIColor(red: 0/255, green: 122/255, blue: 255/255, alpha: 1.0)
    }
    static let bluePressed = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 36/255, green: 128/255, blue: 235/255, alpha: 1.0)
            : UIColor(red: 0/255, green: 98/255, blue: 214/255, alpha: 1.0)
    }
    static let purple = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 162/255, green: 120/255, blue: 248/255, alpha: 1.0)
            : UIColor(red: 111/255, green: 66/255, blue: 193/255, alpha: 1.0)
    }
    static let indigo = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 130/255, green: 128/255, blue: 255/255, alpha: 1.0)
            : UIColor(red: 88/255, green: 86/255, blue: 214/255, alpha: 1.0)
    }
    static let teal = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 52/255, green: 205/255, blue: 228/255, alpha: 1.0)
            : UIColor(red: 20/255, green: 155/255, blue: 178/255, alpha: 1.0)
    }
    static let orange = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 255/255, green: 154/255, blue: 56/255, alpha: 1.0)
            : UIColor(red: 245/255, green: 122/255, blue: 16/255, alpha: 1.0)
    }
    static let green = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 56/255, green: 212/255, blue: 96/255, alpha: 1.0)
            : UIColor(red: 36/255, green: 162/255, blue: 68/255, alpha: 1.0)
    }
    static let red = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 255/255, green: 88/255, blue: 104/255, alpha: 1.0)
            : UIColor(red: 220/255, green: 53/255, blue: 69/255, alpha: 1.0)
    }
    static let magenta = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 255/255, green: 82/255, blue: 142/255, alpha: 1.0)
            : UIColor(red: 228/255, green: 30/255, blue: 99/255, alpha: 1.0)
    }

    static let bgGradientStartColor = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 17/255, green: 19/255, blue: 31/255, alpha: 1.0)
            : UIColor(red: 243/255, green: 226/255, blue: 255/255, alpha: 1.0)
    }
    static let bgGradientEndColor = UIColor { trait in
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

    static let cornerRadius: CGFloat = 18.0
}

private final class DiagnosticGradientBackgroundView: UIView {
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

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if previousTraitCollection?.hasDifferentColorAppearance(comparedTo: traitCollection) == true {
            updateGradientColors()
        }
    }

    private func setupGradient() {
        guard let gradientLayer = self.layer as? CAGradientLayer else { return }
        gradientLayer.startPoint = CGPoint(x: 0.0, y: 0.0)
        gradientLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
        updateGradientColors()
    }

    private func updateGradientColors() {
        guard let gradientLayer = self.layer as? CAGradientLayer else { return }
        gradientLayer.colors = [
            DiagnosticCSSTheme.bgGradientStartColor.resolvedColor(with: traitCollection).cgColor,
            DiagnosticCSSTheme.bgGradientEndColor.resolvedColor(with: traitCollection).cgColor
        ]
    }
}

private final class DiagnosticHeroGradientView: UIView {
    override class var layerClass: AnyClass {
        return CAGradientLayer.self
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        configureGradient()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        configureGradient()
    }

    private func configureGradient() {
        guard let grad = self.layer as? CAGradientLayer else { return }
        grad.colors = [
            DiagnosticCSSTheme.heroStartColor.resolvedColor(with: traitCollection).cgColor,
            DiagnosticCSSTheme.heroEndColor.resolvedColor(with: traitCollection).cgColor
        ]
        grad.startPoint = CGPoint(x: 0.0, y: 0.0)
        grad.endPoint = CGPoint(x: 1.0, y: 1.0)
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if previousTraitCollection?.hasDifferentColorAppearance(comparedTo: traitCollection) == true {
            configureGradient()
        }
    }
}


enum DiagnosticCheckState: Sendable {
    case idle
    case running(String)
    case success(String)
    case warning(String)
    case failure(String)

    var isHealthy: Bool {
        if case .success = self { return true }
        return false
    }

    var messageText: String {
        switch self {
        case .idle: return "Chưa kiểm tra"
        case .running(let m), .success(let m), .warning(let m), .failure(let m): return m
        }
    }
}

struct VerifiedAnisetteServerInfo: Sendable, Hashable {
    let name: String
    let address: String
    let pingMs: Int
    let totalMs: Int
    let testedAppName: String
}

enum AnisetteScanSummary: Sendable {
    case skippedNotSignedIn
    case skippedNoNetwork
    case currentServerHealthy(serverLabel: String, pingMs: Int, totalMs: Int)
    case appleAccountIssue(serverLabel: String, errorDetail: String)
    case scanningAlternativesLive(
        failedServerLabel: String,
        failedReason: String,
        progressText: String,
        foundHealthyServers: [VerifiedAnisetteServerInfo],
        completedCount: Int,
        totalOtherCount: Int
    )
    case currentFailedFoundAlternatives(
        failedServerLabel: String,
        failedReason: String,
        healthyServers: [VerifiedAnisetteServerInfo],
        totalScannedOtherCount: Int
    )
    case allServersFailed(
        failedServerLabel: String,
        totalScannedCount: Int,
        lastErrorDetail: String
    )

    var isAnisetteHealthy: Bool {
        switch self {
        case .currentServerHealthy, .skippedNotSignedIn, .skippedNoNetwork:
            return true
        case .appleAccountIssue, .scanningAlternativesLive, .currentFailedFoundAlternatives, .allServersFailed:
            return false
        }
    }
}

struct FullSystemDiagnosticReport: Sendable {
    let timestamp: Date
    let stepStates: [DiagnosticCheckState]
    let step5InstalledAppCount: Int?
    let remediationTips: [String]
    let anisetteSummary: AnisetteScanSummary?

    var isCompletelyHealthy: Bool {
        let allStepsOK = stepStates.allSatisfy { $0.isHealthy }
        if !allStepsOK { return false }
        if let summary = anisetteSummary {
            if case .currentServerHealthy = summary { return true }
            return false
        }
        return true
    }
}


extension TabBarController
{
    fileprivate enum Tab: Int, CaseIterable
    {
        case news
        case sources
        case browse
        case myApps
        case settings

        var vietnameseTitle: String {
            switch self {
            case .news:     return "Tổng quan"
            case .sources:  return "Sửa lỗi"
            case .browse:   return "Kho App"
            case .myApps:   return "Ứng dụng"
            case .settings: return "Cài đặt"
            }
        }

        var normalSymbolName: String {
            switch self {
            case .news:     return "checkmark.shield"
            case .sources:  return "wrench.and.screwdriver"
            case .browse:   return "square.grid.2x2"
            case .myApps:   return "square.stack.3d.up"
            case .settings: return "gearshape"
            }
        }

        var selectedSymbolName: String {
            switch self {
            case .news:     return "checkmark.shield.fill"
            case .sources:  return "wrench.and.screwdriver.fill"
            case .browse:   return "square.grid.2x2.fill"
            case .myApps:   return "square.stack.3d.up.fill"
            case .settings: return "gearshape.fill"
            }
        }
    }
}

final class TabBarController: UITabBarController, UITabBarControllerDelegate
{
    private var initialSegue: (identifier: String, sender: Any?)?
    private var _viewDidAppear = false
    private var didTriggerStartupAutoCheck = false

    private var sourcesViewController: SourcesViewController!

    private lazy var cachedNormalIcons: [Tab: UIImage] = {
        let cfg = UIImage.SymbolConfiguration(pointSize: 18, weight: .medium)
        var dict: [Tab: UIImage] = [:]
        for tab in Tab.allCases {
            dict[tab] = UIImage(systemName: tab.normalSymbolName, withConfiguration: cfg)
        }
        return dict
    }()

    private lazy var cachedSelectedIcons: [Tab: UIImage] = {
        let cfg = UIImage.SymbolConfiguration(pointSize: 18, weight: .bold)
        var dict: [Tab: UIImage] = [:]
        for tab in Tab.allCases {
            dict[tab] = UIImage(systemName: tab.selectedSymbolName, withConfiguration: cfg)
        }
        return dict
    }()

    required init?(coder aDecoder: NSCoder)
    {
        super.init(coder: aDecoder)

        NotificationCenter.default.addObserver(self, selector: #selector(TabBarController.importApp(_:)), name: AppDelegate.importAppDeepLinkNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(TabBarController.presentSources(_:)), name: AppDelegate.addSourceDeepLinkNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(TabBarController.openErrorLog(_:)), name: ToastView.openErrorLogNotification, object: nil)
    }

    private func syncGlobalSavedAppearanceMode()
    {
        let rawMode = UserDefaults.standard.integer(forKey: "com.sidestore.settings.appearanceMode")
        let style: UIUserInterfaceStyle
        switch rawMode {
        case 1: style = .light
        case 2: style = .dark
        default: style = .unspecified
        }
        self.overrideUserInterfaceStyle = style
        let windows = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
        for window in windows where window.overrideUserInterfaceStyle != style {
            window.overrideUserInterfaceStyle = style
        }
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?)
    {
        super.traitCollectionDidChange(previousTraitCollection)
        if previousTraitCollection?.hasDifferentColorAppearance(comparedTo: traitCollection) == true {
            self.configureAdaptiveTabBarAppearance()
            self.applyVietnameseTabBarItems()
        }
    }

    override func viewDidLoad()
    {
        super.viewDidLoad()
        debugLog("[TabBarController] viewDidLoad()")

        self.syncGlobalSavedAppearanceMode()
        self.delegate = self
        self.configureAdaptiveTabBarAppearance()

        if let viewControllers = self.viewControllers {
            for vc in viewControllers {
                if let nav = vc as? UINavigationController,
                   let foundSources = nav.viewControllers.first as? SourcesViewController {
                    self.sourcesViewController = foundSources
                    break
                } else if let foundSources = vc as? SourcesViewController {
                    self.sourcesViewController = foundSources
                    break
                }
            }
        }

        self.applyVietnameseTabBarItems()
        self.selectedIndex = Tab.myApps.rawValue
    }

    private func configureAdaptiveTabBarAppearance()
    {
        let appearance = UITabBarAppearance()
        appearance.configureWithDefaultBackground()
        appearance.backgroundColor = DiagnosticCSSTheme.cardBackground.withAlphaComponent(0.95)
        appearance.shadowColor = DiagnosticCSSTheme.border

        let normalAttrs: [NSAttributedString.Key: Any] = [
            .foregroundColor: DiagnosticCSSTheme.subText,
            .font: UIFont.systemFont(ofSize: 10.5, weight: .semibold)
        ]
        let selectedAttrs: [NSAttributedString.Key: Any] = [
            .foregroundColor: DiagnosticCSSTheme.blue,
            .font: UIFont.systemFont(ofSize: 10.5, weight: .bold)
        ]

        let itemAppearances = [
            appearance.stackedLayoutAppearance,
            appearance.inlineLayoutAppearance,
            appearance.compactInlineLayoutAppearance
        ]
        for itemApp in itemAppearances {
            itemApp.normal.iconColor = DiagnosticCSSTheme.subText
            itemApp.normal.titleTextAttributes = normalAttrs
            itemApp.selected.iconColor = DiagnosticCSSTheme.blue
            itemApp.selected.titleTextAttributes = selectedAttrs
        }

        self.tabBar.tintColor = DiagnosticCSSTheme.blue
        self.tabBar.unselectedItemTintColor = DiagnosticCSSTheme.subText
        self.tabBar.standardAppearance = appearance
        if #available(iOS 15.0, *) {
            self.tabBar.scrollEdgeAppearance = appearance
        }
    }

    override func viewWillAppear(_ animated: Bool)
    {
        super.viewWillAppear(animated)
        self.applyVietnameseTabBarItems()
    }

    override func viewDidAppear(_ animated: Bool)
    {
        super.viewDidAppear(animated)
        debugLog("[TabBarController] viewDidAppear() — TabBarController is now visible")

        self.applyVietnameseTabBarItems()

        _viewDidAppear = true

        if let (identifier, sender) = self.initialSegue
        {
            self.initialSegue = nil
            self.performSegue(withIdentifier: identifier, sender: sender)
        }

        if !didTriggerStartupAutoCheck {
            didTriggerStartupAutoCheck = true
            Task {
                await GoodAnisetteRegistryManager.shared.refreshFromRawRemote()
            }
            SystemDiagnosticEngine.shared.runBackgroundStartupCheckIfNeeded(on: self)
        }
    }

    override func performSegue(withIdentifier identifier: String, sender: Any?)
    {
        guard _viewDidAppear else {
            self.initialSegue = (identifier, sender)
            return
        }

        super.performSegue(withIdentifier: identifier, sender: sender)
    }

    fileprivate func applyVietnameseTabBarItems()
    {
        guard let viewControllers = self.viewControllers else { return }

        for tab in Tab.allCases
        {
            guard tab.rawValue < viewControllers.count else { continue }
            let vc = viewControllers[tab.rawValue]

            let title = tab.vietnameseTitle
            let normalImage = cachedNormalIcons[tab]
            let selectedImage = cachedSelectedIcons[tab]

            vc.tabBarItem.title = title
            vc.tabBarItem.image = normalImage
            vc.tabBarItem.selectedImage = selectedImage

            if let nav = vc as? UINavigationController, let rootVC = nav.viewControllers.first
            {
                if tab == .browse
                {
                    rootVC.title = title
                    rootVC.navigationItem.title = title
                }
                else if let currentTitle = rootVC.title,
                        ["News", "Sources", "Browse", "My Apps", "Settings"].contains(currentTitle)
                {
                    rootVC.title = title
                }

                rootVC.tabBarItem.title = title
                rootVC.tabBarItem.image = normalImage
                rootVC.tabBarItem.selectedImage = selectedImage
            }
        }
    }

    func tabBarController(_ tabBarController: UITabBarController, didSelect viewController: UIViewController)
    {
        self.applyVietnameseTabBarItems()

        DispatchQueue.main.async { [weak self] in
            self?.applyVietnameseTabBarItems()
        }
    }

    @MainActor
    func navigateToSystemDiagnostic(with report: FullSystemDiagnosticReport? = nil)
    {
        SystemDiagnosticEngine.shared.cancelBackgroundStartupCheck()

        if let report {
            SystemDiagnosticEngine.shared.latestReport = report
        }

        if let vcs = self.viewControllers {
            for (idx, vc) in vcs.enumerated() {
                if let diagVC = vc as? SystemDiagnosticViewController {
                    self.selectedIndex = idx
                    diagVC.applyExternalReportIfAvailable()
                    self.applyVietnameseTabBarItems()
                    return
                }
                if let nav = vc as? UINavigationController,
                   let diagVC = nav.viewControllers.first(where: { $0 is SystemDiagnosticViewController }) as? SystemDiagnosticViewController {
                    self.selectedIndex = idx
                    nav.popToViewController(diagVC, animated: false)
                    diagVC.applyExternalReportIfAvailable()
                    self.applyVietnameseTabBarItems()
                    return
                }
            }
        }

        let modalDiag = SystemDiagnosticViewController()
        let nav = UINavigationController(rootViewController: modalDiag)
        nav.modalPresentationStyle = .pageSheet
        self.topMostPresenter().present(nav, animated: true)
    }

    @MainActor
    fileprivate func topMostPresenter() -> UIViewController
    {
        var top: UIViewController = self
        while let presented = top.presentedViewController, !presented.isBeingDismissed {
            top = presented
        }
        return top
    }
}

extension TabBarController
{
    @objc func presentSources(_ sender: Any)
    {
        if let presentedViewController = self.presentedViewController
        {
            presentedViewController.dismiss(animated: true) {
                self.presentSources(sender)
            }
            return
        }

        if let notification = (sender as? Notification),
           let sourceURL = notification.userInfo?[AppDelegate.addSourceDeepLinkURLKey] as? URL
        {
            self.sourcesViewController?.deepLinkSourceURL = sourceURL
        }

        if let sourcesVC = self.sourcesViewController,
           let vcs = self.viewControllers,
           let targetIndex = vcs.firstIndex(where: {
               $0 === sourcesVC || (($0 as? UINavigationController)?.viewControllers.contains(sourcesVC) == true)
           }) {
            self.selectedIndex = targetIndex
        } else {
            self.selectedIndex = Tab.sources.rawValue
        }
        self.applyVietnameseTabBarItems()
    }
}

private extension TabBarController
{
    @objc func importApp(_ notification: Notification)
    {
        SystemDiagnosticEngine.shared.cancelBackgroundStartupCheck()
        self.selectedIndex = Tab.myApps.rawValue
        self.applyVietnameseTabBarItems()
    }

    @objc func openErrorLog(_ notification: Notification)
    {
        self.selectedIndex = Tab.settings.rawValue
        self.applyVietnameseTabBarItems()
    }
}


struct StartupHealthyBannerInfo: Sendable {
    let serverName: String
    let serverAddress: String
    let pingMs: Int
    let totalMs: Int
    let didAutoSwitch: Bool
    let previousServerName: String?
    let didRecoverAppleToken: Bool
}

@MainActor
final class SystemDiagnosticEngine
{
    static let shared = SystemDiagnosticEngine()

    private(set) var isRunning: Bool = false
    private(set) var isRunningFullDiagnostic: Bool = false
    private(set) var isRunningBackgroundCheck: Bool = false

    var latestReport: FullSystemDiagnosticReport?
    var latestStartupAnisetteSummary: AnisetteScanSummary?
    fileprivate var latestHealthyBannerInfo: StartupHealthyBannerInfo?

    private var backgroundStartupTask: Task<Void, Never>?
    private var backgroundActivityMonitorTask: Task<Void, Never>?
    private var backgroundStartupTaskID: UUID?
    private weak var activeStartupPopup: SystemDiagnosticStartupPopupViewController?
    private var isPresentingStartupPopup = false

    private var isFetchingAnisetteData = false
    private var anisetteFetchWaiters: [(id: UUID, continuation: CheckedContinuation<Void, Never>)] = []

    private struct V3ServerProbeCandidate: Sendable {
        let name: String
        let address: String
        let normalizedKey: String
        let url: URL
        let isCurrent: Bool
    }

    private enum V3ClientInfoProbeOutcome: Sendable {
        case aliveV3(candidate: V3ServerProbeCandidate, clientInfo: String, userAgent: String?, pingMs: Int)
        case legacyOrInvalid(candidate: V3ServerProbeCandidate, isLegacyV1: Bool, reason: String)
        case networkFailure(candidate: V3ServerProbeCandidate, reason: String)
        case cancelled
    }

    private struct AliveV3ServerEntry: Sendable {
        let candidate: V3ServerProbeCandidate
        let clientInfo: String
        let userAgent: String?
        let pingMs: Int

        /// 0 = macOS ADI (ưu tiên cao nhất cho Xcode token), 1 = Trung lập, 2 = Windows ADI (dự phòng cuối)
        var platformPriority: Int {
            let ci = clientInfo.lowercased()
            let nameLower = candidate.name.lowercased()
            if ci.contains("windows") || ci.contains("<pc>") || ci.contains("microsoft") || nameLower.contains("windows") {
                return 2
            }
            if ci.contains("mac") || ci.contains("darwin") || ci.contains("os x") {
                return 0
            }
            return 1
        }

        var isWindowsADI: Bool {
            return platformPriority == 2
        }
    }

    @MainActor
    private final class V3StreamingQueue {
        private var buffer: [AliveV3ServerEntry] = []
        private var isFinished: Bool = false
        private var waiter: CheckedContinuation<AliveV3ServerEntry?, Never>?
        private let strictlyPreferCurrentIfAlive: Bool
        private var waitingForCurrentProbe: Bool
        private var waitingForPreferredMacProbe: Bool
        private var graceTimeoutTask: Task<Void, Never>?

        var aliveV3Count: Int = 0
        var step1LastFailureDetail: String = "Không có máy chủ V3 phản hồi"
        var step1CurrentServerFailureReason: String? = nil

        init(
            hasCurrentCandidate: Bool,
            strictlyPreferCurrentIfAlive: Bool,
            preferMacOverWindows: Bool = true
        ) {
            self.waitingForCurrentProbe = hasCurrentCandidate
            self.strictlyPreferCurrentIfAlive = strictlyPreferCurrentIfAlive
            self.waitingForPreferredMacProbe = preferMacOverWindows && !strictlyPreferCurrentIfAlive
        }

        private var isHoldingInitialRelease: Bool {
            if isFinished { return false }
            if waitingForCurrentProbe { return true }
            if waitingForPreferredMacProbe && !buffer.isEmpty && buffer.allSatisfy({ $0.isWindowsADI }) {
                return true
            }
            return false
        }

        func startInitialGraceTimer(seconds: TimeInterval) {
            guard waitingForCurrentProbe || waitingForPreferredMacProbe else { return }
            graceTimeoutTask?.cancel()
            let ns = UInt64(max(0.1, seconds) * 1_000_000_000)
            graceTimeoutTask = Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: ns)
                guard let self, !Task.isCancelled else { return }
                self.releaseInitialProbeHold()
            }
        }

        func releaseInitialProbeHold() {
            guard waitingForCurrentProbe || waitingForPreferredMacProbe else { return }
            waitingForCurrentProbe = false
            waitingForPreferredMacProbe = false
            graceTimeoutTask?.cancel()
            graceTimeoutTask = nil
            flushWaiterIfReady()
        }

        private func cancelGraceTimerIfNoHoldNeeded() {
            if !waitingForCurrentProbe && !waitingForPreferredMacProbe {
                graceTimeoutTask?.cancel()
                graceTimeoutTask = nil
            }
        }

        private func sortBuffer() {
            if strictlyPreferCurrentIfAlive {
                buffer.sort { lhs, rhs in
                    if lhs.candidate.isCurrent != rhs.candidate.isCurrent {
                        return lhs.candidate.isCurrent
                    }
                    if lhs.platformPriority != rhs.platformPriority {
                        return lhs.platformPriority < rhs.platformPriority
                    }
                    return lhs.pingMs < rhs.pingMs
                }
                return
            }

            buffer.sort { lhs, rhs in
                if lhs.platformPriority != rhs.platformPriority {
                    return lhs.platformPriority < rhs.platformPriority
                }
                return lhs.pingMs < rhs.pingMs
            }

            if let currentIdx = buffer.firstIndex(where: { $0.candidate.isCurrent && !$0.isWindowsADI }),
               currentIdx > 0 {
                let currentEntry = buffer[currentIdx]
                let fastestSameTierPing = buffer[0].pingMs
                if currentEntry.pingMs <= 600 || (currentEntry.pingMs - fastestSameTierPing) <= 250 {
                    let preferredCurrent = buffer.remove(at: currentIdx)
                    buffer.insert(preferredCurrent, at: 0)
                }
            }
        }

        private func flushWaiterIfReady() {
            guard let waiter = self.waiter else { return }
            if !isHoldingInitialRelease {
                if !buffer.isEmpty {
                    self.waiter = nil
                    let nextEntry = buffer.removeFirst()
                    waiter.resume(returning: nextEntry)
                } else if isFinished {
                    self.waiter = nil
                    waiter.resume(returning: nil)
                }
            } else if isFinished {
                waitingForCurrentProbe = false
                waitingForPreferredMacProbe = false
                self.waiter = nil
                let nextEntry = buffer.isEmpty ? nil : buffer.removeFirst()
                waiter.resume(returning: nextEntry)
            }
        }

        func push(_ entry: AliveV3ServerEntry) {
            guard !isFinished else { return }
            aliveV3Count += 1
            buffer.append(entry)
            if entry.candidate.isCurrent {
                waitingForCurrentProbe = false
            }
            if !entry.isWindowsADI {
                waitingForPreferredMacProbe = false
            }
            sortBuffer()
            cancelGraceTimerIfNoHoldNeeded()
            flushWaiterIfReady()
        }

        func recordFailure(reason: String, isCurrent: Bool) {
            step1LastFailureDetail = reason
            if isCurrent {
                step1CurrentServerFailureReason = reason
                if waitingForCurrentProbe {
                    waitingForCurrentProbe = false
                    cancelGraceTimerIfNoHoldNeeded()
                    flushWaiterIfReady()
                }
            }
        }

        func finishProbing() {
            guard !isFinished else { return }
            isFinished = true
            waitingForCurrentProbe = false
            waitingForPreferredMacProbe = false
            graceTimeoutTask?.cancel()
            graceTimeoutTask = nil
            flushWaiterIfReady()
        }

        func abort() {
            isFinished = true
            waitingForCurrentProbe = false
            waitingForPreferredMacProbe = false
            graceTimeoutTask?.cancel()
            graceTimeoutTask = nil
            buffer.removeAll()
            if let waiter = self.waiter {
                self.waiter = nil
                waiter.resume(returning: nil)
            }
        }

        func next() async -> AliveV3ServerEntry? {
            if Task.isCancelled {
                abort()
                return nil
            }
            if !isHoldingInitialRelease {
                if !buffer.isEmpty {
                    return buffer.removeFirst()
                }
                if isFinished {
                    return nil
                }
            }
            return await withTaskCancellationHandler {
                await withCheckedContinuation { continuation in
                    if Task.isCancelled {
                        continuation.resume(returning: nil)
                    } else if !self.isHoldingInitialRelease && !self.buffer.isEmpty {
                        continuation.resume(returning: self.buffer.removeFirst())
                    } else if self.isFinished {
                        continuation.resume(returning: nil)
                    } else {
                        self.waiter = continuation
                    }
                }
            } onCancel: { [weak self] in
                Task { @MainActor [weak self] in
                    self?.abort()
                }
            }
        }
    }

    private init() {}

    private func hasActiveAppRefreshOrInstall(includeStoreApps: Bool = true) -> Bool
    {
        let context = DatabaseManager.shared.viewContext
        var installedApps: [InstalledApp] = []
        var storeApps: [StoreApp] = []

        context.performAndWait {
            installedApps = InstalledApp.all(in: context)
            if includeStoreApps {
                storeApps = StoreApp.all(in: context)
            }
        }

        for app in installedApps {
            if let progress = AppManager.shared.refreshProgress(for: app),
               !progress.isFinished && !progress.isCancelled {
                return true
            }
            if let progress = AppManager.shared.installationProgress(for: app),
               !progress.isFinished && !progress.isCancelled {
                return true
            }
        }

        if includeStoreApps {
            for app in storeApps {
                if let progress = AppManager.shared.installationProgress(for: app),
                   !progress.isFinished && !progress.isCancelled {
                    return true
                }
                if let progress = AppManager.shared.refreshProgress(for: app),
                   !progress.isFinished && !progress.isCancelled {
                    return true
                }
            }
        }

        return false
    }

    private func startBackgroundActivityMonitor(for taskID: UUID, on tabBarController: TabBarController)
    {
        backgroundActivityMonitorTask?.cancel()
        backgroundActivityMonitorTask = Task { @MainActor [weak self, weak tabBarController] in
            var tick = 0
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 250_000_000)
                guard let self,
                      !Task.isCancelled,
                      self.backgroundStartupTaskID == taskID,
                      self.isRunningBackgroundCheck else {
                    return
                }
                tick += 1
                if self.hasActiveAppRefreshOrInstall(includeStoreApps: tick % 4 == 0) {
                    debugLog("[AutoDoctor] Active app refresh/install detected. Stopping background Anisette check immediately.")
                    self.cancelBackgroundStartupCheck()
                    return
                }
                if let tabBarController,
                   let presented = tabBarController.presentedViewController,
                   presented !== self.activeStartupPopup,
                   !(presented is SystemDiagnosticStartupPopupViewController) {
                    debugLog("[AutoDoctor] Another modal presented during startup scan. Stopping background Anisette check.")
                    self.cancelBackgroundStartupCheck()
                    return
                }
            }
        }
    }

    func cancelBackgroundStartupCheck(dismissPopup: Bool = true)
    {
        backgroundStartupTaskID = nil
        backgroundActivityMonitorTask?.cancel()
        backgroundActivityMonitorTask = nil
        if let task = backgroundStartupTask {
            debugLog("[AutoDoctor] Stopping background startup Anisette server check immediately.")
            task.cancel()
            backgroundStartupTask = nil
        }
        isRunningBackgroundCheck = false
        isRunning = isRunningFullDiagnostic

        if dismissPopup {
            if let popup = activeStartupPopup, !popup.isDismissingBanner {
                popup.dismissBanner(animated: false)
            }
            activeStartupPopup = nil
            isPresentingStartupPopup = false
        }
    }

    private static let startupAppleVerifyCooldownSeconds: TimeInterval = 25 * 60
    private static let lastAppleVerifiedAtKey = "SideStore.AutoDoctor.LastAppleVerifiedAt"
    private static let lastAppleVerifiedServerKey = "SideStore.AutoDoctor.LastAppleVerifiedServer"
    private static let lastAppleVerifiedDSIDKey = "SideStore.AutoDoctor.LastAppleVerifiedDSID"
    private static let lastAppleVerifiedTokenSuffixKey = "SideStore.AutoDoctor.LastAppleVerifiedTokenSuffix"
    private static let lastAppleVerifiedTeamNameKey = "SideStore.AutoDoctor.LastAppleVerifiedTeamName"

    private func recordRecentAppleVerification(
        serverAddress: String,
        dsid: String,
        xcodeToken: String,
        teamName: String
    ) {
        let ud = UserDefaults.standard
        ud.set(Date().timeIntervalSince1970, forKey: Self.lastAppleVerifiedAtKey)
        ud.set(Self.normalizeServerKey(serverAddress), forKey: Self.lastAppleVerifiedServerKey)
        ud.set(dsid, forKey: Self.lastAppleVerifiedDSIDKey)
        ud.set(String(xcodeToken.suffix(12)), forKey: Self.lastAppleVerifiedTokenSuffixKey)
        ud.set(teamName, forKey: Self.lastAppleVerifiedTeamNameKey)
    }

    private func clearRecentAppleVerification() {
        let ud = UserDefaults.standard
        ud.removeObject(forKey: Self.lastAppleVerifiedAtKey)
        ud.removeObject(forKey: Self.lastAppleVerifiedServerKey)
        ud.removeObject(forKey: Self.lastAppleVerifiedDSIDKey)
        ud.removeObject(forKey: Self.lastAppleVerifiedTokenSuffixKey)
        ud.removeObject(forKey: Self.lastAppleVerifiedTeamNameKey)
    }

    private func recentAppleVerificationIfValid(
        serverAddress: String,
        dsid: String,
        xcodeToken: String
    ) -> (ageSeconds: Int, teamName: String)? {
        let ud = UserDefaults.standard
        let ts = ud.double(forKey: Self.lastAppleVerifiedAtKey)
        guard ts > 0 else { return nil }

        let elapsed = Date().timeIntervalSince1970 - ts
        guard elapsed >= 0, elapsed < Self.startupAppleVerifyCooldownSeconds else {
            return nil
        }

        guard let savedServer = ud.string(forKey: Self.lastAppleVerifiedServerKey),
              savedServer == Self.normalizeServerKey(serverAddress),
              let savedDSID = ud.string(forKey: Self.lastAppleVerifiedDSIDKey),
              savedDSID == dsid,
              let savedTokenSuffix = ud.string(forKey: Self.lastAppleVerifiedTokenSuffixKey),
              savedTokenSuffix == String(xcodeToken.suffix(12)) else {
            return nil
        }

        let teamName = ud.string(forKey: Self.lastAppleVerifiedTeamNameKey) ?? "Apple Developer"
        return (ageSeconds: Int(elapsed), teamName: teamName)
    }

    func switchActiveAnisetteServer(to server: VerifiedAnisetteServerInfo, preserveHotCache: Bool = false)
    {
        let ud = UserDefaults.standard
        ud.useOnDeviceAnisette = false
        ud.textServer = false
        ud.customAnisetteURL = nil
        ud.menuAnisetteURL = server.address
        ud.synchronize()

        if let adsid = AuthManager.shared.adsid, !adsid.isEmpty,
           let xcodeToken = AuthManager.shared.xcodeToken, !xcodeToken.isEmpty {
            recordRecentAppleVerification(
                serverAddress: server.address,
                dsid: adsid,
                xcodeToken: xcodeToken,
                teamName: server.testedAppName
            )
        }

        SideSign.AnisetteDataManager.shared.clearCache()
        Task {
            await AnisetteServersManager.shared.promoteWorkingServerAsCurrent(server.address)
            if !preserveHotCache {
                await AnisetteProvider.invalidateHotCache()
            }
        }
        GoodAnisetteRegistryManager.shared.recordVerifiedGoodServerAndSyncToGitHub(
            address: server.address,
            serverName: server.name,
            pingMs: server.pingMs
        )
        NotificationCenter.default.post(
            name: .anisetteActiveServerDidChange,
            object: nil,
            userInfo: ["address": server.address, "name": server.name]
        )
        debugLog("[AutoDoctor] Switched active Anisette server to: \(server.name) (\(server.address))")
    }

    private func loadPreparedAppleCredentials(xcodeVersion: String) -> (adsid: String, xcodeToken: String, xcodeVersion: String)?
    {
        guard !Task.isCancelled,
              let adsid = AuthManager.shared.adsid, !adsid.isEmpty,
              let xcodeToken = AuthManager.shared.xcodeToken, !xcodeToken.isEmpty else {
            return nil
        }
        return (adsid: adsid, xcodeToken: xcodeToken, xcodeVersion: xcodeVersion)
    }

    func runBackgroundStartupCheckIfNeeded(on tabBarController: TabBarController)
    {
        cancelBackgroundStartupCheck()
        let taskID = UUID()
        backgroundStartupTaskID = taskID

        backgroundStartupTask = Task { @MainActor [weak self, weak tabBarController] in
            guard let self else { return }

            try? await Task.sleep(nanoseconds: 990_000_000)
            guard !Task.isCancelled, self.backgroundStartupTaskID == taskID, !self.isRunningFullDiagnostic else { return }
            guard let tabBarController else { return }

            var waitCycles = 0
            while (tabBarController.presentedViewController != nil || AppBootManager.shared.needsPairingPrompt) && waitCycles < 45 {
                try? await Task.sleep(nanoseconds: 600_000_000)
                guard !Task.isCancelled, self.backgroundStartupTaskID == taskID, !self.isRunningFullDiagnostic else { return }
                waitCycles += 1
            }

            guard !Task.isCancelled, self.backgroundStartupTaskID == taskID, !self.isRunningFullDiagnostic else { return }

            if AppBootManager.shared.needsPairingPrompt ||
                tabBarController.presentedViewController != nil ||
                UIApplication.shared.applicationState != .active {
                debugLog("[AutoDoctor] Pairing prompt or modal still active after startup wait (or app inactive). Skipping startup Anisette check.")
                self.backgroundStartupTask = nil
                self.backgroundStartupTaskID = nil
                return
            }

            if UserDefaults.standard.useOnDeviceAnisette {
                debugLog("[AutoDoctor] On-Device Anisette (ODA) is enabled. Skipping remote Anisette startup check.")
                self.backgroundStartupTask = nil
                self.backgroundStartupTaskID = nil
                return
            }

            let hasInternet = await DiagnosticNetworkProbe.hasActiveInternetConnection()
            guard hasInternet else {
                debugLog("[AutoDoctor] Offline / Airplane Mode detected. Skipping startup Anisette check.")
                self.backgroundStartupTask = nil
                self.backgroundStartupTaskID = nil
                return
            }

            guard !Task.isCancelled, self.backgroundStartupTaskID == taskID, !self.isRunningFullDiagnostic else { return }

            if AppBootManager.shared.needsPairingPrompt ||
                tabBarController.presentedViewController != nil ||
                UIApplication.shared.applicationState != .active {
                self.backgroundStartupTask = nil
                self.backgroundStartupTaskID = nil
                return
            }

            guard let adsid = AuthManager.shared.adsid, !adsid.isEmpty,
                  let xcodeToken = AuthManager.shared.xcodeToken, !xcodeToken.isEmpty else {
                debugLog("[AutoDoctor] Apple ID not signed in. Stopping startup Anisette check.")
                self.backgroundStartupTask = nil
                self.backgroundStartupTaskID = nil
                return
            }

            guard !self.hasActiveAppRefreshOrInstall(includeStoreApps: true) else {
                debugLog("[AutoDoctor] App refresh/install already running. Skipping startup Anisette check.")
                self.backgroundStartupTask = nil
                self.backgroundStartupTaskID = nil
                return
            }

            debugLog("[AutoDoctor] Starting V3 3-step background Anisette server check...")
            self.isRunningBackgroundCheck = true
            self.isRunning = true
            self.startBackgroundActivityMonitor(for: taskID, on: tabBarController)

            let anisetteCheck = await self.verifyAndScanAnisetteServers(
                isBackgroundCheck: true,
                scanAlternativesIfCurrentFails: true,
                onProgress: { _ in },
                onLiveSummaryUpdate: nil
            )

            guard !Task.isCancelled, self.backgroundStartupTaskID == taskID, !self.isRunningFullDiagnostic else {
                if self.backgroundStartupTaskID == taskID {
                    self.backgroundActivityMonitorTask?.cancel()
                    self.backgroundActivityMonitorTask = nil
                    self.backgroundStartupTask = nil
                    self.backgroundStartupTaskID = nil
                    self.isRunningBackgroundCheck = false
                    self.isRunning = self.isRunningFullDiagnostic
                }
                debugLog("[AutoDoctor] Background Anisette server check stopped because manual diagnostic/refresh took over.")
                return
            }

            self.backgroundActivityMonitorTask?.cancel()
            self.backgroundActivityMonitorTask = nil
            self.backgroundStartupTask = nil
            self.backgroundStartupTaskID = nil
            self.isRunningBackgroundCheck = false
            self.isRunning = self.isRunningFullDiagnostic

            let summary = anisetteCheck.summary
            self.latestStartupAnisetteSummary = summary

            switch summary {
            case .skippedNoNetwork, .skippedNotSignedIn:
                debugLog("[AutoDoctor] Startup Anisette check skipped (offline or not signed in).")
                return
            case .currentServerHealthy, .allServersFailed, .appleAccountIssue, .currentFailedFoundAlternatives, .scanningAlternativesLive:
                self.presentOrUpdateStartupAlert(summary: summary, on: tabBarController)
            }
        }
    }

    private func presentOrUpdateStartupAlert(summary: AnisetteScanSummary, on tabBarController: TabBarController)
    {
        guard !isRunningFullDiagnostic else { return }
        guard UIApplication.shared.applicationState == .active else { return }
        guard !hasActiveAppRefreshOrInstall(includeStoreApps: false) else {
            cancelBackgroundStartupCheck()
            return
        }

        let bannerInfo = self.latestHealthyBannerInfo

        if let existingPopup = activeStartupPopup, !existingPopup.isDismissingBanner {
            if existingPopup.parent != nil || existingPopup.viewIfLoaded?.superview != nil || isPresentingStartupPopup {
                existingPopup.updateSummary(summary, healthyBannerInfo: bannerInfo)
                return
            }
        }

        let presenter = tabBarController.topMostPresenter()
        if presenter is SystemDiagnosticViewController || presenter is UIAlertController {
            return
        }
        guard presenter === tabBarController,
              tabBarController.presentedViewController == nil,
              !tabBarController.isBeingPresented,
              !tabBarController.isBeingDismissed else {
            return
        }

        let popup = SystemDiagnosticStartupPopupViewController(
            summary: summary,
            healthyBannerInfo: bannerInfo,
            onSelectServer: { [weak self, weak tabBarController] chosenServer in
                guard let self else { return }
                self.cancelBackgroundStartupCheck(dismissPopup: false)
                self.switchActiveAnisetteServer(to: chosenServer)
                self.latestStartupAnisetteSummary = .currentServerHealthy(
                    serverLabel: chosenServer.name,
                    pingMs: chosenServer.pingMs,
                    totalMs: chosenServer.totalMs
                )
                if let diagVC = tabBarController?.selectedViewController as? SystemDiagnosticViewController {
                    diagVC.applyExternalReportIfAvailable()
                } else if let nav = tabBarController?.selectedViewController as? UINavigationController,
                          let diagVC = nav.visibleViewController as? SystemDiagnosticViewController {
                    diagVC.applyExternalReportIfAvailable()
                }
            },
            onOpenFullDoctor: { [weak self, weak tabBarController] in
                self?.cancelBackgroundStartupCheck(dismissPopup: false)
                self?.activeStartupPopup = nil
                self?.isPresentingStartupPopup = false
                tabBarController?.navigateToSystemDiagnostic()
            },
            onDismissCancelScan: { [weak self, weak tabBarController] in
                self?.cancelBackgroundStartupCheck(dismissPopup: false)
                self?.activeStartupPopup = nil
                self?.isPresentingStartupPopup = false
                if let diagVC = tabBarController?.selectedViewController as? SystemDiagnosticViewController {
                    diagVC.applyExternalReportIfAvailable()
                } else if let nav = tabBarController?.selectedViewController as? UINavigationController,
                          let diagVC = nav.visibleViewController as? SystemDiagnosticViewController {
                    diagVC.applyExternalReportIfAvailable()
                }
            }
        )
        activeStartupPopup = popup
        isPresentingStartupPopup = true
        tabBarController.addChild(popup)
        popup.view.frame = tabBarController.view.bounds
        popup.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        tabBarController.view.addSubview(popup.view)
        popup.didMove(toParent: tabBarController)
        isPresentingStartupPopup = false
    }

    func executeDiagnosticFlow(
        allowCellularShortcutToggle: Bool,
        scanAlternativeServersOnFailure: Bool,
        onStepUpdate: ((Int, DiagnosticCheckState) -> Void)?,
        onStep5CountUpdate: ((Int) -> Void)?
    ) async -> FullSystemDiagnosticReport
    {
        cancelBackgroundStartupCheck()

        isRunningFullDiagnostic = true
        isRunning = true
        defer {
            isRunningFullDiagnostic = false
            isRunning = isRunningBackgroundCheck
        }

        var states: [DiagnosticCheckState] = Array(repeating: .idle, count: 6)
        var remediationTips: [String] = []
        var step5Count: Int? = nil
        var anisetteSummary: AnisetteScanSummary? = nil
        var didToggleOffCellularInStep2 = false

        func setStep(_ idx: Int, _ st: DiagnosticCheckState) {
            states[idx] = st
            onStepUpdate?(idx, st)
        }

        setStep(0, .running("Đang quét giao diện mạng tun/utun của LocalDevVPN..."))
        await Task.yield()

        let vpnActive = await checkLocalDevVPNActive()
        let isWifi = minimuxer.network.isWifiSatisfied

        if vpnActive {
            setStep(0, .success(isWifi ? "Đã bật LocalDevVPN (Đang dùng Wi-Fi)" : "Đã bật LocalDevVPN (Đang dùng 4G)"))
        } else {
            setStep(0, .failure("Chưa bật LocalDevVPN (hoặc StosVPN)!"))
            remediationTips.append("Chưa bật LocalDevVPN: Bạn hãy mở ứng dụng LocalDevVPN (hoặc StosVPN) lên và gạt nút Bật kết nối VPN trước khi Làm mới / Cài đặt ứng dụng nhé!")
        }

        setStep(1, .running("Tầng 1: Đang kiểm tra cấu trúc File Pairing..."))
        await Task.yield()

        let hasValidPairingPlist: Bool = {
            guard let pairingString = PairingFileManager.shared.fetchPairingFile(),
                  let pairingData = pairingString.data(using: .utf8),
                  let plist = try? PropertyListSerialization.propertyList(from: pairingData, options: [], format: nil) as? [String: Any],
                  !plist.isEmpty else {
                return false
            }
            return true
        }()

        if !hasValidPairingPlist {
            setStep(1, .failure("Thiếu File Pairing hoặc cấu trúc file bị hỏng (Cần cắm máy tính tạo lại)!"))
            remediationTips.append("Thiếu File Pairing: Hãy cắm iPhone/iPad vào máy tính, dùng idevicepair (hoặc jitterbugpair) để tạo lại file ghép nối rồi nạp lại vào ứng dụng.")
        } else if !vpnActive {
            setStep(1, .warning("File Pairing hợp lệ (Chờ bật LocalDevVPN để kiểm tra đường truyền ngầm lockdownd)."))
        } else {
            if !isWifi && allowCellularShortcutToggle {
                setStep(1, .running("Không có Wi-Fi: Đang gọi Phím tắt TẮT 4G để kiểm tra đường truyền 127.0.0.1..."))
                didToggleOffCellularInStep2 = await CellularRefreshManager.shared.turnOffDataIfNeeded()
            }

            setStep(1, .running("Tầng 2: Đang ping đường truyền ngầm lockdownd (Minimuxer)..."))
            let lockdownOK = await testMinimuxerLiveLockdownConnection(allowFullReset: allowCellularShortcutToggle || isWifi)

            if lockdownOK {
                setStep(1, .success("Ghép nối & Đường truyền ngầm: Hoạt động hoàn hảo!"))
            } else if !isWifi && !allowCellularShortcutToggle {
                if let cachedUDID = try? await fetchUDID(forceLive: false), !cachedUDID.isEmpty {
                    setStep(1, .success("File Pairing hợp lệ • Đang dùng 4G (Sẵn sàng tự tắt/bật 4G khi Làm mới)."))
                } else {
                    setStep(1, .warning("Đang dùng 4G: Vào Bác Sĩ Hệ Thống bấm Khám bệnh hoặc kết nối Wi-Fi để đo trực tiếp đường truyền ngầm."))
                }
            } else {
                setStep(1, .failure("Lỗi File Pairing hoặc Thiết bị đã ghép nối trên iPhone có vấn đề hoặc Kẹt đường truyền ngầm của iOS!"))
                remediationTips.append("Kẹt đường truyền ngầm / Lỗi ghép nối: Hãy Khởi động lại (Restart) iPhone/iPad rồi thử lại. Nếu vẫn báo lỗi này, hãy cắm máy tính để thiết lập lại Thiết bị đã ghép nối (Trust) và tạo lại Pairing File mới!")
            }
        }

        if didToggleOffCellularInStep2 {
            setStep(2, .running("Đang gọi Phím tắt BẬT LẠI 4G để kiểm tra Máy chủ Anisette..."))
            _ = await CellularRefreshManager.shared.turnOnDataIfNeeded(addOnDelay: 1.2)
            didToggleOffCellularInStep2 = false
            try? await Task.sleep(nanoseconds: 500_000_000)
        }

        let anisetteResult = await verifyAndScanAnisetteServers(
            scanAlternativesIfCurrentFails: scanAlternativeServersOnFailure,
            onProgress: { progressText in
                setStep(2, .running(progressText))
            },
            onLiveSummaryUpdate: nil
        )
        anisetteSummary = anisetteResult.summary
        setStep(2, anisetteResult.stepState)
        if let tip = anisetteResult.remediationTip {
            remediationTips.append(tip)
        }

        setStep(3, .running("Đang kiểm tra Chứng chỉ phát triển và Tài khoản Apple ID..."))
        await Task.yield()

        let certCheck = checkActiveRootCertificate()
        if let rootSerial = certCheck.serialNumber
        {
            setStep(3, .success(certCheck.message))

            setStep(4, .running("Đang quét và đối chiếu chứng chỉ của toàn bộ ứng dụng đã cài..."))
            let appSync = await Task.detached(priority: .userInitiated) {
                await Self.checkInstalledAppsCertificateSyncOffMain(activeRootSerial: rootSerial)
            }.value

            step5Count = appSync.totalCount
            onStep5CountUpdate?(appSync.totalCount)

            if appSync.mismatchedAppNames.isEmpty {
                setStep(4, .success("Đồng bộ ứng dụng: Tất cả \(appSync.totalCount) app đều dùng đúng chứng chỉ hiện tại."))
            } else {
                let listText = appSync.mismatchedAppNames.joined(separator: ", ")
                setStep(4, .warning("Phát hiện lệch chứng chỉ ở ứng dụng: [\(listText)]"))
                remediationTips.append("Ứng dụng [\(listText)] đang dùng chứng chỉ cũ (khác với chứng chỉ gốc hiện tại): Bạn hãy vào tab Ứng dụng, nhấn giữ lâu vào ứng dụng [\(listText)] và chọn Ký lại / Làm mới để nạp lại chứng chỉ mới nhé!")
            }
        }
        else
        {
            setStep(3, .failure(certCheck.message))
            remediationTips.append("Lỗi Chứng chỉ gốc: Chưa có chứng chỉ hợp lệ hoặc bạn chưa đăng nhập Apple ID. Hãy vào tab Cài đặt -> Tài khoản để đăng nhập lại và làm mới ứng dụng.")
            setStep(4, .warning("Không thể đối chiếu do chưa có Chứng chỉ gốc ở Bước 4."))
        }

        setStep(5, .running("Đang kiểm tra cấu trúc ID và Phần mở rộng (App Extensions) của các ứng dụng..."))
        let idProfileCheck = await Task.detached(priority: .userInitiated) {
            await Self.checkInstalledAppsMainProfileStandardOffMain()
        }.value

        if idProfileCheck.legacyMultiIDAppNames.isEmpty {
            if idProfileCheck.checkedCount == 0 {
                setStep(5, .success("Hệ thống đang dùng chuẩn gộp 1 ID chính mới nhất (Tối ưu làm mới & Tiết kiệm App ID)."))
            } else {
                setStep(5, .success("Chuẩn ID mới: Tất cả ứng dụng đều dùng 1 ID chính duy nhất (Giữ mở rộng ăn theo, làm mới siêu ổn định)."))
            }
        } else {
            let legacyListText = idProfileCheck.legacyMultiIDAppNames.joined(separator: ", ")
            setStep(5, .warning("Phát hiện ứng dụng cài theo cấu trúc tách nhiều ID cũ: [\(legacyListText)]"))
            remediationTips.append("Chuẩn hóa cấu trúc ID cho ứng dụng [\(legacyListText)]: Các ứng dụng này có chứa phần mở rộng nhưng được cài từ bản cũ (đăng ký tách nhiều ID riêng), dễ gây lỗi hoặc kẹt hạn mức 10 ID khi Làm mới. Bạn hãy vào tab Ứng dụng, nhấn giữ vào [\(legacyListText)] và chọn Ký lại (hoặc cài đè file .ipa) để chuyển sang chuẩn 1 ID chính mới nhất mà không mất dữ liệu nhé!")
        }

        return FullSystemDiagnosticReport(
            timestamp: Date(),
            stepStates: states,
            step5InstalledAppCount: step5Count,
            remediationTips: remediationTips,
            anisetteSummary: anisetteSummary
        )
    }


    private func checkLocalDevVPNActive() async -> Bool
    {
        #if targetEnvironment(simulator)
        return true
        #else
        if Self.hasActiveLocalDevVPNUtunInterface() {
            return true
        }
        let readyResult = await minimuxer.core.isReady(withNetworkCheck: true)
        if case .success(true) = readyResult {
            return true
        }
        return false
        #endif
    }

    private nonisolated static func hasActiveLocalDevVPNUtunInterface() -> Bool
    {
        let configuredIP = ConnectionConfig.shared.tunnelIfaceIp?.trimmingCharacters(in: .whitespacesAndNewlines)

        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let firstAddr = ifaddr else { return false }
        defer { freeifaddrs(ifaddr) }

        var ptr: UnsafeMutablePointer<ifaddrs>? = firstAddr
        while let current = ptr
        {
            let flags = Int32(current.pointee.ifa_flags)
            let isUp = (flags & IFF_UP) != 0 && (flags & IFF_RUNNING) != 0
            let isPointToPoint = (flags & IFF_POINTOPOINT) != 0

            if isUp && isPointToPoint,
               let namePtr = current.pointee.ifa_name,
               let addr = current.pointee.ifa_addr
            {
                let name = String(cString: namePtr)
                if name.hasPrefix("utun") || name.hasPrefix("tun") || name.hasPrefix("ppp")
                {
                    let family = Int32(addr.pointee.sa_family)
                    if family == AF_INET
                    {
                        let sin = addr.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { $0.pointee }
                        var buffer = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
                        var addrCopy = sin.sin_addr
                        inet_ntop(AF_INET, &addrCopy, &buffer, socklen_t(INET_ADDRSTRLEN))
                        let ipString = String(cString: buffer)
                        if ipString.hasPrefix("10.7.") {
                            return true
                        }
                        if let configuredIP, !configuredIP.isEmpty, configuredIP != "0.0.0.0", ipString == configuredIP {
                            return true
                        }
                    }
                    else if family == AF_INET6, UserDefaults.standard.acceptIPv6ConnectionConfig
                    {
                        let sin6 = addr.withMemoryRebound(to: sockaddr_in6.self, capacity: 1) { $0.pointee }
                        var buffer = [CChar](repeating: 0, count: Int(INET6_ADDRSTRLEN))
                        var addr6Copy = sin6.sin6_addr
                        inet_ntop(AF_INET6, &addr6Copy, &buffer, socklen_t(INET6_ADDRSTRLEN))
                        let ip6String = String(cString: buffer)
                        if let configuredIP, !configuredIP.isEmpty, ip6String.caseInsensitiveCompare(configuredIP) == .orderedSame {
                            return true
                        }
                    }
                }
            }
            ptr = current.pointee.ifa_next
        }
        return false
    }

    private func testMinimuxerLiveLockdownConnection(allowFullReset: Bool) async -> Bool
    {
        #if targetEnvironment(simulator)
        return true
        #else
        await minimuxer.network.refreshEndpoint()
        if let udid = try? await fetchUDID(forceLive: true), !udid.isEmpty {
            return true
        }
        guard allowFullReset else { return false }
        return await CellularRefreshManager.shared.resetAndPrepareMinimuxer(timeout: 5.5)
        #endif
    }


    private func cancelAnisetteFetchWaiter(id: UUID)
    {
        if let idx = anisetteFetchWaiters.firstIndex(where: { $0.id == id }) {
            let removed = anisetteFetchWaiters.remove(at: idx)
            removed.continuation.resume()
        }
    }

    private func wakeNextAnisetteWaiterIfIdle()
    {
        if !isFetchingAnisetteData, !anisetteFetchWaiters.isEmpty {
            let next = anisetteFetchWaiters.removeFirst()
            next.continuation.resume()
        }
    }

    private func withSerializedAnisetteFetch<T>(
        _ body: () async throws -> T
    ) async throws -> T {
        if Task.isCancelled {
            wakeNextAnisetteWaiterIfIdle()
            throw CancellationError()
        }
        while isFetchingAnisetteData {
            let waiterID = UUID()
            try await withTaskCancellationHandler {
                await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                    if Task.isCancelled {
                        continuation.resume()
                    } else {
                        self.anisetteFetchWaiters.append((id: waiterID, continuation: continuation))
                    }
                }
                if Task.isCancelled {
                    self.wakeNextAnisetteWaiterIfIdle()
                    throw CancellationError()
                }
            } onCancel: { [weak self] in
                Task { @MainActor [weak self] in
                    self?.cancelAnisetteFetchWaiter(id: waiterID)
                }
            }
        }
        if Task.isCancelled {
            wakeNextAnisetteWaiterIfIdle()
            throw CancellationError()
        }
        isFetchingAnisetteData = true
        defer {
            isFetchingAnisetteData = false
            if !anisetteFetchWaiters.isEmpty {
                let next = anisetteFetchWaiters.removeFirst()
                next.continuation.resume()
            }
        }
        return try await body()
    }

    private func runMainActorWithTimeout<Value>(
        seconds: TimeInterval,
        operation: @escaping @MainActor () async throws -> Value
    ) async throws -> Value {
        try Task.checkCancellation()
        let box = MainActorBox<Value>()
        let workTask = Task { @MainActor in
            box.value = try await operation()
        }
        let timeoutTask = Task { @MainActor in
            let ns = UInt64(max(0.1, seconds) * 1_000_000_000)
            try await Task.sleep(nanoseconds: ns)
            workTask.cancel()
        }
        defer {
            timeoutTask.cancel()
            workTask.cancel()
        }
        do {
            try await withTaskCancellationHandler {
                try await workTask.value
            } onCancel: {
                workTask.cancel()
                timeoutTask.cancel()
            }
            if let result = box.value {
                return result
            }
            throw ServerCheckTimeoutError()
        } catch {
            if Task.isCancelled {
                throw CancellationError()
            }
            let nsErr = error as NSError
            if error is CancellationError || (nsErr.domain == NSURLErrorDomain && nsErr.code == NSURLErrorCancelled) {
                throw ServerCheckTimeoutError()
            }
            throw error
        }
    }

    private nonisolated static func normalizeServerKey(_ raw: String) -> String
    {
        var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        while cleaned.hasSuffix("/") {
            cleaned.removeLast()
        }
        return cleaned
    }

    private nonisolated static func makeV3ClientInfoURL(from baseURL: URL) -> URL?
    {
        var cleaned = baseURL.absoluteString.trimmingCharacters(in: .whitespacesAndNewlines)
        while cleaned.hasSuffix("/") {
            cleaned.removeLast()
        }
        guard !cleaned.isEmpty else { return nil }
        if cleaned.lowercased().hasSuffix("/v3/client_info") {
            return URL(string: cleaned)
        }
        return URL(string: "\(cleaned)/v3/client_info")
    }

    private nonisolated static func parseHTTPDateHeader(_ rawDate: String?) -> Date?
    {
        guard let rawDate = rawDate?.trimmingCharacters(in: .whitespacesAndNewlines), !rawDate.isEmpty else {
            return nil
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        return formatter.date(from: rawDate)
    }

    private nonisolated static func probeV3ClientInfo(
        candidate: V3ServerProbeCandidate,
        timeout: TimeInterval = 5.0
    ) async -> V3ClientInfoProbeOutcome
    {
        if Task.isCancelled {
            return .cancelled
        }
        guard let v3URL = makeV3ClientInfoURL(from: candidate.url) else {
            return .legacyOrInvalid(candidate: candidate, isLegacyV1: false, reason: "URL /v3/client_info không hợp lệ")
        }

        var request = URLRequest(url: v3URL)
        request.httpMethod = "GET"
        request.timeoutInterval = timeout
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let probeStart = CFAbsoluteTimeGetCurrent()
        do {
            let (data, response) = try await DiagnosticNetworkProbe.session.data(for: request)
            if Task.isCancelled {
                return .cancelled
            }
            let pingMs = max(1, Int((CFAbsoluteTimeGetCurrent() - probeStart) * 1000))

            guard let http = response as? HTTPURLResponse else {
                return .legacyOrInvalid(candidate: candidate, isLegacyV1: false, reason: "Phản hồi không phải HTTP")
            }

            if http.statusCode == 404 || http.statusCode == 405 || http.statusCode == 501 {
                return .legacyOrInvalid(candidate: candidate, isLegacyV1: true, reason: "Máy chủ V1 cũ (HTTP \(http.statusCode))")
            }

            guard http.statusCode == 200 else {
                if (500...599).contains(http.statusCode) {
                    return .networkFailure(candidate: candidate, reason: "Sập cổng máy chủ (HTTP \(http.statusCode))")
                }
                return .legacyOrInvalid(candidate: candidate, isLegacyV1: false, reason: "HTTP \(http.statusCode)")
            }

            if let headerDate = parseHTTPDateHeader(http.value(forHTTPHeaderField: "Date")) {
                let clockSkew = abs(headerDate.timeIntervalSinceNow)
                if clockSkew > 120.0 {
                    return .legacyOrInvalid(
                        candidate: candidate,
                        isLegacyV1: false,
                        reason: "Lệch giờ hệ thống (\(Int(clockSkew))s > 120s)"
                    )
                }
            }

            guard !data.isEmpty,
                  let rawBody = String(data: data, encoding: .utf8),
                  rawBody.contains("client_info") else {
                return .legacyOrInvalid(candidate: candidate, isLegacyV1: true, reason: "Dữ liệu trả về không có chữ client_info")
            }

            guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let rawClientInfo = json["client_info"] as? String else {
                return .legacyOrInvalid(candidate: candidate, isLegacyV1: true, reason: "JSON /v3/client_info không hợp lệ")
            }

            let clientInfo = rawClientInfo.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !clientInfo.isEmpty else {
                return .legacyOrInvalid(candidate: candidate, isLegacyV1: true, reason: "Trường client_info rỗng")
            }

            let rawUserAgent = ((json["user_agent"] as? String) ?? (json["userAgent"] as? String))?
                .trimmingCharacters(in: .whitespacesAndNewlines)

            return .aliveV3(
                candidate: candidate,
                clientInfo: clientInfo,
                userAgent: (rawUserAgent?.isEmpty == false) ? rawUserAgent : nil,
                pingMs: pingMs
            )
        } catch {
            let nsErr = error as NSError
            if error is CancellationError || (nsErr.domain == NSURLErrorDomain && nsErr.code == NSURLErrorCancelled) {
                return .cancelled
            }
            return .networkFailure(candidate: candidate, reason: "Quá 5s không phản hồi (\(conciseErrorText(error)))")
        }
    }

    private nonisolated static func validateAnisetteOTP(_ data: ALTAnisetteData) -> String?
    {
        let machineID = data.machineID.trimmingCharacters(in: .whitespacesAndNewlines)
        if machineID.count < 6 {
            return "Thiếu hoặc hỏng machineID"
        }

        let otp = data.oneTimePassword.trimmingCharacters(in: .whitespacesAndNewlines)
        if otp.count < 6 {
            return "Thiếu hoặc hỏng oneTimePassword"
        }

        let localUser = data.localUserID.trimmingCharacters(in: .whitespacesAndNewlines)
        if localUser.isEmpty {
            return "Thiếu localUserID"
        }

        let routing = data.routingInfo.trimmingCharacters(in: .whitespacesAndNewlines)
        if routing.isEmpty || routing == "0" || UInt64(routing) == nil {
            return "routingInfo không hợp lệ (\(routing.isEmpty ? "rỗng" : routing))"
        }

        for child in Mirror(reflecting: data).children {
            if let dateVal = child.value as? Date {
                let clockSkew = abs(dateVal.timeIntervalSinceNow)
                if clockSkew > 120.0 {
                    return "Máy chủ lệch giờ hệ thống (\(Int(clockSkew))s > 120s)"
                }
            } else if let label = child.label?.lowercased(),
                      label.contains("time") && !label.contains("zone"),
                      let rawTime = child.value as? String {
                let trimmedTime = rawTime.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmedTime.isEmpty {
                    let isoFrac = ISO8601DateFormatter()
                    isoFrac.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
                    let isoPlain = ISO8601DateFormatter()
                    isoPlain.formatOptions = [.withInternetDateTime]
                    if let parsedDate = isoFrac.date(from: trimmedTime) ?? isoPlain.date(from: trimmedTime) {
                        let clockSkew = abs(parsedDate.timeIntervalSinceNow)
                        if clockSkew > 120.0 {
                            return "Máy chủ lệch giờ hệ thống (\(Int(clockSkew))s > 120s)"
                        }
                    }
                }
            }
        }

        return nil
    }

    private func resolveCurrentAnisetteServer(cachedItems: [AnisetteServerItem]) -> (name: String, address: String, url: URL)?
    {
        let defaults = UserDefaults.standard

        if defaults.textServer,
           let custom = defaults.textInputAnisetteURL?.trimmingCharacters(in: .whitespacesAndNewlines),
           !custom.isEmpty,
           let url = URL(string: custom) {
            let key = Self.normalizeServerKey(custom)
            let name = cachedItems.first(where: { Self.normalizeServerKey($0.address) == key })?.name ?? (url.host ?? custom)
            return (name, custom, url)
        }
        if let customURL = defaults.customAnisetteURL?.trimmingCharacters(in: .whitespacesAndNewlines),
           !customURL.isEmpty,
           let url = URL(string: customURL) {
            let key = Self.normalizeServerKey(customURL)
            let name = cachedItems.first(where: { Self.normalizeServerKey($0.address) == key })?.name ?? (url.host ?? customURL)
            return (name, customURL, url)
        }

        let activeItems = cachedItems.filter { !$0.isHidden }
        let menuURL = defaults.menuAnisetteURL.trimmingCharacters(in: .whitespacesAndNewlines)

        if !menuURL.isEmpty {
            let menuKey = Self.normalizeServerKey(menuURL)
            if let matched = activeItems.first(where: { Self.normalizeServerKey($0.address) == menuKey }),
               let url = URL(string: matched.address.trimmingCharacters(in: .whitespacesAndNewlines)) {
                return (matched.name, matched.address.trimmingCharacters(in: .whitespacesAndNewlines), url)
            }
            if let direct = URL(string: menuURL) {
                return (direct.host ?? menuURL, menuURL, direct)
            }
        }
        if let first = activeItems.first,
           let url = URL(string: first.address.trimmingCharacters(in: .whitespacesAndNewlines)) {
            return (first.name, first.address.trimmingCharacters(in: .whitespacesAndNewlines), url)
        }
        let fallbackAddr = AppConstants.Anisette.Servers.defaultServerURL
        if let fallbackURL = URL(string: fallbackAddr) {
            return ("SideStore Official", fallbackAddr, fallbackURL)
        }
        return nil
    }

    private func buildProbeCandidates(
        localItems: [AnisetteServerItem],
        extraActiveURLs: [String],
        currentServer: (name: String, address: String, url: URL)?,
        includeAlternatives: Bool
    ) -> [V3ServerProbeCandidate]
    {
        var result: [V3ServerProbeCandidate] = []
        var seenKeys = Set<String>()
        let currentKey = currentServer.map { Self.normalizeServerKey($0.address) }

        func appendCandidate(name: String, rawAddress: String, isCurrent: Bool) {
            let trimmed = rawAddress.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, let url = URL(string: trimmed) else { return }
            let key = Self.normalizeServerKey(trimmed)
            guard !key.isEmpty, !seenKeys.contains(key) else { return }
            seenKeys.insert(key)
            result.append(
                V3ServerProbeCandidate(
                    name: name,
                    address: trimmed,
                    normalizedKey: key,
                    url: url,
                    isCurrent: isCurrent || (key == currentKey)
                )
            )
        }

        if let currentServer {
            appendCandidate(name: currentServer.name, rawAddress: currentServer.address, isCurrent: true)
        }

        guard includeAlternatives else {
            return result
        }

        for item in localItems where !item.isHidden {
            appendCandidate(name: item.name, rawAddress: item.address, isCurrent: false)
        }

        for rawURL in extraActiveURLs {
            let key = Self.normalizeServerKey(rawURL)
            let matchedName = localItems.first(where: { Self.normalizeServerKey($0.address) == key })?.name
                ?? (URL(string: rawURL)?.host ?? rawURL)
            appendCandidate(name: matchedName, rawAddress: rawURL, isCurrent: false)
        }

        appendCandidate(name: "SideStore (New)", rawAddress: "https://new.ani.sidestore.io", isCurrent: false)
        appendCandidate(name: "SideStore Official", rawAddress: AppConstants.Anisette.Servers.defaultServerURL, isCurrent: false)

        return result
    }

    private nonisolated static func isAppleSessionExpiredError(_ error: Error) -> Bool
    {
        let nsErr = error as NSError
        let code = nsErr.code
        let combined = "\(nsErr.localizedDescription) \(nsErr.localizedFailureReason ?? "")".lowercased()

        let sessionCodes: Set<Int> = [1100, -22421, -20101, 401, 403]
        if sessionCodes.contains(code) {
            return true
        }

        let sessionKeywords = [
            "session has expired",
            "session expired",
            "invalid session",
            "sign in again",
            "please log in",
            "log in again",
            "authentication token",
            "unauthenticated",
            "unauthorized",
            "1100"
        ]
        return sessionKeywords.contains { combined.contains($0) }
    }

    private nonisolated static func isUnrecoverableAppleAccountError(_ error: Error) -> Bool
    {
        let nsErr = error as NSError
        let code = nsErr.code
        let combined = "\(nsErr.localizedDescription) \(nsErr.localizedFailureReason ?? "")".lowercased()

        let hardCodes: Set<Int> = [-20209, -22406, 7460, 9129]
        if hardCodes.contains(code) {
            return true
        }

        let hardKeywords = [
            "locked",
            "two-factor",
            "password",
            "mật khẩu",
            "maintenance",
            "program license agreement",
            "update your account",
            "missing credentials",
            "no credentials"
        ]
        return hardKeywords.contains { combined.contains($0) }
    }

    private nonisolated static func conciseErrorText(_ error: Error) -> String
    {
        let nsErr = error as NSError
        let desc = nsErr.localizedDescription.trimmingCharacters(in: .whitespacesAndNewlines)
        if desc.isEmpty {
            return "Mã lỗi \(nsErr.code)"
        }
        return desc.count > 105 ? "\(desc.prefix(105))..." : desc
    }

    private func verifyAndScanAnisetteServers(
        isBackgroundCheck: Bool = false,
        scanAlternativesIfCurrentFails: Bool,
        onProgress: @escaping (String) -> Void,
        onLiveSummaryUpdate: ((AnisetteScanSummary) -> Void)?
    ) async -> (stepState: DiagnosticCheckState, remediationTip: String?, summary: AnisetteScanSummary)
    {
        self.latestHealthyBannerInfo = nil

        if Task.isCancelled {
            return (
                .idle,
                nil,
                .allServersFailed(failedServerLabel: "Đã hủy", totalScannedCount: 0, lastErrorDetail: "Đã dừng kiểm tra")
            )
        }

        if isBackgroundCheck && self.hasActiveAppRefreshOrInstall(includeStoreApps: true) {
            self.cancelBackgroundStartupCheck()
            return (.idle, nil, .skippedNoNetwork)
        }

        if UserDefaults.standard.useOnDeviceAnisette {
            return (
                .success("Đang sử dụng On-Device Anisette (ODA trực tiếp trên thiết bị) — Không cần máy chủ từ xa."),
                nil,
                .currentServerHealthy(serverLabel: "On-Device Anisette (ODA)", pingMs: 1, totalMs: 1)
            )
        }

        guard await DiagnosticNetworkProbe.hasActiveInternetConnection() else {
            return (
                .warning("Thiết bị đang Mất mạng hoặc ở Chế độ máy bay — Bỏ qua kiểm tra máy chủ Anisette."),
                nil,
                .skippedNoNetwork
            )
        }

        AuthManager.shared.warmUpCredentialsCache()

        async let xcodeVersionTask = AnisetteConfigManager.shared.resolvedXcodeVersion()
        async let headersTask = AnisetteConfigManager.shared.makeRequestHeaders()
        async let localServersTask = AnisetteServersManager.shared.loadLocalServers()
        async let activeURLsTask = AnisetteServersManager.shared.getActiveServerURLs()

        var (xcodeVersion, baseHeaders, localServerItems, activeServerURLs) = await (
            xcodeVersionTask,
            headersTask,
            localServersTask,
            activeURLsTask
        )

        guard var activeCreds = loadPreparedAppleCredentials(xcodeVersion: xcodeVersion) else {
            return (
                .warning("Chưa đăng nhập Apple ID — Tạm dừng kiểm tra máy chủ Anisette để đảm bảo độ chính xác."),
                "Chưa đăng nhập Apple ID: Hãy đăng nhập tài khoản Apple ID trong tab Cài đặt -> Tài khoản trước khi kiểm tra máy chủ Anisette.",
                .skippedNotSignedIn
            )
        }

        let visibleLocalCount = localServerItems.reduce(into: 0) { count, item in
            if !item.isHidden { count += 1 }
        }
        if visibleLocalCount <= 1 && scanAlternativesIfCurrentFails {
            if let synced = try? await runMainActorWithTimeout(seconds: 1.8, operation: {
                try await AnisetteServersManager.shared.syncWithRemote()
            }), !synced.isEmpty {
                localServerItems = synced
                activeServerURLs = await AnisetteServersManager.shared.getActiveServerURLs()
            }
        }

        let initialCurrent = resolveCurrentAnisetteServer(cachedItems: localServerItems)
        let failedCurrentLabel = DiagnosticSerialHelper.conciseServerName(initialCurrent?.name ?? "Chưa cấu hình")
        let isRotationLocked = UserDefaults.standard.disableAnisetteRotation
        let allowScanAlternatives = scanAlternativesIfCurrentFails

        if isBackgroundCheck,
           let current = initialCurrent,
           let cachedVerify = self.recentAppleVerificationIfValid(
               serverAddress: current.address,
               dsid: activeCreds.adsid,
               xcodeToken: activeCreds.xcodeToken
           ) {
            let currentCand = V3ServerProbeCandidate(
                name: current.name,
                address: current.address,
                normalizedKey: Self.normalizeServerKey(current.address),
                url: current.url,
                isCurrent: true
            )
            onProgress("Bước 1/1: Máy chủ [\(failedCurrentLabel)] vừa xác thực Apple gần đây — Đang ping nhanh /v3/client_info...")
            let quickOutcome = await Self.probeV3ClientInfo(candidate: currentCand, timeout: 5.0)
            switch quickOutcome {
            case .aliveV3(let cand, let clientInfo, let userAgent, let pingMs):
                let resolvedUA: String = userAgent
                    ?? AnisetteConfigManager.shared.cachedV3ClientMeta(forServerURL: cand.address)?.userAgent
                    ?? baseHeaders.userAgent
                    ?? "Xcode"
                AnisetteConfigManager.shared.saveCachedV3ClientMeta(
                    CachedV3ServerClientMeta(
                        clientInfo: clientInfo,
                        userAgent: resolvedUA,
                        updatedAt: Date()
                    ),
                    forServerURL: cand.address
                )
                GoodAnisetteRegistryManager.shared.recordVerifiedGoodServerAndSyncToGitHub(
                    address: cand.address,
                    serverName: cand.name,
                    pingMs: pingMs
                )
                self.latestHealthyBannerInfo = StartupHealthyBannerInfo(
                    serverName: cand.name,
                    serverAddress: cand.address,
                    pingMs: pingMs,
                    totalMs: pingMs,
                    didAutoSwitch: false,
                    previousServerName: nil,
                    didRecoverAppleToken: false
                )
                let hostLabel = "\(cand.name) (\(cand.url.host ?? cand.address))"
                let ageLabel = cachedVerify.ageSeconds < 60
                    ? "vừa kiểm tra"
                    : "\(cachedVerify.ageSeconds / 60) phút trước"
                debugLog("[AutoDoctor] Startup cooldown active (\(ageLabel)). Verified Step 1 (/v3/client_info) in \(pingMs)ms without hitting Apple API.")
                return (
                    .success("Chuẩn V3 TỐT [\(cand.name)]: Ping \(pingMs)ms • Phiên Apple '\(cachedVerify.teamName)' còn mới (\(ageLabel))."),
                    nil,
                    .currentServerHealthy(serverLabel: hostLabel, pingMs: pingMs, totalMs: pingMs)
                )
            case .cancelled:
                return (
                    .idle,
                    nil,
                    .allServersFailed(failedServerLabel: failedCurrentLabel, totalScannedCount: 0, lastErrorDetail: "Đã dừng kiểm tra")
                )
            case .legacyOrInvalid(_, let isLegacyV1, _):
                if isLegacyV1 {
                    AnisetteConfigManager.shared.markServerCurrentlyLegacyV1(forServerURL: currentCand.address)
                }
            case .networkFailure:
                AnisetteConfigManager.shared.recordServerTransientNetworkFailure(forServerURL: currentCand.address)
            }
        }

        let probeCandidates = buildProbeCandidates(
            localItems: localServerItems,
            extraActiveURLs: activeServerURLs,
            currentServer: initialCurrent,
            includeAlternatives: allowScanAlternatives
        )

        guard !probeCandidates.isEmpty else {
            let emptyFail = AnisetteScanSummary.allServersFailed(
                failedServerLabel: failedCurrentLabel,
                totalScannedCount: 0,
                lastErrorDetail: "Danh sách máy chủ trống"
            )
            onLiveSummaryUpdate?(emptyFail)
            return (
                .failure("Không tìm thấy máy chủ Anisette nào trong cấu hình!"),
                "Hãy vào Cài đặt -> Máy chủ Anisette để nạp lại danh sách máy chủ.",
                emptyFail
            )
        }

        let totalProbeCount = probeCandidates.count
        onProgress("Bước 1/3: Đang dò song song \(totalProbeCount) máy chủ chuẩn V3 (/v3/client_info • ưu tiên macOS)...")

        let hasCurrentCandidate = probeCandidates.contains(where: { $0.isCurrent })
        let v3Queue = V3StreamingQueue(
            hasCurrentCandidate: hasCurrentCandidate,
            strictlyPreferCurrentIfAlive: isRotationLocked,
            preferMacOverWindows: !isRotationLocked
        )
        if !isRotationLocked {
            v3Queue.startInitialGraceTimer(seconds: 1.2)
        }

        let fallbackUserAgent = baseHeaders.userAgent
        var lastFailureDetail: String? = nil
        var currentServerFailureReason: String? = nil

        let producerTask = Task { @MainActor in
            await withTaskGroup(of: V3ClientInfoProbeOutcome.self) { group in
                for cand in probeCandidates {
                    group.addTask {
                        await Self.probeV3ClientInfo(candidate: cand, timeout: 5.0)
                    }
                }

                for await outcome in group {
                    if Task.isCancelled {
                        group.cancelAll()
                        break
                    }

                    switch outcome {
                    case .aliveV3(let cand, let clientInfo, let userAgent, let pingMs):
                        let resolvedUA: String = userAgent
                            ?? AnisetteConfigManager.shared.cachedV3ClientMeta(forServerURL: cand.address)?.userAgent
                            ?? fallbackUserAgent
                            ?? "Xcode"
                        AnisetteConfigManager.shared.saveCachedV3ClientMeta(
                            CachedV3ServerClientMeta(
                                clientInfo: clientInfo,
                                userAgent: resolvedUA,
                                updatedAt: Date()
                            ),
                            forServerURL: cand.address
                        )
                        v3Queue.push(
                            AliveV3ServerEntry(
                                candidate: cand,
                                clientInfo: clientInfo,
                                userAgent: resolvedUA,
                                pingMs: pingMs
                            )
                        )
                    case .legacyOrInvalid(let cand, let isLegacyV1, let reason):
                        v3Queue.recordFailure(reason: reason, isCurrent: cand.isCurrent)
                        if isLegacyV1 {
                            AnisetteConfigManager.shared.markServerCurrentlyLegacyV1(forServerURL: cand.address)
                        }
                    case .networkFailure(let cand, let reason):
                        v3Queue.recordFailure(reason: reason, isCurrent: cand.isCurrent)
                        AnisetteConfigManager.shared.recordServerTransientNetworkFailure(forServerURL: cand.address)
                    case .cancelled:
                        break
                    }
                }
            }
            v3Queue.finishProbing()
        }

        defer {
            producerTask.cancel()
            v3Queue.abort()
        }

        let fetchServerOTPForSlot: @MainActor (AliveV3ServerEntry, GoldenAnisetteSlot) async throws -> (
            anisetteData: ALTAnisetteData,
            identityIdentifier: UUID,
            newAdiBlob: Data?,
            effectiveAdiBlob: Data?,
            isFreshProvision: Bool,
            otpMs: Int
        ) = { [weak self] entry, slot in
            guard let self else { throw CancellationError() }
            let resolvedIdentity = AnisetteConfigManager.shared.resolvePortableIdentity(
                forServerURL: entry.candidate.address,
                clientInfo: entry.clientInfo,
                preferredSlot: slot
            )
            let isFreshProvision = (resolvedIdentity.adiBlob == nil)
            let otpTimeout: TimeInterval = isFreshProvision ? 8.0 : 4.5
            let requestHeaders = await AnisetteConfigManager.shared.makeRequestHeaders()
            let otpStart = CFAbsoluteTimeGetCurrent()

            let (fetchedData, newAdiBlob) = try await self.withSerializedAnisetteFetch {
                try await self.runMainActorWithTimeout(seconds: otpTimeout) {
                    try Task.checkCancellation()
                    if isBackgroundCheck && self.hasActiveAppRefreshOrInstall(includeStoreApps: false) {
                        self.cancelBackgroundStartupCheck()
                        throw CancellationError()
                    }
                    SideSign.AnisetteDataManager.shared.clearCache()
                    return try await SideSign.AnisetteDataManager.shared.fetchAnisetteDataWithFailover(
                        servers: [entry.candidate.url],
                        startIndex: 0,
                        identifier: resolvedIdentity.identifier,
                        existingAdiBlob: resolvedIdentity.adiBlob,
                        headers: requestHeaders,
                        onError: { error in
                            if let anisetteError = error as? SideSign.AnisetteError,
                               case .outdatedV1Server = anisetteError {
                                return true
                            }
                            return false
                        },
                        onSuccess: { _ in }
                    )
                }
            }

            let elapsedSec = max(0.001, CFAbsoluteTimeGetCurrent() - otpStart)
            let otpMs = max(1, Int(elapsedSec * 1000))
            AnisetteConfigManager.shared.recordServerV3OTPResponse(
                forServerURL: entry.candidate.address,
                latencySeconds: elapsedSec
            )

            let effectiveBlob = newAdiBlob ?? resolvedIdentity.adiBlob
            if let freshBlob = newAdiBlob {
                AnisetteConfigManager.shared.commitIdentity(
                    forServerURL: entry.candidate.address,
                    identifier: resolvedIdentity.identifier,
                    newAdiBlob: freshBlob,
                    clearExistingBlobIfNil: false,
                    syncAsActiveLegacySlot: false
                )
            }

            return (
                anisetteData: fetchedData,
                identityIdentifier: resolvedIdentity.identifier,
                newAdiBlob: newAdiBlob,
                effectiveAdiBlob: effectiveBlob,
                isFreshProvision: isFreshProvision,
                otpMs: otpMs
            )
        }

        struct DeferredExpiredCandidate {
            let entry: AliveV3ServerEntry
            let slot: GoldenAnisetteSlot
            let otpPack: (
                anisetteData: ALTAnisetteData,
                identityIdentifier: UUID,
                newAdiBlob: Data?,
                effectiveAdiBlob: Data?,
                isFreshProvision: Bool,
                otpMs: Int
            )
            let preparedCandidate: AnisettePreparedCandidate
        }

        var preferredSlot: GoldenAnisetteSlot = .primary
        var srpAttemptsCount = 0
        let maxSRPAttempts = 2
        var didRecoverToken = false
        var sessionExpiredServerKeys = Set<String>()
        var lastExpiredServerName: String? = nil
        var lastExpiredErrorDetail: String? = nil
        var deferredFirstExpiredCandidate: DeferredExpiredCandidate? = nil

        serverLoop: while let entry = await v3Queue.next() {
            if Task.isCancelled {
                break
            }
            if isBackgroundCheck && self.hasActiveAppRefreshOrInstall(includeStoreApps: false) {
                self.cancelBackgroundStartupCheck()
                return (.idle, nil, .skippedNoNetwork)
            }

            let shortEntryName = DiagnosticSerialHelper.conciseServerName(entry.candidate.name)
            let slotsToTry: [GoldenAnisetteSlot] = (preferredSlot == .primary) ? [.primary, .backup] : [.backup, .primary]

            slotLoop: for (slotIndex, candidateSlot) in slotsToTry.enumerated() {
                if Task.isCancelled {
                    break serverLoop
                }
                if isBackgroundCheck && self.hasActiveAppRefreshOrInstall(includeStoreApps: false) {
                    self.cancelBackgroundStartupCheck()
                    return (.idle, nil, .skippedNoNetwork)
                }

                let slotLabel = (slotIndex == 0) ? "" : " (khoang dự phòng)"
                onProgress("Bước 2/3: Đang xin OTP V3\(slotLabel) từ [\(shortEntryName)] (\(entry.pingMs)ms)...")

                let otpPack: (
                    anisetteData: ALTAnisetteData,
                    identityIdentifier: UUID,
                    newAdiBlob: Data?,
                    effectiveAdiBlob: Data?,
                    isFreshProvision: Bool,
                    otpMs: Int
                )
                do {
                    otpPack = try await fetchServerOTPForSlot(entry, candidateSlot)
                } catch is CancellationError {
                    break serverLoop
                } catch {
                    if let anisetteError = error as? SideSign.AnisetteError,
                       case .outdatedV1Server = anisetteError {
                        AnisetteConfigManager.shared.markServerCurrentlyLegacyV1(forServerURL: entry.candidate.address)
                    } else {
                        AnisetteConfigManager.shared.recordServerTransientNetworkFailure(forServerURL: entry.candidate.address)
                    }
                    let reason = "Lỗi cấp OTP V3 (\(Self.conciseErrorText(error)))"
                    lastFailureDetail = reason
                    if entry.candidate.isCurrent {
                        currentServerFailureReason = reason
                    }
                    continue serverLoop
                }

                if let otpInvalidReason = Self.validateAnisetteOTP(otpPack.anisetteData) {
                    lastFailureDetail = otpInvalidReason
                    if entry.candidate.isCurrent {
                        currentServerFailureReason = otpInvalidReason
                    }
                    if slotIndex == 0 {
                        continue slotLoop
                    }
                    continue serverLoop
                }

                if Task.isCancelled {
                    break serverLoop
                }

                onProgress("Bước 3/3: Đang xác thực Apple (listTeams) qua [\(shortEntryName)]...")
                let verifyStart = CFAbsoluteTimeGetCurrent()

                let preparedCandidateForSRP = AnisettePreparedCandidate(
                    serverURL: entry.candidate.url,
                    data: otpPack.anisetteData,
                    identityIdentifier: otpPack.identityIdentifier,
                    newAdiBlob: otpPack.newAdiBlob,
                    isFreshProvision: otpPack.isFreshProvision,
                    rttMilliseconds: Double(entry.pingMs + otpPack.otpMs),
                    goldenSlot: candidateSlot,
                    clientInfo: entry.clientInfo
                )

                var verifiedTeams: [ALTTeam]? = nil
                do {
                    let probeAccount = self.makeDiagnosticProbeAccount(dsid: activeCreds.adsid)
                    let session = ALTAppleAPISession(
                        dsid: activeCreds.adsid,
                        authToken: activeCreds.xcodeToken,
                        anisetteData: otpPack.anisetteData,
                        xcodeVersion: activeCreds.xcodeVersion
                    )
                    verifiedTeams = try await runMainActorWithTimeout(seconds: 10.0) {
                        try await ALTAppleAPI.shared.fetchTeams(for: probeAccount, session: session)
                    }
                } catch is CancellationError {
                    break serverLoop
                } catch {
                    if Task.isCancelled {
                        break serverLoop
                    }

                    if Self.isUnrecoverableAppleAccountError(error) {
                        self.clearRecentAppleVerification()
                        let detail = Self.conciseErrorText(error)
                        let accSummary = AnisetteScanSummary.appleAccountIssue(
                            serverLabel: entry.candidate.name,
                            errorDetail: detail
                        )
                        onLiveSummaryUpdate?(accSummary)
                        return (
                            .failure("Máy chủ V3 [\(entry.candidate.name)] hoạt động tốt, nhưng Tài khoản Apple ID báo lỗi: \(detail)"),
                            "Lỗi Tài khoản Apple ID: Máy chủ Anisette vẫn hoạt động bình thường nhưng Apple từ chối tài khoản (\(detail)). Hãy vào Cài đặt -> Tài khoản đăng nhập lại Apple ID nhé!",
                            accSummary
                        )
                    }

                    if Self.isAppleSessionExpiredError(error) {
                        let expiredDetail = Self.conciseErrorText(error)
                        sessionExpiredServerKeys.insert(entry.candidate.normalizedKey)
                        lastExpiredServerName = entry.candidate.name
                        lastExpiredErrorDetail = expiredDetail
                        lastFailureDetail = expiredDetail
                        if entry.candidate.isCurrent {
                            currentServerFailureReason = "Báo phiên hết hạn (1100) — Đang đối chiếu máy chủ khác"
                        }

                        // Lần đầu gặp 1100: KHÔNG gọi đăng nhập ngầm SRP vội, nhảy sang máy chủ V3 khác thử trước!
                        if sessionExpiredServerKeys.count < 2 {
                            if deferredFirstExpiredCandidate == nil ||
                                (deferredFirstExpiredCandidate?.entry.isWindowsADI == true && !entry.isWindowsADI) {
                                deferredFirstExpiredCandidate = DeferredExpiredCandidate(
                                    entry: entry,
                                    slot: candidateSlot,
                                    otpPack: otpPack,
                                    preparedCandidate: preparedCandidateForSRP
                                )
                            }
                            onProgress("Bước 3/3: [\(shortEntryName)] báo 1100 — Đang thử sang máy chủ V3 khác trước khi đăng nhập ngầm...")
                            continue serverLoop
                        }

                        // Ít nhất 2 máy chủ V3 khác nhau đều báo 1100 -> Phiên hết hạn thật, mới gọi SRP
                        if srpAttemptsCount < maxSRPAttempts {
                            srpAttemptsCount += 1
                            onProgress("Bước 3/3: Cả \(sessionExpiredServerKeys.count) máy chủ đều báo 1100 — Đang tự đăng nhập ngầm (SRP) qua [\(shortEntryName)]...")

                            let srpResult = await self.performSRPSessionRecovery(
                                on: entry,
                                otpData: otpPack.anisetteData,
                                preparedCandidate: preparedCandidateForSRP,
                                currentCreds: activeCreds
                            )

                            switch srpResult {
                            case .cancelled:
                                break serverLoop

                            case .recovered(let teams, let updatedCreds):
                                activeCreds = updatedCreds
                                didRecoverToken = true
                                verifiedTeams = teams

                            case .unrecoverableAccount(let hardDetail):
                                self.clearRecentAppleVerification()
                                let accSummary = AnisetteScanSummary.appleAccountIssue(
                                    serverLabel: entry.candidate.name,
                                    errorDetail: hardDetail
                                )
                                onLiveSummaryUpdate?(accSummary)
                                return (
                                    .failure("Không thể tự phục hồi phiên đăng nhập Apple ID qua [\(entry.candidate.name)]: \(hardDetail)"),
                                    "Phiên đăng nhập Apple ID đã hết hạn và không thể tự xin lại token (\(hardDetail)): Hãy vào Cài đặt -> Tài khoản đăng nhập lại Apple ID nhé!",
                                    accSummary
                                )

                            case .retryNextServer(let recDetail, let isAnisetteRejected):
                                lastExpiredServerName = entry.candidate.name
                                lastExpiredErrorDetail = recDetail
                                lastFailureDetail = recDetail
                                if entry.candidate.isCurrent {
                                    currentServerFailureReason = isAnisetteRejected
                                        ? "Apple từ chối OTP — \(recDetail)"
                                        : recDetail
                                }

                                if isAnisetteRejected {
                                    AnisetteConfigManager.shared.markServerAppleCooldown(entry.candidate.address, durationSeconds: 1800)
                                    await AnisetteProvider.quarantineAppleRejectedServer(
                                        entry.candidate.address,
                                        ttl: 1800,
                                        rejectedSlot: candidateSlot
                                    )
                                    _ = AnisetteConfigManager.shared.markGoldenSlotCooldownAndRotateIfPossible(
                                        slot: candidateSlot,
                                        clientInfo: entry.clientInfo,
                                        durationSeconds: 1800
                                    )
                                    preferredSlot = (candidateSlot == .primary) ? .backup : .primary
                                }

                                // Nếu mới thử SRP trên 1 máy chủ mà vẫn 1100/từ chối, cho phép thử nốt 1 máy chủ V3 khác
                                if srpAttemptsCount < maxSRPAttempts {
                                    onProgress("Bước 3/3: Phục hồi phiên qua [\(shortEntryName)] chưa thành công — Đang thử nốt 1 máy chủ V3 khác...")
                                    continue serverLoop
                                } else {
                                    self.clearRecentAppleVerification()
                                    let accSummary = AnisetteScanSummary.appleAccountIssue(
                                        serverLabel: entry.candidate.name,
                                        errorDetail: recDetail
                                    )
                                    onLiveSummaryUpdate?(accSummary)
                                    return (
                                        .failure("Không thể tự phục hồi phiên đăng nhập Apple ID qua [\(entry.candidate.name)]: \(recDetail)"),
                                        "Phiên đăng nhập Apple ID đã hết hạn và không thể tự xin lại token (\(recDetail)): Hãy vào Cài đặt -> Tài khoản đăng nhập lại Apple ID nhé!",
                                        accSummary
                                    )
                                }
                            }
                        } else {
                            self.clearRecentAppleVerification()
                            let accSummary = AnisetteScanSummary.appleAccountIssue(
                                serverLabel: entry.candidate.name,
                                errorDetail: expiredDetail
                            )
                            onLiveSummaryUpdate?(accSummary)
                            return (
                                .failure("Máy chủ V3 [\(entry.candidate.name)] hoạt động tốt, nhưng phiên Apple ID đã hết hạn: \(expiredDetail)"),
                                "Phiên đăng nhập Apple ID đã hết hạn và không thể tự xin lại token (\(expiredDetail)): Hãy vào Cài đặt -> Tài khoản đăng nhập lại Apple ID nhé!",
                                accSummary
                            )
                        }
                    } else if AnisetteProvider.isAppleAnisetteRejectionError(error) {
                        let detail = (error is ServerCheckTimeoutError)
                            ? "Quá thời gian xác thực với Apple"
                            : Self.conciseErrorText(error)
                        lastFailureDetail = "Apple từ chối OTP (\(detail))"
                        if entry.candidate.isCurrent {
                            currentServerFailureReason = "Apple từ chối OTP — \(detail)"
                        }

                        AnisetteConfigManager.shared.markServerAppleCooldown(entry.candidate.address, durationSeconds: 1800)
                        await AnisetteProvider.quarantineAppleRejectedServer(
                            entry.candidate.address,
                            ttl: 1800,
                            rejectedSlot: candidateSlot
                        )
                        _ = AnisetteConfigManager.shared.markGoldenSlotCooldownAndRotateIfPossible(
                            slot: candidateSlot,
                            clientInfo: entry.clientInfo,
                            durationSeconds: 1800
                        )
                        preferredSlot = (candidateSlot == .primary) ? .backup : .primary

                        if slotIndex == 0 {
                            continue slotLoop
                        }
                        continue serverLoop
                    } else {
                        let detail = (error is ServerCheckTimeoutError)
                            ? "Quá thời gian xác thực với Apple"
                            : Self.conciseErrorText(error)
                        lastFailureDetail = detail
                        if entry.candidate.isCurrent {
                            currentServerFailureReason = detail
                        }
                        continue serverLoop
                    }
                }

                guard let teams = verifiedTeams, !teams.isEmpty else {
                    let emptyTeamReason = "Apple trả về danh sách Team rỗng"
                    lastFailureDetail = emptyTeamReason
                    if entry.candidate.isCurrent {
                        currentServerFailureReason = emptyTeamReason
                    }
                    continue serverLoop
                }

                return await self.finalizeVerifiedAnisetteServer(
                    entry: entry,
                    candidateSlot: candidateSlot,
                    otpPack: otpPack,
                    teams: teams,
                    verifyStart: verifyStart,
                    activeCreds: activeCreds,
                    failedCurrentLabel: failedCurrentLabel,
                    didRecoverToken: didRecoverToken
                )
            }
        }

        if Task.isCancelled {
            return (
                .idle,
                nil,
                .allServersFailed(failedServerLabel: failedCurrentLabel, totalScannedCount: 0, lastErrorDetail: "Đã dừng kiểm tra")
            )
        }

        if !(await DiagnosticNetworkProbe.hasActiveInternetConnection()) {
            return (
                .warning("Thiết bị vừa mất kết nối mạng — Dừng kiểm tra máy chủ Anisette."),
                nil,
                .skippedNoNetwork
            )
        }

        // Trường hợp chỉ có đúng 1 máy chủ V3 sống duy nhất nên không có máy chủ thứ 2 để đối chiếu 1100
        if sessionExpiredServerKeys.count == 1,
           srpAttemptsCount == 0,
           let deferred = deferredFirstExpiredCandidate,
           !(isBackgroundCheck && deferred.entry.isWindowsADI) {
            let shortDeferredName = DiagnosticSerialHelper.conciseServerName(deferred.entry.candidate.name)
            onProgress("Bước 3/3: Đang thử tự đăng nhập ngầm (SRP) qua máy chủ V3 duy nhất [\(shortDeferredName)]...")
            let fallbackStart = CFAbsoluteTimeGetCurrent()
            let srpResult = await self.performSRPSessionRecovery(
                on: deferred.entry,
                otpData: deferred.otpPack.anisetteData,
                preparedCandidate: deferred.preparedCandidate,
                currentCreds: activeCreds
            )
            switch srpResult {
            case .cancelled:
                return (
                    .idle,
                    nil,
                    .allServersFailed(failedServerLabel: failedCurrentLabel, totalScannedCount: 0, lastErrorDetail: "Đã dừng kiểm tra")
                )
            case .recovered(let teams, let updatedCreds) where !teams.isEmpty:
                activeCreds = updatedCreds
                didRecoverToken = true
                return await self.finalizeVerifiedAnisetteServer(
                    entry: deferred.entry,
                    candidateSlot: deferred.slot,
                    otpPack: deferred.otpPack,
                    teams: teams,
                    verifyStart: fallbackStart,
                    activeCreds: activeCreds,
                    failedCurrentLabel: failedCurrentLabel,
                    didRecoverToken: true
                )
            case .recovered:
                lastExpiredErrorDetail = "Apple trả về danh sách Team rỗng"
            case .unrecoverableAccount(let detail), .retryNextServer(let detail, _):
                lastExpiredServerName = deferred.entry.candidate.name
                lastExpiredErrorDetail = detail
            }
        }

        if !sessionExpiredServerKeys.isEmpty {
            self.clearRecentAppleVerification()
            let srvLabel = lastExpiredServerName ?? failedCurrentLabel
            let errDetail = lastExpiredErrorDetail ?? lastFailureDetail ?? "Mã lỗi 1100"
            let accSummary = AnisetteScanSummary.appleAccountIssue(
                serverLabel: srvLabel,
                errorDetail: errDetail
            )
            onLiveSummaryUpdate?(accSummary)
            return (
                .failure("Các máy chủ V3 hoạt động tốt, nhưng phiên đăng nhập Apple ID báo hết hạn: \(errDetail)"),
                "Phiên đăng nhập Apple ID đã hết hạn (\(errDetail)): Hãy vào Cài đặt -> Tài khoản đăng nhập lại Apple ID nhé!",
                accSummary
            )
        }

        if v3Queue.aliveV3Count == 0 {
            Task {
                await AnisetteServersManager.shared.syncOnFailureIfNeeded()
            }
            let detail = v3Queue.step1CurrentServerFailureReason ?? v3Queue.step1LastFailureDetail
            let noV3Summary = AnisetteScanSummary.allServersFailed(
                failedServerLabel: failedCurrentLabel,
                totalScannedCount: totalProbeCount,
                lastErrorDetail: detail
            )
            onLiveSummaryUpdate?(noV3Summary)
            return (
                .failure("Cả \(totalProbeCount) máy chủ đều không đạt chuẩn V3 (/v3/client_info) hoặc đang ngưng phản hồi!"),
                "Tất cả \(totalProbeCount) máy chủ Anisette hiện không phản hồi chuẩn V3 (\(detail)): Hãy kiểm tra lại mạng Wi-Fi/4G hoặc thử lại sau ít phút.",
                noV3Summary
            )
        }

        Task {
            await AnisetteServersManager.shared.syncOnFailureIfNeeded()
        }
        let finalDetail = currentServerFailureReason
            ?? v3Queue.step1CurrentServerFailureReason
            ?? lastFailureDetail
            ?? v3Queue.step1LastFailureDetail
        let allFailSummary = AnisetteScanSummary.allServersFailed(
            failedServerLabel: failedCurrentLabel,
            totalScannedCount: totalProbeCount,
            lastErrorDetail: finalDetail
        )
        onLiveSummaryUpdate?(allFailSummary)
        return (
            .failure("Cả \(totalProbeCount) máy chủ Anisette đều thất bại qua 3 bước kiểm duyệt V3 (\(finalDetail))!"),
            "Tất cả \(totalProbeCount) máy chủ Anisette hiện không hoạt động (\(finalDetail)): Bạn hãy kiểm tra lại kết nối mạng Internet hoặc thử lại sau ít phút!",
            allFailSummary
        )
    }

    private enum SRPRecoveryResult {
        case recovered(teams: [ALTTeam], updatedCreds: (adsid: String, xcodeToken: String, xcodeVersion: String))
        case unrecoverableAccount(detail: String)
        case retryNextServer(detail: String, isAnisetteRejected: Bool)
        case cancelled
    }

    private func makeDiagnosticProbeAccount(dsid: String) -> ALTAccount
    {
        var resolvedIdentifier = dsid
        var resolvedAppleID = AuthManager.shared.currentAppleID?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let context = DatabaseManager.shared.viewContext
        context.performAndWait {
            if let dbAccount = DatabaseManager.shared.activeAccount(in: context) {
                let trimmedID = dbAccount.identifier.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmedID.isEmpty {
                    resolvedIdentifier = trimmedID
                }
                let trimmedAppleID = dbAccount.appleID.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmedAppleID.isEmpty {
                    resolvedAppleID = trimmedAppleID
                }
            }
        }
        return ALTAccount(appleID: resolvedAppleID, identifier: resolvedIdentifier)
    }

    private func performSRPSessionRecovery(
        on entry: AliveV3ServerEntry,
        otpData: ALTAnisetteData,
        preparedCandidate: AnisettePreparedCandidate,
        currentCreds: (adsid: String, xcodeToken: String, xcodeVersion: String)
    ) async -> SRPRecoveryResult {
        let previousMenuURL = UserDefaults.standard.menuAnisetteURL
        UserDefaults.standard.menuAnisetteURL = entry.candidate.address
        await AnisetteProvider.stagePreparedCandidateForNextFetch(preparedCandidate)

        do {
            let recoveredSession = try await runMainActorWithTimeout(seconds: 16.0) {
                try await AuthManager.shared.recoverFromExpiredSession()
            }
            let updatedCreds: (adsid: String, xcodeToken: String, xcodeVersion: String)
            if let refreshed = self.loadPreparedAppleCredentials(xcodeVersion: currentCreds.xcodeVersion) {
                updatedCreds = refreshed
            } else {
                updatedCreds = (
                    adsid: recoveredSession.dsid,
                    xcodeToken: recoveredSession.authToken,
                    xcodeVersion: currentCreds.xcodeVersion
                )
            }

            let retryAccount = self.makeDiagnosticProbeAccount(dsid: updatedCreds.adsid)
            let retrySession = ALTAppleAPISession(
                dsid: updatedCreds.adsid,
                authToken: updatedCreds.xcodeToken,
                anisetteData: otpData,
                xcodeVersion: updatedCreds.xcodeVersion
            )
            let teams = try await runMainActorWithTimeout(seconds: 10.0) {
                try await ALTAppleAPI.shared.fetchTeams(for: retryAccount, session: retrySession)
            }
            return .recovered(teams: teams, updatedCreds: updatedCreds)
        } catch is CancellationError {
            UserDefaults.standard.menuAnisetteURL = previousMenuURL
            await AnisetteProvider.invalidateHotCache()
            return .cancelled
        } catch let recoveryError {
            UserDefaults.standard.menuAnisetteURL = previousMenuURL
            await AnisetteProvider.invalidateHotCache()
            if Task.isCancelled {
                return .cancelled
            }
            let detail = Self.conciseErrorText(recoveryError)
            if Self.isUnrecoverableAppleAccountError(recoveryError) {
                return .unrecoverableAccount(detail: detail)
            }
            let isRejected = AnisetteProvider.isAppleAnisetteRejectionError(recoveryError)
            return .retryNextServer(detail: detail, isAnisetteRejected: isRejected)
        }
    }

    private func finalizeVerifiedAnisetteServer(
        entry: AliveV3ServerEntry,
        candidateSlot: GoldenAnisetteSlot,
        otpPack: (
            anisetteData: ALTAnisetteData,
            identityIdentifier: UUID,
            newAdiBlob: Data?,
            effectiveAdiBlob: Data?,
            isFreshProvision: Bool,
            otpMs: Int
        ),
        teams: [ALTTeam],
        verifyStart: CFAbsoluteTime,
        activeCreds: (adsid: String, xcodeToken: String, xcodeVersion: String),
        failedCurrentLabel: String,
        didRecoverToken: Bool
    ) async -> (stepState: DiagnosticCheckState, remediationTip: String?, summary: AnisetteScanSummary) {
        let verifyMs = max(1, Int((CFAbsoluteTimeGetCurrent() - verifyStart) * 1000))
        let totalMs = max(entry.pingMs, entry.pingMs + otpPack.otpMs + verifyMs)
        let teamDisplayName = teams.first?.name ?? "Apple Developer"

        let verifiedServer = VerifiedAnisetteServerInfo(
            name: entry.candidate.name,
            address: entry.candidate.address,
            pingMs: entry.pingMs,
            totalMs: totalMs,
            testedAppName: teamDisplayName
        )

        let finalCandidate = AnisettePreparedCandidate(
            serverURL: entry.candidate.url,
            data: otpPack.anisetteData,
            identityIdentifier: otpPack.identityIdentifier,
            newAdiBlob: otpPack.newAdiBlob,
            isFreshProvision: otpPack.isFreshProvision,
            rttMilliseconds: Double(entry.pingMs + otpPack.otpMs),
            goldenSlot: candidateSlot,
            clientInfo: entry.clientInfo
        )

        let ud = UserDefaults.standard
        ud.useOnDeviceAnisette = false
        ud.textServer = false
        ud.customAnisetteURL = nil
        ud.menuAnisetteURL = verifiedServer.address
        ud.synchronize()
        SideSign.AnisetteDataManager.shared.clearCache()

        if let goldenBlob = otpPack.effectiveAdiBlob {
            AnisetteConfigManager.shared.storeGoldenIdentity(
                slot: candidateSlot,
                identifier: otpPack.identityIdentifier,
                adiBlob: goldenBlob,
                clientInfo: entry.clientInfo,
                sourceServerURL: entry.candidate.address,
                appleVerified: true
            )
            AnisetteConfigManager.shared.commitIdentity(
                forServerURL: entry.candidate.address,
                identifier: otpPack.identityIdentifier,
                newAdiBlob: goldenBlob,
                clearExistingBlobIfNil: false,
                syncAsActiveLegacySlot: true
            )
        }

        self.recordRecentAppleVerification(
            serverAddress: entry.candidate.address,
            dsid: activeCreds.adsid,
            xcodeToken: activeCreds.xcodeToken,
            teamName: teamDisplayName
        )
        AnisetteConfigManager.shared.markServerAppleVerified(entry.candidate.address)
        await AnisetteServersManager.shared.promoteWorkingServerAsCurrent(entry.candidate.address)
        await AnisetteProvider.commitAppleVerifiedCandidate(finalCandidate)
        await AnisetteProvider.stagePreparedCandidateForNextFetch(finalCandidate)

        GoodAnisetteRegistryManager.shared.recordVerifiedGoodServerAndSyncToGitHub(
            address: entry.candidate.address,
            serverName: entry.candidate.name,
            pingMs: entry.pingMs
        )

        NotificationCenter.default.post(
            name: .anisetteActiveServerDidChange,
            object: nil,
            userInfo: ["address": verifiedServer.address, "name": verifiedServer.name]
        )

        let didSwitchServer = !entry.candidate.isCurrent
        self.latestHealthyBannerInfo = StartupHealthyBannerInfo(
            serverName: entry.candidate.name,
            serverAddress: entry.candidate.address,
            pingMs: entry.pingMs,
            totalMs: totalMs,
            didAutoSwitch: didSwitchServer,
            previousServerName: didSwitchServer ? failedCurrentLabel : nil,
            didRecoverAppleToken: didRecoverToken
        )

        let hostLabel = "\(entry.candidate.name) (\(entry.candidate.url.host ?? entry.candidate.address))"
        let tokenSuffix = didRecoverToken ? " • Đã tự phục hồi Token Apple" : ""

        if didSwitchServer {
            return (
                .success("Đã tự động chốt máy chủ V3 TỐT [\(entry.candidate.name)]: Ping \(entry.pingMs)ms • Xác thực Team '\(teamDisplayName)' thành công (Tổng \(totalMs)ms)\(tokenSuffix)."),
                nil,
                .currentServerHealthy(serverLabel: hostLabel, pingMs: entry.pingMs, totalMs: totalMs)
            )
        } else {
            return (
                .success("Chuẩn V3 TỐT [\(entry.candidate.name)]: Ping \(entry.pingMs)ms • OTP hợp lệ & Xác thực Team '\(teamDisplayName)' thành công (Tổng \(totalMs)ms)\(tokenSuffix)."),
                nil,
                .currentServerHealthy(serverLabel: hostLabel, pingMs: entry.pingMs, totalMs: totalMs)
            )
        }
    }


    private func checkActiveRootCertificate() -> (serialNumber: String?, message: String)
    {
        let context = DatabaseManager.shared.viewContext
        var hasActiveAccount = false

        context.performAndWait {
            hasActiveAccount = (DatabaseManager.shared.activeAccount(in: context) != nil)
        }

        let activeCertSerial = CertificateManager.shared.activeCertificate?.serialNumber
            ?? CertificateManager.shared.getSigningCertificate(at: Bundle.Info.activeBundleURL)?.serialNumber

        guard let serial = activeCertSerial?.trimmingCharacters(in: .whitespacesAndNewlines),
              !serial.isEmpty else {
            return (nil, "Chứng chỉ lỗi hoặc chưa đăng nhập tài khoản Apple ID!")
        }

        let shortSerial = serial.count > 10 ? "\(serial.prefix(10))..." : serial
        let accountNote = hasActiveAccount ? "Đã đăng nhập Apple ID" : "Chứng chỉ lưu sẵn"
        return (serial, "Hợp lệ (\(accountNote) • Serial: \(shortSerial))")
    }

    private nonisolated static func checkInstalledAppsCertificateSyncOffMain(activeRootSerial: String) async -> (totalCount: Int, mismatchedAppNames: [String])
    {
        let context = DatabaseManager.shared.persistentContainer.newBackgroundContext()
        var total = 0
        var mismatched: [String] = []
        let normalizedRoot = DiagnosticSerialHelper.normalize(activeRootSerial)

        context.performAndWait {
            let allApps = InstalledApp.all(in: context)
            total = allApps.count
            var didRepairDatabase = false

            for app in allApps
            {
                var resolvedSerial = app.certificateSerialNumber?.trimmingCharacters(in: .whitespacesAndNewlines)

                if resolvedSerial == nil || resolvedSerial!.isEmpty {
                    if let signedCert = CertificateManager.shared.getSigningCertificate(for: app) {
                        resolvedSerial = signedCert.serialNumber
                    }
                }

                let resignedProfile = app.customProvisioningProfile
                if resolvedSerial == nil || resolvedSerial!.isEmpty,
                   let profileCerts = resignedProfile?.certificates,
                   !profileCerts.isEmpty
                {
                    if let matched = profileCerts.first(where: { DiagnosticSerialHelper.normalize($0.serialNumber) == normalizedRoot }) {
                        resolvedSerial = matched.serialNumber
                    } else {
                        resolvedSerial = profileCerts.first?.serialNumber
                    }
                }

                let normalizedAppSerial = DiagnosticSerialHelper.normalize(resolvedSerial)
                var isMatchedWithRoot = false

                if !normalizedAppSerial.isEmpty && !normalizedRoot.isEmpty {
                    if normalizedAppSerial == normalizedRoot {
                        isMatchedWithRoot = true
                    } else if let profileCerts = resignedProfile?.certificates,
                              profileCerts.contains(where: { DiagnosticSerialHelper.normalize($0.serialNumber) == normalizedRoot }) {
                        resolvedSerial = activeRootSerial
                        isMatchedWithRoot = true
                    }
                }

                if isMatchedWithRoot {
                    let finalSerial = (resolvedSerial?.isEmpty == false) ? resolvedSerial! : activeRootSerial
                    if app.certificateSerialNumber != finalSerial {
                        app.certificateSerialNumber = finalSerial
                        didRepairDatabase = true
                    }
                } else {
                    mismatched.append(app.name)
                }
            }

            if didRepairDatabase && context.hasChanges {
                try? context.save()
            }
        }

        mismatched.sort()
        return (total, mismatched)
    }

    private nonisolated static func checkInstalledAppsMainProfileStandardOffMain() async -> (checkedCount: Int, legacyMultiIDAppNames: [String])
    {
        let context = DatabaseManager.shared.persistentContainer.newBackgroundContext()
        var checkedCount = 0
        var legacyApps: [String] = []

        context.performAndWait {
            let allApps = InstalledApp.all(in: context)

            for app in allApps
            {
                if app.bundleIdentifier == StoreApp.altstoreAppID || app.bundleIdentifier.isAltStoreAppID {
                    continue
                }

                checkedCount += 1

                let hasExtensionsInBundle: Bool = {
                    if let cachedBundle = ALTApplication(fileURL: app.fileURL) {
                        if cachedBundle.isAltStoreApp { return false }
                        return !cachedBundle.appExtensions.isEmpty
                    }
                    let plugInsURL = app.fileURL.appendingPathComponent("PlugIns")
                    if let items = try? FileManager.default.contentsOfDirectory(at: plugInsURL, includingPropertiesForKeys: nil) {
                        return items.contains { $0.pathExtension.lowercased() == "appex" }
                    }
                    return false
                }()

                if hasExtensionsInBundle && !app.useMainProfile {
                    legacyApps.append(app.name)
                }
            }
        }

        legacyApps.sort()
        return (checkedCount, legacyApps)
    }
}


@MainActor
private func makeHealthyServerActionButton(
    index: Int,
    server: VerifiedAnisetteServerInfo,
    prefixTitle: String,
    badgeSuffix: String,
    cornerRadius: CGFloat
) -> UIButton {
    let titleLine = "\(prefixTitle): \(server.name) • \(server.pingMs)ms\(badgeSuffix)"
    let subLine = server.address

    let bgColor = DiagnosticCSSTheme.blue
    let fgColor = DiagnosticCSSTheme.white

    if #available(iOS 15.0, *) {
        var config = UIButton.Configuration.filled()
        config.baseBackgroundColor = bgColor
        config.baseForegroundColor = fgColor
        config.cornerStyle = .fixed
        config.background.cornerRadius = cornerRadius
        config.background.strokeColor = UIColor.white.withAlphaComponent(0.22)
        config.background.strokeWidth = 1.0
        config.contentInsets = NSDirectionalEdgeInsets(top: 11, leading: 13, bottom: 11, trailing: 13)
        config.titleAlignment = .leading
        config.titlePadding = 3

        var titleAttr = AttributedString(titleLine)
        titleAttr.font = UIFont.systemFont(ofSize: 13.5, weight: .heavy)
        titleAttr.foregroundColor = fgColor
        config.attributedTitle = titleAttr

        var subAttr = AttributedString(subLine)
        subAttr.font = UIFont.systemFont(ofSize: 11.5, weight: .medium)
        subAttr.foregroundColor = fgColor.withAlphaComponent(0.88)
        config.attributedSubtitle = subAttr

        let btn = UIButton(configuration: config)
        btn.tag = index
        btn.contentHorizontalAlignment = .leading
        btn.layer.shadowColor = DiagnosticCSSTheme.blue.cgColor
        btn.layer.shadowOffset = CGSize(width: 0, height: 3)
        btn.layer.shadowRadius = 6
        btn.layer.shadowOpacity = 0.20
        return btn
    } else {
        let fullText = "\(titleLine)\n\(subLine)"
        let btn = UIButton(type: .system)
        btn.tag = index
        btn.contentHorizontalAlignment = .left
        btn.titleLabel?.numberOfLines = 2
        btn.titleLabel?.font = UIFont.systemFont(ofSize: 13, weight: .bold)
        btn.setTitle(fullText, for: .normal)
        btn.setTitleColor(fgColor, for: .normal)
        btn.backgroundColor = bgColor
        btn.layer.cornerRadius = cornerRadius
        btn.contentEdgeInsets = UIEdgeInsets(top: 10, left: 13, bottom: 10, right: 13)
        return btn
    }
}


@MainActor
private final class TopBannerPassthroughView: UIView
{
    weak var interactiveCardView: UIView?

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool
    {
        guard let card = interactiveCardView, !card.isHidden, card.alpha > 0.01 else {
            return false
        }
        let converted = convert(point, to: card)
        return card.bounds.contains(converted)
    }
}

@MainActor
private final class SystemDiagnosticStartupPopupViewController: UIViewController
{
    private var summary: AnisetteScanSummary
    private var healthyBannerInfo: StartupHealthyBannerInfo?
    private let onSelectServer: (VerifiedAnisetteServerInfo) -> Void
    private let onOpenFullDoctor: () -> Void
    private let onDismissCancelScan: () -> Void

    fileprivate private(set) var isDismissingBanner = false

    private let shadowWrapper = UIView()
    private var shadowWrapperTopConstraint: NSLayoutConstraint?
    private let cardView = UIView()
    private let mainVStack = UIStackView()
    private let headerBox = DiagnosticHeroGradientView()

    private let doctorIconView = UIImageView()
    private let headerTitleLabel = UILabel()
    private let headerDoctorBtn = UIButton(type: .system)
    private let headerCloseBtn = UIButton(type: .system)

    private let bodyWrapper = UIView()
    private let bodyStack = UIStackView()

    private let footerWrapper = UIView()
    private let closeBtn = UIButton(type: .system)
    private let primaryActionBtn = UIButton(type: .system)

    private let scanContainerBox = UIView()
    private let scanInnerStack = UIStackView()
    private let liveProgressRow = UIStackView()
    private let liveSpinner = UIActivityIndicatorView(style: .medium)
    private let liveStatusLabel = UILabel()
    private let foundHeaderLabel = UILabel()
    private let serverButtonsStack = UIStackView()

    private let specialMessageBox = UIView()
    private let specialMessageLabel = UILabel()

    private var serverButtons: [UIButton] = []
    private var healthyServersList: [VerifiedAnisetteServerInfo] = []
    private var renderedServerSignatures: [String] = []
    private var didSelectServerAndClosing = false
    private var autoDismissTask: Task<Void, Never>?
    private var remainingAutoDismissSeconds: Int = 4

    init(
        summary: AnisetteScanSummary,
        healthyBannerInfo: StartupHealthyBannerInfo? = nil,
        onSelectServer: @escaping (VerifiedAnisetteServerInfo) -> Void,
        onOpenFullDoctor: @escaping () -> Void,
        onDismissCancelScan: @escaping () -> Void
    ) {
        self.summary = summary
        self.healthyBannerInfo = healthyBannerInfo
        self.onSelectServer = onSelectServer
        self.onOpenFullDoctor = onOpenFullDoctor
        self.onDismissCancelScan = onDismissCancelScan
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView()
    {
        let passthrough = TopBannerPassthroughView(frame: UIScreen.main.bounds)
        passthrough.backgroundColor = .clear
        passthrough.interactiveCardView = cardView
        self.view = passthrough
    }

    override func viewDidLoad()
    {
        super.viewDidLoad()
        setupPopupUI()
        setupPersistentBodyViews()
        renderCurrentSummaryState(animatedLayout: false, resetAutoDismissTimer: true)
    }

    override func viewWillDisappear(_ animated: Bool)
    {
        super.viewWillDisappear(animated)
        stopAutoDismissTimer()
    }

    override func viewSafeAreaInsetsDidChange()
    {
        super.viewSafeAreaInsetsDidChange()
        updateTopConstraintForSafeArea()
    }

    override func viewDidLayoutSubviews()
    {
        super.viewDidLayoutSubviews()
        updateTopConstraintForSafeArea()
    }

    private func resolvedTopSafeInset() -> CGFloat
    {
        let windowInset = view.window?.safeAreaInsets.top
            ?? UIApplication.shared.connectedScenes
                .compactMap { $0 as? UIWindowScene }
                .flatMap { $0.windows }
                .first(where: { $0.isKeyWindow })?.safeAreaInsets.top
            ?? 0
        let parentInset = parent?.view.safeAreaInsets.top ?? 0
        let selfInset = view.safeAreaInsets.top
        let statusBarHeight = view.window?.windowScene?.statusBarManager?.statusBarFrame.height ?? 0
        return max(windowInset, parentInset, selfInset, statusBarHeight)
    }

    private func updateTopConstraintForSafeArea()
    {
        let isHealthyCompact: Bool
        if case .currentServerHealthy = summary {
            isHealthyCompact = true
        } else {
            isHealthyCompact = false
        }
        let targetConstant = resolvedTopSafeInset() + (isHealthyCompact ? 8 : 6)
        if shadowWrapperTopConstraint?.constant != targetConstant {
            shadowWrapperTopConstraint?.constant = targetConstant
        }
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?)
    {
        super.traitCollectionDidChange(previousTraitCollection)
        guard previousTraitCollection?.hasDifferentColorAppearance(comparedTo: traitCollection) == true else { return }
        shadowWrapper.layer.shadowOpacity = traitCollection.userInterfaceStyle == .dark ? 0.42 : 0.16
        cardView.layer.borderColor = DiagnosticCSSTheme.popupBorder.resolvedColor(with: traitCollection).cgColor
        closeBtn.layer.borderColor = DiagnosticCSSTheme.border.resolvedColor(with: traitCollection).cgColor
        renderCurrentSummaryState(animatedLayout: false, resetAutoDismissTimer: false)
    }

    func updateSummary(_ newSummary: AnisetteScanSummary, healthyBannerInfo: StartupHealthyBannerInfo? = nil)
    {
        guard !didSelectServerAndClosing && !isDismissingBanner else { return }
        self.summary = newSummary
        self.healthyBannerInfo = healthyBannerInfo
        guard isViewLoaded else { return }
        renderCurrentSummaryState(animatedLayout: true, resetAutoDismissTimer: true)
    }

    fileprivate func dismissBanner(animated: Bool, completion: (() -> Void)? = nil)
    {
        guard !isDismissingBanner else {
            completion?()
            return
        }
        isDismissingBanner = true
        stopAutoDismissTimer()

        let finishRemoval = { [weak self] in
            guard let self else {
                completion?()
                return
            }
            if self.parent != nil {
                self.willMove(toParent: nil)
                self.view.removeFromSuperview()
                self.removeFromParent()
            } else if self.presentingViewController != nil {
                self.dismiss(animated: false)
            } else {
                self.view.removeFromSuperview()
            }
            completion?()
        }

        guard animated, isViewLoaded, view.window != nil else {
            finishRemoval()
            return
        }

        UIView.animate(
            withDuration: 0.22,
            delay: 0,
            options: [.beginFromCurrentState, .curveEaseIn],
            animations: {
                self.shadowWrapper.transform = CGAffineTransform(translationX: 0, y: -150).scaledBy(x: 0.96, y: 0.96)
                self.shadowWrapper.alpha = 0
            },
            completion: { _ in
                finishRemoval()
            }
        )
    }

    private func stopAutoDismissTimer()
    {
        autoDismissTask?.cancel()
        autoDismissTask = nil
    }

    private func startFourSecondAutoDismissTimer()
    {
        stopAutoDismissTimer()
        remainingAutoDismissSeconds = 4
        headerCloseBtn.setTitle("Đóng 4s", for: .normal)
        closeBtn.setTitle("Đóng (4s)", for: .normal)

        autoDismissTask = Task { @MainActor [weak self] in
            for sec in stride(from: 3, through: 1, by: -1) {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard let self, !Task.isCancelled, !self.didSelectServerAndClosing, !self.isDismissingBanner else { return }
                self.remainingAutoDismissSeconds = sec
                self.headerCloseBtn.setTitle("Đóng \(sec)s", for: .normal)
                self.closeBtn.setTitle("Đóng (\(sec)s)", for: .normal)
            }
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            guard let self, !Task.isCancelled, !self.didSelectServerAndClosing, !self.isDismissingBanner else { return }
            self.onDismissCancelScan()
            self.dismissBanner(animated: true)
        }
    }

    private func updateHeaderSymbol(_ symbolName: String)
    {
        let cfg = UIImage.SymbolConfiguration(pointSize: 12.5, weight: .bold)
        doctorIconView.image = UIImage(systemName: symbolName, withConfiguration: cfg)
    }

    private func setupPopupUI()
    {
        shadowWrapper.translatesAutoresizingMaskIntoConstraints = false
        shadowWrapper.backgroundColor = .clear
        shadowWrapper.layer.shadowColor = UIColor.black.cgColor
        shadowWrapper.layer.shadowOffset = CGSize(width: 0, height: 6)
        shadowWrapper.layer.shadowRadius = 14
        shadowWrapper.layer.shadowOpacity = traitCollection.userInterfaceStyle == .dark ? 0.42 : 0.16
        view.addSubview(shadowWrapper)

        cardView.translatesAutoresizingMaskIntoConstraints = false
        cardView.backgroundColor = DiagnosticCSSTheme.cardBackground
        cardView.layer.cornerRadius = 16
        cardView.layer.masksToBounds = true
        cardView.layer.borderWidth = 1.15
        cardView.layer.borderColor = DiagnosticCSSTheme.popupBorder.resolvedColor(with: traitCollection).cgColor
        shadowWrapper.addSubview(cardView)

        let swipeUp = UISwipeGestureRecognizer(target: self, action: #selector(handleDismissTapped))
        swipeUp.direction = .up
        cardView.addGestureRecognizer(swipeUp)

        mainVStack.translatesAutoresizingMaskIntoConstraints = false
        mainVStack.axis = .vertical
        mainVStack.spacing = 0
        cardView.addSubview(mainVStack)

        headerBox.translatesAutoresizingMaskIntoConstraints = false

        let doctorIconContainer = UIView()
        doctorIconContainer.translatesAutoresizingMaskIntoConstraints = false
        doctorIconContainer.backgroundColor = UIColor.white.withAlphaComponent(0.22)
        doctorIconContainer.layer.cornerRadius = 8
        doctorIconContainer.layer.borderWidth = 1.0
        doctorIconContainer.layer.borderColor = UIColor.white.withAlphaComponent(0.42).cgColor

        doctorIconView.translatesAutoresizingMaskIntoConstraints = false
        updateHeaderSymbol("checkmark.shield.fill")
        doctorIconView.tintColor = .white
        doctorIconView.contentMode = .scaleAspectFit
        doctorIconContainer.addSubview(doctorIconView)

        headerTitleLabel.translatesAutoresizingMaskIntoConstraints = false
        headerTitleLabel.text = "Anisette V3 Sẵn Sàng"
        headerTitleLabel.font = UIFont.systemFont(ofSize: 14, weight: .heavy)
        headerTitleLabel.textColor = .white
        headerTitleLabel.textAlignment = .left
        headerTitleLabel.numberOfLines = 1
        headerTitleLabel.adjustsFontSizeToFitWidth = true
        headerTitleLabel.minimumScaleFactor = 0.80
        headerTitleLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)
        headerTitleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        headerDoctorBtn.translatesAutoresizingMaskIntoConstraints = false
        headerDoctorBtn.setTitle("Khám", for: .normal)
        headerDoctorBtn.titleLabel?.font = UIFont.systemFont(ofSize: 12, weight: .bold)
        headerDoctorBtn.setTitleColor(.white, for: .normal)
        headerDoctorBtn.backgroundColor = UIColor.white.withAlphaComponent(0.20)
        headerDoctorBtn.layer.cornerRadius = 8.5
        headerDoctorBtn.layer.borderWidth = 1.0
        headerDoctorBtn.layer.borderColor = UIColor.white.withAlphaComponent(0.38).cgColor
        headerDoctorBtn.addTarget(self, action: #selector(handlePrimaryActionTapped(_:)), for: .touchUpInside)

        headerCloseBtn.translatesAutoresizingMaskIntoConstraints = false
        headerCloseBtn.setTitle("Đóng 4s", for: .normal)
        headerCloseBtn.titleLabel?.font = UIFont.monospacedDigitSystemFont(ofSize: 12, weight: .bold)
        headerCloseBtn.setTitleColor(.white, for: .normal)
        headerCloseBtn.backgroundColor = UIColor.white.withAlphaComponent(0.24)
        headerCloseBtn.layer.cornerRadius = 8.5
        headerCloseBtn.layer.borderWidth = 1.0
        headerCloseBtn.layer.borderColor = UIColor.white.withAlphaComponent(0.45).cgColor
        headerCloseBtn.addTarget(self, action: #selector(handleDismissTapped), for: .touchUpInside)

        let headerRow = UIStackView(arrangedSubviews: [doctorIconContainer, headerTitleLabel, headerDoctorBtn, headerCloseBtn])
        headerRow.translatesAutoresizingMaskIntoConstraints = false
        headerRow.axis = .horizontal
        headerRow.alignment = .center
        headerRow.spacing = 7
        headerBox.addSubview(headerRow)

        bodyWrapper.translatesAutoresizingMaskIntoConstraints = false
        bodyWrapper.backgroundColor = .clear

        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.showsVerticalScrollIndicator = true
        bodyWrapper.addSubview(scroll)

        bodyStack.translatesAutoresizingMaskIntoConstraints = false
        bodyStack.axis = .vertical
        bodyStack.spacing = 8
        scroll.addSubview(bodyStack)

        footerWrapper.translatesAutoresizingMaskIntoConstraints = false
        footerWrapper.backgroundColor = .clear

        let footerStack = UIStackView()
        footerStack.translatesAutoresizingMaskIntoConstraints = false
        footerStack.axis = .horizontal
        footerStack.spacing = 8
        footerStack.distribution = .fillEqually

        closeBtn.setTitle("Đóng", for: .normal)
        closeBtn.titleLabel?.font = UIFont.monospacedDigitSystemFont(ofSize: 13.5, weight: .bold)
        closeBtn.setTitleColor(DiagnosticCSSTheme.pureBlack, for: .normal)
        closeBtn.backgroundColor = DiagnosticCSSTheme.light
        closeBtn.layer.cornerRadius = 10
        closeBtn.layer.borderWidth = 1.0
        closeBtn.layer.borderColor = DiagnosticCSSTheme.border.resolvedColor(with: traitCollection).cgColor
        closeBtn.addTarget(self, action: #selector(handleDismissTapped), for: .touchUpInside)

        primaryActionBtn.titleLabel?.font = UIFont.systemFont(ofSize: 13.5, weight: .heavy)
        primaryActionBtn.setTitleColor(DiagnosticCSSTheme.white, for: .normal)
        primaryActionBtn.backgroundColor = DiagnosticCSSTheme.blue
        primaryActionBtn.layer.cornerRadius = 10
        primaryActionBtn.addTarget(self, action: #selector(handlePrimaryActionTapped(_:)), for: .touchUpInside)

        footerStack.addArrangedSubview(closeBtn)
        footerStack.addArrangedSubview(primaryActionBtn)
        footerWrapper.addSubview(footerStack)

        mainVStack.addArrangedSubview(headerBox)
        mainVStack.addArrangedSubview(bodyWrapper)
        mainVStack.addArrangedSubview(footerWrapper)

        let scrollHeightConstraint = scroll.heightAnchor.constraint(equalTo: bodyStack.heightAnchor)
        scrollHeightConstraint.priority = .defaultHigh

        let scrollBottomConstraint = scroll.bottomAnchor.constraint(equalTo: bodyWrapper.bottomAnchor, constant: -8)
        scrollBottomConstraint.priority = UILayoutPriority(999)

        let footerBottomConstraint = footerStack.bottomAnchor.constraint(equalTo: footerWrapper.bottomAnchor, constant: -9)
        footerBottomConstraint.priority = UILayoutPriority(999)

        let footerBtnHeight = closeBtn.heightAnchor.constraint(equalToConstant: 36)
        footerBtnHeight.priority = UILayoutPriority(999)

        let primaryBtnHeight = primaryActionBtn.heightAnchor.constraint(equalToConstant: 36)
        primaryBtnHeight.priority = UILayoutPriority(999)

        let topConstraint = shadowWrapper.topAnchor.constraint(equalTo: view.topAnchor, constant: resolvedTopSafeInset() + 6)
        self.shadowWrapperTopConstraint = topConstraint

        NSLayoutConstraint.activate([
            topConstraint,
            shadowWrapper.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            shadowWrapper.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            shadowWrapper.heightAnchor.constraint(lessThanOrEqualTo: view.safeAreaLayoutGuide.heightAnchor, multiplier: 0.68),

            cardView.topAnchor.constraint(equalTo: shadowWrapper.topAnchor),
            cardView.leadingAnchor.constraint(equalTo: shadowWrapper.leadingAnchor),
            cardView.trailingAnchor.constraint(equalTo: shadowWrapper.trailingAnchor),
            cardView.bottomAnchor.constraint(equalTo: shadowWrapper.bottomAnchor),

            mainVStack.topAnchor.constraint(equalTo: cardView.topAnchor),
            mainVStack.leadingAnchor.constraint(equalTo: cardView.leadingAnchor),
            mainVStack.trailingAnchor.constraint(equalTo: cardView.trailingAnchor),
            mainVStack.bottomAnchor.constraint(equalTo: cardView.bottomAnchor),

            doctorIconContainer.widthAnchor.constraint(equalToConstant: 24),
            doctorIconContainer.heightAnchor.constraint(equalToConstant: 24),
            doctorIconView.centerXAnchor.constraint(equalTo: doctorIconContainer.centerXAnchor),
            doctorIconView.centerYAnchor.constraint(equalTo: doctorIconContainer.centerYAnchor),

            headerDoctorBtn.widthAnchor.constraint(equalToConstant: 50),
            headerDoctorBtn.heightAnchor.constraint(equalToConstant: 26),

            headerCloseBtn.widthAnchor.constraint(equalToConstant: 66),
            headerCloseBtn.heightAnchor.constraint(equalToConstant: 26),

            headerRow.topAnchor.constraint(equalTo: headerBox.topAnchor, constant: 8),
            headerRow.leadingAnchor.constraint(equalTo: headerBox.leadingAnchor, constant: 10),
            headerRow.trailingAnchor.constraint(equalTo: headerBox.trailingAnchor, constant: -10),
            headerRow.bottomAnchor.constraint(equalTo: headerBox.bottomAnchor, constant: -8),

            scroll.topAnchor.constraint(equalTo: bodyWrapper.topAnchor, constant: 8),
            scroll.leadingAnchor.constraint(equalTo: bodyWrapper.leadingAnchor, constant: 10),
            scroll.trailingAnchor.constraint(equalTo: bodyWrapper.trailingAnchor, constant: -10),
            scrollBottomConstraint,

            bodyStack.topAnchor.constraint(equalTo: scroll.topAnchor),
            bodyStack.leadingAnchor.constraint(equalTo: scroll.leadingAnchor),
            bodyStack.trailingAnchor.constraint(equalTo: scroll.trailingAnchor),
            bodyStack.bottomAnchor.constraint(equalTo: scroll.bottomAnchor),
            bodyStack.widthAnchor.constraint(equalTo: scroll.widthAnchor),
            scrollHeightConstraint,

            footerStack.topAnchor.constraint(equalTo: footerWrapper.topAnchor, constant: 0),
            footerStack.leadingAnchor.constraint(equalTo: footerWrapper.leadingAnchor, constant: 10),
            footerStack.trailingAnchor.constraint(equalTo: footerWrapper.trailingAnchor, constant: -10),
            footerBottomConstraint,
            footerBtnHeight,
            primaryBtnHeight
        ])

        shadowWrapper.transform = CGAffineTransform(translationX: 0, y: -130).scaledBy(x: 0.96, y: 0.96)
        shadowWrapper.alpha = 0
        UIView.animate(
            withDuration: 0.34,
            delay: 0,
            usingSpringWithDamping: 0.82,
            initialSpringVelocity: 0.6,
            options: [.curveEaseOut, .allowUserInteraction]
        ) {
            self.shadowWrapper.transform = .identity
            self.shadowWrapper.alpha = 1
        }
    }

    private func setupPersistentBodyViews()
    {
        scanContainerBox.translatesAutoresizingMaskIntoConstraints = false
        scanContainerBox.backgroundColor = DiagnosticCSSTheme.light
        scanContainerBox.layer.cornerRadius = 12
        scanContainerBox.layer.borderWidth = 1.0
        scanContainerBox.layer.borderColor = DiagnosticCSSTheme.blue.withAlphaComponent(0.30).resolvedColor(with: traitCollection).cgColor

        scanInnerStack.translatesAutoresizingMaskIntoConstraints = false
        scanInnerStack.axis = .vertical
        scanInnerStack.spacing = 8
        scanContainerBox.addSubview(scanInnerStack)

        liveSpinner.color = DiagnosticCSSTheme.blue
        liveSpinner.hidesWhenStopped = true
        liveSpinner.setContentHuggingPriority(.required, for: .horizontal)
        liveSpinner.setContentCompressionResistancePriority(.required, for: .horizontal)

        liveStatusLabel.numberOfLines = 1
        liveStatusLabel.lineBreakMode = .byTruncatingTail
        liveStatusLabel.font = UIFont.monospacedDigitSystemFont(ofSize: 12.5, weight: .bold)
        liveStatusLabel.textColor = DiagnosticCSSTheme.blue
        liveStatusLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)
        liveStatusLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        liveProgressRow.translatesAutoresizingMaskIntoConstraints = false
        liveProgressRow.axis = .horizontal
        liveProgressRow.alignment = .center
        liveProgressRow.spacing = 8
        liveProgressRow.addArrangedSubview(liveSpinner)
        liveProgressRow.addArrangedSubview(liveStatusLabel)
        let liveRowHeight = liveProgressRow.heightAnchor.constraint(equalToConstant: 20)
        liveRowHeight.priority = UILayoutPriority(999)
        liveRowHeight.isActive = true

        foundHeaderLabel.numberOfLines = 0
        foundHeaderLabel.font = UIFont.systemFont(ofSize: 12.5, weight: .heavy)
        foundHeaderLabel.textColor = DiagnosticCSSTheme.green

        serverButtonsStack.axis = .vertical
        serverButtonsStack.spacing = 7

        scanInnerStack.addArrangedSubview(liveProgressRow)
        scanInnerStack.addArrangedSubview(foundHeaderLabel)
        scanInnerStack.addArrangedSubview(serverButtonsStack)

        let scanBottom = scanInnerStack.bottomAnchor.constraint(equalTo: scanContainerBox.bottomAnchor, constant: -10)
        scanBottom.priority = UILayoutPriority(999)

        NSLayoutConstraint.activate([
            scanInnerStack.topAnchor.constraint(equalTo: scanContainerBox.topAnchor, constant: 10),
            scanInnerStack.leadingAnchor.constraint(equalTo: scanContainerBox.leadingAnchor, constant: 10),
            scanInnerStack.trailingAnchor.constraint(equalTo: scanContainerBox.trailingAnchor, constant: -10),
            scanBottom
        ])

        specialMessageBox.translatesAutoresizingMaskIntoConstraints = false
        specialMessageBox.layer.cornerRadius = 11
        specialMessageBox.layer.borderWidth = 1.0

        specialMessageLabel.translatesAutoresizingMaskIntoConstraints = false
        specialMessageLabel.numberOfLines = 0
        specialMessageLabel.font = UIFont.monospacedDigitSystemFont(ofSize: 12.8, weight: .bold)
        specialMessageBox.addSubview(specialMessageLabel)

        let msgBottom = specialMessageLabel.bottomAnchor.constraint(equalTo: specialMessageBox.bottomAnchor, constant: -8)
        msgBottom.priority = UILayoutPriority(999)

        NSLayoutConstraint.activate([
            specialMessageLabel.topAnchor.constraint(equalTo: specialMessageBox.topAnchor, constant: 8),
            specialMessageLabel.leadingAnchor.constraint(equalTo: specialMessageBox.leadingAnchor, constant: 10),
            specialMessageLabel.trailingAnchor.constraint(equalTo: specialMessageBox.trailingAnchor, constant: -10),
            msgBottom
        ])

        bodyStack.addArrangedSubview(scanContainerBox)
        bodyStack.addArrangedSubview(specialMessageBox)

        specialMessageBox.widthAnchor.constraint(lessThanOrEqualTo: bodyStack.widthAnchor).isActive = true
    }

    private func setView(_ target: UIView, hidden: Bool) -> Bool
    {
        if target.isHidden != hidden {
            target.isHidden = hidden
            return true
        }
        return false
    }

    private func syncHealthyServerButtonsIfNeeded(_ sortedHealthy: [VerifiedAnisetteServerInfo]) -> Bool
    {
        self.healthyServersList = sortedHealthy
        let newSignatures = sortedHealthy.map { "\($0.address)|\($0.pingMs)" }
        guard newSignatures != renderedServerSignatures else {
            return false
        }

        renderedServerSignatures = newSignatures
        serverButtons.removeAll()
        serverButtonsStack.arrangedSubviews.forEach {
            serverButtonsStack.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        for (idx, srv) in sortedHealthy.enumerated() {
            let fastTag = (idx == 0) ? " • Nhanh nhất" : ""
            let btn = makeHealthyServerActionButton(
                index: idx,
                server: srv,
                prefixTitle: "⚡ Chọn",
                badgeSuffix: fastTag,
                cornerRadius: 11
            )
            btn.addTarget(self, action: #selector(handleQuickSwitchServer(_:)), for: .touchUpInside)
            serverButtons.append(btn)
            serverButtonsStack.addArrangedSubview(btn)
        }
        return true
    }

    private func renderCurrentSummaryState(animatedLayout: Bool, resetAutoDismissTimer: Bool)
    {
        var structuralChanged = false

        let isHealthyCompact: Bool
        if case .currentServerHealthy = summary {
            isHealthyCompact = true
        } else {
            isHealthyCompact = false
        }

        if isHealthyCompact {
            cardView.backgroundColor = .clear
            cardView.layer.borderWidth = 0
            bodyStack.alignment = .center
            specialMessageLabel.textAlignment = .center
            (self.view as? TopBannerPassthroughView)?.interactiveCardView = specialMessageBox
        } else {
            cardView.backgroundColor = DiagnosticCSSTheme.cardBackground
            cardView.layer.borderWidth = 1.15
            cardView.layer.borderColor = DiagnosticCSSTheme.popupBorder.resolvedColor(with: traitCollection).cgColor
            bodyStack.alignment = .fill
            specialMessageLabel.textAlignment = .left
            (self.view as? TopBannerPassthroughView)?.interactiveCardView = cardView
        }
        updateTopConstraintForSafeArea()
        structuralChanged = setView(headerBox, hidden: isHealthyCompact) || structuralChanged

        switch summary
        {
        case .currentServerHealthy(let serverLabel, let pingMs, _):
            liveSpinner.stopAnimating()
            _ = syncHealthyServerButtonsIfNeeded([])

            specialMessageBox.backgroundColor = UIColor { trait in
                trait.userInterfaceStyle == .dark
                    ? UIColor(red: 30/255, green: 49/255, blue: 53/255, alpha: 1.0)
                    : UIColor(red: 233/255, green: 246/255, blue: 236/255, alpha: 1.0)
            }
            specialMessageBox.layer.borderColor = DiagnosticCSSTheme.green.withAlphaComponent(0.36).resolvedColor(with: traitCollection).cgColor
            specialMessageLabel.textColor = DiagnosticCSSTheme.pureBlack
            specialMessageLabel.numberOfLines = 2
            specialMessageLabel.lineBreakMode = .byWordWrapping
            specialMessageLabel.adjustsFontSizeToFitWidth = true
            specialMessageLabel.minimumScaleFactor = 0.85

            if let info = healthyBannerInfo {
                if info.didAutoSwitch {
                    updateHeaderSymbol("bolt.shield.fill")
                    headerTitleLabel.text = "Đã Tự Đổi Máy Chủ V3"
                    specialMessageLabel.text = "Đã tự động đổi máy chủ tốt: \(info.serverName) - Ping \(info.pingMs)ms"
                } else {
                    updateHeaderSymbol("checkmark.shield.fill")
                    headerTitleLabel.text = "Anisette V3 Sẵn Sàng"
                    specialMessageLabel.text = "Máy chủ hiện tại tốt: \(info.serverName) - Ping \(info.pingMs)ms"
                }
            } else {
                updateHeaderSymbol("checkmark.shield.fill")
                headerTitleLabel.text = "Anisette V3 Sẵn Sàng"
                specialMessageLabel.text = "Máy chủ hiện tại tốt: \(serverLabel) - Ping \(pingMs)ms"
            }

            structuralChanged = setView(headerDoctorBtn, hidden: false) || structuralChanged
            structuralChanged = setView(headerCloseBtn, hidden: false) || structuralChanged
            structuralChanged = setView(bodyWrapper, hidden: false) || structuralChanged
            structuralChanged = setView(scanContainerBox, hidden: true) || structuralChanged
            structuralChanged = setView(specialMessageBox, hidden: false) || structuralChanged
            structuralChanged = setView(footerWrapper, hidden: true) || structuralChanged

            if resetAutoDismissTimer {
                startFourSecondAutoDismissTimer()
            } else if autoDismissTask != nil {
                headerCloseBtn.setTitle("Đóng \(remainingAutoDismissSeconds)s", for: .normal)
                closeBtn.setTitle("Đóng (\(remainingAutoDismissSeconds)s)", for: .normal)
            }

        case .skippedNotSignedIn, .skippedNoNetwork:
            stopAutoDismissTimer()
            updateHeaderSymbol("stethoscope")
            headerTitleLabel.text = "Kiểm Tra Anisette"
            headerCloseBtn.setTitle("Đóng", for: .normal)

            structuralChanged = setView(headerDoctorBtn, hidden: false) || structuralChanged
            structuralChanged = setView(headerCloseBtn, hidden: false) || structuralChanged
            structuralChanged = setView(bodyWrapper, hidden: true) || structuralChanged
            structuralChanged = setView(scanContainerBox, hidden: true) || structuralChanged
            structuralChanged = setView(specialMessageBox, hidden: true) || structuralChanged
            structuralChanged = setView(footerWrapper, hidden: true) || structuralChanged
            _ = syncHealthyServerButtonsIfNeeded([])

        case .scanningAlternativesLive(let failedName, _, let progressText, let foundHealthy, _, _):
            stopAutoDismissTimer()
            let shortName = DiagnosticSerialHelper.conciseServerName(failedName)
            updateHeaderSymbol("antenna.radiowaves.left.and.right")
            headerTitleLabel.text = "Máy Chủ \(shortName) Lỗi • Đang Dò"
            closeBtn.setTitle("Đóng", for: .normal)

            structuralChanged = setView(headerDoctorBtn, hidden: true) || structuralChanged
            structuralChanged = setView(headerCloseBtn, hidden: true) || structuralChanged
            structuralChanged = setView(bodyWrapper, hidden: false) || structuralChanged
            structuralChanged = setView(scanContainerBox, hidden: false) || structuralChanged
            structuralChanged = setView(specialMessageBox, hidden: true) || structuralChanged
            structuralChanged = setView(footerWrapper, hidden: false) || structuralChanged

            scanContainerBox.layer.borderColor = DiagnosticCSSTheme.blue.withAlphaComponent(0.30).resolvedColor(with: traitCollection).cgColor

            structuralChanged = setView(liveProgressRow, hidden: false) || structuralChanged
            if !liveSpinner.isAnimating {
                liveSpinner.startAnimating()
            }
            liveStatusLabel.text = progressText

            let sortedHealthy = foundHealthy.sorted {
                if $0.pingMs != $1.pingMs { return $0.pingMs < $1.pingMs }
                return $0.totalMs < $1.totalMs
            }

            if sortedHealthy.isEmpty {
                structuralChanged = setView(foundHeaderLabel, hidden: true) || structuralChanged
                structuralChanged = setView(serverButtonsStack, hidden: true) || structuralChanged
                _ = syncHealthyServerButtonsIfNeeded([])

                primaryActionBtn.setTitle("Đang dò...", for: .normal)
                primaryActionBtn.isEnabled = false
                primaryActionBtn.alpha = 0.65
                primaryActionBtn.backgroundColor = DiagnosticCSSTheme.blue
            } else {
                foundHeaderLabel.textColor = DiagnosticCSSTheme.green
                foundHeaderLabel.text = "✅ Chọn nhanh máy chủ V3 tốt:"
                structuralChanged = setView(foundHeaderLabel, hidden: false) || structuralChanged
                structuralChanged = setView(serverButtonsStack, hidden: false) || structuralChanged
                if syncHealthyServerButtonsIfNeeded(sortedHealthy) {
                    structuralChanged = true
                }

                primaryActionBtn.setTitle("Đổi Máy Chủ", for: .normal)
                primaryActionBtn.isEnabled = true
                primaryActionBtn.alpha = 1.0
                primaryActionBtn.backgroundColor = DiagnosticCSSTheme.blue
            }

        case .currentFailedFoundAlternatives(let failedName, _, let healthyList, _):
            stopAutoDismissTimer()
            let shortName = DiagnosticSerialHelper.conciseServerName(failedName)
            updateHeaderSymbol("bolt.horizontal.circle.fill")
            headerTitleLabel.text = "Đổi Máy Chủ V3 Thay Thế"
            closeBtn.setTitle("Để sau", for: .normal)

            structuralChanged = setView(headerDoctorBtn, hidden: true) || structuralChanged
            structuralChanged = setView(headerCloseBtn, hidden: true) || structuralChanged
            structuralChanged = setView(bodyWrapper, hidden: false) || structuralChanged
            structuralChanged = setView(scanContainerBox, hidden: false) || structuralChanged
            structuralChanged = setView(specialMessageBox, hidden: true) || structuralChanged
            structuralChanged = setView(footerWrapper, hidden: false) || structuralChanged

            scanContainerBox.layer.borderColor = DiagnosticCSSTheme.innerBorder.resolvedColor(with: traitCollection).cgColor

            liveSpinner.stopAnimating()
            structuralChanged = setView(liveProgressRow, hidden: true) || structuralChanged

            let sortedHealthy = healthyList.sorted {
                if $0.pingMs != $1.pingMs { return $0.pingMs < $1.pingMs }
                return $0.totalMs < $1.totalMs
            }

            foundHeaderLabel.textColor = DiagnosticCSSTheme.pureBlack
            foundHeaderLabel.text = "⚠️ \(shortName) lỗi — Chọn máy chủ V3 tốt:"
            structuralChanged = setView(foundHeaderLabel, hidden: false) || structuralChanged
            structuralChanged = setView(serverButtonsStack, hidden: sortedHealthy.isEmpty) || structuralChanged
            if syncHealthyServerButtonsIfNeeded(sortedHealthy) {
                structuralChanged = true
            }

            primaryActionBtn.setTitle(!sortedHealthy.isEmpty ? "Đổi Máy Chủ" : "Khám Bệnh", for: .normal)
            primaryActionBtn.isEnabled = true
            primaryActionBtn.alpha = 1.0
            primaryActionBtn.backgroundColor = DiagnosticCSSTheme.blue

        case .allServersFailed(_, let totalCount, let lastErrorDetail):
            stopAutoDismissTimer()
            updateHeaderSymbol("exclamationmark.triangle.fill")
            headerTitleLabel.text = "Máy Chủ Anisette Gián Đoạn"
            closeBtn.setTitle("Đóng", for: .normal)

            liveSpinner.stopAnimating()
            _ = syncHealthyServerButtonsIfNeeded([])

            specialMessageBox.backgroundColor = DiagnosticCSSTheme.red.withAlphaComponent(0.10)
            specialMessageBox.layer.borderColor = DiagnosticCSSTheme.red.withAlphaComponent(0.38).resolvedColor(with: traitCollection).cgColor
            specialMessageLabel.textColor = DiagnosticCSSTheme.red
            specialMessageLabel.numberOfLines = 0
            specialMessageLabel.adjustsFontSizeToFitWidth = false
            specialMessageLabel.text = "⚠️ Cả \(totalCount) máy chủ V3 không phản hồi (\(lastErrorDetail))."

            structuralChanged = setView(headerDoctorBtn, hidden: true) || structuralChanged
            structuralChanged = setView(headerCloseBtn, hidden: true) || structuralChanged
            structuralChanged = setView(bodyWrapper, hidden: false) || structuralChanged
            structuralChanged = setView(scanContainerBox, hidden: true) || structuralChanged
            structuralChanged = setView(specialMessageBox, hidden: false) || structuralChanged
            structuralChanged = setView(footerWrapper, hidden: false) || structuralChanged

            primaryActionBtn.setTitle("Khám Bệnh", for: .normal)
            primaryActionBtn.isEnabled = true
            primaryActionBtn.alpha = 1.0
            primaryActionBtn.backgroundColor = DiagnosticCSSTheme.blue

        case .appleAccountIssue(let srv, let detail):
            stopAutoDismissTimer()
            let shortName = DiagnosticSerialHelper.conciseServerName(srv)
            updateHeaderSymbol("person.crop.circle.badge.exclamationmark")
            headerTitleLabel.text = "Cần Đăng Nhập Lại Apple ID"
            closeBtn.setTitle("Đóng", for: .normal)

            liveSpinner.stopAnimating()
            _ = syncHealthyServerButtonsIfNeeded([])

            specialMessageBox.backgroundColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.12)
            specialMessageBox.layer.borderColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.40).resolvedColor(with: traitCollection).cgColor
            specialMessageLabel.textColor = DiagnosticCSSTheme.pureBlack
            specialMessageLabel.numberOfLines = 0
            specialMessageLabel.adjustsFontSizeToFitWidth = false
            specialMessageLabel.text = "🔑 Máy chủ \(shortName) tốt, nhưng Apple ID lỗi: \(detail)"

            structuralChanged = setView(headerDoctorBtn, hidden: true) || structuralChanged
            structuralChanged = setView(headerCloseBtn, hidden: true) || structuralChanged
            structuralChanged = setView(bodyWrapper, hidden: false) || structuralChanged
            structuralChanged = setView(scanContainerBox, hidden: true) || structuralChanged
            structuralChanged = setView(specialMessageBox, hidden: false) || structuralChanged
            structuralChanged = setView(footerWrapper, hidden: false) || structuralChanged

            primaryActionBtn.setTitle("Khám Bệnh", for: .normal)
            primaryActionBtn.isEnabled = true
            primaryActionBtn.alpha = 1.0
            primaryActionBtn.backgroundColor = DiagnosticCSSTheme.blue
        }

        if animatedLayout && structuralChanged {
            UIView.animate(withDuration: 0.18, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction, .curveEaseOut]) {
                self.view.layoutIfNeeded()
            }
        }
    }

    private func applyServerSwitchAndDismiss(chosen: VerifiedAnisetteServerInfo, tappedButton: UIButton?)
    {
        guard !didSelectServerAndClosing else { return }
        didSelectServerAndClosing = true
        stopAutoDismissTimer()

        #if !os(tvOS)
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
        #endif

        onSelectServer(chosen)

        if let sender = tappedButton {
            let selectedText = "✅ Đã đổi: \(chosen.name) (\(chosen.pingMs)ms)"
            if #available(iOS 15.0, *), var cfg = sender.configuration {
                var attr = AttributedString(selectedText)
                attr.font = UIFont.systemFont(ofSize: 13.5, weight: .heavy)
                attr.foregroundColor = .white
                cfg.attributedTitle = attr
                cfg.baseBackgroundColor = DiagnosticCSSTheme.green
                sender.configuration = cfg
            } else {
                sender.setTitle(selectedText, for: .normal)
                sender.backgroundColor = DiagnosticCSSTheme.green
            }
            for btn in serverButtons where btn !== sender {
                btn.alpha = 0.55
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self] in
            self?.dismissBanner(animated: true)
        }
    }

    @objc private func handleQuickSwitchServer(_ sender: UIButton)
    {
        let idx = sender.tag
        guard idx >= 0 && idx < healthyServersList.count else { return }
        let chosen = healthyServersList[idx]
        applyServerSwitchAndDismiss(chosen: chosen, tappedButton: sender)
    }

    @objc private func handleDismissTapped()
    {
        stopAutoDismissTimer()
        onDismissCancelScan()
        self.dismissBanner(animated: true)
    }

    @objc private func handlePrimaryActionTapped(_ sender: UIButton)
    {
        stopAutoDismissTimer()

        if let lowestPingServer = healthyServersList.min(by: { $0.pingMs < $1.pingMs }) {
            let matchedIdx = healthyServersList.firstIndex(of: lowestPingServer) ?? 0
            let targetBtn = (matchedIdx < serverButtons.count) ? serverButtons[matchedIdx] : nil

            sender.setTitle("✓ Đã Đổi", for: .normal)
            sender.backgroundColor = DiagnosticCSSTheme.green
            sender.isEnabled = false

            applyServerSwitchAndDismiss(chosen: lowestPingServer, tappedButton: targetBtn)
        } else {
            let action = self.onOpenFullDoctor
            self.dismissBanner(animated: true) {
                action()
            }
        }
    }
}


@MainActor
final class SystemDiagnosticViewController: UIViewController
{
    private struct StepSpec
    {
        let title: String
        let symbol: String
        let accentColor: UIColor
    }

    private struct StepCardViews
    {
        let container: UIView
        let badgeBox: UIView
        let symbolImageView: UIImageView
        let spinner: UIActivityIndicatorView
        let titleLabel: UILabel
        let pillView: UIView
        let pillLabel: UILabel
        let statusBox: UIView
        let statusIconView: UIImageView
        let statusLabel: UILabel
        let accentColor: UIColor
    }

    private let backgroundView = DiagnosticGradientBackgroundView(frame: .zero)
    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()

    private let heroCard = DiagnosticHeroGradientView()
    private let closeButton = UIButton(type: .system)
    private let networkPillView = UIView()
    private let networkBadgeLabel = UILabel()

    private let startButton = UIButton(type: .system)
    private let startButtonGradientLayer = CAGradientLayer()

    private var stepCards: [StepCardViews] = []

    private let quickServersWrapper = UIView()
    private let quickServersContainer = UIView()
    private let quickServersSummaryLabel = UILabel()
    private let quickServersStack = UIStackView()
    private var displayedHealthyServers: [VerifiedAnisetteServerInfo] = []

    private let remediationSectionWrapper = UIView()
    private let remediationContainer = UIView()
    private let remediationTextLabel = UILabel()

    private var isRunningDiagnostic = false
    private var wasNavigationBarHiddenOnEnter: Bool?

    private let stepSpecs: [StepSpec] = [
        StepSpec(title: "1. Kết nối LocalDevVPN", symbol: "network.badge.shield.half.filled", accentColor: DiagnosticCSSTheme.blue),
        StepSpec(title: "2. Đường truyền ngầm & File Pairing", symbol: "cable.connector.horizontal", accentColor: DiagnosticCSSTheme.purple),
        StepSpec(title: "3. Máy chủ Anisette (Tự dò & Xin thử ID)", symbol: "server.rack", accentColor: DiagnosticCSSTheme.teal),
        StepSpec(title: "4. Chứng chỉ gốc (Certificate)", symbol: "checkmark.seal.fill", accentColor: DiagnosticCSSTheme.purple),
        StepSpec(title: "5. Đồng bộ Chứng chỉ các App đang cài", symbol: "square.stack.3d.up.badge.a.fill", accentColor: DiagnosticCSSTheme.indigo),
        StepSpec(title: "6. Chuẩn Gộp ID Mở rộng (Tối ưu Làm mới)", symbol: "puzzlepiece.extension.fill", accentColor: DiagnosticCSSTheme.orange)
    ]

    #if !os(tvOS)
    override var preferredStatusBarStyle: UIStatusBarStyle {
        return traitCollection.userInterfaceStyle == .dark ? .lightContent : .darkContent
    }
    #endif

    override func viewDidLoad()
    {
        super.viewDidLoad()
        self.navigationItem.title = nil

        setupUI()
        resetAllStepsToIdle()
        applyExternalReportIfAvailable()

        (self.tabBarController as? TabBarController)?.applyVietnameseTabBarItems()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?)
    {
        super.traitCollectionDidChange(previousTraitCollection)
        guard previousTraitCollection?.hasDifferentColorAppearance(comparedTo: traitCollection) == true else { return }

        #if !os(tvOS)
        setNeedsStatusBarAppearanceUpdate()
        #endif

        let borderCG = DiagnosticCSSTheme.border.resolvedColor(with: traitCollection).cgColor
        let shadowCG = DiagnosticCSSTheme.cardShadow.resolvedColor(with: traitCollection).cgColor

        for card in stepCards {
            card.container.layer.borderColor = borderCG
            card.container.layer.shadowColor = shadowCG
            card.badgeBox.layer.borderColor = card.accentColor.withAlphaComponent(0.28).resolvedColor(with: traitCollection).cgColor
        }

        quickServersContainer.layer.borderColor = DiagnosticCSSTheme.blue.withAlphaComponent(0.38).resolvedColor(with: traitCollection).cgColor
        quickServersContainer.layer.shadowColor = shadowCG

        remediationContainer.layer.borderColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.55).resolvedColor(with: traitCollection).cgColor
        remediationContainer.layer.shadowColor = shadowCG

        if !isRunningDiagnostic {
            if SystemDiagnosticEngine.shared.latestReport != nil {
                applyExternalReportIfAvailable()
            } else {
                for i in 0..<stepCards.count {
                    updateStep(i, state: .idle)
                }
            }
        }
    }

    override func viewWillAppear(_ animated: Bool)
    {
        super.viewWillAppear(animated)
        if wasNavigationBarHiddenOnEnter == nil {
            wasNavigationBarHiddenOnEnter = self.navigationController?.isNavigationBarHidden
        }
        self.navigationController?.setNavigationBarHidden(true, animated: animated)
        updateCloseButtonVisibility()
        updateNetworkBadge()
        applyExternalReportIfAvailable()
        (self.tabBarController as? TabBarController)?.applyVietnameseTabBarItems()
    }

    override func viewWillDisappear(_ animated: Bool)
    {
        super.viewWillDisappear(animated)
        if let nav = self.navigationController, nav.viewControllers.count > 1, wasNavigationBarHiddenOnEnter == false {
            nav.setNavigationBarHidden(false, animated: animated)
        }
    }

    override func viewDidLayoutSubviews()
    {
        super.viewDidLayoutSubviews()
        startButtonGradientLayer.frame = startButton.bounds
    }

    func applyExternalReportIfAvailable()
    {
        guard !isRunningDiagnostic, !stepCards.isEmpty else { return }

        if let report = SystemDiagnosticEngine.shared.latestReport {
            for i in 0..<min(stepCards.count, report.stepStates.count) {
                updateStep(i, state: report.stepStates[i])
            }
            if let count = report.step5InstalledAppCount {
                stepCards[4].titleLabel.text = "5. App đang cài (\(count) ứng dụng)"
            }
            renderQuickServersBox(from: report.anisetteSummary)
            showRemediation(report.remediationTips)
        } else if let startupSummary = SystemDiagnosticEngine.shared.latestStartupAnisetteSummary {
            renderQuickServersBox(from: startupSummary)
        }
    }

    private func updateCloseButtonVisibility()
    {
        let isModal = (self.presentingViewController != nil) || (self.navigationController?.presentingViewController != nil)
        let isPushed = (self.navigationController?.viewControllers.count ?? 0) > 1
        closeButton.isHidden = !(isModal || isPushed)
    }

    @objc private func handleCloseButtonTapped()
    {
        if let nav = self.navigationController, nav.viewControllers.count > 1 {
            nav.popViewController(animated: true)
        } else {
            self.dismiss(animated: true)
        }
    }

    private func loadSideStoreAppIcon() -> UIImage?
    {
        if let icons = Bundle.main.infoDictionary?["CFBundleIcons"] as? [String: Any],
           let primary = icons["CFBundlePrimaryIcon"] as? [String: Any],
           let files = primary["CFBundleIconFiles"] as? [String],
           let lastIcon = files.last,
           let image = UIImage(named: lastIcon) {
            return image
        }
        if let image = UIImage(named: "AppIcon60x60") ?? UIImage(named: "AppIcon") {
            return image
        }
        return nil
    }

    private func setupUI()
    {
        backgroundView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(backgroundView)

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.alwaysBounceVertical = true
        scrollView.showsVerticalScrollIndicator = false
        scrollView.backgroundColor = .clear
        scrollView.contentInset = UIEdgeInsets(top: 4, left: 0, bottom: 36, right: 0)
        view.addSubview(scrollView)

        contentStack.axis = .vertical
        contentStack.spacing = 14
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentStack)

        NSLayoutConstraint.activate([
            backgroundView.topAnchor.constraint(equalTo: view.topAnchor),
            backgroundView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            backgroundView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            backgroundView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            contentStack.topAnchor.constraint(equalTo: scrollView.topAnchor, constant: 4),
            contentStack.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor, constant: 16),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor, constant: -16),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor, constant: -24),
            contentStack.widthAnchor.constraint(equalTo: scrollView.widthAnchor, constant: -32)
        ])

        setupHeroBanner()
        setupStartActionCard()

        let checklistHeader = makeSectionHeader(
            title: "KẾT QUẢ CHẨN ĐOÁN 6 HẠNG MỤC",
            icon: "stethoscope",
            accentColor: DiagnosticCSSTheme.blue
        )
        contentStack.addArrangedSubview(checklistHeader)

        let cardsStack = UIStackView()
        cardsStack.axis = .vertical
        cardsStack.spacing = 10
        cardsStack.translatesAutoresizingMaskIntoConstraints = false

        for spec in stepSpecs
        {
            let card = makeStepCard(spec: spec)
            stepCards.append(card)
            cardsStack.addArrangedSubview(card.container)
        }
        contentStack.addArrangedSubview(cardsStack)

        setupQuickServersSection()
        setupRemediationSection()
    }

    private func setupHeroBanner()
    {
        heroCard.translatesAutoresizingMaskIntoConstraints = false
        heroCard.layer.cornerRadius = DiagnosticCSSTheme.cornerRadius
        heroCard.layer.masksToBounds = false
        heroCard.layer.borderWidth = 1.2
        heroCard.layer.borderColor = UIColor.white.withAlphaComponent(0.32).cgColor
        heroCard.layer.shadowColor = DiagnosticCSSTheme.blue.cgColor
        heroCard.layer.shadowOffset = CGSize(width: 0, height: 7)
        heroCard.layer.shadowRadius = 16
        heroCard.layer.shadowOpacity = 0.28

        let iconBadge = UIView()
        iconBadge.translatesAutoresizingMaskIntoConstraints = false
        iconBadge.backgroundColor = UIColor.white.withAlphaComponent(0.20)
        iconBadge.layer.cornerRadius = 11
        iconBadge.layer.borderWidth = 1.0
        iconBadge.layer.borderColor = UIColor.white.withAlphaComponent(0.45).cgColor

        let iconImageView = UIImageView()
        iconImageView.translatesAutoresizingMaskIntoConstraints = false
        iconImageView.contentMode = .scaleAspectFit
        if let appIcon = loadSideStoreAppIcon() {
            iconImageView.image = appIcon
            iconImageView.layer.cornerRadius = 8
            iconImageView.clipsToBounds = true
        } else {
            let symConfig = UIImage.SymbolConfiguration(pointSize: 18, weight: .bold)
            iconImageView.image = UIImage(systemName: "stethoscope", withConfiguration: symConfig)
            iconImageView.tintColor = .white
        }
        iconBadge.addSubview(iconImageView)

        let titleLabel = UILabel()
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = "Bác Sĩ Hệ Thống"
        titleLabel.font = UIFont.systemFont(ofSize: 22, weight: .heavy)
        titleLabel.textColor = DiagnosticCSSTheme.white
        titleLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        titleLabel.layer.shadowColor = UIColor.black.cgColor
        titleLabel.layer.shadowOffset = CGSize(width: 0, height: 2)
        titleLabel.layer.shadowRadius = 4
        titleLabel.layer.shadowOpacity = 0.28

        let verifiedIcon = UIImageView()
        verifiedIcon.translatesAutoresizingMaskIntoConstraints = false
        let verifiedConfig = UIImage.SymbolConfiguration(pointSize: 15, weight: .bold)
        verifiedIcon.image = UIImage(systemName: "cross.case.fill", withConfiguration: verifiedConfig)
        verifiedIcon.tintColor = UIColor(red: 140/255, green: 255/255, blue: 195/255, alpha: 1.0)

        let titleStack = UIStackView(arrangedSubviews: [iconBadge, titleLabel, verifiedIcon])
        titleStack.translatesAutoresizingMaskIntoConstraints = false
        titleStack.axis = .horizontal
        titleStack.alignment = .center
        titleStack.spacing = 8

        let subLabel = UILabel()
        subLabel.translatesAutoresizingMaskIntoConstraints = false
        subLabel.text = "✨ Tự dò Máy chủ Anisette ngầm khi mở App • Kiểm tra toàn diện VPN, Pairing, Chứng chỉ & Chuẩn ID"
        subLabel.font = UIFont.systemFont(ofSize: 12.5, weight: .semibold)
        subLabel.textColor = DiagnosticCSSTheme.white.withAlphaComponent(0.96)
        subLabel.textAlignment = .center
        subLabel.numberOfLines = 2

        networkPillView.translatesAutoresizingMaskIntoConstraints = false
        networkPillView.backgroundColor = UIColor.white.withAlphaComponent(0.18)
        networkPillView.layer.cornerRadius = 12
        networkPillView.layer.borderWidth = 1.0
        networkPillView.layer.borderColor = UIColor.white.withAlphaComponent(0.38).cgColor

        networkBadgeLabel.translatesAutoresizingMaskIntoConstraints = false
        networkBadgeLabel.font = UIFont.systemFont(ofSize: 11.5, weight: .bold)
        networkBadgeLabel.textColor = DiagnosticCSSTheme.white
        networkBadgeLabel.textAlignment = .center
        networkBadgeLabel.numberOfLines = 1
        networkBadgeLabel.adjustsFontSizeToFitWidth = true
        networkBadgeLabel.minimumScaleFactor = 0.8
        networkPillView.addSubview(networkBadgeLabel)

        let heroStack = UIStackView(arrangedSubviews: [titleStack, subLabel, networkPillView])
        heroStack.translatesAutoresizingMaskIntoConstraints = false
        heroStack.axis = .vertical
        heroStack.alignment = .center
        heroStack.spacing = 7
        heroCard.addSubview(heroStack)

        closeButton.translatesAutoresizingMaskIntoConstraints = false
        let closeSymCfg = UIImage.SymbolConfiguration(pointSize: 13, weight: .heavy)
        closeButton.setImage(UIImage(systemName: "xmark", withConfiguration: closeSymCfg), for: .normal)
        closeButton.tintColor = DiagnosticCSSTheme.white
        closeButton.backgroundColor = UIColor.white.withAlphaComponent(0.20)
        closeButton.layer.cornerRadius = 15
        closeButton.layer.borderWidth = 1.0
        closeButton.layer.borderColor = UIColor.white.withAlphaComponent(0.42).cgColor
        closeButton.addTarget(self, action: #selector(handleCloseButtonTapped), for: .touchUpInside)
        heroCard.addSubview(closeButton)

        NSLayoutConstraint.activate([
            iconBadge.widthAnchor.constraint(equalToConstant: 32),
            iconBadge.heightAnchor.constraint(equalToConstant: 32),

            iconImageView.centerXAnchor.constraint(equalTo: iconBadge.centerXAnchor),
            iconImageView.centerYAnchor.constraint(equalTo: iconBadge.centerYAnchor),
            iconImageView.widthAnchor.constraint(equalToConstant: 24),
            iconImageView.heightAnchor.constraint(equalToConstant: 24),

            closeButton.topAnchor.constraint(equalTo: heroCard.topAnchor, constant: 12),
            closeButton.trailingAnchor.constraint(equalTo: heroCard.trailingAnchor, constant: -12),
            closeButton.widthAnchor.constraint(equalToConstant: 30),
            closeButton.heightAnchor.constraint(equalToConstant: 30),

            heroStack.topAnchor.constraint(equalTo: heroCard.topAnchor, constant: 14),
            heroStack.leadingAnchor.constraint(equalTo: heroCard.leadingAnchor, constant: 14),
            heroStack.trailingAnchor.constraint(equalTo: heroCard.trailingAnchor, constant: -14),
            heroStack.bottomAnchor.constraint(equalTo: heroCard.bottomAnchor, constant: -12),

            subLabel.widthAnchor.constraint(equalTo: heroStack.widthAnchor),

            networkPillView.heightAnchor.constraint(equalToConstant: 24),
            networkPillView.widthAnchor.constraint(lessThanOrEqualTo: heroStack.widthAnchor),

            networkBadgeLabel.leadingAnchor.constraint(equalTo: networkPillView.leadingAnchor, constant: 10),
            networkBadgeLabel.trailingAnchor.constraint(equalTo: networkPillView.trailingAnchor, constant: -10),
            networkBadgeLabel.centerYAnchor.constraint(equalTo: networkPillView.centerYAnchor)
        ])

        contentStack.addArrangedSubview(heroCard)
    }

    private func setupStartActionCard()
    {
        startButton.translatesAutoresizingMaskIntoConstraints = false
        startButton.setTitle("🩺 NHẤP VÀO ĐÂY ĐỂ KHÁM BỆNH", for: .normal)
        startButton.titleLabel?.font = UIFont.systemFont(ofSize: 15.5, weight: .heavy)
        startButton.titleLabel?.adjustsFontSizeToFitWidth = true
        startButton.titleLabel?.minimumScaleFactor = 0.82
        startButton.setTitleColor(DiagnosticCSSTheme.white, for: .normal)
        startButton.layer.cornerRadius = 15
        startButton.layer.masksToBounds = false
        startButton.layer.shadowColor = DiagnosticCSSTheme.blue.cgColor
        startButton.layer.shadowOffset = CGSize(width: 0, height: 5)
        startButton.layer.shadowRadius = 12
        startButton.layer.shadowOpacity = 0.32

        startButtonGradientLayer.colors = [DiagnosticCSSTheme.heroStart, DiagnosticCSSTheme.heroEnd]
        startButtonGradientLayer.startPoint = CGPoint(x: 0, y: 0.5)
        startButtonGradientLayer.endPoint = CGPoint(x: 1, y: 0.5)
        startButtonGradientLayer.cornerRadius = 15
        startButtonGradientLayer.borderWidth = 1.1
        startButtonGradientLayer.borderColor = UIColor.white.withAlphaComponent(0.35).cgColor
        startButton.layer.insertSublayer(startButtonGradientLayer, at: 0)

        startButton.heightAnchor.constraint(equalToConstant: 50).isActive = true
        startButton.addTarget(self, action: #selector(handleStartButtonTouchDown), for: .touchDown)
        startButton.addTarget(self, action: #selector(handleStartButtonTouchUp), for: [.touchUpOutside, .touchCancel])
        startButton.addTarget(self, action: #selector(handleStartButtonTapped), for: .touchUpInside)

        contentStack.addArrangedSubview(startButton)
    }

    private func setupQuickServersSection()
    {
        quickServersWrapper.translatesAutoresizingMaskIntoConstraints = false
        quickServersWrapper.backgroundColor = .clear
        quickServersWrapper.isHidden = true

        let header = makeSectionHeader(
            title: "ĐỔI NHANH SANG MÁY CHỦ ANISETTE TỐT",
            icon: "bolt.horizontal.circle.fill",
            accentColor: DiagnosticCSSTheme.blue
        )

        let container = quickServersContainer
        container.translatesAutoresizingMaskIntoConstraints = false
        container.backgroundColor = DiagnosticCSSTheme.cardBackground
        container.layer.cornerRadius = DiagnosticCSSTheme.cornerRadius
        container.layer.borderWidth = 1.2
        container.layer.borderColor = DiagnosticCSSTheme.blue.withAlphaComponent(0.38).resolvedColor(with: traitCollection).cgColor
        container.layer.shadowColor = DiagnosticCSSTheme.cardShadow.resolvedColor(with: traitCollection).cgColor
        container.layer.shadowOffset = CGSize(width: 0, height: 6)
        container.layer.shadowRadius = 14
        container.layer.shadowOpacity = 1.0

        quickServersSummaryLabel.translatesAutoresizingMaskIntoConstraints = false
        quickServersSummaryLabel.font = UIFont.systemFont(ofSize: 13.5, weight: .bold)
        quickServersSummaryLabel.textColor = DiagnosticCSSTheme.pureBlack
        quickServersSummaryLabel.numberOfLines = 0

        quickServersStack.translatesAutoresizingMaskIntoConstraints = false
        quickServersStack.axis = .vertical
        quickServersStack.spacing = 9

        let innerVStack = UIStackView(arrangedSubviews: [quickServersSummaryLabel, quickServersStack])
        innerVStack.translatesAutoresizingMaskIntoConstraints = false
        innerVStack.axis = .vertical
        innerVStack.spacing = 10
        container.addSubview(innerVStack)

        let vStack = UIStackView(arrangedSubviews: [header, container])
        vStack.translatesAutoresizingMaskIntoConstraints = false
        vStack.axis = .vertical
        vStack.spacing = 8
        quickServersWrapper.addSubview(vStack)

        NSLayoutConstraint.activate([
            vStack.topAnchor.constraint(equalTo: quickServersWrapper.topAnchor),
            vStack.leadingAnchor.constraint(equalTo: quickServersWrapper.leadingAnchor),
            vStack.trailingAnchor.constraint(equalTo: quickServersWrapper.trailingAnchor),
            vStack.bottomAnchor.constraint(equalTo: quickServersWrapper.bottomAnchor),

            innerVStack.topAnchor.constraint(equalTo: container.topAnchor, constant: 13),
            innerVStack.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 13),
            innerVStack.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -13),
            innerVStack.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -13)
        ])

        contentStack.addArrangedSubview(quickServersWrapper)
    }

    private func renderQuickServersBox(from summary: AnisetteScanSummary?)
    {
        quickServersStack.arrangedSubviews.forEach {
            quickServersStack.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }
        displayedHealthyServers = []

        let resolvedData: (failedLabel: String, healthyServers: [VerifiedAnisetteServerInfo], scannedCount: Int)? = {
            guard let summary else { return nil }
            switch summary {
            case .currentFailedFoundAlternatives(let failedLabel, _, let healthyServers, let scannedCount):
                return (failedLabel, healthyServers, scannedCount)
            case .scanningAlternativesLive(let failedLabel, _, _, let foundHealthy, let completed, _):
                return (failedLabel, foundHealthy, completed)
            default:
                return nil
            }
        }()

        guard let data = resolvedData, !data.healthyServers.isEmpty else {
            quickServersWrapper.isHidden = true
            return
        }

        let sortedServers = data.healthyServers.sorted { $0.pingMs < $1.pingMs }
        displayedHealthyServers = sortedServers

        let shortFailed = DiagnosticSerialHelper.conciseServerName(data.failedLabel)
        quickServersSummaryLabel.text = "Máy chủ hiện tại [\(shortFailed)] bị lỗi. Đã ping \(data.scannedCount) máy chủ — Top \(sortedServers.count) máy chủ sống tốt ping thấp nhất:"

        for (idx, srv) in sortedServers.enumerated() {
            let bestBadge = (idx == 0) ? " • Ping thấp nhất" : ""
            let btn = makeHealthyServerActionButton(
                index: idx,
                server: srv,
                prefixTitle: "⚡ Đổi sang",
                badgeSuffix: bestBadge,
                cornerRadius: 12
            )
            btn.addTarget(self, action: #selector(handleSelectHealthyServer(_:)), for: .touchUpInside)
            quickServersStack.addArrangedSubview(btn)
        }
        quickServersWrapper.isHidden = false
    }

    @objc private func handleSelectHealthyServer(_ sender: UIButton)
    {
        let idx = sender.tag
        guard idx >= 0 && idx < displayedHealthyServers.count else { return }
        let chosen = displayedHealthyServers[idx]

        #if !os(tvOS)
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
        #endif

        SystemDiagnosticEngine.shared.switchActiveAnisetteServer(to: chosen)
        SystemDiagnosticEngine.shared.latestStartupAnisetteSummary = .currentServerHealthy(
            serverLabel: chosen.name,
            pingMs: chosen.pingMs,
            totalMs: chosen.totalMs
        )
        updateStep(2, state: .success("Đã đổi sang máy chủ TỐT [\(chosen.name)] (\(chosen.pingMs)ms • Đã xin thử thành công ID '\(chosen.testedAppName)')."))
        quickServersWrapper.isHidden = true
    }

    private func makeSectionHeader(title: String, icon: String, accentColor: UIColor) -> UIView
    {
        let wrapper = UIView()
        wrapper.translatesAutoresizingMaskIntoConstraints = false
        wrapper.backgroundColor = .clear

        let iconBox = UIView()
        iconBox.translatesAutoresizingMaskIntoConstraints = false
        iconBox.backgroundColor = accentColor.withAlphaComponent(0.14)
        iconBox.layer.cornerRadius = 6.5

        let iconView = UIImageView()
        iconView.translatesAutoresizingMaskIntoConstraints = false
        let cfg = UIImage.SymbolConfiguration(pointSize: 11.5, weight: .heavy)
        iconView.image = UIImage(systemName: icon, withConfiguration: cfg)
        iconView.tintColor = accentColor
        iconBox.addSubview(iconView)

        let titleLabel = UILabel()
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = title
        titleLabel.font = UIFont.systemFont(ofSize: 14, weight: .heavy)
        titleLabel.textColor = accentColor

        let underline = UIView()
        underline.translatesAutoresizingMaskIntoConstraints = false
        underline.backgroundColor = accentColor
        underline.layer.cornerRadius = 1.75

        wrapper.addSubview(iconBox)
        wrapper.addSubview(titleLabel)
        wrapper.addSubview(underline)

        NSLayoutConstraint.activate([
            iconBox.leadingAnchor.constraint(equalTo: wrapper.leadingAnchor, constant: 4),
            iconBox.topAnchor.constraint(equalTo: wrapper.topAnchor, constant: 2),
            iconBox.widthAnchor.constraint(equalToConstant: 22),
            iconBox.heightAnchor.constraint(equalToConstant: 22),

            iconView.centerXAnchor.constraint(equalTo: iconBox.centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: iconBox.centerYAnchor),

            titleLabel.leadingAnchor.constraint(equalTo: iconBox.trailingAnchor, constant: 8),
            titleLabel.centerYAnchor.constraint(equalTo: iconBox.centerYAnchor),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: wrapper.trailingAnchor, constant: -4),

            underline.leadingAnchor.constraint(equalTo: iconBox.leadingAnchor),
            underline.topAnchor.constraint(equalTo: iconBox.bottomAnchor, constant: 4),
            underline.widthAnchor.constraint(equalToConstant: 38),
            underline.heightAnchor.constraint(equalToConstant: 3.5),
            underline.bottomAnchor.constraint(equalTo: wrapper.bottomAnchor, constant: -2)
        ])

        return wrapper
    }

    private func makeStepCard(spec: StepSpec) -> StepCardViews
    {
        let container = UIView()
        container.translatesAutoresizingMaskIntoConstraints = false
        container.backgroundColor = DiagnosticCSSTheme.cardBackground
        container.layer.cornerRadius = DiagnosticCSSTheme.cornerRadius
        container.layer.borderWidth = 1.1
        container.layer.borderColor = DiagnosticCSSTheme.border.resolvedColor(with: traitCollection).cgColor
        container.layer.shadowColor = DiagnosticCSSTheme.cardShadow.resolvedColor(with: traitCollection).cgColor
        container.layer.shadowOffset = CGSize(width: 0, height: 6)
        container.layer.shadowRadius = 14
        container.layer.shadowOpacity = 1.0

        let badgeBox = UIView()
        badgeBox.translatesAutoresizingMaskIntoConstraints = false
        badgeBox.backgroundColor = spec.accentColor.withAlphaComponent(0.14)
        badgeBox.layer.cornerRadius = 8.5
        badgeBox.layer.borderWidth = 1.0
        badgeBox.layer.borderColor = spec.accentColor.withAlphaComponent(0.28).resolvedColor(with: traitCollection).cgColor

        let symbolImageView = UIImageView()
        symbolImageView.translatesAutoresizingMaskIntoConstraints = false
        let symCfg = UIImage.SymbolConfiguration(pointSize: 14, weight: .bold)
        symbolImageView.image = UIImage(systemName: spec.symbol, withConfiguration: symCfg)
        symbolImageView.tintColor = spec.accentColor
        symbolImageView.contentMode = .scaleAspectFit
        badgeBox.addSubview(symbolImageView)

        let spinner = UIActivityIndicatorView(style: .medium)
        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.color = spec.accentColor
        spinner.hidesWhenStopped = true
        badgeBox.addSubview(spinner)

        let titleLabel = UILabel()
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = spec.title
        titleLabel.font = UIFont.systemFont(ofSize: 15, weight: .bold)
        titleLabel.textColor = DiagnosticCSSTheme.pureBlack
        titleLabel.numberOfLines = 2

        let pillView = UIView()
        pillView.translatesAutoresizingMaskIntoConstraints = false
        pillView.backgroundColor = DiagnosticCSSTheme.light
        pillView.layer.cornerRadius = 10
        pillView.layer.borderWidth = 1.0
        pillView.layer.borderColor = DiagnosticCSSTheme.innerBorder.resolvedColor(with: traitCollection).cgColor

        let pillLabel = UILabel()
        pillLabel.translatesAutoresizingMaskIntoConstraints = false
        pillLabel.text = "Chờ khám"
        pillLabel.font = UIFont.systemFont(ofSize: 11, weight: .bold)
        pillLabel.textColor = DiagnosticCSSTheme.blue
        pillLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        pillView.addSubview(pillLabel)

        let statusBox = UIView()
        statusBox.translatesAutoresizingMaskIntoConstraints = false
        statusBox.backgroundColor = DiagnosticCSSTheme.light
        statusBox.layer.cornerRadius = 12
        statusBox.layer.borderWidth = 1.0
        statusBox.layer.borderColor = DiagnosticCSSTheme.innerBorder.resolvedColor(with: traitCollection).cgColor

        let statusIconView = UIImageView()
        statusIconView.translatesAutoresizingMaskIntoConstraints = false
        let stCfg = UIImage.SymbolConfiguration(pointSize: 14, weight: .bold)
        statusIconView.image = UIImage(systemName: "circle.dashed", withConfiguration: stCfg)
        statusIconView.tintColor = DiagnosticCSSTheme.blue.withAlphaComponent(0.6)
        statusIconView.contentMode = .scaleAspectFit

        let statusLabel = UILabel()
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        statusLabel.text = "Chưa kiểm tra"
        statusLabel.font = UIFont.systemFont(ofSize: 13, weight: .semibold)
        statusLabel.textColor = DiagnosticCSSTheme.subText
        statusLabel.numberOfLines = 0

        statusBox.addSubview(statusIconView)
        statusBox.addSubview(statusLabel)

        container.addSubview(badgeBox)
        container.addSubview(titleLabel)
        container.addSubview(pillView)
        container.addSubview(statusBox)

        NSLayoutConstraint.activate([
            badgeBox.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 13),
            badgeBox.topAnchor.constraint(equalTo: container.topAnchor, constant: 13),
            badgeBox.widthAnchor.constraint(equalToConstant: 30),
            badgeBox.heightAnchor.constraint(equalToConstant: 30),

            symbolImageView.centerXAnchor.constraint(equalTo: badgeBox.centerXAnchor),
            symbolImageView.centerYAnchor.constraint(equalTo: badgeBox.centerYAnchor),

            spinner.centerXAnchor.constraint(equalTo: badgeBox.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: badgeBox.centerYAnchor),

            pillView.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -13),
            pillView.centerYAnchor.constraint(equalTo: badgeBox.centerYAnchor),
            pillView.heightAnchor.constraint(equalToConstant: 22),

            pillLabel.leadingAnchor.constraint(equalTo: pillView.leadingAnchor, constant: 8),
            pillLabel.trailingAnchor.constraint(equalTo: pillView.trailingAnchor, constant: -8),
            pillLabel.centerYAnchor.constraint(equalTo: pillView.centerYAnchor),

            titleLabel.leadingAnchor.constraint(equalTo: badgeBox.trailingAnchor, constant: 10),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: pillView.leadingAnchor, constant: -8),
            titleLabel.centerYAnchor.constraint(equalTo: badgeBox.centerYAnchor),

            statusBox.topAnchor.constraint(equalTo: badgeBox.bottomAnchor, constant: 10),
            statusBox.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 13),
            statusBox.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -13),
            statusBox.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -12),

            statusIconView.leadingAnchor.constraint(equalTo: statusBox.leadingAnchor, constant: 10),
            statusIconView.centerYAnchor.constraint(equalTo: statusBox.centerYAnchor),
            statusIconView.widthAnchor.constraint(equalToConstant: 18),
            statusIconView.heightAnchor.constraint(equalToConstant: 18),

            statusLabel.topAnchor.constraint(equalTo: statusBox.topAnchor, constant: 9),
            statusLabel.leadingAnchor.constraint(equalTo: statusIconView.trailingAnchor, constant: 8),
            statusLabel.trailingAnchor.constraint(equalTo: statusBox.trailingAnchor, constant: -10),
            statusLabel.bottomAnchor.constraint(equalTo: statusBox.bottomAnchor, constant: -9)
        ])

        return StepCardViews(
            container: container,
            badgeBox: badgeBox,
            symbolImageView: symbolImageView,
            spinner: spinner,
            titleLabel: titleLabel,
            pillView: pillView,
            pillLabel: pillLabel,
            statusBox: statusBox,
            statusIconView: statusIconView,
            statusLabel: statusLabel,
            accentColor: spec.accentColor
        )
    }

    private func setupRemediationSection()
    {
        remediationSectionWrapper.translatesAutoresizingMaskIntoConstraints = false
        remediationSectionWrapper.backgroundColor = .clear
        remediationSectionWrapper.isHidden = true

        let header = makeSectionHeader(
            title: "PHÁC ĐỒ KHẮC PHỤC LỖI PHÁT HIỆN",
            icon: "cross.vial.fill",
            accentColor: DiagnosticCSSTheme.magenta
        )

        remediationContainer.translatesAutoresizingMaskIntoConstraints = false
        remediationContainer.backgroundColor = DiagnosticCSSTheme.cardBackground
        remediationContainer.layer.cornerRadius = DiagnosticCSSTheme.cornerRadius
        remediationContainer.layer.borderWidth = 1.3
        remediationContainer.layer.borderColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.55).resolvedColor(with: traitCollection).cgColor
        remediationContainer.layer.shadowColor = DiagnosticCSSTheme.cardShadow.resolvedColor(with: traitCollection).cgColor
        remediationContainer.layer.shadowOffset = CGSize(width: 0, height: 6)
        remediationContainer.layer.shadowRadius = 14
        remediationContainer.layer.shadowOpacity = 1.0

        let innerBox = UIView()
        innerBox.translatesAutoresizingMaskIntoConstraints = false
        innerBox.backgroundColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.10)
        innerBox.layer.cornerRadius = 13
        innerBox.layer.borderWidth = 1.0
        innerBox.layer.borderColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.30).resolvedColor(with: traitCollection).cgColor

        remediationTextLabel.translatesAutoresizingMaskIntoConstraints = false
        remediationTextLabel.font = UIFont.systemFont(ofSize: 13.5, weight: .semibold)
        remediationTextLabel.textColor = DiagnosticCSSTheme.pureBlack
        remediationTextLabel.numberOfLines = 0

        innerBox.addSubview(remediationTextLabel)
        remediationContainer.addSubview(innerBox)

        let vStack = UIStackView(arrangedSubviews: [header, remediationContainer])
        vStack.translatesAutoresizingMaskIntoConstraints = false
        vStack.axis = .vertical
        vStack.spacing = 8
        remediationSectionWrapper.addSubview(vStack)

        NSLayoutConstraint.activate([
            vStack.topAnchor.constraint(equalTo: remediationSectionWrapper.topAnchor),
            vStack.leadingAnchor.constraint(equalTo: remediationSectionWrapper.leadingAnchor),
            vStack.trailingAnchor.constraint(equalTo: remediationSectionWrapper.trailingAnchor),
            vStack.bottomAnchor.constraint(equalTo: remediationSectionWrapper.bottomAnchor),

            innerBox.topAnchor.constraint(equalTo: remediationContainer.topAnchor, constant: 12),
            innerBox.leadingAnchor.constraint(equalTo: remediationContainer.leadingAnchor, constant: 12),
            innerBox.trailingAnchor.constraint(equalTo: remediationContainer.trailingAnchor, constant: -12),
            innerBox.bottomAnchor.constraint(equalTo: remediationContainer.bottomAnchor, constant: -12),

            remediationTextLabel.topAnchor.constraint(equalTo: innerBox.topAnchor, constant: 12),
            remediationTextLabel.leadingAnchor.constraint(equalTo: innerBox.leadingAnchor, constant: 12),
            remediationTextLabel.trailingAnchor.constraint(equalTo: innerBox.trailingAnchor, constant: -12),
            remediationTextLabel.bottomAnchor.constraint(equalTo: innerBox.bottomAnchor, constant: -12)
        ])

        contentStack.addArrangedSubview(remediationSectionWrapper)
    }

    private func updateNetworkBadge()
    {
        Task { @MainActor [weak self] in
            guard let self else { return }
            let hasInternet = await DiagnosticNetworkProbe.hasActiveInternetConnection()
            if !hasInternet {
                self.networkPillView.isHidden = false
                self.networkBadgeLabel.text = "✈️ Mạng hiện tại: Mất mạng / Chế độ máy bay"
                self.networkPillView.backgroundColor = DiagnosticCSSTheme.red.withAlphaComponent(0.32)
                return
            }
            let hasWifi = minimuxer.network.isWifiSatisfied
            if hasWifi {
                self.networkPillView.isHidden = false
                self.networkBadgeLabel.text = "🛜 Mạng hiện tại: Wi-Fi (Kiểm tra trực tiếp không cần tắt 4G)"
                self.networkPillView.backgroundColor = DiagnosticCSSTheme.green.withAlphaComponent(0.28)
            } else {
                self.networkPillView.isHidden = false
                self.networkBadgeLabel.text = "📶 Mạng hiện tại: Dữ liệu di động (4G/5G)"
                self.networkPillView.backgroundColor = UIColor.white.withAlphaComponent(0.18)
            }
        }
    }

    private func updateStep(_ index: Int, state: DiagnosticCheckState)
    {
        guard index >= 0 && index < stepCards.count else { return }
        let card = stepCards[index]
        let stCfg = UIImage.SymbolConfiguration(pointSize: 14.5, weight: .bold)

        switch state
        {
        case .idle:
            card.spinner.stopAnimating()
            card.symbolImageView.isHidden = false
            card.pillLabel.text = "Chờ khám"
            card.pillLabel.textColor = card.accentColor
            card.pillView.backgroundColor = card.accentColor.withAlphaComponent(0.14)
            card.pillView.layer.borderColor = card.accentColor.withAlphaComponent(0.28).resolvedColor(with: traitCollection).cgColor

            card.statusBox.backgroundColor = DiagnosticCSSTheme.light
            card.statusBox.layer.borderColor = DiagnosticCSSTheme.innerBorder.resolvedColor(with: traitCollection).cgColor
            card.statusIconView.image = UIImage(systemName: "clock.badge.questionmark", withConfiguration: stCfg)
            card.statusIconView.tintColor = card.accentColor
            card.statusLabel.text = "Bấm nút Khám bệnh phía trên để bắt đầu kiểm tra..."
            card.statusLabel.textColor = DiagnosticCSSTheme.subText

        case .running(let msg):
            card.symbolImageView.isHidden = true
            card.spinner.startAnimating()
            card.pillLabel.text = "Đang khám..."
            card.pillLabel.textColor = DiagnosticCSSTheme.blue
            card.pillView.backgroundColor = DiagnosticCSSTheme.blue.withAlphaComponent(0.15)
            card.pillView.layer.borderColor = DiagnosticCSSTheme.blue.withAlphaComponent(0.35).resolvedColor(with: traitCollection).cgColor

            card.statusBox.backgroundColor = DiagnosticCSSTheme.blue.withAlphaComponent(0.10)
            card.statusBox.layer.borderColor = DiagnosticCSSTheme.blue.withAlphaComponent(0.30).resolvedColor(with: traitCollection).cgColor
            card.statusIconView.image = UIImage(systemName: "waveform.path.ecg", withConfiguration: stCfg)
            card.statusIconView.tintColor = DiagnosticCSSTheme.blue
            card.statusLabel.text = msg
            card.statusLabel.textColor = DiagnosticCSSTheme.blue

        case .success(let msg):
            card.spinner.stopAnimating()
            card.symbolImageView.isHidden = false
            card.pillLabel.text = "Tốt • Ổn định"
            card.pillLabel.textColor = DiagnosticCSSTheme.green
            card.pillView.backgroundColor = DiagnosticCSSTheme.green.withAlphaComponent(0.16)
            card.pillView.layer.borderColor = DiagnosticCSSTheme.green.withAlphaComponent(0.35).resolvedColor(with: traitCollection).cgColor

            card.statusBox.backgroundColor = DiagnosticCSSTheme.green.withAlphaComponent(0.11)
            card.statusBox.layer.borderColor = DiagnosticCSSTheme.green.withAlphaComponent(0.32).resolvedColor(with: traitCollection).cgColor
            card.statusIconView.image = UIImage(systemName: "checkmark.circle.fill", withConfiguration: stCfg)
            card.statusIconView.tintColor = DiagnosticCSSTheme.green
            card.statusLabel.text = msg
            card.statusLabel.textColor = DiagnosticCSSTheme.pureBlack

        case .warning(let msg):
            card.spinner.stopAnimating()
            card.symbolImageView.isHidden = false
            card.pillLabel.text = "Cần chú ý"
            card.pillLabel.textColor = DiagnosticCSSTheme.orange
            card.pillView.backgroundColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.16)
            card.pillView.layer.borderColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.38).resolvedColor(with: traitCollection).cgColor

            card.statusBox.backgroundColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.12)
            card.statusBox.layer.borderColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.36).resolvedColor(with: traitCollection).cgColor
            card.statusIconView.image = UIImage(systemName: "exclamationmark.triangle.fill", withConfiguration: stCfg)
            card.statusIconView.tintColor = DiagnosticCSSTheme.orange
            card.statusLabel.text = msg
            card.statusLabel.textColor = DiagnosticCSSTheme.pureBlack

        case .failure(let msg):
            card.spinner.stopAnimating()
            card.symbolImageView.isHidden = false
            card.pillLabel.text = "Phát hiện lỗi"
            card.pillLabel.textColor = DiagnosticCSSTheme.red
            card.pillView.backgroundColor = DiagnosticCSSTheme.red.withAlphaComponent(0.16)
            card.pillView.layer.borderColor = DiagnosticCSSTheme.red.withAlphaComponent(0.38).resolvedColor(with: traitCollection).cgColor

            card.statusBox.backgroundColor = DiagnosticCSSTheme.red.withAlphaComponent(0.11)
            card.statusBox.layer.borderColor = DiagnosticCSSTheme.red.withAlphaComponent(0.34).resolvedColor(with: traitCollection).cgColor
            card.statusIconView.image = UIImage(systemName: "xmark.octagon.fill", withConfiguration: stCfg)
            card.statusIconView.tintColor = DiagnosticCSSTheme.red
            card.statusLabel.text = msg
            card.statusLabel.textColor = DiagnosticCSSTheme.pureBlack
        }
    }

    private func resetAllStepsToIdle()
    {
        for i in 0..<stepCards.count {
            stepCards[i].titleLabel.text = stepSpecs[i].title
            updateStep(i, state: .idle)
        }
        quickServersWrapper.isHidden = true
        remediationSectionWrapper.isHidden = true
        remediationTextLabel.text = nil
    }

    private func showRemediation(_ tips: [String])
    {
        guard !tips.isEmpty else {
            remediationSectionWrapper.isHidden = true
            return
        }

        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 4.5
        let formatted = tips.map { "💊 \($0)" }.joined(separator: "\n\n")
        remediationTextLabel.attributedText = NSAttributedString(
            string: formatted,
            attributes: [
                .font: UIFont.systemFont(ofSize: 13.5, weight: .bold),
                .foregroundColor: DiagnosticCSSTheme.pureBlack,
                .paragraphStyle: paragraph
            ]
        )
        remediationSectionWrapper.isHidden = false
    }

    @objc private func handleStartButtonTouchDown()
    {
        UIView.animate(withDuration: 0.12) {
            self.startButton.transform = CGAffineTransform(translationX: 3, y: -1).scaledBy(x: 0.97, y: 0.97)
        }
    }

    @objc private func handleStartButtonTouchUp()
    {
        UIView.animate(withDuration: 0.28, delay: 0, usingSpringWithDamping: 0.62, initialSpringVelocity: 0.5, options: .curveEaseOut) {
            self.startButton.transform = .identity
        }
    }

    @objc private func handleStartButtonTapped()
    {
        handleStartButtonTouchUp()

        SystemDiagnosticEngine.shared.cancelBackgroundStartupCheck()

        guard !isRunningDiagnostic && !SystemDiagnosticEngine.shared.isRunningFullDiagnostic else { return }
        isRunningDiagnostic = true
        startButton.isEnabled = false
        startButton.alpha = 0.75
        startButton.setTitle("⏳ BÁC SĨ ĐANG KHÁM & DÒ MÁY CHỦ...", for: .normal)

        resetAllStepsToIdle()
        updateNetworkBadge()

        Task { @MainActor [weak self] in
            let report = await SystemDiagnosticEngine.shared.executeDiagnosticFlow(
                allowCellularShortcutToggle: true,
                scanAlternativeServersOnFailure: true,
                onStepUpdate: { [weak self] stepIdx, state in
                    self?.updateStep(stepIdx, state: state)
                },
                onStep5CountUpdate: { [weak self] appCount in
                    self?.stepCards[4].titleLabel.text = "5. App đang cài (\(appCount) ứng dụng)"
                }
            )

            SystemDiagnosticEngine.shared.latestReport = report
            guard let self else { return }

            self.renderQuickServersBox(from: report.anisetteSummary)
            self.showRemediation(report.remediationTips)

            self.isRunningDiagnostic = false
            self.startButton.isEnabled = true
            self.startButton.alpha = 1.0
            self.startButton.setTitle("🩺 NHẤP VÀO ĐÂY ĐỂ KHÁM BỆNH", for: .normal)
            self.updateNetworkBadge()
        }
    }
}
