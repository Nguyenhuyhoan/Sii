
//
//  DatabaseManager.swift
//  AltStore
//
//  Created by Riley Testut on 5/20/19.
//  Copyright © 2019 Riley Testut. All rights reserved.
//

import CoreData
import SideSign

extension CFNotificationName
{
    fileprivate static let willMigrateDatabase = CFNotificationName("com.rileytestut.AltStore.WillMigrateDatabase" as CFString)
}

private let ReceivedWillMigrateDatabaseNotification: @convention(c) (CFNotificationCenter?, UnsafeMutableRawPointer?, CFNotificationName?, UnsafeRawPointer?, CFDictionary?) -> Void = { (center, observer, name, object, userInfo) in
    DatabaseManager.shared.receivedWillMigrateDatabaseNotification()
}

public class DatabaseManager: @unchecked Sendable
{
    public static private(set) var shared = DatabaseManager()
    
    public let persistentContainer: PersistentContainer
    
    private let lock = NSLock()
    private var _isStarted = false
    public var isStarted: Bool {
        self.lock.withLock { self._isStarted }
    }
    
    private var startTask: Task<Void, Error>?
    private var ignoreWillMigrateDatabaseNotification = false

    private init()
    {
        self.persistentContainer = PersistentContainer(name: AppConstants.Database.name, bundle: Bundle(for: DatabaseManager.self))
        self.persistentContainer.preferredMergePolicy = MergePolicy()
        
        let observer = Unmanaged.passUnretained(self).toOpaque()
        CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), observer, ReceivedWillMigrateDatabaseNotification, CFNotificationName.willMigrateDatabase.rawValue, nil, .deliverImmediately)
    }
    
    public class func deleteDatabase() -> Bool
    {
        do {
            let container = Self.shared.persistentContainer
            let databaseStore = container.persistentStoreCoordinator.persistentStores.first
            let databaseStoreURL = databaseStore?.url ?? PersistentContainer.defaultDirectoryURL().appendingPathComponent(AppConstants.Database.fileName)
            
            Self.shared.persistentContainer.viewContext.reset()

            for store in Self.shared.persistentContainer.persistentStoreCoordinator.persistentStores {
                try? Self.shared.persistentContainer.persistentStoreCoordinator.remove(store)
            }

            if FileManager.default.fileExists(atPath: databaseStoreURL.path) {
                try Self.shared.persistentContainer.persistentStoreCoordinator.destroyPersistentStore(
                    at: databaseStoreURL,
                    ofType: NSSQLiteStoreType,
                    options: nil
                )
                try? FileManager.default.removeItem(at: databaseStoreURL)
            }
            return true
        } catch {
            return false
        }
    }
    
    public class func recreateDatabase() {
        _ = Self.deleteDatabase()
        Self.shared = DatabaseManager()
    }

    public func start() async throws
    {
        if self.isStarted { return }
        
        let task = self.lock.withLock {
            if let startTask { return startTask }
            let task = Task<Void, Error>.detached(priority: .userInitiated) { try await self.performStart() }
            self.startTask = task
            return task
        }
        
        do {
            try await task.value
            self.lock.withLock { self._isStarted = true }
        } catch {
            self.lock.withLock { self.startTask = nil }
            throw error
        }
    }

    private func performStart() async throws
    {
        if self.persistentContainer.isMigrationRequired
        {
            self.ignoreWillMigrateDatabaseNotification = true
            CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(), .willMigrateDatabase, nil, nil, true)
        }

        try await self.persistentContainer.loadPersistentStores()
        try await self.prepareDatabase()
    }

    public func purgeLoggedErrors(before date: Date? = nil) async throws
    {
        try await self.persistentContainer.performBackgroundTask { context in
            let predicate = date.map { NSPredicate(format: "%K <= %@", #keyPath(LoggedError.date), $0 as NSDate) }
            let loggedErrors = LoggedError.all(satisfying: predicate, in: context, requestProperties: [\.returnsObjectsAsFaults: true])
            loggedErrors.forEach { context.delete($0) }
            try context.save()
        }
    }

    public func updateFeaturedSortIDs() async
    {
        // ĐÃ TẮT HOÀN TOÀN: Không bao giờ lôi toàn bộ Nguồn và App trong DB ra gán lại UUID ngẫu nhiên rồi save() nữa!
        return
    }

    public var viewContext: NSManagedObjectContext {
        return self.persistentContainer.viewContext
    }
    
    public func activeAccount(in context: NSManagedObjectContext) -> Account?
    {
        let predicate = NSPredicate(format: "%K == YES", #keyPath(Account.isActiveAccount))
        return Account.first(satisfying: predicate, in: context)
    }
    
    public func activeTeam(in context: NSManagedObjectContext) -> Team?
    {
        let predicate = NSPredicate(format: "%K == YES", #keyPath(Team.isActiveTeam))
        return Team.first(satisfying: predicate, in: context)
    }

    private func prepareDatabase() async throws
    {
        guard !Bundle.isAppExtension() else { return }
        
        let context = self.persistentContainer.newBackgroundContext()
        try await context.perform {
            guard let localAppBundle = ALTApplication(fileURL: Bundle.Info.activeBundleURL) else { return }
            
            #if !targetEnvironment(simulator)
            guard localAppBundle.provisioningProfile != nil else {
                throw ALTError(.invalidApp)
            }
            #endif
            
            let altStoreSource: Source
            if let source = Source.first(satisfying: NSPredicate(format: "%K == %@", #keyPath(Source.identifier), Source.altStoreIdentifier), in: context) {
                altStoreSource = source
            } else {
                altStoreSource = Source.makeAltStoreSource(in: context)
            }
            
            if altStoreSource.sourceURL != Source.altStoreSourceURL {
                try? altStoreSource.setSourceURL(Source.altStoreSourceURL)
            }
            
            let storeApp: StoreApp
            if let app = StoreApp.first(satisfying: NSPredicate(format: "%K == %@", #keyPath(StoreApp.bundleIdentifier), StoreApp.altstoreAppID), in: context) {
                storeApp = app
            } else {
                storeApp = StoreApp.makeAltStoreApp(version: localAppBundle.version, buildVersion: nil, in: context)
                storeApp.source = altStoreSource
            }
                        
            let serialNumber = CertificateManager.shared.activeCertificate?.serialNumber
                ?? CertificateManager.shared.getSigningCertificate(at: Bundle.Info.activeBundleURL)?.serialNumber
            
            let installedApp: InstalledApp
            if let app = storeApp.installedApp {
                installedApp = app
                if !installedApp.useMainProfile {
                    installedApp.useMainProfile = true
                }
            } else {
                installedApp = try InstalledApp(
                    resignedAppBundle: localAppBundle,
                    originalBundleIdentifier: StoreApp.altstoreAppID,
                    certificateSerialNumber: serialNumber,
                    storeBuildVersion: nil,
                    context: context
                )
                
                // Ép cứng luôn dùng Profile của App chính, không xin thêm App ID cho LiveWidgetExtension hay các PlugIns khác
                installedApp.useMainProfile = true
                
                installedApp.storeApp = storeApp
                if installedApp.releaseTrack == nil,
                   let trackEntity = storeApp.latestSupportedVersion?.releaseTrack {
                    installedApp.releaseTrack = trackEntity
                }
            }
            
            // Đảm bảo tất cả các ứng dụng đã cài trong Database đều bật useMainProfile = true
            let allInstalledApps = InstalledApp.all(in: context)
            for app in allInstalledApps where !app.useMainProfile {
                app.useMainProfile = true
            }
            
            /* App Extensions */
            var installedExtensions = Set<InstalledExtension>()
            for appExtension in localAppBundle.appExtensions
            {
                let resignedBundleID = appExtension.bundleIdentifier
                let originalBundleID = resignedBundleID.replacingOccurrences(of: localAppBundle.bundleIdentifier, with: StoreApp.altstoreAppID)
                
                let installedExtension: InstalledExtension
                if let existing = installedApp.appExtensions.first(where: { $0.bundleIdentifier == originalBundleID }) {
                    installedExtension = existing
                } else {
                    installedExtension = try InstalledExtension(resignedAppExtensionBundle: appExtension, originalBundleIdentifier: originalBundleID, context: context)
                }
                installedExtension.update(resignedAppExtensionBundle: appExtension)
                installedExtensions.insert(installedExtension)
            }
            if installedApp.appExtensions != installedExtensions {
                installedApp.appExtensions = installedExtensions
            }
            
            let targetAppBundleURL = installedApp.fileURL
            let isMissingStagedBundle = !FileManager.default.fileExists(atPath: targetAppBundleURL.path)
            let isVersionChanged = (installedApp.version != localAppBundle.version) || (installedApp.buildVersion != localAppBundle.buildVersion)
            
            // Đồng bộ gói .app chuẩn vào kho lưu trữ (installedApp.fileURL) và tính fingerprint ngay từ lần mở đầu tiên
            // hoặc khi cập nhật phiên bản mới từ bên ngoài, giúp hiện Icon ngay lập tức và Refresh không bị lỗi targetAppBundle is nil:
            if isMissingStagedBundle || installedApp.appBundleFingerprint == nil || isVersionChanged {
                let bundleURL = Bundle.Info.activeBundleURL
                let altstoreAppID = StoreApp.altstoreAppID
                let localBundleID = localAppBundle.bundleIdentifier
                let extensionBundleIDMap = installedExtensions.reduce(into: [String: String]()) { dict, ext in
                    dict[ext.resignedBundleIdentifier] = ext.bundleIdentifier
                }
                
                let tempDirectoryURL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
                let tempAppBundleURL = tempDirectoryURL.appendingPathComponent("App.app", isDirectory: true)
                defer {
                    try? FileManager.default.removeItem(at: tempDirectoryURL)
                }
                
                do {
                    try FileManager.default.createDirectory(at: tempDirectoryURL, withIntermediateDirectories: true)
                    try FileManager.default.copyItem(at: bundleURL, to: tempAppBundleURL)
                    self.ensureOwnerWritePermissions(at: tempAppBundleURL)
                    
                    guard let tempAppBundle = ALTApplication(fileURL: tempAppBundleURL) else {
                        throw ALTError(.invalidApp)
                    }
                    
                    try tempAppBundle.updateInfoPlist(with: [kCFBundleIdentifierKey as String: altstoreAppID])
                    for appExtension in tempAppBundle.appExtensions {
                        let originalBundleID = extensionBundleIDMap[appExtension.bundleIdentifier]
                            ?? appExtension.bundleIdentifier.replacingOccurrences(of: localBundleID, with: altstoreAppID)
                        try appExtension.updateInfoPlist(with: [kCFBundleIdentifierKey as String: originalBundleID])
                    }
                    
                    // Đặt gói .app đã khôi phục Bundle ID gốc vào đúng installedApp.fileURL cho loadIcon() và PipelineRunner (Refresh)
                    let parentDirectoryURL = targetAppBundleURL.deletingLastPathComponent()
                    try FileManager.default.createDirectory(at: parentDirectoryURL, withIntermediateDirectories: true)
                    if FileManager.default.fileExists(atPath: targetAppBundleURL.path) {
                        try FileManager.default.removeItem(at: targetAppBundleURL)
                    }
                    try FileManager.default.copyItem(at: tempAppBundleURL, to: targetAppBundleURL)
                    
                    // Tính fingerprint từ bản tạm (tách riêng try? để nếu cache lỗi cũng không làm mất installedApp.fileURL)
                    if let (signature, _) = try? CacheAppOperation.cachePayload(for: tempAppBundleURL) {
                        installedApp.appBundleFingerprint = signature
                    }
                } catch {
                    print("[DatabaseManager] Failed to sync active app bundle to installedApp.fileURL: \(error)")
                }
            }
                        
            self.reconcileSelfFromSelfBinary(installedApp: installedApp, localAppBundle: localAppBundle, serialNumber: serialNumber)
            
            if context.hasChanges {
                try context.save()
            }
        }
    }
    
    private func ensureOwnerWritePermissions(at rootURL: URL)
    {
        let fileManager = FileManager.default
        if let attributes = try? fileManager.attributesOfItem(atPath: rootURL.path),
           let permissions = attributes[.posixPermissions] as? NSNumber {
            let mode = permissions.uint16Value
            if (mode & 0o200) == 0 {
                try? fileManager.setAttributes([.posixPermissions: NSNumber(value: mode | 0o200)], ofItemAtPath: rootURL.path)
            }
        }
        
        guard let enumerator = fileManager.enumerator(at: rootURL, includingPropertiesForKeys: nil, options: []) else { return }
        for case let fileURL as URL in enumerator {
            guard let attributes = try? fileManager.attributesOfItem(atPath: fileURL.path),
                  let fileType = attributes[.type] as? FileAttributeType,
                  fileType != .typeSymbolicLink,
                  let permissions = attributes[.posixPermissions] as? NSNumber else { continue }
            
            let mode = permissions.uint16Value
            if (mode & 0o200) == 0 {
                try? fileManager.setAttributes([.posixPermissions: NSNumber(value: mode | 0o200)], ofItemAtPath: fileURL.path)
            }
        }
    }
    
    private func reconcileSelfFromSelfBinary(installedApp: InstalledApp, localAppBundle: ALTApplication, serialNumber: String?) {
        if installedApp.name != localAppBundle.name {
            installedApp.name = localAppBundle.name
        }
        if installedApp.resignedBundleIdentifier != localAppBundle.bundleIdentifier {
            installedApp.resignedBundleIdentifier = localAppBundle.bundleIdentifier
        }
        if installedApp.version != localAppBundle.version {
            installedApp.version = localAppBundle.version
        }
        if installedApp.buildVersion != localAppBundle.buildVersion {
            installedApp.buildVersion = localAppBundle.buildVersion
        }
        
        let effectiveSerial = serialNumber
        if installedApp.certificateSerialNumber != effectiveSerial {
            installedApp.certificateSerialNumber = effectiveSerial
        }
        
        let activeKeychainSerial = CertificateManager.shared.activeCertificate?.serialNumber
        let isCross = (activeKeychainSerial != nil && !activeKeychainSerial!.isEmpty && effectiveSerial != nil && effectiveSerial != activeKeychainSerial)
        let newStatus: CertificateStatus = .valid(isCrossSigned: isCross)
        if installedApp.certificateStatus != newStatus {
            installedApp.certificateStatus = newStatus
        }
        
        // TỐI ƯU & BẢO VỆ DỮ LIỆU REFRESH:
        // Chỉ cập nhật ngày từ file nhị phân gốc nếu ngày hết hạn trong file nhị phân MỚI HƠN ngày đang lưu trong DB.
        // Giúp giữ nguyên 100% hạn 7 ngày sau khi Refresh bằng 4G / Shortcut và tránh ghi SQLite thừa mỗi lần mở app.
        if let provisioningProfile = localAppBundle.provisioningProfile,
           provisioningProfile.expirationDate > installedApp.expirationDate {
            installedApp.refreshedDate = provisioningProfile.creationDate
            installedApp.expirationDate = provisioningProfile.expirationDate
        }
    }
    
    fileprivate func receivedWillMigrateDatabaseNotification()
    {
        defer { self.ignoreWillMigrateDatabaseNotification = false }
        guard !self.ignoreWillMigrateDatabaseNotification else { return }
        exit(104)
    }
}
