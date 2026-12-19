//
//  AuthManager.swift
//  SideStore
//
//  Created by Magesh K on 1/8/26.
//  Copyright © 2026 SideStore. All rights reserved.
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

    // Bộ đệm RAM + Keychain AfterFirstUnlockThisDeviceOnly để đọc an toàn 100% lúc 6h sáng dù màn hình khóa cứng hay cold-boot qua đêm
    private static let overnightKeychainService = "com.sidestore.auth.overnight.v1"
    private var cachedAppleID: String?
    private var cachedPassword: String?
    private var cachedAdsid: String?
    private var cachedXcodeToken: String?

    private static func saveOvernightKeychain(_ value: String?, account: String) {
        let baseQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Self.overnightKeychainService,
            kSecAttrAccount as String: account
        ]
        guard let value, !value.isEmpty, let data = value.data(using: .utf8) else {
            SecItemDelete(baseQuery as CFDictionary)
            return
        }
        let attributesToUpdate: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]
        let updateStatus = SecItemUpdate(baseQuery as CFDictionary, attributesToUpdate as CFDictionary)
        if updateStatus == errSecItemNotFound {
            var addQuery = baseQuery
            addQuery[kSecValueData as String] = data
            addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            SecItemAdd(addQuery as CFDictionary, nil)
        } else if updateStatus != errSecSuccess {
            SecItemDelete(baseQuery as CFDictionary)
            var addQuery = baseQuery
            addQuery[kSecValueData as String] = data
            addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            SecItemAdd(addQuery as CFDictionary, nil)
        }
    }

Mục 2: Ở 4 getter (currentAppleID, password, adsid, xcodeToken), chỉ gọi saveOvernightKeychain khi giá trị đọc được khác với bản lưu sẵn trong RAM

    private static func loadOvernightKeychain(account: String) -> String? {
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
        return str
    }

    private static func clearAllOvernightKeychain() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Self.overnightKeychainService
        ]
        SecItemDelete(query as CFDictionary)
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
                let didChange = self.sessionTimestampLock.withLock { () -> Bool in
                    guard self.cachedAppleID != val else { return false }
                    self.cachedAppleID = val
                    return true
                }
                if didChange {
                    Self.saveOvernightKeychain(val, account: "appleID")
                }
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
                let didChange = self.sessionTimestampLock.withLock { () -> Bool in
                    guard self.cachedPassword != val else { return false }
                    self.cachedPassword = val
                    return true
                }
                if didChange {
                    Self.saveOvernightKeychain(val, account: "password")
                }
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
                let didChange = self.sessionTimestampLock.withLock { () -> Bool in
                    guard self.cachedAdsid != val else { return false }
                    self.cachedAdsid = val
                    return true
                }
                if didChange {
                    Self.saveOvernightKeychain(val, account: "adsid")
                }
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
                let didChange = self.sessionTimestampLock.withLock { () -> Bool in
                    guard self.cachedXcodeToken != val else { return false }
                    self.cachedXcodeToken = val
                    return true
                }
                if didChange {
                    Self.saveOvernightKeychain(val, account: "xcodeToken")
                }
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

Mục 3: Trong signOut, nếu keepAnisetteData == false thì xóa luôn cả OvernightAnisetteIdentityVault và hot cache để không bị Vault bơm ngược định danh cũ trở lại Keychain
    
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
        if !keepAnisetteData {
            AnisetteConfigManager.shared.clearStoredIdentity()
        }
        await AnisetteProvider.invalidateHotCache()
        debugLog("[AuthManager] Cleared sign-in info from keychain.")

        if !keepAnisetteHeaders {

Mục 4: Xác nhận với AnisetteProvider ngay sau khi xin lại phiên thành công trong recoverFromExpiredSession() và sau khi signIn(...) thành công (để chốt máy chủ V3 đã được Apple GSA phê duyệt làm Sticky Champion)
            debugLog("[AuthManager] Resetting Anisette header customizations to defaults.")
            AnisetteConfigManager.shared.resetToDefaults()
        }

        if !keepSideSignHeaders {
            debugLog("[AuthManager] Resetting SideSign header customizations to defaults.")
            SideSignConfigManager.shared.resetToDefaults()
        }

        AnisetteDataManager.shared.clearCache()
    }
    
    public func invalidateCachedSession() {
        self.session = nil
        self.sessionTimestampLock.withLock {
            self.lastSessionTimestamp = 0
        }
        AnisetteDataManager.shared.clearCache()
    }

    @discardableResult
    public func getAuthenticatedSession() async throws -> ALTAppleAPISession {
        return try await TaskChainCoalescer.shared.coalesce(key: "apple_auth_session") {
            guard let adsid = self.adsid,                           // directory services id
                  let xcodeToken = self.xcodeToken else             // xcode token
            {
                debugLog("[AuthManager] No stored tokens found.")
                throw OperationError.notAuthenticated
            }

            // Nếu phiên vừa được làm mới khi đổi máy chủ Anisette, nằm trong RAM qua đêm (> 60s) HOẶC đang chạy Phím tắt ngầm,
            // luôn xóa cache nội bộ của SideSign để bắt buộc lấy gói Anisette V3 mới nhất từ AnisetteProvider.
            let shouldRefreshAnisetteCache = self.session == nil || self.sessionTimestampLock.withLock {
                let now = CFAbsoluteTimeGetCurrent()
                return AutomatedExecutionScope.hasActiveAutomatedSession
                    || (self.lastSessionTimestamp == 0)
                    || (now - self.lastSessionTimestamp > 60)
            }
            if shouldRefreshAnisetteCache {
                debugLog("[AuthManager] Clearing stale in-memory Anisette cache before creating Apple API session.")
                AnisetteDataManager.shared.clearCache()
            }

            let anisetteData = try await AnisetteProvider.fetch()   // one time pass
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

    /// Nạp trước thông tin Keychain vào bộ nhớ đệm & chuẩn hóa quyền đọc Keychain/File sang AfterFirstUnlock để chạy ngầm lúc 6h sáng luôn đọc được 100%
    public func warmUpCredentialsCache() {
        _ = self.currentAppleID
        _ = self.password
        _ = self.adsid
        _ = self.xcodeToken

        Task { @MainActor in
            guard UIApplication.shared.isProtectedDataAvailable else { return }
            let shouldRunPrep = Self.overnightPrepLock.withLock {
                let now = CFAbsoluteTimeGetCurrent()
                guard now - Self.lastOvernightPrepTimestamp > 30.0 else { return false }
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

    /// Chuyển tại chỗ (không xóa dữ liệu) TẤT CẢ các lớp Keychain của App (Generic, Internet, Cert, PrivateKey, Identity) từ WhenUnlocked sang AfterFirstUnlock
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

    /// Hạ cấp cờ NSFileProtectionComplete (kể cả trong App Group Container chứa Pairing File / Database) xuống completeUntilFirstUserAuthentication
    private static func normalizeSandboxFileProtectionForOvernightAccess() {
        let fm = FileManager.default
        let searchDomains: [FileManager.SearchPathDirectory] = [
            .documentDirectory,
            .applicationSupportDirectory,
            .cachesDirectory,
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

    /// Tự động phục hồi phiên Apple ngầm khi gặp lỗi `Your session has expired` sau khi để qua đêm (Không bao giờ bật UI/WebView gây treo)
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

            let freshAnisetteData = try await AnisetteProvider.fetch()
            let xcodeVersion = await AnisetteConfigManager.shared.resolvedXcodeVersion()
            var renewalError: Error?

            // Nếu có lưu sẵn Apple ID & mật khẩu, tự động xin cấp lại xcodeToken mới ngầm với chốt ngắt cứng phi cấu trúc 12 giây (đủ thời gian bắt tay SRP trên 4G, không treo TaskGroup khi khóa màn hình)
            if let appleID = self.currentAppleID?.trimmingCharacters(in: .whitespacesAndNewlines),
               !appleID.isEmpty,
               let password = self.password,
               !password.isEmpty
            {
                do {
                    let timeoutGate = AuthSessionTimeoutGate()
                    let signInWorker = Task {
                        do {
                            let (_, session) = try await self.signIn(
                                appleID: appleID,
                                password: password,
                                anisetteData: freshAnisetteData,
                                xcodeVersion: xcodeVersion,
                                verificationHandler: nil
                            )
                            timeoutGate.resumeOnce(with: .success(session))
                        } catch {
                            timeoutGate.resumeOnce(with: .failure(error))
                        }
                    }
                    let timerTask = Task {
                        try? await Task.sleep(nanoseconds: 12_000_000_000)
                        guard !Task.isCancelled else { return }
                        timeoutGate.resumeOnce(with: .failure(CancellationError()))
                        signInWorker.cancel()
                    }
                    defer {
                        signInWorker.cancel()
                        timerTask.cancel()
                    }

                    let renewedSession = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<ALTAppleAPISession, Error>) in
                        timeoutGate.install(continuation)
                    }
                    self.adsid = renewedSession.dsid
                    self.xcodeToken = renewedSession.authToken
                    self.session = renewedSession
                    self.sessionTimestampLock.withLock {
                        self.lastSessionTimestamp = CFAbsoluteTimeGetCurrent()
                    }
                    await AnisetteProvider.confirmDispatchedServerApprovedByApple()
                    debugLog("[AuthManager] Silently renewed expired Apple API session token successfully.")
                    return renewedSession

Mục 5: Xác nhận confirmDispatchedServerApprovedByApple() ở cuối hàm signIn(presentingViewController:...)
                } catch {
                    renewalError = error
                    debugLog("[AuthManager] Silent Apple ID token renewal failed (\(error)).")
                    // Nếu chính bước xin lại token bị Apple từ chối Anisette (-22410), ném ra ngay cho PipelineRunner đổi sang máy chủ V3 dự phòng!
                    if AnisetteProvider.isAppleAnisetteRejectionError(error) {
                        throw error
                    }
                }
            }

            // Không dùng lại xcodeToken cũ vừa bị máy chủ Apple từ chối hết hạn để tránh retry vô ích gây chạm mốc timeout 2003
            guard let adsid = self.adsid,
                  let xcodeToken = self.xcodeToken,
                  xcodeToken != previousToken else
            {
                throw renewalError ?? OperationError.notAuthenticated
            }

            let rebuiltSession = ALTAppleAPISession(
                dsid: adsid,
                authToken: xcodeToken,
                anisetteData: freshAnisetteData,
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
        if let team = self.team {
            return team
        }
        
        let team = try await self.resolveActiveTeam()
        self.team = team
        return team
    }

    private func resolveActiveTeam() async throws -> ALTTeam {
        try await DatabaseManager.shared.persistentContainer.performBackgroundTask { context in
            guard let dbTeam = DatabaseManager.shared.activeTeam(in: context) else {
                throw OperationError.notAuthenticated
            }
            return ALTTeam(identifier: dbTeam.identifier, name: dbTeam.name, type: dbTeam.type)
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
        self.team = result.team
        self.session = result.session
        self.sessionTimestampLock.withLock {
            self.lastSessionTimestamp = CFAbsoluteTimeGetCurrent()
        }
        await AnisetteProvider.confirmDispatchedServerApprovedByApple()
        self.warmUpCredentialsCache()
        return result
    }
    
    
    // Developer Portal Operations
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
    //TODO: this is not clean, but for now this should be fine, ie we should later make this proper async instead of blocking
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