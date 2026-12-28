//
//  AnisetteServersManager.swift
//  SideStore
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
    public static let customSource = AppConstants.Anisette.Servers.customSource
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
        if let canonical = AnisetteConfigManager.normalizeServerKey(raw) {
            return canonical
        }
        var trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        while trimmed.hasSuffix("/") && trimmed.count > 10 {
            trimmed.removeLast()
        }
        return trimmed.lowercased()
    }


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
            try? data.write(to: userFacingFileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            try? data.write(to: privateBackupFileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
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
            let remoteServers = try await fetchMergedRemoteServers(primarySource: sourceURL)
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
        if let rawText = String(data: data, encoding: .utf8) {
            let cleanedText = rawText.replacingOccurrences(of: "\u{FEFF}", with: "")
            let lines = cleanedText.components(separatedBy: .newlines)
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            var parsed: [Server] = []
            var pendingName: String?
            for line in lines {
                let lower = line.lowercased()
                if (lower.hasPrefix("https://") || lower.hasPrefix("http://")),
                   let url = URL(string: line),
                   let host = url.host {
                    let name = pendingName ?? host
                    parsed.append(Server(name: name, address: line))
                    pendingName = nil
                } else {
                    pendingName = line
                }
            }
            if !parsed.isEmpty {
                return parsed
            }
        }
        throw NSError(domain: "AnisetteServersManager", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid JSON format returned from '\(sourceDescription)'."])
    }

    private func fetchRemoteServersResult(
        serverSource: String,
        timeoutInterval: TimeInterval,
        useEphemeralSession: Bool
    ) async -> Result<[Server], Error> {
        do {
            let servers = try await fetchRemoteServers(
                serverSource: serverSource,
                timeoutInterval: timeoutInterval,
                useEphemeralSession: useEphemeralSession
            )
            return .success(servers)
        } catch {
            debugLog("[AnisetteServersManager] Server source failed ('\(serverSource)'): \(error.localizedDescription)")
            return .failure(error)
        }
    }

    private func fetchOptionalRemoteServersResult(
        serverSource: String?,
        timeoutInterval: TimeInterval,
        useEphemeralSession: Bool
    ) async -> Result<[Server], Error>? {
        guard let serverSource else { return nil }
        return await fetchRemoteServersResult(
            serverSource: serverSource,
            timeoutInterval: timeoutInterval,
            useEphemeralSession: useEphemeralSession
        )
    }

    private func fetchMergedRemoteServers(
        primarySource: String,
        timeoutInterval: TimeInterval = 4.0,
        useEphemeralSession: Bool = false
    ) async throws -> [Server] {
        let secondarySource = AnisetteServersManager.customSource
        let shouldFetchSecondary = Self.normalizeServerURLString(primarySource) != Self.normalizeServerURLString(secondarySource)
        let effectiveTimeout = min(timeoutInterval, 4.0)

        async let primaryResult = fetchRemoteServersResult(
            serverSource: primarySource,
            timeoutInterval: effectiveTimeout,
            useEphemeralSession: useEphemeralSession
        )
        async let secondaryResult = fetchOptionalRemoteServersResult(
            serverSource: shouldFetchSecondary ? secondarySource : nil,
            timeoutInterval: effectiveTimeout,
            useEphemeralSession: useEphemeralSession
        )

        let resolvedPrimary = await primaryResult
        let resolvedSecondary = await secondaryResult

        var primaryServers: [Server] = []
        var primaryError: Error?
        switch resolvedPrimary {
        case .success(let servers): primaryServers = servers
        case .failure(let error): primaryError = error
        }

        var secondaryServers: [Server] = []
        var secondaryError: Error?
        if let resolvedSecondary {
            switch resolvedSecondary {
            case .success(let servers): secondaryServers = servers
            case .failure(let error): secondaryError = error
            }
        }

        var merged: [Server] = []
        var seen = Set<String>()
        for server in primaryServers + secondaryServers {
            let trimmedAddress = server.address.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedAddress.isEmpty else { continue }
            let key = Self.normalizeServerURLString(trimmedAddress)
            if seen.insert(key).inserted {
                merged.append(Server(name: server.name, address: trimmedAddress))
            }
        }

        if merged.isEmpty {
            if let error = primaryError ?? secondaryError {
                throw error
            }
        }
        return merged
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
            config.allowsCellularAccess = true
            config.allowsExpensiveNetworkAccess = true
            config.allowsConstrainedNetworkAccess = true
            let session = URLSession(configuration: config)
            defer { session.finishTasksAndInvalidate() }
            (data, response) = try await session.data(for: request)
        } else {
            request.allowsCellularAccess = true
            request.allowsExpensiveNetworkAccess = true
            request.allowsConstrainedNetworkAccess = true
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
        request.allowsCellularAccess = true
        request.allowsExpensiveNetworkAccess = true
        request.allowsConstrainedNetworkAccess = true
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

        let remoteServers = try await fetchMergedRemoteServers(primarySource: sourceURL)
        let localItems = loadLocalServers()

        var mergedItems: [AnisetteServerItem] = []
        var remainingRemote = remoteServers

        for local in localItems {
            let normalizedLocal = Self.normalizeServerURLString(local.address)
            if let remoteIndex = remainingRemote.firstIndex(where: { Self.normalizeServerURLString($0.address) == normalizedLocal }) {
                let remote = remainingRemote.remove(at: remoteIndex)
                var updated = local
                updated.name = remote.name
                mergedItems.append(updated)
            }
        }

        for newRemote in remainingRemote {
            mergedItems.append(AnisetteServerItem(name: newRemote.name, address: newRemote.address, isHidden: false))
        }

        saveLocalServers(mergedItems)
        return mergedItems
    }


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
        let urls = [userFacingFileURL, privateBackupFileURL, rawImportedBackupFileURL]
        for fileURL in urls where fm.fileExists(atPath: fileURL.path) {
            try? fm.setAttributes(
                [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
                ofItemAtPath: fileURL.path
            )
        }
        let currentLocal = loadLocalServers()
        if !currentLocal.isEmpty,
           let encoded = try? Foundation.JSONEncoder().encode(currentLocal) {
            UserDefaults.standard.set(encoded, forKey: lockScreenLocalMirrorKey)
        }
    }

    public func ensureEmergencyBackupOnForegroundOpen() async {
        hardenExistingFilesForLockScreen()

        let now = Date().timeIntervalSince1970
        guard now - lastForegroundSyncAttemptTime >= 60 else { return }
        lastForegroundSyncAttemptTime = now

        await performDailySyncIfNeeded()
        hardenExistingFilesForLockScreen()
    }

    public func getAllCandidateServerURLsForPrebaking() -> [String] {
        var seen = Set<String>()
        var ordered: [String] = []

        func appendURL(_ raw: String) {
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
                ordered.append(trimmed)
            }
        }

        appendURL(UserDefaults.standard.menuAnisetteURL)
        for url in getActiveServerURLs() {
            appendURL(url)
        }
        if ordered.isEmpty {
            for item in loadLocalServers() {
                appendURL(item.address)
            }
        }
        if ordered.isEmpty {
            appendURL("https://ani.sidestore.io")
        }
        return ordered
    }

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

        let preferredCurrent = UserDefaults.standard.menuAnisetteURL
        appendCandidate(preferredCurrent)
        for url in getActiveServerURLs() {
            appendCandidate(url)
        }
        for backupItem in loadEmergencyBackupItems() where !backupItem.isHidden {
            appendCandidate(backupItem.address)
        }
        if result.isEmpty {
            for item in loadLocalServers() {
                appendCandidate(item.address)
            }
        }
        if result.isEmpty && !normalizedExcluded.contains(Self.normalizeServerURLString("https://ani.sidestore.io")) {
            appendCandidate("https://ani.sidestore.io")
        }

        return AnisetteConfigManager.shared.rankServersForHedgedV3Stream(
            result,
            preferredCurrentURL: preferredCurrent
        )
    }

    public func getRankedCandidateURLsForHedgedStream(excluding excludedURLs: Set<String> = []) -> [String] {
        return getCachedEmergencyCandidateURLs(excluding: excludedURLs)
    }

    public func fetchLiveEmergencyCandidateURLs(
        timeout: TimeInterval = 2.2,
        excluding excludedURLs: Set<String> = []
    ) async -> [String] {
        return getCachedEmergencyCandidateURLs(excluding: excludedURLs)
    }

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
            let fallbackHost = URL(string: trimmed)?.host ?? trimmed
            items.append(AnisetteServerItem(name: fallbackHost, address: trimmed, isHidden: false))
        }

        UserDefaults.standard.menuAnisetteURL = resolvedAddress
        saveLocalServers(items)
        UserDefaults.standard.menuAnisetteURL = resolvedAddress
        debugLog("[AnisetteServersManager] Promoted Apple-verified working server as current menuAnisetteURL: \(resolvedAddress)")
    }
}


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