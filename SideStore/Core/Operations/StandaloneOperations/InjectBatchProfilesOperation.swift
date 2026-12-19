
//
//  InjectBatchProfilesOperation.swift
//  SideStore
//
//  Created by Magesh K on 14/09/26.
//  Copyright © 2026 SideStore. All rights reserved.
//

import Foundation
import CoreData
import SideSign
import Minimuxer

final class InjectBatchProfilesOperation: BaseStandaloneOperation<StandaloneOperationContext, Void>, @unchecked Sendable {
    static let failingBundleIDErrorKey = "SideStoreFailingBundleID"
    static let failingAppNameErrorKey = "SideStoreFailingAppName"
    static let errorDomain = "SideStore.ProfileInjectionError"

    let batches: [PendingProfileBatch]
    let skipCellularToggle: Bool
    var onAppCompleted: (@Sendable (String) -> Void)?

    init(
        batches: [PendingProfileBatch],
        context: StandaloneOperationContext,
        skipCellularToggle: Bool = false,
        onAppCompleted: (@Sendable (String) -> Void)? = nil
    ) throws {
        self.batches = batches
        self.skipCellularToggle = skipCellularToggle
        self.onAppCompleted = onAppCompleted
        try super.init(context: context)
    }

    override func execute(parentProgress: Progress?) async throws {
        let startTime = CFAbsoluteTimeGetCurrent()
        self.debugLog("[InjectBatchProfilesOperation] execute() started")
        CellularRefreshManager.shared.isActivelyInjectingInBackground = true
        defer {
            CellularRefreshManager.shared.isActivelyInjectingInBackground = false
            let elapsed = CFAbsoluteTimeGetCurrent() - startTime
            self.debugLog("[InjectBatchProfilesOperation] execute() took: \(String(format: "%.3fs", elapsed))")
        }
        try await super.executePreconditionCheck(parentProgress: parentProgress)
        try Task.checkCancellation()

        guard !self.batches.isEmpty else {
            self.debugLog("[InjectBatchProfilesOperation] No pending profiles collected across batch, skipping")
            return
        }

        // Sắp xếp để ứng dụng chính (lc+ss / SideStore) luôn được tiêm profile cuối cùng
        let sortedBatches = self.batches.sorted { b1, b2 in
            let isB1Self = (b1.bundleID == StoreApp.altstoreAppID) || b1.bundleID.isAltStoreAppID || (b1.bundleID == Bundle.main.bundleIdentifier)
            let isB2Self = (b2.bundleID == StoreApp.altstoreAppID) || b2.bundleID.isAltStoreAppID || (b2.bundleID == Bundle.main.bundleIdentifier)
            if isB1Self != isB2Self {
                return !isB1Self
            }
            return false
        }

        self.debugLog("[InjectBatchProfilesOperation] Running batch injection for \(sortedBatches.count) app(s)")

        // Tắt 4G đúng 1 lần duy nhất (nếu chạy nội bộ trong App).
        // Lưu ý: Nếu hàm này trả về true, nó ĐÃ tự gọi resetAndPrepareMinimuxer() bên trong.
        let didTurnOffAndReset = self.skipCellularToggle
            ? false
            : await CellularRefreshManager.shared.turnOffDataIfNeeded()

        let isAutomated = AutomatedExecutionScope.hasActiveAutomatedSession

        do {
            if !didTurnOffAndReset {
                // Trường hợp chạy qua Shortcut 2 giai đoạn (4G đã tắt sẵn từ bên ngoài) hoặc Wi-Fi:
                // Mở khóa dò cổng rppairing mới ngay từ nhịp đầu để bắt kịp nếu iOS đổi cổng qua đêm.
                resetRemotePairingPortResolveThrottle()
                await minimuxer.network.refreshEndpoint()
                let firstTimeout: TimeInterval = isAutomated
                    ? OvernightRefreshBudgetClock.shared.clampedTimeout(ideal: 2.6, minimum: 1.4, reserveAfter: 3.5)
                    : 3.5
                var isReady = await CellularRefreshManager.shared.resetAndPrepareMinimuxer(timeout: firstTimeout)

                if !isReady && (!isAutomated || OvernightRefreshBudgetClock.shared.hasAtLeast(4.2)) {
                    try Task.checkCancellation()
                    try? await Task.sleep(nanoseconds: 200_000_000)
                    try Task.checkCancellation()
                    resetRemotePairingPortResolveThrottle()
                    await minimuxer.network.refreshEndpoint()
                    let secondTimeout: TimeInterval = isAutomated
                        ? OvernightRefreshBudgetClock.shared.clampedTimeout(ideal: 2.2, minimum: 1.2, reserveAfter: 2.4)
                        : 2.8
                    isReady = await CellularRefreshManager.shared.resetAndPrepareMinimuxer(timeout: secondTimeout)
                }

                if !isReady {
                    try Task.checkCancellation()
                    do {
                        try await checkMinimuxerLiveReady()
                    } catch {
                        throw self.enrichMinimuxerConnectionError(error)
                    }
                }
            }

            let maxAttempts = 3

            for batch in sortedBatches {
                try Task.checkCancellation()
                self.debugLog("[InjectBatchProfilesOperation] Installing \(batch.profiles.count) profile(s) for \(batch.bundleID)...")
                var mainProfile: ALTProvisioningProfile?

                let dbContext = batch.app?.managedObjectContext ?? self.context.dbBackgroundContext
                let targetBundleID = batch.bundleID
                let existingAppObjectID = batch.app?.objectID

                for profileData in batch.profiles {
                    try Task.checkCancellation()

                    if mainProfile == nil, let parsed = try? ALTProvisioningProfile(data: profileData) {
                        mainProfile = parsed
                    }

                    var lastError: Error?
                    for attempt in 1...maxAttempts {
                        try Task.checkCancellation()
                        do {
                            try await installProvisioningProfiles(profileData)
                            lastError = nil
                            break
                        } catch {
                            if error is CancellationError {
                                throw error
                            }
                            lastError = error
                            self.debugLog("[InjectBatchProfilesOperation] Attempt \(attempt)/\(maxAttempts) failed for \(batch.bundleID): \(error)")

                            if Self.isNonRetriableInjectionError(error) {
                                break
                            }
                            if isAutomated && !OvernightRefreshBudgetClock.shared.hasAtLeast(3.2) {
                                self.debugLog("[InjectBatchProfilesOperation] Stopping retry early to preserve real error before overnight watchdog.")
                                break
                            }

                            // Chỉ sleep và reset Minimuxer khi VẪN CÒN lượt thử tiếp theo
                            if attempt < maxAttempts {
                                let backoffNanoseconds: UInt64 = (attempt == 1) ? 280_000_000 : 420_000_000
                                try? await Task.sleep(nanoseconds: backoffNanoseconds)
                                try Task.checkCancellation()

                                resetRemotePairingPortResolveThrottle()
                                await minimuxer.network.refreshEndpoint()
                                let retryTimeout: TimeInterval = isAutomated
                                    ? OvernightRefreshBudgetClock.shared.clampedTimeout(ideal: 2.0, minimum: 1.0, reserveAfter: 1.8)
                                    : 2.8
                                _ = await CellularRefreshManager.shared.resetAndPrepareMinimuxer(timeout: retryTimeout)
                            }
                        }
                    }

                    if let error = lastError {
                        let resolvedAppName = await self.resolveAppName(
                            bundleID: targetBundleID,
                            existingObjectID: existingAppObjectID,
                            in: dbContext
                        )
                        throw self.enrichAppInjectionError(
                            error,
                            bundleID: targetBundleID,
                            appName: resolvedAppName
                        )
                    }
                }

                // Cập nhật Database cho cả trường hợp chạy trong App (batch.app != nil)
                // VÀ trường hợp chạy từ Shortcut Giai đoạn 2 đọc từ JSON (batch.app == nil)
                let certStatus = batch.certStatus
                let parsedExpirationDate = mainProfile?.expirationDate
                let injectedDate = Date()

                await dbContext.perform {
                    if (dbContext.mergePolicy as AnyObject) === (NSErrorMergePolicy as AnyObject) {
                        dbContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
                    }

                    let appToUpdate: InstalledApp?
                    if let objectID = existingAppObjectID,
                       let existingApp = try? dbContext.existingObject(with: objectID) as? InstalledApp {
                        appToUpdate = existingApp
                    } else {
                        let predicate = NSPredicate(
                            format: "%K == %@ OR %K == %@",
                            #keyPath(InstalledApp.bundleIdentifier), targetBundleID,
                            #keyPath(InstalledApp.resignedBundleIdentifier), targetBundleID
                        )
                        appToUpdate = InstalledApp.first(satisfying: predicate, in: dbContext)
                    }

                    if let installedApp = appToUpdate {
                        if let certStatus = certStatus {
                            installedApp.certificateStatus = certStatus
                        }
                        if let expirationDate = parsedExpirationDate {
                            installedApp.refreshedDate = injectedDate
                            installedApp.expirationDate = expirationDate
                        }
                        if dbContext.hasChanges {
                            do {
                                try dbContext.save()
                            } catch {
                                self.debugLog("[InjectBatchProfilesOperation] Failed to save DB for \(targetBundleID): \(error)")
                            }
                        }
                    }
                }

                self.onAppCompleted?(batch.bundleID)
                self.debugLog("[InjectBatchProfilesOperation] Successfully processed \(batch.bundleID)")
            }

            // Bật lại 4G ngay sau khi tiêm xong tất cả (nếu tắt nội bộ từ trong App)
            if !self.skipCellularToggle {
                await CellularRefreshManager.shared.turnOnDataIfNeeded()
            }
        } catch {
            // Đảm bảo luôn bật lại 4G nếu có lỗi bất ngờ
            if !self.skipCellularToggle {
                await CellularRefreshManager.shared.turnOnDataIfNeeded()
            }
            throw error
        }

        self.debugLog("[InjectBatchProfilesOperation] Batch profile injection completed for all \(sortedBatches.count) app(s)")
        self.setProgress(100)
    }

    private func resolveAppName(
        bundleID: String,
        existingObjectID: NSManagedObjectID?,
        in dbContext: NSManagedObjectContext
    ) async -> String? {
        await dbContext.perform {
            let app: InstalledApp?
            if let objectID = existingObjectID,
               let existing = try? dbContext.existingObject(with: objectID) as? InstalledApp {
                app = existing
            } else {
                let predicate = NSPredicate(
                    format: "%K == %@ OR %K == %@",
                    #keyPath(InstalledApp.bundleIdentifier), bundleID,
                    #keyPath(InstalledApp.resignedBundleIdentifier), bundleID
                )
                app = InstalledApp.first(satisfying: predicate, in: dbContext)
            }
            let rawName = (app?.value(forKey: "name") as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            return (rawName?.isEmpty == false) ? rawName : nil
        }
    }

    private func enrichMinimuxerConnectionError(_ underlying: Error) -> NSError {
        let nsError = underlying as NSError
        let domain = nsError.domain.isEmpty ? Self.errorDomain : nsError.domain
        let code = (nsError.code == 0) ? 2001 : nsError.code
        let detail = nsError.localizedDescription.trimmingCharacters(in: .whitespacesAndNewlines)

        let description: String
        if detail.isEmpty {
            description = "Không thể kết nối với thiết bị qua LocalDevVPN."
        } else {
            description = "Không thể kết nối với thiết bị qua LocalDevVPN (\(detail))."
        }

        let userInfo: [String: Any] = [
            NSLocalizedFailureErrorKey: "Failed to Refresh Apps",
            NSLocalizedDescriptionKey: description,
            NSLocalizedRecoverySuggestionErrorKey: "Hãy đảm bảo LocalDevVPN (hoặc StosVPN) đã bật kết nối và tệp ghép đôi (Pairing file) vẫn còn hợp lệ."
        ]
        return NSError(domain: domain, code: code, userInfo: userInfo)
    }

    private func enrichAppInjectionError(
        _ underlying: Error,
        bundleID: String,
        appName: String?
    ) -> NSError {
        let nsError = underlying as NSError
        let domain = nsError.domain.isEmpty ? Self.errorDomain : nsError.domain
        let code = (nsError.code == 0) ? 2004 : nsError.code
        let displayName = appName ?? bundleID
        let rawDetail = nsError.localizedDescription.trimmingCharacters(in: .whitespacesAndNewlines)

        let description: String
        if rawDetail.isEmpty {
            description = "Không thể tiêm chứng chỉ gia hạn cho ứng dụng \"\(displayName)\"."
        } else {
            description = "Không thể tiêm chứng chỉ gia hạn cho \"\(displayName)\": \(rawDetail)"
        }

        var userInfo: [String: Any] = [
            Self.failingBundleIDErrorKey: bundleID,
            NSLocalizedFailureErrorKey: "Failed to Refresh \(displayName)",
            NSLocalizedDescriptionKey: description,
            NSLocalizedRecoverySuggestionErrorKey: "Hãy kiểm tra kết nối LocalDevVPN và đảm bảo tệp ghép đôi (Pairing file) chưa hết hạn."
        ]
        if let appName, !appName.isEmpty {
            userInfo[Self.failingAppNameErrorKey] = appName
        }
        return NSError(domain: domain, code: code, userInfo: userInfo)
    }

    private static func isNonRetriableInjectionError(_ error: Error) -> Bool {
        if let opErr = error as? OperationError {
            switch opErr {
            case .invalidPairingFile, .pairingNotComplete, .invalidVPN:
                return true
            default:
                break
            }
        }
        if let minErr = error as? MinimuxerError {
            switch minErr {
            case .invalidPairing, .pairingNotLoaded, .invalidVPN:
                return true
            default:
                break
            }
        }
        return false
    }
}
