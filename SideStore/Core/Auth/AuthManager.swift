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
        SecItemDelete(baseQuery as CFDictionary)
        guard let value, !value.isEmpty, let data = value.data(using: .utf8) else { return }
        var addQuery = baseQuery
        addQuery[kSecValueData as String] = data
        addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(addQuery as CFDictionary, nil)
    }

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
            guard let adsid = self.adsid,                           // directory services id
                  let xcodeToken = self.xcodeToken else             // xcode token
            {
                debugLog("[AuthManager] No stored tokens found.")
                throw OperationError.notAuthenticated
            }

            // Nếu app nằm sống trong RAM qua đêm lúc cắm sạc (> 60 giây kể từ lần lấy phiên gần nhất),
            // xóa cache Anisette trong RAM để luôn lấy mốc thời gian X-Apple-I-Client-Time chuẩn xác nhất.
            let shouldRefreshAnisetteCache = self.sessionTimestampLock.withLock {
                let now = CFAbsoluteTimeGetCurrent()
                return (self.lastSessionTimestamp == 0) || (now - self.lastSessionTimestamp > 60)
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

    /// Nạp trước thông tin Keychain vào bộ nhớ đệm (gọi lúc App khởi chạy/mở khóa) để chạy ngầm qua đêm luôn đọc được
    public func warmUpCredentialsCache() {
        _ = self.currentAppleID
        _ = self.password
        _ = self.adsid
        _ = self.xcodeToken
    }

    /// Tự động phục hồi phiên Apple ngầm khi gặp lỗi `Your session has expired` sau khi để qua đêm (Không bao giờ bật UI/WebView gây treo)
    @discardableResult
    public func recoverFromExpiredSession() async throws -> ALTAppleAPISession {
        return try await TaskChainCoalescer.shared.coalesce(key: "apple_auth_session_recovery") {
            debugLog("[AuthManager] Recovering from expired Apple API session...")
            self.session = nil
            self.sessionTimestampLock.withLock {
                self.lastSessionTimestamp = 0
            }
            AnisetteDataManager.shared.clearCache()

            let freshAnisetteData = try await AnisetteProvider.fetch()
            let xcodeVersion = await AnisetteConfigManager.shared.resolvedXcodeVersion()

            // Nếu có lưu sẵn Apple ID & mật khẩu, tự động xin cấp lại xcodeToken mới ngầm với chốt ngắt cứng phi cấu trúc 5.5 giây (không bao giờ treo TaskGroup khi khóa màn hình)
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
                        try? await Task.sleep(nanoseconds: 5_500_000_000)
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
                    debugLog("[AuthManager] Silently renewed expired Apple API session token successfully.")
                    return renewedSession
                } catch {
                    debugLog("[AuthManager] Silent Apple ID token renewal skipped/failed (\(error)); falling back to fresh Anisette session.")
                }
            }

            guard let adsid = self.adsid,
                  let xcodeToken = self.xcodeToken else
            {
                throw OperationError.notAuthenticated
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