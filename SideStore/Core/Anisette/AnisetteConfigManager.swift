//  AnisetteConfigManager.swift
//  SideStore
//
//  Created by Magesh K on 31/7/26.
//  Copyright © 2026 SideStore. All rights reserved.
//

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

private final class OvernightAnisetteIdentityVault: @unchecked Sendable {
    static let shared = OvernightAnisetteIdentityVault()

    private struct Payload: Codable {
        var identifier: String?
        var adiBlob: String?
        var serverAdiBlobs: [String: String]?
        var migratedLegacyHost: String?
        var isVaultAuthoritative: Bool?
    }

    static func serverVaultKey(for url: URL?) -> String? {
        guard let url,
              let host = url.host?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
              !host.isEmpty else {
            return nil
        }
        if let port = url.port, port != 80 && port != 443 {
            return "\(host):\(port)"
        }
        return host
    }

    private let lock = NSLock()
    private var memoryCache: Payload?

    private var vaultURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("SideStore", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(
                at: dir,
                withIntermediateDirectories: true,
                attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication]
            )
        }
        return dir.appendingPathComponent("anisette-identity-vault.json")
    }

    private func loadUnlocked() -> Payload {
        if let cached = memoryCache {
            return cached
        }
        guard let data = try? Data(contentsOf: vaultURL),
              let decoded = try? Foundation.JSONDecoder().decode(Payload.self, from: data) else {
            let empty = Payload()
            memoryCache = empty
            return empty
        }
        memoryCache = decoded
        return decoded
    }

    private func persistUnlocked(_ payload: Payload) {
        memoryCache = payload
        guard let data = try? Foundation.JSONEncoder().encode(payload) else { return }
        try? data.write(to: vaultURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    func readIdentifier(keychainValue: String?) -> String? {
        var healKeychainTo: String?
        let resolved: String? = {
            lock.lock()
            defer { lock.unlock() }
            var current = loadUnlocked()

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
        var shouldClearKeychainBlob = false
        lock.lock()
        var current = loadUnlocked()
        let idChanged = (current.identifier != newValue)
        guard idChanged || current.isVaultAuthoritative != true else {
            lock.unlock()
            return
        }
        if idChanged {
            current.adiBlob = nil
            current.serverAdiBlobs = nil
            current.migratedLegacyHost = nil
            shouldClearKeychainBlob = true
        }
        current.identifier = newValue
        current.isVaultAuthoritative = true
        persistUnlocked(current)
        lock.unlock()

        if shouldClearKeychainBlob {
            Keychain.shared.adiPb = nil
        }
    }

Mục 2: Đảm bảo writeAdiBlob(nil) dọn sạch luôn cả serverAdiBlobs và migratedLegacyHost trong Vault

    func readAdiBlob(keychainValue: String?) -> String? {
        var healKeychainTo: String?
        let resolved: String? = {
            lock.lock()
            defer { lock.unlock() }
            var current = loadUnlocked()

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
        let hasPerServerBlobs = (newValue == nil && (current.serverAdiBlobs?.isEmpty == false || current.migratedLegacyHost != nil))
        guard current.adiBlob != newValue || hasPerServerBlobs || current.isVaultAuthoritative != true else { return }
        current.adiBlob = newValue
        if newValue == nil {
            current.serverAdiBlobs = nil
            current.migratedLegacyHost = nil
        }
        current.isVaultAuthoritative = true
        persistUnlocked(current)
    }

Mục 3: Trong atomicCommit, nếu UUID thiết bị thay đổi thì dọn sạch serverAdiBlobs cũ của các máy chủ khác trước khi ghi adi.pb mới

    func atomicSnapshot(
        keychainIdentifier: String?,
        keychainAdiBlob: String?,
        serverURL: URL? = nil
    ) -> (identifier: UUID, adiBlob: Data?) {
        var generatedNewIdString: String?
        var healId: String?
        var healBlob: String?
        let serverKey = Self.serverVaultKey(for: serverURL)
        let defaultSelectedKey = Self.serverVaultKey(for: UserDefaults.standard.selectedAnisetteURL)

        let pair: (UUID, Data?) = {
            lock.lock()
            defer { lock.unlock() }
            var current = loadUnlocked()
            var dirty = false

            let rawId: String?
            if let vId = current.identifier, !vId.isEmpty {
                rawId = vId
                if let kcId = keychainIdentifier, kcId != vId {
                    healId = vId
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
                generatedNewIdString = fresh.uuidString
                dirty = true
                resolvedUUID = fresh
            }

            let rawBlobString: String?
            if let serverKey {
                if let storedForServer = current.serverAdiBlobs?[serverKey] {
                    // Chuỗi rỗng "" là dấu hiệu đã xóa adi.pb cũ sau lỗi -22410 để ép cấp mới sạch 100%
                    rawBlobString = storedForServer.isEmpty ? nil : storedForServer
                } else if current.migratedLegacyHost == nil,
                          serverKey == defaultSelectedKey,
                          let legacyBlob = (current.adiBlob?.isEmpty == false ? current.adiBlob : keychainAdiBlob),
                          !legacyBlob.isEmpty {
                    var map = current.serverAdiBlobs ?? [:]
                    map[serverKey] = legacyBlob
                    current.serverAdiBlobs = map
                    current.migratedLegacyHost = serverKey
                    if current.adiBlob != legacyBlob {
                        current.adiBlob = legacyBlob
                    }
                    dirty = true
                    rawBlobString = legacyBlob
                } else {
                    // Máy chủ khác chưa từng cấp phát -> trả nil để cấp adi.pb riêng, tuyệt đối không dùng chéo adi.pb của máy chủ khác
                    rawBlobString = nil
                }
            } else {
                if let vBlob = current.adiBlob, !vBlob.isEmpty {
                    rawBlobString = vBlob
                    if let kcBlob = keychainAdiBlob, kcBlob != vBlob {
                        healBlob = vBlob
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

        if let newId = generatedNewIdString {
            Keychain.shared.identifier = newId
        } else if let targetId = healId {
            Keychain.shared.identifier = targetId
        }
        if let targetBlob = healBlob {
            Keychain.shared.adiPb = targetBlob
        }
        return pair
    }

    func atomicCommit(
        identifier: UUID,
        newAdiBlob: Data?,
        serverURL: URL? = nil,
        clearExistingBlobIfNil: Bool
    ) {
        let idStr = identifier.uuidString
        let encodedBlob = newAdiBlob?.base64EncodedString()
        let serverKey = Self.serverVaultKey(for: serverURL)
        var finalBlobToSync: String?
        var shouldSyncBlob = false

        lock.lock()
        var current = loadUnlocked()
        var changed = false

        if current.identifier != idStr {
            if let oldId = current.identifier, !oldId.isEmpty {
                current.adiBlob = nil
                current.serverAdiBlobs = nil
                current.migratedLegacyHost = nil
            }
            current.identifier = idStr
            changed = true
        }

Mục 4: Thêm hàm clearAllIdentity() trong Vault và clearStoredIdentity() trong AnisetteConfigManager để khi signOut(keepAnisetteData: false) không bị Vault bơm ngược UUID/adi.pb cũ trở lại Keychain

        if let serverKey {
            var map = current.serverAdiBlobs ?? [:]
            if let blobStr = encodedBlob {
                if map[serverKey] != blobStr {
                    map[serverKey] = blobStr
                    current.serverAdiBlobs = map
                    changed = true
                }
                if current.migratedLegacyHost == nil {
                    current.migratedLegacyHost = serverKey
                    changed = true
                }
                if current.adiBlob != blobStr {
                    current.adiBlob = blobStr
                    changed = true
                }
                finalBlobToSync = blobStr
                shouldSyncBlob = true
            } else if clearExistingBlobIfNil {
                if map[serverKey] != "" {
                    map[serverKey] = ""
                    current.serverAdiBlobs = map
                    changed = true
                }
                if current.migratedLegacyHost == serverKey && current.adiBlob != nil {
                    current.adiBlob = nil
                    changed = true
                    finalBlobToSync = nil
                    shouldSyncBlob = true
                }
            }
        } else {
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

        Keychain.shared.identifier = idStr
        if shouldSyncBlob {
            Keychain.shared.adiPb = finalBlobToSync
        }
    }

    @discardableResult
    func invalidateServerAdiBlob(for serverURL: URL?) -> Bool {
        guard let serverKey = Self.serverVaultKey(for: serverURL) else { return false }
        var shouldClearKeychainBlob = false
        let hadNonEmptyBlob: Bool = {
            lock.lock()
            defer { lock.unlock() }
            var current = loadUnlocked()
            var map = current.serverAdiBlobs ?? [:]
            let existing = map[serverKey]
            let wasNonEmpty = (existing?.isEmpty == false)
                || (existing == nil && current.migratedLegacyHost == nil && current.adiBlob?.isEmpty == false)

            if map[serverKey] != "" {
                map[serverKey] = ""
                current.serverAdiBlobs = map
                if current.migratedLegacyHost == serverKey && current.adiBlob != nil {
                    current.adiBlob = nil
                    shouldClearKeychainBlob = true
                }
                current.isVaultAuthoritative = true
                persistUnlocked(current)
            }
            return wasNonEmpty
        }()

        if shouldClearKeychainBlob {
            Keychain.shared.adiPb = nil
        }
        return hadNonEmptyBlob
    }

    func clearAllIdentity() {
        lock.lock()
        memoryCache = Payload(
            identifier: nil,
            adiBlob: nil,
            serverAdiBlobs: nil,
            migratedLegacyHost: nil,
            isVaultAuthoritative: true
        )
        try? FileManager.default.removeItem(at: vaultURL)
        lock.unlock()

        Keychain.shared.identifier = nil
        Keychain.shared.adiPb = nil
        UserDefaults.standard.removeObject(forKey: "SideStore.LastAppleVerifiedAnisetteURL")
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

Mục 5: Expose hàm clearStoredIdentity() ra ngoài AnisetteConfigManager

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

    public nonisolated func currentIdentitySnapshot(for serverURL: URL? = nil) -> (identifier: UUID, adiBlob: Data?) {
        return OvernightAnisetteIdentityVault.shared.atomicSnapshot(
            keychainIdentifier: Keychain.shared.identifier,
            keychainAdiBlob: Keychain.shared.adiPb,
            serverURL: serverURL
        )
    }

    public nonisolated func commitIdentity(
        identifier: UUID,
        newAdiBlob: Data?,
        for serverURL: URL? = nil,
        clearExistingBlobIfNil: Bool = false
    ) {
        OvernightAnisetteIdentityVault.shared.atomicCommit(
            identifier: identifier,
            newAdiBlob: newAdiBlob,
            serverURL: serverURL,
            clearExistingBlobIfNil: clearExistingBlobIfNil
        )
    }

    @discardableResult
    public nonisolated func invalidateAdiBlob(for serverURL: URL?) -> Bool {
        return OvernightAnisetteIdentityVault.shared.invalidateServerAdiBlob(for: serverURL)
    }

    public nonisolated func clearStoredIdentity() {
        OvernightAnisetteIdentityVault.shared.clearAllIdentity()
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
        
        // Flexible decoding supporting both camelCase and snake_case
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