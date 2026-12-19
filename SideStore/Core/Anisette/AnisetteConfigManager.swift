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

public struct ServerAnisetteIdentitySummary: Sendable, Equatable {
    public let normalizedServerURL: String
    public let identifier: UUID
    public let hasAdiBlob: Bool
    public let updatedAt: Date?
    public let lastAppleVerifiedAt: Date?
    public let temporaryCooldownUntil: Date?
    public let lastHealthCheckedAt: Date?

    public var isInAppleCooldown: Bool {
        guard let until = temporaryCooldownUntil else { return false }
        return until > Date()
    }

    public func isAdiOlderThan(_ maxAgeSeconds: TimeInterval) -> Bool {
        guard hasAdiBlob else { return true }
        guard let referenceDate = lastHealthCheckedAt ?? lastAppleVerifiedAt ?? updatedAt else {
            return true
        }
        return Date().timeIntervalSince(referenceDate) >= maxAgeSeconds
    }
}

public final class OvernightRefreshBudgetClock: @unchecked Sendable {
    public static let shared = OvernightRefreshBudgetClock()

    public static let defaultStage1HardCeilingSeconds: TimeInterval = 21.5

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
        var lastHealthCheckedAt: Date? = nil
    }

    private struct Payload: Codable {
        var identifier: String?
        var adiBlob: String?
        var isVaultAuthoritative: Bool?
        var activeServerKey: String?
        var perServerRecords: [String: ServerIdentityRecord]?
        var hasMigratedLegacySingleSlot: Bool?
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
        memoryCache = normalized
        return normalized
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
        var dirty = true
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
                    // Brand-new isolated compartment for this server — never overwrite another server's adi.pb!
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

            // Fallback when no server URL context exists yet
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
                rec.lastHealthCheckedAt = Date()
            } else if clearExistingBlobIfNil {
                if rec.adiBlob != nil {
                    rec.adiBlob = nil
                    changed = true
                }
                rec.lastHealthCheckedAt = nil
            }
            rec.updatedAt = Date()
            map[serverKey] = rec
            pruneRecordsIfNeeded(&map, protectedKey: serverKey)
            current.perServerRecords = map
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
            temporaryCooldownUntil: rec.temporaryCooldownUntil,
            lastHealthCheckedAt: rec.lastHealthCheckedAt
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
                    temporaryCooldownUntil: rec.temporaryCooldownUntil,
                    lastHealthCheckedAt: rec.lastHealthCheckedAt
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
        guard var rec = current.perServerRecords?[key] else { return }
        let now = Date()
        rec.lastAppleVerifiedAt = now
        rec.lastHealthCheckedAt = now
        rec.temporaryCooldownUntil = nil
        current.perServerRecords?[key] = rec
        persistUnlocked(current)
    }

    func markAdiHealthChecked(forServerURL rawServerURL: String) {
        guard let key = Self.normalizeServerKey(rawServerURL) else { return }
        lock.lock()
        defer { lock.unlock() }
        var current = loadUnlocked()
        guard var rec = current.perServerRecords?[key] else { return }
        let now = Date()
        rec.lastHealthCheckedAt = now
        rec.updatedAt = now
        current.perServerRecords?[key] = rec
        persistUnlocked(current)
    }

    func markAppleCooldown(forServerURL rawServerURL: String, durationSeconds: TimeInterval) {
        guard let key = Self.normalizeServerKey(rawServerURL) else { return }
        lock.lock()
        defer { lock.unlock() }
        var current = loadUnlocked()
        guard var rec = current.perServerRecords?[key] else { return }
        // Keep the precious adi.pb intact! Only deprioritize temporarily.
        rec.temporaryCooldownUntil = Date().addingTimeInterval(max(60, durationSeconds))
        current.perServerRecords?[key] = rec
        persistUnlocked(current)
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

    public nonisolated static let defaultAdiHealthCheckIntervalSeconds: TimeInterval = 3 * 24 * 60 * 60

    public nonisolated func markServerAppleVerified(_ serverURL: String) {
        OvernightAnisetteIdentityVault.shared.markAppleVerified(forServerURL: serverURL)
    }

    public nonisolated func markServerAdiHealthChecked(_ serverURL: String) {
        OvernightAnisetteIdentityVault.shared.markAdiHealthChecked(forServerURL: serverURL)
    }

    public nonisolated func needsForegroundAdiMaintenance(
        forServerURL serverURL: String,
        maxAgeSeconds: TimeInterval = AnisetteConfigManager.defaultAdiHealthCheckIntervalSeconds
    ) -> (needsAction: Bool, hasExistingBlob: Bool) {
        guard let summary = identitySummary(forServerURL: serverURL), summary.hasAdiBlob else {
            return (true, false)
        }
        return (summary.isAdiOlderThan(maxAgeSeconds), true)
    }

    public nonisolated func markServerAppleCooldown(_ serverURL: String, durationSeconds: TimeInterval = 1800) {
        OvernightAnisetteIdentityVault.shared.markAppleCooldown(forServerURL: serverURL, durationSeconds: durationSeconds)
    }

    public nonisolated static func normalizeServerKey(_ rawURL: String?) -> String? {
        return OvernightAnisetteIdentityVault.normalizeServerKey(rawURL)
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