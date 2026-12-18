//
//  AnisetteServersManager.swift
//  SideStore
//
//  Created by Magesh K on 28/07/26.
//  Copyright © 2026 SideStore. All rights reserved.
//

import Foundation

public struct AnisetteServerItem: Codable, Identifiable, Hashable {
    public var id: String { address }
    public var name: String
    public var address: String
    public var isHidden: Bool

    public init(name: String, address: String, isHidden: Bool = false) {
        self.name = name
        self.address = address
        self.isHidden = isHidden
    }
}

public actor AnisetteServersManager {
    public static let shared = AnisetteServersManager()
    public static let defaultSource = AppConstants.Anisette.Servers.defaultSource
    public static let githubCanonicalSource = "https://raw.githubusercontent.com/SideStore/anisette-servers/main/servers.json"

    private var inMemoryServersCache: [AnisetteServerItem]?
    private var inMemoryEmergencyBackupCache: [AnisetteServerItem]?
    private var isSyncing: Bool = false
    private var isSyncingEmergencyBackup: Bool = false
    private var hasSyncedEmergencyBackupThisLaunch: Bool = false
    private var lastForegroundSyncAttemptTime: TimeInterval = 0

    private let userFacingFileURL: URL = {
        let docs = FileManager.default.documentsDirectory
        return docs.appendingPathComponent("anisette-servers.json")
    }()

    private let privateBackupFileURL: URL = {
        let appSupport = FileManager.default.applicationSupportDirectory
        let dir = appSupport.appendingPathComponent("SideStore", isDirectory: true)
        try? FileManager.default.createDirectory(
            at: dir,
            withIntermediateDirectories: true,
            attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication]
        )
        return dir.appendingPathComponent("anisette-servers-backup.json")
    }()

    private let emergencyGitHubBackupFileURL: URL = {
        let appSupport = FileManager.default.applicationSupportDirectory
        let dir = appSupport.appendingPathComponent("SideStore", isDirectory: true)
        try? FileManager.default.createDirectory(
            at: dir,
            withIntermediateDirectories: true,
            attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication]
        )
        return dir.appendingPathComponent("anisette-github-emergency-backup.json")
    }()

    private let rawImportedBackupFileURL: URL = {
        let appSupport = FileManager.default.applicationSupportDirectory
        let dir = appSupport.appendingPathComponent("SideStore", isDirectory: true)
        try? FileManager.default.createDirectory(
            at: dir,
            withIntermediateDirectories: true,
            attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication]
        )
        return dir.appendingPathComponent("raw-imported-backup.json")
    }()

    private let lastDailySyncKey = "AnisetteServersManager.lastDailySyncTimestamp"
    private let lastDailySyncSuccessKey = "AnisetteServersManager.lastDailySyncSuccess"
    private let lastFailureSyncKey = "AnisetteServersManager.lastFailureSyncTimestamp"
    private let lastEmergencyBackupSyncKey = "AnisetteServersManager.lastEmergencyBackupSyncTimestamp"
    private let lockScreenLocalMirrorKey = "AnisetteServersManager.lockScreenLocalMirrorData"
    private let lockScreenEmergencyMirrorKey = "AnisetteServersManager.lockScreenEmergencyMirrorData"

    private init() {}

    public nonisolated static func normalizeServerURLString(_ raw: String) -> String {
        var trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        while trimmed.hasSuffix("/") && trimmed.count > 10 {
            trimmed.removeLast()
        }
        return trimmed.lowercased()
    }

    // MARK: - Local Persistence & In-Memory Caching

    private func decodeServerItems(from data: Data) -> [AnisetteServerItem] {
        let decoder = Foundation.JSONDecoder()
        if let decoded = try? decoder.decode([AnisetteServerItem].self, from: data) {
            return decoded
        }
        if let json = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] {
            var items: [AnisetteServerItem] = []
            for dict in json {
                let rawAddr = (dict["address"] as? String) ?? (dict["url"] as? String)
                if let address = rawAddr?.trimmingCharacters(in: .whitespacesAndNewlines), !address.isEmpty {
                    let name = (dict["name"] as? String) ?? (URL(string: address)?.host ?? address)
                    let isHidden = dict["isHidden"] as? Bool ?? false
                    items.append(AnisetteServerItem(name: name, address: address, isHidden: isHidden))
                }
            }
            return items
        }
        return []
    }

    public func loadLocalServers() -> [AnisetteServerItem] {
        if let cached = inMemoryServersCache, !cached.isEmpty {
            return cached
        }

        let fileManager = FileManager.default

        // If user-facing file was deleted by user, restore from private internal mirror backup
        if !fileManager.fileExists(atPath: userFacingFileURL.path) && fileManager.fileExists(atPath: privateBackupFileURL.path) {
            try? fileManager.copyItem(at: privateBackupFileURL, to: userFacingFileURL)
            try? fileManager.setAttributes(
                [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
                ofItemAtPath: userFacingFileURL.path
            )
            debugLog("[AnisetteServersManager] User-facing file was missing. Successfully restored from private mirror backup.")
        }

        let candidateURLs = [userFacingFileURL, privateBackupFileURL]
        for fileURL in candidateURLs where fileManager.fileExists(atPath: fileURL.path) {
            if let data = try? Data(contentsOf: fileURL) {
                let items = decodeServerItems(from: data)
                if !items.isEmpty {
                    inMemoryServersCache = items
                    return items
                }
            }
        }

        // Lock-screen fallback if file read is temporarily unavailable
        if let mirrorData = UserDefaults.standard.data(forKey: lockScreenLocalMirrorKey) {
            let mirrored = decodeServerItems(from: mirrorData)
            if !mirrored.isEmpty {
                inMemoryServersCache = mirrored
                return mirrored
            }
        }

        return []
    }

    public func saveLocalServers(_ items: [AnisetteServerItem]) {
        inMemoryServersCache = items

        let encoder = Foundation.JSONEncoder()
        encoder.outputFormatting = .prettyPrinted
        if let data = try? encoder.encode(items) {
            // 1. Write to user-facing Documents directory (readable after first unlock for 6 AM Shortcut)
            try? data.write(to: userFacingFileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            // 2. Mirror write to internal Application Support backup directory
            try? data.write(to: privateBackupFileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            // 3. Mirror to UserDefaults for guaranteed lock-screen availability
            UserDefaults.standard.set(data, forKey: lockScreenLocalMirrorKey)
        }

        let active = items.filter { !$0.isHidden }.map(\.address)
        let currentURL = UserDefaults.standard.menuAnisetteURL
        let normalizedCurrent = Self.normalizeServerURLString(currentURL)
        let containsCurrent = active.contains { Self.normalizeServerURLString($0) == normalizedCurrent }
        if !containsCurrent, let first = active.first {
            UserDefaults.standard.menuAnisetteURL = first
        }
    }

    public func getActiveServerURLs() -> [String] {
        let servers = loadLocalServers()
        return servers.filter { !$0.isHidden }.map(\.address)
    }

    // MARK: - Offline File Mode State Keys

    private let isOfflineModeKey = "AnisetteServersManager.isOfflineMode"
    private let importedFileNameKey = "AnisetteServersManager.importedFileName"

    public var isOfflineMode: Bool {
        get { storedOfflineMode }
        set { storedOfflineMode = newValue }
    }

    public var importedFileName: String? {
        get { storedImportedFileName }
        set { storedImportedFileName = newValue }
    }

    public func importFromFile(url: URL) throws -> [AnisetteServerItem] {
        let isAccessing = url.startAccessingSecurityScopedResource()
        defer {
            if isAccessing {
                url.stopAccessingSecurityScopedResource()
            }
        }

        let data = try Data(contentsOf: url)
        return try importFromData(data: data, filename: url.lastPathComponent)
    }

    public func importFromData(data: Data, filename: String) throws -> [AnisetteServerItem] {
        var parsedServers: [Server] = []

        let decoder = Foundation.JSONDecoder()
        if let serversObj = try? decoder.decode(AnisetteServerData.self, from: data) {
            parsedServers = serversObj.servers
        } else if let serversArray = try? decoder.decode([Server].self, from: data) {
            parsedServers = serversArray
        } else if let json = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] {
            for dict in json {
                if let name = dict["name"] as? String, let address = dict["address"] as? String {
                    parsedServers.append(Server(name: name, address: address))
                }
            }
        } else if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let list = json["servers"] as? [[String: Any]] {
            for dict in list {
                if let name = dict["name"] as? String, let address = dict["address"] as? String {
                    parsedServers.append(Server(name: name, address: address))
                }
            }
        } else {
            throw NSError(domain: "AnisetteServersManager", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid JSON format in imported file."])
        }

        let importedItems = parsedServers.map { AnisetteServerItem(name: $0.name, address: $0.address, isHidden: false) }
        saveLocalServers(importedItems)
        // Save raw imported file backup for Reset feature
        try? data.write(to: rawImportedBackupFileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        self.isOfflineMode = true
        self.importedFileName = filename
        return importedItems
    }

    public func exportCatalogData(unmodified: Bool = false) -> Data? {
        let itemsToExport: [AnisetteServerItem]

        if unmodified, isOfflineMode,
           FileManager.default.fileExists(atPath: rawImportedBackupFileURL.path),
           let data = try? Data(contentsOf: rawImportedBackupFileURL) {
            let decoder = Foundation.JSONDecoder()
            var parsedServers: [Server] = []
            if let serversObj = try? decoder.decode(AnisetteServerData.self, from: data) {
                parsedServers = serversObj.servers
            } else if let serversArray = try? decoder.decode([Server].self, from: data) {
                parsedServers = serversArray
            } else if let json = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] {
                for dict in json {
                    if let name = dict["name"] as? String, let address = dict["address"] as? String {
                        parsedServers.append(Server(name: name, address: address))
                    }
                }
            } else if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let list = json["servers"] as? [[String: Any]] {
                for dict in list {
                    if let name = dict["name"] as? String, let address = dict["address"] as? String {
                        parsedServers.append(Server(name: name, address: address))
                    }
                }
            }
            itemsToExport = parsedServers.map { AnisetteServerItem(name: $0.name, address: $0.address, isHidden: false) }
        } else {
            itemsToExport = loadLocalServers().filter { !$0.isHidden }
        }

        let exportableServers = itemsToExport.map { Server(name: $0.name, address: $0.address) }
        let catalog = AnisetteServerData(servers: exportableServers)

        let encoder = Foundation.JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try? encoder.encode(catalog)
    }

    @discardableResult
    public func resetToOriginalState() async throws -> [AnisetteServerItem] {
        if isOfflineMode {
            guard FileManager.default.fileExists(atPath: rawImportedBackupFileURL.path),
                  let data = try? Data(contentsOf: rawImportedBackupFileURL) else {
                throw NSError(domain: "AnisetteServersManager", code: -1, userInfo: [NSLocalizedDescriptionKey: "No raw imported backup found to reset."])
            }

            let decoder = Foundation.JSONDecoder()
            var parsedServers: [Server] = []

            if let serversObj = try? decoder.decode(AnisetteServerData.self, from: data) {
                parsedServers = serversObj.servers
            } else if let serversArray = try? decoder.decode([Server].self, from: data) {
                parsedServers = serversArray
            } else if let json = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] {
                for dict in json {
                    if let name = dict["name"] as? String, let address = dict["address"] as? String {
                        parsedServers.append(Server(name: name, address: address))
                    }
                }
            } else if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let list = json["servers"] as? [[String: Any]] {
                for dict in list {
                    if let name = dict["name"] as? String, let address = dict["address"] as? String {
                        parsedServers.append(Server(name: name, address: address))
                    }
                }
            }

            let rawItems = parsedServers.map { AnisetteServerItem(name: $0.name, address: $0.address, isHidden: false) }
            saveLocalServers(rawItems)
            return rawItems
        } else {
            inMemoryServersCache = nil
            let sourceURL = UserDefaults.standard.menuAnisetteList.isEmpty ? AnisetteServersManager.defaultSource : UserDefaults.standard.menuAnisetteList
            let remoteServers = try await fetchRemoteServers(serverSource: sourceURL)
            let rawItems = remoteServers.map { AnisetteServerItem(name: $0.name, address: $0.address, isHidden: false) }
            saveLocalServers(rawItems)
            return rawItems
        }
    }

    public func clearOfflineFileMode() {
        self.isOfflineMode = false
        self.importedFileName = nil
        try? FileManager.default.removeItem(at: rawImportedBackupFileURL)
        UserDefaults.standard.menuAnisetteList = AnisetteServersManager.defaultSource
    }

    // MARK: - Remote Fetching & Public Internet Check

    private func parseRemoteServerPayload(_ data: Data, sourceDescription: String) throws -> [Server] {
        let decoder = Foundation.JSONDecoder()
        if let serversObj = try? decoder.decode(AnisetteServerData.self, from: data), !serversObj.servers.isEmpty {
            return serversObj.servers
        }
        if let serversArray = try? decoder.decode([Server].self, from: data), !serversArray.isEmpty {
            return serversArray
        }
        if let jsonObj = try? JSONSerialization.jsonObject(with: data) {
            let rawDictList: [[String: Any]]? = {
                if let arr = jsonObj as? [[String: Any]] { return arr }
                if let root = jsonObj as? [String: Any], let arr = root["servers"] as? [[String: Any]] { return arr }
                return nil
            }()
            if let list = rawDictList {
                var parsed: [Server] = []
                for dict in list {
                    let rawAddress = (dict["address"] as? String) ?? (dict["url"] as? String)
                    if let address = rawAddress?.trimmingCharacters(in: .whitespacesAndNewlines), !address.isEmpty {
                        let fallbackName = URL(string: address)?.host ?? address
                        let name = (dict["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                        parsed.append(Server(name: (name?.isEmpty == false ? name! : fallbackName), address: address))
                    }
                }
                if !parsed.isEmpty {
                    return parsed
                }
            }
            if let urlStrings = jsonObj as? [String] {
                let parsed = urlStrings.compactMap { raw -> Server? in
                    let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty, let host = URL(string: trimmed)?.host else { return nil }
                    return Server(name: host, address: trimmed)
                }
                if !parsed.isEmpty {
                    return parsed
                }
            }
        }
        throw NSError(domain: "AnisetteServersManager", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid JSON format returned from '\(sourceDescription)'."])
    }

    func fetchRemoteServers(serverSource: String, timeoutInterval: TimeInterval = 8.0, useEphemeralSession: Bool = false) async throws -> [Server] {
        guard let url = URL(string: serverSource.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            return []
        }

        var request = URLRequest(url: url)
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        request.timeoutInterval = timeoutInterval

        let data: Data
        let response: URLResponse
        if useEphemeralSession {
            let config = URLSessionConfiguration.ephemeral
            config.timeoutIntervalForRequest = timeoutInterval
            config.timeoutIntervalForResource = timeoutInterval
            config.waitsForConnectivity = false
            let session = URLSession(configuration: config)
            defer { session.finishTasksAndInvalidate() }
            (data, response) = try await session.data(for: request)
        } else {
            (data, response) = try await URLSession.shared.data(for: request)
        }

        guard let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) else {
            let statusCode = (response as? HTTPURLResponse)?.statusCode ?? -1
            let statusName = HTTPURLResponse.localizedString(forStatusCode: statusCode).capitalized
            debugLog("[AnisetteServersManager] Remote fetch failed for URL '\(serverSource)' | Status: HTTP \(statusCode) (\(statusName))")
            throw NSError(domain: "AnisetteServersManager", code: statusCode, userInfo: [NSLocalizedDescriptionKey: "Request failed with HTTP status \(statusCode)."])
        }

        return try parseRemoteServerPayload(data, sourceDescription: serverSource)
    }

    public func isPublicInternetAvailable() async -> Bool {
        let url = AppConstants.Anisette.Servers.connectivityCheckURL
        var request = URLRequest(url: url)
        request.timeoutInterval = 3.0
        request.httpMethod = "HEAD"
        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            if let httpResp = response as? HTTPURLResponse, (200...399).contains(httpResp.statusCode) {
                return true
            }
            return false
        } catch {
            return false
        }
    }

    // MARK: - Smart Syncing

    @discardableResult
    public func syncWithRemote(sourceURLString: String? = nil, forceRemote: Bool = false) async throws -> [AnisetteServerItem] {
        if isOfflineMode && !forceRemote {
            debugLog("[AnisetteServersManager] Background remote sync skipped because user is in Offline File Mode.")
            return loadLocalServers()
        }

        guard !isSyncing else {
            debugLog("[AnisetteServersManager] Sync request ignored (sync operation is already in progress)")
            return loadLocalServers()
        }
        isSyncing = true
        defer { isSyncing = false }

        let sourceURL = sourceURLString ?? (UserDefaults.standard.menuAnisetteList.isEmpty ? AnisetteServersManager.defaultSource : UserDefaults.standard.menuAnisetteList)

        let remoteServers = try await fetchRemoteServers(serverSource: sourceURL)
        let localItems = loadLocalServers()

        var mergedItems: [AnisetteServerItem] = []
        var remainingRemote = remoteServers

        // 1. Preserve local user preferences (ordering and hidden status) for existing servers
        for local in localItems {
            if let remoteIndex = remainingRemote.firstIndex(where: { $0.address == local.address }) {
                let remote = remainingRemote.remove(at: remoteIndex)
                var updated = local
                updated.name = remote.name
                mergedItems.append(updated)
            }
        }

        // 2. Append newly added remote servers
        for newRemote in remainingRemote {
            mergedItems.append(AnisetteServerItem(name: newRemote.name, address: newRemote.address, isHidden: false))
        }

        saveLocalServers(mergedItems)
        return mergedItems
    }

    // MARK: - Triggered Syncs

    /// Kicks off background sync on app boot if > 24 hours ago OR if previous sync failed/interrupted
    public func performDailySyncIfNeeded() async {
        if isOfflineMode {
            return
        }

        let lastSyncTime = lastDailySyncTimestamp
        let lastSuccess = lastDailySyncWasSuccessful
        let now = Date().timeIntervalSince1970

        let twentyFourHours: TimeInterval = 24 * 60 * 60

        if !lastSuccess || (now - lastSyncTime >= twentyFourHours) {
            do {
                try await syncWithRemote()
                lastDailySyncTimestamp = now
                lastDailySyncWasSuccessful = true
                debugLog("[AnisetteServersManager] Daily boot sync completed successfully")
            } catch {
                lastDailySyncWasSuccessful = false
                debugLog("[AnisetteServersManager] Daily boot sync failed for URL '\(UserDefaults.standard.menuAnisetteList)': \(error.localizedDescription)")
            }
        }
    }

    /// Triggered when FetchAnisetteDataOperation encounters no working server.
    /// Rate-limited to once per 15 minutes and ignores duplicate requests while syncing.
    public func syncOnFailureIfNeeded() async {
        if isOfflineMode {
            return
        }

        guard !isSyncing else {
            debugLog("[AnisetteServersManager] Failure-triggered sync skipped (sync operation is already in progress)")
            return
        }

        let lastFailureTime = lastFailureSyncTimestamp
        let now = Date().timeIntervalSince1970
        let fifteenMinutes: TimeInterval = 15 * 60

        guard (now - lastFailureTime >= fifteenMinutes) else {
            debugLog("[AnisetteServersManager] Failure-triggered sync skipped (rate limited to once per 15 mins)")
            return
        }

        lastFailureSyncTimestamp = now
        do {
            try await syncWithRemote()
            debugLog("[AnisetteServersManager] Failure-triggered background sync completed")
        } catch {
            debugLog("[AnisetteServersManager] Failure-triggered background sync failed for URL '\(UserDefaults.standard.menuAnisetteList)': \(error.localizedDescription)")
        }
    }

    // MARK: - Emergency GitHub Backup & Overnight Failover Support

    private func loadEmergencyBackupItems() -> [AnisetteServerItem] {
        if let cached = inMemoryEmergencyBackupCache, !cached.isEmpty {
            return cached
        }
        if FileManager.default.fileExists(atPath: emergencyGitHubBackupFileURL.path),
           let data = try? Data(contentsOf: emergencyGitHubBackupFileURL) {
            let decoded = decodeServerItems(from: data)
            if !decoded.isEmpty {
                inMemoryEmergencyBackupCache = decoded
                return decoded
            }
        }
        if let mirrorData = UserDefaults.standard.data(forKey: lockScreenEmergencyMirrorKey) {
            let mirrored = decodeServerItems(from: mirrorData)
            if !mirrored.isEmpty {
                inMemoryEmergencyBackupCache = mirrored
                return mirrored
            }
        }
        return []
    }

    private func saveEmergencyBackupItems(_ items: [AnisetteServerItem]) {
        guard !items.isEmpty else { return }
        inMemoryEmergencyBackupCache = items
        let encoder = Foundation.JSONEncoder()
        encoder.outputFormatting = .prettyPrinted
        if let data = try? encoder.encode(items) {
            try? data.write(
                to: emergencyGitHubBackupFileURL,
                options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]
            )
            UserDefaults.standard.set(data, forKey: lockScreenEmergencyMirrorKey)
        }
    }

    private func hardenExistingFilesForLockScreen() {
        let fm = FileManager.default
        let urls = [userFacingFileURL, privateBackupFileURL, emergencyGitHubBackupFileURL, rawImportedBackupFileURL]
        for fileURL in urls where fm.fileExists(atPath: fileURL.path) {
            try? fm.setAttributes(
                [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
                ofItemAtPath: fileURL.path
            )
        }
        let currentLocal = loadLocalServers()
        if !currentLocal.isEmpty,
           UserDefaults.standard.data(forKey: lockScreenLocalMirrorKey) == nil,
           let encoded = try? Foundation.JSONEncoder().encode(currentLocal) {
            UserDefaults.standard.set(encoded, forKey: lockScreenLocalMirrorKey)
        }
    }

    /// Silently called when the user opens the app in foreground (or > 24h) to keep an up-to-date
    /// lock-screen readable `servers.json` backup on disk.
    public func ensureEmergencyBackupOnForegroundOpen() async {
        hardenExistingFilesForLockScreen()

        let now = Date().timeIntervalSince1970
        guard now - lastForegroundSyncAttemptTime >= 60 else { return }
        lastForegroundSyncAttemptTime = now

        let lastBackupTime = UserDefaults.standard.double(forKey: lastEmergencyBackupSyncKey)
        let twentyFourHours: TimeInterval = 24 * 60 * 60
        let hasExistingBackup = !loadEmergencyBackupItems().isEmpty
            && FileManager.default.fileExists(atPath: emergencyGitHubBackupFileURL.path)

        let shouldRefreshEmergencyBackup = !hasSyncedEmergencyBackupThisLaunch
            || !hasExistingBackup
            || (now - lastBackupTime >= twentyFourHours)

        if shouldRefreshEmergencyBackup && !isSyncingEmergencyBackup {
            isSyncingEmergencyBackup = true
            defer { isSyncingEmergencyBackup = false }

            var sourcesToFetch: [String] = [Self.githubCanonicalSource]
            let customSource = UserDefaults.standard.menuAnisetteList.trimmingCharacters(in: .whitespacesAndNewlines)
            if !customSource.isEmpty,
               Self.normalizeServerURLString(customSource) != Self.normalizeServerURLString(Self.githubCanonicalSource) {
                sourcesToFetch.append(customSource)
            }

            var collected: [AnisetteServerItem] = []
            var seen = Set<String>()

            for source in sourcesToFetch {
                if let remote = try? await fetchRemoteServers(serverSource: source, timeoutInterval: 8.0) {
                    for srv in remote {
                        let norm = Self.normalizeServerURLString(srv.address)
                        if !norm.isEmpty && seen.insert(norm).inserted {
                            collected.append(AnisetteServerItem(name: srv.name, address: srv.address, isHidden: false))
                        }
                    }
                }
            }

            if !collected.isEmpty {
                saveEmergencyBackupItems(collected)
                hasSyncedEmergencyBackupThisLaunch = true
                UserDefaults.standard.set(now, forKey: lastEmergencyBackupSyncKey)
                debugLog("[AnisetteServersManager] Foreground emergency servers.json backup saved (\(collected.count) servers).")
            }
        }

        await performDailySyncIfNeeded()
    }

    /// Returns all cached candidate Anisette server URLs immediately (< 1ms, zero network)
    /// for instant parallel racing when the primary server fails in background/Shortcut mode.
    public func getCachedEmergencyCandidateURLs(excluding excludedURLs: Set<String> = []) -> [String] {
        let normalizedExcluded = Set(excludedURLs.map { Self.normalizeServerURLString($0) })
        var seen = normalizedExcluded
        var result: [String] = []

        func appendCandidate(_ raw: String) {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty,
                  let parsed = URL(string: trimmed),
                  let scheme = parsed.scheme?.lowercased(),
                  (scheme == "https" || scheme == "http"),
                  parsed.host != nil else {
                return
            }
            let norm = Self.normalizeServerURLString(trimmed)
            if seen.insert(norm).inserted {
                result.append(trimmed)
            }
        }

        // 1. Active user-configured servers
        for url in getActiveServerURLs() {
            appendCandidate(url)
        }
        // 2. Emergency GitHub backup saved on disk / UserDefaults
        for item in loadEmergencyBackupItems() {
            appendCandidate(item.address)
        }
        // 3. Currently selected URL & any remaining local items (even if hidden, as tail rescue)
        appendCandidate(UserDefaults.standard.menuAnisetteURL)
        for item in loadLocalServers() {
            appendCandidate(item.address)
        }
        // 4. Hardcoded canonical seed in case fresh install never synced yet
        appendCandidate("https://ani.sidestore.io")

        return result
    }

    /// Pulls live `servers.json` from GitHub (and custom list if configured) with a tight timeout,
    /// persists the updated emergency backup, and returns fresh candidate URLs.
    public func fetchLiveEmergencyCandidateURLs(
        timeout: TimeInterval = 2.2,
        excluding excludedURLs: Set<String> = []
    ) async -> [String] {
        let normalizedExcluded = Set(excludedURLs.map { Self.normalizeServerURLString($0) })
        var sources: [String] = [Self.githubCanonicalSource]
        let customSource = UserDefaults.standard.menuAnisetteList.trimmingCharacters(in: .whitespacesAndNewlines)
        if !customSource.isEmpty,
           Self.normalizeServerURLString(customSource) != Self.normalizeServerURLString(Self.githubCanonicalSource) {
            sources.append(customSource)
        }

        var fetchedServers: [Server] = []
        await withTaskGroup(of: [Server].self) { group in
            for src in sources {
                group.addTask {
                    (try? await self.fetchRemoteServers(
                        serverSource: src,
                        timeoutInterval: timeout,
                        useEphemeralSession: true
                    )) ?? []
                }
            }
            for await partial in group {
                fetchedServers.append(contentsOf: partial)
            }
        }

        guard !fetchedServers.isEmpty else { return [] }

        var backupItems: [AnisetteServerItem] = []
        var seenForBackup = Set<String>()
        for srv in fetchedServers {
            let norm = Self.normalizeServerURLString(srv.address)
            if !norm.isEmpty && seenForBackup.insert(norm).inserted {
                backupItems.append(AnisetteServerItem(name: srv.name, address: srv.address, isHidden: false))
            }
        }
        if !backupItems.isEmpty {
            saveEmergencyBackupItems(backupItems)
            UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: lastEmergencyBackupSyncKey)
        }

        var seenResult = normalizedExcluded
        var cleanURLs: [String] = []
        for item in backupItems {
            let trimmed = item.address.trimmingCharacters(in: .whitespacesAndNewlines)
            let norm = Self.normalizeServerURLString(trimmed)
            if !trimmed.isEmpty && seenResult.insert(norm).inserted {
                cleanURLs.append(trimmed)
            }
        }
        return cleanURLs
    }

    /// Promotes a newly discovered working server to be the active `menuAnisetteURL` permanently
    /// (Option A) and ensures it exists as a visible entry in local servers so Settings UI stays synced.
    public func promoteWorkingServerAsCurrent(_ serverURL: String) {
        let trimmed = serverURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let targetNorm = Self.normalizeServerURLString(trimmed)

        var items = loadLocalServers()
        var resolvedAddress = trimmed

        if let existingIndex = items.firstIndex(where: { Self.normalizeServerURLString($0.address) == targetNorm }) {
            items[existingIndex].isHidden = false
            resolvedAddress = items[existingIndex].address
        } else {
            let knownName = loadEmergencyBackupItems()
                .first(where: { Self.normalizeServerURLString($0.address) == targetNorm })?
                .name
            let fallbackHost = URL(string: trimmed)?.host ?? trimmed
            let finalName = (knownName?.isEmpty == false) ? knownName! : fallbackHost
            items.append(AnisetteServerItem(name: finalName, address: trimmed, isHidden: false))
        }

        UserDefaults.standard.menuAnisetteURL = resolvedAddress
        saveLocalServers(items)
        UserDefaults.standard.menuAnisetteURL = resolvedAddress
        debugLog("[AnisetteServersManager] Promoted working server as current menuAnisetteURL: \(resolvedAddress)")
    }
}

// MARK: - Private AnisetteServersManager Domain Persistence Extension

private extension AnisetteServersManager {
    var storedOfflineMode: Bool {
        get { UserDefaults.standard.bool(forKey: isOfflineModeKey) }
        set { UserDefaults.standard.set(newValue, forKey: isOfflineModeKey) }
    }
    
    var storedImportedFileName: String? {
        get { UserDefaults.standard.string(forKey: importedFileNameKey) }
        set { UserDefaults.standard.set(newValue, forKey: importedFileNameKey) }
    }
    
    var lastDailySyncTimestamp: Double {
        get { UserDefaults.standard.double(forKey: lastDailySyncKey) }
        set { UserDefaults.standard.set(newValue, forKey: lastDailySyncKey) }
    }
    
    var lastDailySyncWasSuccessful: Bool {
        get { UserDefaults.standard.bool(forKey: lastDailySyncSuccessKey) }
        set { UserDefaults.standard.set(newValue, forKey: lastDailySyncSuccessKey) }
    }
    
    var lastFailureSyncTimestamp: Double {
        get { UserDefaults.standard.double(forKey: lastFailureSyncKey) }
        set { UserDefaults.standard.set(newValue, forKey: lastFailureSyncKey) }
    }
}