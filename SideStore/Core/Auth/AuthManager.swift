//
//  AuthManager.swift
//  SideStore
//

@preconcurrency import UIKit
import Foundation
import Security
import SideSign
import CoreData

private final class AuthSessionTimeoutGate: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<ALTAppleAPISession, Error>?
    private var resolvedResult: Result<ALTAppleAPISession, Error>?

    func install(_ continuation: CheckedContinuation<ALTAppleAPISession, Error>) {
        var immediate: Result<ALTAppleAPISession, Error>?
        lock.withLock {
            if let existing = resolvedResult {
                immediate = existing
            } else {
                self.continuation = continuation
            }
        }
        if let immediate {
            continuation.resume(with: immediate)
        }
    }

    func resumeOnce(with result: Result<ALTAppleAPISession, Error>) {
        var cont: CheckedContinuation<ALTAppleAPISession, Error>?
        lock.withLock {
            guard resolvedResult == nil else { return }
            resolvedResult = result
            cont = continuation
            continuation = nil
        }
        cont?.resume(with: result)
    }
}

public final class AuthManager: @unchecked Sendable {
    public static let shared = AuthManager()
    
    private var portalProxy: DeveloperPortalProxyWithAuth {
        DeveloperPortalProxy.shared as! DeveloperPortalProxyWithAuth
    }
    
    private init() {
        Task { @MainActor [weak self] in
            if UIApplication.shared.isProtectedDataAvailable {
                self?.warmUpCredentialsCache()
            }
            NotificationCenter.default.addObserver(
                forName: UIApplication.protectedDataDidBecomeAvailableNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                self?.warmUpCredentialsCache()
            }
            NotificationCenter.default.addObserver(
                forName: UIApplication.willResignActiveNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                if UIApplication.shared.isProtectedDataAvailable {
                    self?.warmUpCredentialsCache()
                }
            }
        }
    }
    
    private var team: ALTTeam?
    private var session: ALTAppleAPISession?
    private let sessionTimestampLock = NSLock()
    private var lastSessionTimestamp: CFAbsoluteTime = 0

    private static let overnightKeychainService = "com.sidestore.auth.overnight.v1"
    private static let overnightKeychainLock = NSLock()
    private static var syncedOvernightValues: [String: String] = [:]
    private var cachedAppleID: String?
    private var cachedPassword: String?
    private var cachedAdsid: String?
    private var cachedXcodeToken: String?

    private static func encodeRaw<T: RawRepresentable>(_ value: T) -> String where T.RawValue: LosslessStringConvertible {
        String(value.rawValue)
    }

    private static func decodeRaw<T: RawRepresentable>(_ rawString: String) -> T? where T.RawValue: LosslessStringConvertible {
        guard let raw = T.RawValue(rawString) else { return nil }
        return T(rawValue: raw)
    }

    private static func saveOvernightKeychain(_ value: String?, account: String) {
        Self.overnightKeychainLock.withLock {
            let baseQuery: [String: Any] = [
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: Self.overnightKeychainService,
                kSecAttrAccount as String: account
            ]
            guard let value, !value.isEmpty, let data = value.data(using: .utf8) else {
                Self.syncedOvernightValues.removeValue(forKey: account)
                SecItemDelete(baseQuery as CFDictionary)
                return
            }
            if Self.syncedOvernightValues[account] == value {
                return
            }
            let updateAttrs: [String: Any] = [
                kSecValueData as String: data,
                kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            ]
            let updateStatus = SecItemUpdate(baseQuery as CFDictionary, updateAttrs as CFDictionary)
            if updateStatus == errSecItemNotFound {
                var addQuery = baseQuery
                addQuery[kSecValueData as String] = data
                addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
                if SecItemAdd(addQuery as CFDictionary, nil) == errSecSuccess {
                    Self.syncedOvernightValues[account] = value
                }
            } else if updateStatus == errSecSuccess {
                Self.syncedOvernightValues[account] = value
            }
        }
    }

    private static func loadOvernightKeychain(account: String) -> String? {
        Self.overnightKeychainLock.withLock {
            if let mem = Self.syncedOvernightValues[account], !mem.isEmpty {
                return mem
            }
            let query: [String: Any] = [
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: Self.overnightKeychainService,
                kSecAttrAccount as String: account,
                kSecReturnData as String: true,
                kSecMatchLimit as String: kSecMatchLimitOne
            ]
            var item: CFTypeRef?
            let status = SecItemCopyMatching(query as CFDictionary, &item)
            guard status == errSecSuccess,
                  let data = item as? Data,
                  let str = String(data: data, encoding: .utf8),
                  !str.isEmpty else {
                return nil
            }
            Self.syncedOvernightValues[account] = str
            return str
        }
    }

    private static func saveOvernightTeam(_ team: ALTTeam) {
        Self.saveOvernightKeychain(team.identifier, account: "activeTeamID")
        Self.saveOvernightKeychain(team.name, account: "activeTeamName")
        Self.saveOvernightKeychain(Self.encodeRaw(team.type), account: "activeTeamType")
    }

    private static func loadOvernightTeam() -> ALTTeam? {
        guard let id = Self.loadOvernightKeychain(account: "activeTeamID"),
              let name = Self.loadOvernightKeychain(account: "activeTeamName"),
              let typeRaw = Self.loadOvernightKeychain(account: "activeTeamType"),
              let teamType: ALTTeamType = Self.decodeRaw(typeRaw) else {
            return nil
        }
        return ALTTeam(identifier: id, name: name, type: teamType)
    }

    private static func clearAllOvernightKeychain() {
        Self.overnightKeychainLock.withLock {
            Self.syncedOvernightValues.removeAll()
            let query: [String: Any] = [
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: Self.overnightKeychainService
            ]
            SecItemDelete(query as CFDictionary)
        }
    }

    public var isAuthenticated: Bool {
        let hasEmail = self.currentAppleID != nil
        let hasPassword = self.password != nil
        let hasToken = self.xcodeToken != nil
        return hasEmail && (hasPassword || hasToken)
    }
    
    public var currentAppleID: String? {
        get {
            if let val = Keychain.shared.appleIDEmailAddress, !val.isEmpty {
                self.sessionTimestampLock.withLock { self.cachedAppleID = val }
                Self.saveOvernightKeychain(val, account: "appleID")
                return val
            }
            if let mem = self.sessionTimestampLock.withLock({ self.cachedAppleID }), !mem.isEmpty {
                return mem
            }
            if let overnight = Self.loadOvernightKeychain(account: "appleID") {
                self.sessionTimestampLock.withLock { self.cachedAppleID = overnight }
                return overnight
            }
            return nil
        }
        set {
            self.sessionTimestampLock.withLock { self.cachedAppleID = newValue }
            Self.saveOvernightKeychain(newValue, account: "appleID")
            Keychain.shared.appleIDEmailAddress = newValue
        }
    }
    
    public var password: String? {
        get {
            if let val = Keychain.shared.appleIDPassword, !val.isEmpty {
                self.sessionTimestampLock.withLock { self.cachedPassword = val }
                Self.saveOvernightKeychain(val, account: "password")
                return val
            }
            if let mem = self.sessionTimestampLock.withLock({ self.cachedPassword }), !mem.isEmpty {
                return mem
            }
            if let overnight = Self.loadOvernightKeychain(account: "password") {
                self.sessionTimestampLock.withLock { self.cachedPassword = overnight }
                return overnight
            }
            return nil
        }
        set {
            self.sessionTimestampLock.withLock { self.cachedPassword = newValue }
            Self.saveOvernightKeychain(newValue, account: "password")
            Keychain.shared.appleIDPassword = newValue
        }
    }
    
    public var adsid: String? {
        get {
            if let val = Keychain.shared.appleIDAdsid, !val.isEmpty {
                self.sessionTimestampLock.withLock { self.cachedAdsid = val }
                Self.saveOvernightKeychain(val, account: "adsid")
                return val
            }
            if let mem = self.sessionTimestampLock.withLock({ self.cachedAdsid }), !mem.isEmpty {
                return mem
            }
            if let overnight = Self.loadOvernightKeychain(account: "adsid") {
                self.sessionTimestampLock.withLock { self.cachedAdsid = overnight }
                return overnight
            }
            return nil
        }
        set {
            self.sessionTimestampLock.withLock { self.cachedAdsid = newValue }
            Self.saveOvernightKeychain(newValue, account: "adsid")
            Keychain.shared.appleIDAdsid = newValue
        }
    }
    
    public var xcodeToken: String? {
        get {
            if let val = Keychain.shared.appleIDXcodeToken, !val.isEmpty {
                self.sessionTimestampLock.withLock { self.cachedXcodeToken = val }
                Self.saveOvernightKeychain(val, account: "xcodeToken")
                return val
            }
            if let mem = self.sessionTimestampLock.withLock({ self.cachedXcodeToken }), !mem.isEmpty {
                return mem
            }
            if let overnight = Self.loadOvernightKeychain(account: "xcodeToken") {
                self.sessionTimestampLock.withLock { self.cachedXcodeToken = overnight }
                return overnight
            }
            return nil
        }
        set {
            self.sessionTimestampLock.withLock { self.cachedXcodeToken = newValue }
            Self.saveOvernightKeychain(newValue, account: "xcodeToken")
            Keychain.shared.appleIDXcodeToken = newValue
        }
    }
    
    public var hasStoredPassword: Bool {
        return self.password != nil
    }
    
    public var hasStoredXcodeToken: Bool {
        return self.xcodeToken != nil
    }
    
    public func signOut(
        keepCertificate: Bool = false,
        keepAnisetteData: Bool = true,
        keepAnisetteHeaders: Bool = true,
        keepSideSignHeaders: Bool = true
    ) async {
        self.session = nil
        self.team = nil
        self.sessionTimestampLock.withLock {
            self.lastSessionTimestamp = 0
            self.cachedAppleID = nil
            self.cachedPassword = nil
            self.cachedAdsid = nil
            self.cachedXcodeToken = nil
        }
        Self.clearAllOvernightKeychain()
        if !keepCertificate {
            debugLog("[AuthManager] Clearing signing certificate in cert manager and keychain.")
            CertificateManager.shared.clearActiveCertificate()
            debugLog("[AuthManager] Cleared signing certificate in cert manager and keychain.")

        } else {
            debugLog("[AuthManager] Preserved signing certificate in cert manager and keychain.")
        }
        debugLog("[AuthManager] Clearing account and team info in database.")
        await DatabaseManager.shared.deactivateActiveAccountAndTeam()
        debugLog("[AuthManager] Cleared account and team info in database.")

        debugLog("[AuthManager] Clearing sign-in info from keychain.")
        Keychain.shared.clearSignInInfo(keepAnisetteData: keepAnisetteData)
        debugLog("[AuthManager] Cleared sign-in info from keychain.")

        if !keepAnisetteHeaders {
            debugLog("[AuthManager] Resetting Anisette header customizations to defaults.")
            AnisetteConfigManager.shared.resetToDefaults()
        }

        if !keepSideSignHeaders {
            debugLog("[AuthManager] Resetting SideSign header customizations to defaults.")
            SideSignConfigManager.shared.resetToDefaults()
        }

        AnisetteDataManager.shared.clearCache()
    }
    
    @discardableResult
    public func getAuthenticatedSession() async throws -> ALTAppleAPISession {
        return try await TaskChainCoalescer.shared.coalesce(key: "apple_auth_session") {
            guard let adsid = self.adsid,
                  let xcodeToken = self.xcodeToken else
            {
                debugLog("[AuthManager] No stored tokens found.")
                throw OperationError.notAuthenticated
            }

            let shouldRefreshAnisetteCache = self.sessionTimestampLock.withLock {
                let now = CFAbsoluteTimeGetCurrent()
                let maxAge: CFAbsoluteTime = AutomatedExecutionScope.hasActiveAutomatedSession ? 35.0 : 60.0
                return (self.lastSessionTimestamp == 0) || (now - self.lastSessionTimestamp > maxAge)
            }
            if shouldRefreshAnisetteCache {
                debugLog("[AuthManager] Clearing stale SideSign cache before creating Apple API session.")
                AnisetteDataManager.shared.clearCache()
            }

            let anisetteData = try await AnisetteProvider.fetch()
            let xcodeVersion = await AnisetteConfigManager.shared.resolvedXcodeVersion()
            
            let session = ALTAppleAPISession(
                dsid: adsid,
                authToken: xcodeToken,
                anisetteData: anisetteData,
                xcodeVersion: xcodeVersion
            )
            self.session = session
            self.sessionTimestampLock.withLock {
                self.lastSessionTimestamp = CFAbsoluteTimeGetCurrent()
            }
            return session
        }
    }

    private static let overnightPrepLock = NSLock()
    private static var lastOvernightPrepTimestamp: CFAbsoluteTime = 0

    public func warmUpCredentialsCache() {
        _ = self.currentAppleID
        _ = self.password
        _ = self.adsid
        _ = self.xcodeToken
        if let activeCert = CertificateManager.shared.activeCertificate {
            CertificateManager.shared.backupActiveCertificateForOvernight(activeCert)
        } else if let loaded = try? CertificateManager.shared.loadActiveCertificate() {
            CertificateManager.shared.backupActiveCertificateForOvernight(loaded)
        }

        Task { @MainActor in
            guard UIApplication.shared.isProtectedDataAvailable else { return }
            if self.adsid != nil {
                Task {
                    _ = try? await self.getAuthenticatedTeam()
                }
            }
            let shouldRunPrep = Self.overnightPrepLock.withLock {
                let now = CFAbsoluteTimeGetCurrent()
                guard now - Self.lastOvernightPrepTimestamp > 900.0 else { return false }
                Self.lastOvernightPrepTimestamp = now
                return true
            }
            guard shouldRunPrep else { return }

            Task.detached(priority: .utility) {
                Self.upgradeAppKeychainForOvernightAccess()
                Self.normalizeSandboxFileProtectionForOvernightAccess()
            }
        }
    }

    private static func upgradeAppKeychainForOvernightAccess() {
        let secClasses: [CFString] = [
            kSecClassGenericPassword,
            kSecClassInternetPassword,
            kSecClassCertificate,
            kSecClassKey,
            kSecClassIdentity
        ]
        let whenUnlocked = kSecAttrAccessibleWhenUnlocked as String
        let whenUnlockedDeviceOnly = kSecAttrAccessibleWhenUnlockedThisDeviceOnly as String

        for secClass in secClasses {
            let query: [String: Any] = [
                kSecClass as String: secClass,
                kSecMatchLimit as String: kSecMatchLimitAll,
                kSecReturnAttributes as String: true
            ]
            var result: CFTypeRef?
            guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
                  let items = result as? [[String: Any]] else {
                continue
            }

            for item in items {
                guard let accessible = item[kSecAttrAccessible as String] as? String else { continue }
                let targetAccessible: CFString
                if accessible == whenUnlocked {
                    targetAccessible = kSecAttrAccessibleAfterFirstUnlock
                } else if accessible == whenUnlockedDeviceOnly {
                    targetAccessible = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
                } else {
                    continue
                }

                var matchQuery: [String: Any] = [
                    kSecClass as String: secClass
                ]
                let idKeys: [CFString] = [
                    kSecAttrService,
                    kSecAttrAccount,
                    kSecAttrAccessGroup,
                    kSecAttrServer,
                    kSecAttrLabel,
                    kSecAttrApplicationLabel,
                    kSecAttrApplicationTag,
                    kSecAttrSerialNumber
                ]
                for key in idKeys {
                    if let val = item[key as String] {
                        matchQuery[key as String] = val
                    }
                }

                let attributesToUpdate: [String: Any] = [
                    kSecAttrAccessible as String: targetAccessible
                ]
                SecItemUpdate(matchQuery as CFDictionary, attributesToUpdate as CFDictionary)
            }
        }
    }

    private static func normalizeSandboxFileProtectionForOvernightAccess() {
        let fm = FileManager.default
        let searchDomains: [FileManager.SearchPathDirectory] = [
            .documentDirectory,
            .applicationSupportDirectory,
            .libraryDirectory
        ]
        var roots = searchDomains.compactMap { fm.urls(for: $0, in: .userDomainMask).first }

        if let appGroups = Bundle.main.object(forInfoDictionaryKey: "ALTAppGroups") as? [String] {
            for groupID in appGroups {
                if let groupURL = fm.containerURL(forSecurityApplicationGroupIdentifier: groupID) {
                    roots.append(groupURL)
                }
            }
        }
        if let singleGroup = Bundle.main.object(forInfoDictionaryKey: "ALTAppGroup") as? String,
           let groupURL = fm.containerURL(forSecurityApplicationGroupIdentifier: singleGroup) {
            roots.append(groupURL)
        }

        for root in roots {
            try? fm.setAttributes(
                [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
                ofItemAtPath: root.path
            )
            guard let enumerator = fm.enumerator(
                at: root,
                includingPropertiesForKeys: [.fileProtectionKey],
                options: [.skipsPackageDescendants]
            ) else {
                continue
            }

            for case let fileURL as URL in enumerator {
                let protection = (try? fileURL.resourceValues(forKeys: [.fileProtectionKey]))?.fileProtection
                if protection == .complete || protection == .completeUnlessOpen {
                    try? fm.setAttributes(
                        [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
                        ofItemAtPath: fileURL.path
                    )
                }
                if fileURL.pathExtension.lowercased() == "app",
                   let appEnum = fm.enumerator(at: fileURL, includingPropertiesForKeys: [.fileProtectionKey]) {
                    for case let innerURL as URL in appEnum {
                        let innerProt = (try? innerURL.resourceValues(forKeys: [.fileProtectionKey]))?.fileProtection
                        if innerProt == .complete || innerProt == .completeUnlessOpen {
                            try? fm.setAttributes(
                                [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
                                ofItemAtPath: innerURL.path
                            )
                        }
                    }
                }
            }
        }
    }

    @discardableResult
    public func recoverFromExpiredSession() async throws -> ALTAppleAPISession {
        return try await TaskChainCoalescer.shared.coalesce(key: "apple_auth_session_recovery") {
            debugLog("[AuthManager] Recovering from expired Apple API session...")
            let previousToken = self.xcodeToken
            self.session = nil
            self.sessionTimestampLock.withLock {
                self.lastSessionTimestamp = 0
            }
            AnisetteDataManager.shared.clearCache()
            await AnisetteProvider.invalidateHotCache()

            var activeAnisetteData = try await AnisetteProvider.fetch()
            let xcodeVersion = await AnisetteConfigManager.shared.resolvedXcodeVersion()
            var renewalError: Error?

            let isAutomated = AutomatedExecutionScope.hasActiveAutomatedSession
            let canAttemptSRPRenewal = !isAutomated || OvernightRefreshBudgetClock.shared.hasAtLeast(4.5)

            if canAttemptSRPRenewal,
               let appleID = self.currentAppleID?.trimmingCharacters(in: .whitespacesAndNewlines),
               !appleID.isEmpty,
               let password = self.password,
               !password.isEmpty
            {
                var excludedRejectedServers = Set<String>()
                var srpAttempt = 0
                let maxSRPAttempts = (UserDefaults.standard.useOnDeviceAnisette || UserDefaults.standard.disableAnisetteRotation) ? 1 : 3

                while srpAttempt < maxSRPAttempts {
                    if srpAttempt > 0 && isAutomated && !OvernightRefreshBudgetClock.shared.hasAtLeast(4.5) {
                        break
                    }
                    let currentOTP = activeAnisetteData
                    do {
                        let srpTimeoutSeconds: TimeInterval = isAutomated
                            ? OvernightRefreshBudgetClock.shared.clampedTimeout(ideal: 9.0, minimum: 3.5, reserveAfter: 3.8)
                            : 12.0
                        let timeoutGate = AuthSessionTimeoutGate()
                        let signInWorker = Task {
                            do {
                                let (_, session) = try await self.signIn(
                                    appleID: appleID,
                                    password: password,
                                    anisetteData: currentOTP,
                                    xcodeVersion: xcodeVersion,
                                    verificationHandler: nil
                                )
                                timeoutGate.resumeOnce(with: .success(session))
                            } catch {
                                timeoutGate.resumeOnce(with: .failure(error))
                            }
                        }
                        let timerTask = Task {
                            try? await Task.sleep(nanoseconds: UInt64(srpTimeoutSeconds * 1_000_000_000))
                            guard !Task.isCancelled else { return }
                            let timeoutErr = NSError(
                                domain: NSURLErrorDomain,
                                code: NSURLErrorTimedOut,
                                userInfo: [NSLocalizedDescriptionKey: "Apple ID session renewal timed out after \(String(format: "%.1f", srpTimeoutSeconds))s."]
                            )
                            timeoutGate.resumeOnce(with: .failure(timeoutErr))
                            signInWorker.cancel()
                        }
                        defer {
                            signInWorker.cancel()
                            timerTask.cancel()
                        }

                        let renewedSession = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<ALTAppleAPISession, Error>) in
                            timeoutGate.install(continuation)
                        }
                        await AnisetteProvider.confirmDispatchedServerApprovedByApple()
                        self.adsid = renewedSession.dsid
                        self.xcodeToken = renewedSession.authToken
                        self.session = renewedSession
                        self.sessionTimestampLock.withLock {
                            self.lastSessionTimestamp = CFAbsoluteTimeGetCurrent()
                        }
                        debugLog("[AuthManager] Silently renewed expired Apple API session token successfully (attempt #\(srpAttempt + 1)).")
                        return renewedSession
                    } catch {
                        if Task.isCancelled {
                            throw CancellationError()
                        }
                        renewalError = error
                        debugLog("[AuthManager] Silent Apple ID token renewal attempt #\(srpAttempt + 1) failed (\(error)).")
                        let nsErr = error as NSError
                        let isSRPTimeout = (nsErr.domain == NSURLErrorDomain && nsErr.code == NSURLErrorTimedOut)
                        let isAnisetteRejected = AnisetteProvider.isAppleAnisetteRejectionError(error)

                        guard !UserDefaults.standard.useOnDeviceAnisette,
                              !UserDefaults.standard.disableAnisetteRotation,
                              (isAnisetteRejected || isSRPTimeout),
                              srpAttempt + 1 < maxSRPAttempts else {
                            if isAnisetteRejected {
                                throw error
                            }
                            break
                        }

                        if let rejectedURL = await AnisetteProvider.lastDispatchedServerURL() {
                            excludedRejectedServers.insert(rejectedURL)
                            if isAnisetteRejected {
                                await AnisetteProvider.quarantineAppleRejectedServer(
                                    rejectedURL,
                                    ttl: 1_800,
                                    rejectedSlot: srpAttempt == 0 ? .primary : .backup
                                )
                            } else {
                                await AnisetteProvider.invalidateHotCache()
                            }
                        }
                        let nextSlot: GoldenAnisetteSlot = isAnisetteRejected ? ((srpAttempt == 0) ? .backup : .primary) : .primary
                        guard let backupCandidate = await AnisetteProvider.nextHedgedStreamCandidate(
                            preferredSlot: nextSlot,
                            excluding: excludedRejectedServers,
                            forceFreshIdentity: isAnisetteRejected && srpAttempt >= 1,
                            maxWait: 4.5
                        ) else {
                            throw error
                        }
                        activeAnisetteData = backupCandidate.data
                        srpAttempt += 1
                    }
                }
            }

            guard let adsid = self.adsid,
                  let xcodeToken = self.xcodeToken,
                  xcodeToken != previousToken else
            {
                throw renewalError ?? OperationError.notAuthenticated
            }

            let rebuiltSession = ALTAppleAPISession(
                dsid: adsid,
                authToken: xcodeToken,
                anisetteData: activeAnisetteData,
                xcodeVersion: xcodeVersion
            )
            self.session = rebuiltSession
            self.sessionTimestampLock.withLock {
                self.lastSessionTimestamp = CFAbsoluteTimeGetCurrent()
            }
            return rebuiltSession
        }
    }

    public func getAuthenticatedTeam() async throws -> ALTTeam {
        if let cached = self.sessionTimestampLock.withLock({ self.team }) {
            return cached
        }
        
        let team = try await self.resolveActiveTeam()
        self.sessionTimestampLock.withLock { self.team = team }
        Self.saveOvernightTeam(team)
        return team
    }

    private func resolveActiveTeam() async throws -> ALTTeam {
        if DatabaseManager.shared.isStarted {
            do {
                let dbResolved = try await DatabaseManager.shared.persistentContainer.performBackgroundTask { context -> ALTTeam in
                    guard let dbTeam = DatabaseManager.shared.activeTeam(in: context) else {
                        throw OperationError.notAuthenticated
                    }
                    return ALTTeam(identifier: dbTeam.identifier, name: dbTeam.name, type: dbTeam.type)
                }
                Self.saveOvernightTeam(dbResolved)
                return dbResolved
            } catch {
                if let overnightTeam = Self.loadOvernightTeam(), self.adsid != nil {
                    debugLog("[AuthManager] Recovered active ALTTeam '\(overnightTeam.identifier)' from OvernightKeychain while CoreData unavailable (\(error)).")
                    return overnightTeam
                }
                throw error
            }
        }

        if let overnightTeam = Self.loadOvernightTeam(), self.adsid != nil {
            debugLog("[AuthManager] Loaded active ALTTeam '\(overnightTeam.identifier)' from OvernightKeychain before DatabaseManager start.")
            return overnightTeam
        }

        return try await DatabaseManager.shared.persistentContainer.performBackgroundTask { context in
            guard let dbTeam = DatabaseManager.shared.activeTeam(in: context) else {
                throw OperationError.notAuthenticated
            }
            let resolved = ALTTeam(identifier: dbTeam.identifier, name: dbTeam.name, type: dbTeam.type)
            Self.saveOvernightTeam(resolved)
            return resolved
        }
    }
    
    @discardableResult
    func signIn(
        presentingViewController: UIViewController? = nil,
        skipDeviceRegistration: Bool = false,
        skipCertificateProvisioning: Bool = false,
        skipResign: Bool = false,
        skipHowTos: Bool = false
    ) async throws -> SignInResult {
        let dbBackgroundContext = DatabaseManager.shared.persistentContainer.newBackgroundContext()
        let signInFlowHandler = SignInFlowHandler(presentingViewController: presentingViewController)
        let context = StandaloneOperationContext(
            steps: .signIn,
            dbBackgroundContext: dbBackgroundContext
        )
        
        let signInOperation = try SignInOperation(
            context: context,
            signInHandler: signInFlowHandler,
            anisetteServerHandler: signInFlowHandler,
            skipDeviceRegistration: skipDeviceRegistration,
            skipCertificateProvisioning: skipCertificateProvisioning,
            skipResign: skipResign,
            skipHowTos: skipHowTos
        )
        let result = try await signInOperation.execute()
        self.sessionTimestampLock.withLock {
            self.team = result.team
            self.session = result.session
        }
        Self.saveOvernightTeam(result.team)
        self.sessionTimestampLock.withLock {
            self.lastSessionTimestamp = CFAbsoluteTimeGetCurrent()
        }
        self.warmUpCredentialsCache()
        return result
    }
    
    
    public func signIn(appleID: String, 
                       password: String, 
                       anisetteData: ALTAnisetteData, 
                       xcodeVersion: String, 
                       machinePassword: String? = nil,
                       accountRepairHandler: DeveloperPortal.AccountRepairHandler = DeveloperPortal.defaultAccountRepairHandler,
                       verificationHandler: DeveloperPortal.VerificationHandler?) async throws -> (ALTAccount, ALTAppleAPISession) 
    {
        return try await self.portalProxy.signIn(
            appleID: appleID, 
            password: password, 
            anisetteData: anisetteData, 
            xcodeVersion: xcodeVersion, 
            machinePassword: machinePassword,
            accountRepairHandler: accountRepairHandler, 
            verificationHandler: verificationHandler
        )
    }
}

fileprivate extension DatabaseManager {
    func deactivateActiveAccountAndTeam() async {
        guard self.isStarted else {
            debugLog("[AuthManager] DatabaseManager is not started. Skipping CoreData active account/team deactivation.")
            return
        }
        let bgContext = self.persistentContainer.newBackgroundContext()
        await bgContext.perform {
            if let account = self.activeAccount(in: bgContext) {
                account.isActiveAccount = false
            }
            if let team = self.activeTeam(in: bgContext) {
                team.isActiveTeam = false
            }

            do {
                try bgContext.save()
            } catch {
                debugLog("[AuthManager] Failed to save CoreData context when deactivating active account and team: \(error)")
            }
        }
        
        await self.viewContext.perform {
            self.viewContext.processPendingChanges()
            self.viewContext.refreshAllObjects()
        }
    }
}