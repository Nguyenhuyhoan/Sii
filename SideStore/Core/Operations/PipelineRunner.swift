
//
//  PipelineRunner.swift
//  AltStore
//
//  Created by Magesh K on 8/3/26.
//  Copyright © 2026 SideStore. All rights reserved.
//

@preconcurrency import UIKit
import CoreData
import SideSign
import Minimuxer


protocol PipelineProgress: Sendable{
    func progress(for operation: AppOperation) -> Progress?
    func set(_ progress: Progress?, for operation: AppOperation)
}
protocol PipelineExecutionContext: AnyObject, Sendable {
    var isActivelyManagingAnyApp: Bool { get }
}
protocol PipelineErrorLogger: AnyObject, Sendable {
    func log(_ error: Error, operation: LoggedError.Operation, app: AppProtocol)
    func getMappedError(for operation: AppOperation, error: Error) -> Error
}

private final class SingleCompletionGate: @unchecked Sendable {
    private let lock = NSLock()
    private var didComplete = false
    private let handler: (Result<InstalledApp, Error>) -> Void

    init(_ handler: @escaping (Result<InstalledApp, Error>) -> Void) {
        self.handler = handler
    }

    func complete(with result: Result<InstalledApp, Error>) {
        let shouldInvoke = lock.withLock {
            guard !didComplete else { return false }
            didComplete = true
            return true
        }
        if shouldInvoke {
            handler(result)
        }
    }
}


final class PipelineRunner: Sendable
{
    let progress: PipelineProgress
    let context: PipelineExecutionContext
    let logger: PipelineErrorLogger
    let defaultEntitlements: [ALTEntitlement: any Sendable]
    
    init(progress: PipelineProgress,
         context: PipelineExecutionContext,
         logger: PipelineErrorLogger,
         defaultEntitlements: [ALTEntitlement: any Sendable] = [:])
    {
        self.progress = progress
        self.context = context
        self.logger = logger
        self.defaultEntitlements = defaultEntitlements
    }
    
    @discardableResult
    func performSingleOperation(_ operation: AppOperation,
                                handler: PipelineExecutionHandler,
                                dbContext: NSManagedObjectContext,
                                completionHandler: @escaping (Result<InstalledApp, Error>) -> Void) -> RefreshGroup
    {
        let completionGate = SingleCompletionGate(completionHandler)
        let group = RefreshGroup(dbContext: dbContext)
        group.completionHandler = { (results) in
            do
            {
                guard let result = results.values.first else {
                    throw group.error ?? OperationError.unknownResult
                }
                let installedApp = try result.get()
                completionGate.complete(with: .success(installedApp))
            }
            catch
            {
                completionGate.complete(with: .failure(error))
            }
        }
        debugLog("[AppManager] performSingleOperation started for: \(operation.bundleIdentifier)")
        group.activeTask = Task.detached {
            do {
                debugLog("[AppManager] performSingleOperation executing task for: \(operation.bundleIdentifier)")
                try await self.perform([operation], handler: handler, group: group)
            } catch {
                if PipelineExecutor.isCancellationError(error) {
                    debugLog("[AppManager] performSingleOperation task CANCELLED for: \(operation.bundleIdentifier)")
                    completionGate.complete(with: .failure(OperationError.cancelled))
                    return
                }
                debugLog("[AppManager] performSingleOperation task failed for: \(operation.bundleIdentifier) with error: \(error)")
                completionGate.complete(with: .failure(error))
            }
        }
        
        return group
    }
    
    func performVoidOperation(_ operation: AppOperation,
                              handler: PipelineExecutionHandler,
                              dbContext: NSManagedObjectContext,
                              completionHandler: @escaping (Result<Void, Error>) -> Void)
    {
        self.performSingleOperation(operation, handler: handler, dbContext: dbContext) { (result) in
            switch result {
            case .success:
                completionHandler(.success(()))
            case .failure(let error):
                completionHandler(.failure(error))
            }
        }
    }
    
    @discardableResult
    func perform(_ operations: [AppOperation],
                 handler: PipelineExecutionHandler,
                 group: RefreshGroup) async throws -> RefreshGroup
    {
        let operations = operations.filter { progress.progress(for: $0) == nil || progress.progress(for: $0)?.isCancelled == true }
        guard !operations.isEmpty else { throw OperationError.cancelled }
        
        final class BackgroundTaskBox: @unchecked Sendable {
            private let lock = NSLock()
            private var id: UIBackgroundTaskIdentifier = .invalid
            func set(_ newID: UIBackgroundTaskIdentifier) {
                lock.withLock { id = newID }
            }
            func takeForEnding() -> UIBackgroundTaskIdentifier {
                lock.withLock {
                    let current = id
                    id = .invalid
                    return current
                }
            }
        }
        let bgTaskBox = BackgroundTaskBox()
        await MainActor.run {
            let taskID = UIApplication.shared.beginBackgroundTask(withName: "com.altstore.AppManager.perform") {
                let toEnd = bgTaskBox.takeForEnding()
                if toEnd != .invalid {
                    UIApplication.shared.endBackgroundTask(toEnd)
                }
            }
            bgTaskBox.set(taskID)
        }
        
        await MainActor.run {
            if UIApplication.shared.applicationState == .active && !UIApplication.shared.isIdleTimerDisabled {
                UIApplication.shared.isIdleTimerDisabled = UserDefaults.standard.isIdleTimeoutDisableEnabled
            }
        }
        
        defer {
            for operation in operations {
                progress.set(nil, for: operation)
            }
            if let error = group.error {
                for operation in operations {
                    group.set(.failure(error), forAppWithBundleIdentifier: operation.bundleIdentifier)
                }
            }
            
            Task { @MainActor in
                if UIApplication.shared.isIdleTimerDisabled && !context.isActivelyManagingAnyApp {
                    UIApplication.shared.isIdleTimerDisabled = false
                }
                let toEnd = bgTaskBox.takeForEnding()
                if toEnd != .invalid {
                    UIApplication.shared.endBackgroundTask(toEnd)
                }
            }
        }
        
        let allAreRefresh = operations.allSatisfy {
            if case .refresh = $0 { return true }
            return false
        }
        
        let isCellularActive = CellularRefreshManager.shared.isShortcutTwoStageMode || CellularRefreshManager.shared.isCellularMode
        let isCellularRefreshGroup = isCellularActive && allAreRefresh
        group.isCellularRefreshGroup = isCellularRefreshGroup
        
        let isAppInactive = await MainActor.run {
            UIApplication.shared.applicationState != .active || !UIApplication.shared.isProtectedDataAvailable
        }
        let isRunningInBackgroundOrShortcut = AutomatedExecutionScope.hasActiveAutomatedSession
            || CellularRefreshManager.shared.isShortcutTwoStageMode
            || CellularRefreshManager.shared.isActivelyInjectingInBackground
            || isAppInactive
        group.sharedContext.isAutomatedBackgroundRun = isRunningInBackgroundOrShortcut
        let automatedSessionToken: UUID? = isRunningInBackgroundOrShortcut ? AutomatedExecutionScope.beginSession() : nil
        defer {
            if let token = automatedSessionToken {
                AutomatedExecutionScope.endSession(token)
            }
        }

        // Không bắt buộc Wi-Fi ở đầu nếu đang ở chế độ 4G (cả khi Cài IPA lẫn Làm mới ứng dụng)
        if !isCellularActive {
            do {
                try await ensureMinimuxerReady()
            } catch {
                if isRunningInBackgroundOrShortcut {
                    group.error = error
                    for operation in operations {
                        let elapsed = CFAbsoluteTimeGetCurrent() - group.operationStartTime
                        operation.logSummary(status: "FAILED", elapsed: elapsed, error: error)
                    }
                    throw error
                }
                let targetAppName = operations.first?.app.name ?? "SideStore"
                await PipelineExecutor.presentDiagnosticErrorAlertOnce(
                    for: group,
                    phase: .systemPush,
                    stepName: "ensureMinimuxerReady",
                    appName: targetAppName,
                    error: error
                )
                let cancelError = OperationError.cancelled
                group.error = cancelError
                for operation in operations {
                    let elapsed = CFAbsoluteTimeGetCurrent() - group.operationStartTime
                    operation.logSummary(status: "CANCELLED", elapsed: elapsed, error: cancelError)
                }
                throw cancelError
            }
        } else if (try? await fetchUDID(forceLive: false)) == nil {
            // Đảm bảo luôn có UDID từ Keychain hoặc Minimuxer trước khi gọi Apple API (giới hạn 1.5s ở Stage 1 để không lẹm quỹ 24.5s)
            let udidTimeout: TimeInterval = CellularRefreshManager.shared.isShortcutTwoStageMode ? 1.5 : 5.0
            _ = await CellularRefreshManager.shared.waitForMinimuxerReady(timeout: udidTimeout)
        }
        
        group.progress.totalUnitCount = Int64(operations.count * 100)
        group.progress.completedUnitCount = 1
        
        for operation in operations
        {
            let progress = Progress.discreteProgress(totalUnitCount: 100)
            self.progress.set(progress, for: operation)
            group.progress.addChild(progress, withPendingUnitCount: 100)
        }
        
        if !isCellularActive {
            let unhandledOperations = operations.filter { operation in
                let isSideStore = (operation.app as? ALTApplication)?.isAltStoreApp == true ||
                                   operation.bundleIdentifier.isAltStoreAppID
                
                if isSideStore {
                    return handler.preflightChecksHandler.isResignActive == true
                }
                return true
            }
            
            do {
                let preflightContext = StandaloneOperationContext(steps: .preflightChecks, dbBackgroundContext: group.dbContext)
                let validateOp = try PreflightChecksOperation(
                    operations: unhandledOperations,
                    handler: handler.preflightChecksHandler,
                    context: preflightContext
                )
                try await validateOp.execute()
            } catch {
                if PipelineExecutor.isCancellationError(error) {
                    group.error = OperationError.cancelled
                    for operation in operations {
                        let elapsed = CFAbsoluteTimeGetCurrent() - group.operationStartTime
                        operation.logSummary(status: "CANCELLED", elapsed: elapsed, error: error)
                    }
                    throw OperationError.cancelled
                }
                
                if isRunningInBackgroundOrShortcut {
                    group.error = error
                    for operation in operations {
                        let elapsed = CFAbsoluteTimeGetCurrent() - group.operationStartTime
                        operation.logSummary(status: "FAILED", elapsed: elapsed, error: error)
                    }
                    throw error
                }
                
                let targetAppName = operations.first?.app.name ?? "SideStore"
                await PipelineExecutor.presentDiagnosticErrorAlertOnce(
                    for: group,
                    phase: .authorization,
                    stepName: "preflightChecks",
                    appName: targetAppName,
                    error: error
                )
                let cancelError = OperationError.cancelled
                group.error = cancelError
                for operation in operations {
                    let elapsed = CFAbsoluteTimeGetCurrent() - group.operationStartTime
                    operation.logSummary(status: "CANCELLED", elapsed: elapsed, error: cancelError)
                }
                throw cancelError
            }
        }
        
        let sortedOperations = operations.sorted { op1, op2 in
            let isOp1Self = (op1.app as? ALTApplication)?.isAltStoreApp == true || op1.bundleIdentifier.isAltStoreAppID || op1.bundleIdentifier == Bundle.main.bundleIdentifier
            let isOp2Self = (op2.app as? ALTApplication)?.isAltStoreApp == true || op2.bundleIdentifier.isAltStoreAppID || op2.bundleIdentifier == Bundle.main.bundleIdentifier
            if isOp1Self != isOp2Self {
                return !isOp1Self
            }
            return false
        }
        
        let operationsCount = sortedOperations.count
        debugLog("[PipelineRunner] Configured fast pipeline for \(operationsCount) operation(s): isCellularRefreshGroup = \(isCellularRefreshGroup)")

        var shouldAbortRemainingInBackground = false

        for operation in sortedOperations {
            // Nếu người dùng đã nhấn "Tắt Thông Báo" ở ứng dụng trước đó trong cùng group (hoặc đã lỗi khi chạy ngầm) -> dừng ngay lập tức, không chạy tiếp ứng dụng sau
            if PipelineExecutor.hasPresentedAlert(for: group) || Task.isCancelled || shouldAbortRemainingInBackground {
                progress.set(nil, for: operation)
                group.set(.failure(OperationError.cancelled), forAppWithBundleIdentifier: operation.bundleIdentifier)
                continue
            }
            
            try await self.performOperation(for: operation, handler: handler, group: group, operationsCount: operationsCount)

            if isRunningInBackgroundOrShortcut,
               case .failure(let opError) = group.results[operation.bundleIdentifier],
               !PipelineExecutor.isCancellationError(opError)
            {
                shouldAbortRemainingInBackground = true
                debugLog("[PipelineRunner] Background/Shortcut fail-fast triggered after error on \(operation.bundleIdentifier); skipping remaining apps.")
            }
        }

        // Chỉ thực hiện tiêm batch profile nếu chưa từng bị lỗi / bấm tắt thông báo
        if isCellularRefreshGroup && !group.sharedContext.pendingProfiles.isEmpty && !PipelineExecutor.hasPresentedAlert(for: group) && !shouldAbortRemainingInBackground {
            let orderedBatches = sortedOperations.compactMap { group.sharedContext.pendingProfiles[$0.bundleIdentifier] }
            
            if CellularRefreshManager.shared.isShortcutTwoStageMode {
                debugLog("[PipelineRunner] Shortcut Stage 1: Staged \(orderedBatches.count) app(s) for Stage 2 injection.")
                CellularRefreshManager.shared.stagedBatches = orderedBatches
                for op in sortedOperations {
                    self.progress.progress(for: op)?.completedUnitCount = 100
                }
            } else {
                debugLog("[PipelineRunner] Starting batch profile injection for \(group.sharedContext.pendingProfiles.count) app(s)...")
                do {
                    let injectContext = StandaloneOperationContext(steps: .injectBatchProfiles, dbBackgroundContext: group.dbContext)
                    let injectOp = try InjectBatchProfilesOperation(
                        batches: orderedBatches,
                        context: injectContext,
                        onAppCompleted: { [weak self] bundleID in
                            if let op = sortedOperations.first(where: { $0.bundleIdentifier == bundleID }) {
                                self?.progress.progress(for: op)?.completedUnitCount = 100
                            }
                        }
                    )
                    try await injectOp.execute()
                } catch {
                    if isRunningInBackgroundOrShortcut {
                        group.error = error
                        throw error
                    }
                    await PipelineExecutor.presentDiagnosticErrorAlertOnce(
                        for: group,
                        phase: .systemPush,
                        stepName: "injectBatchProfiles",
                        appName: "Làm mới (\(orderedBatches.count) ứng dụng)",
                        error: error
                    )
                    group.error = OperationError.cancelled
                    throw OperationError.cancelled
                }
            }
        }

        let shouldReloadWidgets = !(isCellularRefreshGroup && CellularRefreshManager.shared.isShortcutTwoStageMode)
        let hasSuccessfulOperation = group.results.values.contains {
            if case .success = $0 { return true }
            return false
        }
        if shouldReloadWidgets && hasSuccessfulOperation {
            debugLog("[PipelineRunner] Reloading widget timelines once for completed batch...")
            await WidgetDataManager.publishCurrentInstalledApps(in: group.dbContext)
            debugLog("[PipelineRunner] Reloading COMPLETE for widget timelines.")
        }

        await MainActor.run {
            group.completionHandler?(group.results)
        }
        
        return group
    }
    
    func performOperation(for operation: AppOperation, handler: PipelineExecutionHandler, group: RefreshGroup, operationsCount: Int = 1) async throws {
        debugLog("[AppManager] performOperation: Starting execution for app: \(operation.bundleIdentifier)")
        defer {
            Task { @MainActor in
                DatabaseManager.shared.viewContext.processPendingChanges()
            }
        }
        do {
            let result = try await self.performPipeline(for: operation, handler: handler, group: group, operationsCount: operationsCount)
            if !group.isCellularRefreshGroup {
                progress.set(nil, for: operation)
                debugLog("[AppManager] performOperation: completed successfully. progress was reset for installedApp: \(result.bundleIdentifier)")
            }
            
            let bundleID = result.bundleIdentifier
            let dbContext = group.dbContext
            do {
                try await dbContext.perform {
                    let hasChanges = dbContext.hasChanges
                    if hasChanges {
                        try dbContext.save()
                    }
                    debugLog("[AppManager] performOperation: Context changes were saved for installedApp: \(bundleID)")
                }
            } catch {
                debugLog("[AppManager] perform(): Failed to save InstalledApp to database. \(error.localizedDescription)")
            }
            
            group.set(.success(result), forAppWithBundleIdentifier: bundleID)
            debugLog("[AppManager] performOperation: Execution SUCCESS for app: \(operation.bundleIdentifier)")
            
            let elapsed = CFAbsoluteTimeGetCurrent() - group.operationStartTime
            operation.logSummary(status: "SUCCESS", elapsed: elapsed)
            
            if result.bundleIdentifier == StoreApp.altstoreAppID && !CellularRefreshManager.shared.isShortcutTwoStageMode {
                do {
                    let context = StandaloneOperationContext(steps: .scheduleExpirationWarningNotification, dbBackgroundContext: group.dbContext)
                    let scheduleNotifOp = try ScheduleExpirationWarningNotificationOperation(
                        installedApp: result,
                        context: context
                    )
                    try await scheduleNotifOp.execute()
                } catch {
                    debugLog("[PipelineRunner] Non-fatal warning notification scheduling skipped: \(error)")
                }
            }
            
            if !group.isCellularRefreshGroup {
                await CellularRefreshManager.shared.turnOnDataIfNeeded()
            }
        } catch {
            if !group.isCellularRefreshGroup {
                await CellularRefreshManager.shared.turnOnDataIfNeeded()
            }
            progress.set(nil, for: operation)
            
            let elapsed = CFAbsoluteTimeGetCurrent() - group.operationStartTime
            // Nhận diện đầy đủ cả OperationError.cancelled khi người dùng đã nhấn "Tắt Thông Báo"
            let isCancelled = PipelineExecutor.isCancellationError(error) || PipelineExecutor.hasPresentedAlert(for: group)
            let status = isCancelled ? "CANCELLED" : "FAILED"
            if isCancelled {
                debugLog("[AppManager] performOperation: Execution CANCELLED for app: \(operation.bundleIdentifier)")
            } else {
                debugLog("[AppManager] performOperation: Execution FAILED for app: \(operation.bundleIdentifier) with error: \(error.localizedDescription)")
            }
            operation.logSummary(status: status, elapsed: elapsed, error: error)
            
            if isCancelled {
                group.set(.failure(OperationError.cancelled), forAppWithBundleIdentifier: operation.bundleIdentifier)
                return
            }
            
            let mappedError = logger.getMappedError(for: operation, error: error)
            
            logger.log(error, operation: operation.loggedErrorOperation, app: operation.app)
            
            group.set(.failure(mappedError), forAppWithBundleIdentifier: operation.bundleIdentifier)
        }
    }
    
    private func performPipeline(for operation: AppOperation, handler: PipelineExecutionHandler, group: RefreshGroup, operationsCount: Int = 1) async throws -> InstalledApp
    {
        do {
            let verifiedApp = try await performSinglePipelineAttempt(
                for: operation,
                handler: handler,
                group: group,
                operationsCount: operationsCount
            )
            // Apple đã duyệt thành công ID của ứng dụng đã cài -> chính thức chốt lưu máy chủ này!
            await AnisetteProvider.confirmDispatchedServerApprovedByApple()
            return verifiedApp
        } catch {
            // Nếu bản thân AnisetteProvider đã quét cạn toàn bộ dàn máy chủ mà không máy nào sống (ví dụ mất sóng 4G),
            // thoát ngay để ghi log sạch trước vạch 26.5s thay vì quay vòng lại từ đầu!
            if error is AnisetteFailoverExhaustedError {
                await AnisetteProvider.invalidateHotCache()
                throw error
            }

            let allowRotation = group.sharedContext.isAutomatedBackgroundRun || !UserDefaults.standard.disableAnisetteRotation
            let canAttemptFailover = !Task.isCancelled
                && allowRotation
                && !PipelineExecutor.isCancellationError(error)
                && !PipelineExecutor.hasPresentedAlert(for: group)
                && group.sharedContext.pendingProfiles.isEmpty
                && (!UserDefaults.standard.useOnDeviceAnisette || group.sharedContext.isAutomatedBackgroundRun)
                && OvernightRefreshBudgetClock.shared.hasAtLeast(5.5)
                && AnisetteProvider.isAppleAnisetteRejectionError(error)

            guard canAttemptFailover else {
                throw error
            }

            var primaryFailedSet = Set<String>()
            var excludedServers = Set<String>()
            if let failedURL = await AnisetteProvider.lastDispatchedServerURL() {
                primaryFailedSet.insert(failedURL)
                excludedServers.insert(failedURL)
                await AnisetteProvider.quarantineAppleRejectedServer(failedURL)
                debugLog("[PipelineRunner] Anisette server '\(failedURL)' failed Apple verification for installed App ID '\(operation.bundleIdentifier)' (\(error.localizedDescription)). Switching to next pre-baked server compartment...")
            } else {
                await AnisetteProvider.quarantineAppleRejectedServer(nil)
                debugLog("[PipelineRunner] Current Anisette server failed Apple verification for installed App ID '\(operation.bundleIdentifier)' (\(error.localizedDescription)). Switching to next pre-baked server compartment...")
            }

            var lastFailoverError: Error = error

            let isBackgroundRun = group.sharedContext.isAutomatedBackgroundRun
            let maxPhaseAAttempts = isBackgroundRun ? 2 : 3
            let candidateTimeout: TimeInterval = isBackgroundRun ? 2.6 : 3.2

            // Pha A: Ưu tiên chọn ngay máy chủ dự phòng ĐÃ CÓ SẴN ngăn thẻ adi.pb riêng trong Vault (chỉ mất ~0.8s lấy OTP)
            for attemptIndex in 1...maxPhaseAAttempts {
                try Task.checkCancellation()
                if !OvernightRefreshBudgetClock.shared.hasAtLeast(5.5)
                    || (isBackgroundRun && (CFAbsoluteTimeGetCurrent() - group.operationStartTime) > 18.0) {
                    debugLog("[PipelineRunner] Overnight budget tight; stopping Phase A failover loop safely.")
                    break
                }
                guard let candidate = await AnisetteProvider.prepareNextRankedCandidateForAppleVerification(
                    excluding: excludedServers,
                    forceFreshIdentity: false,
                    timeoutPerServer: candidateTimeout
                ) else {
                    break
                }

                excludedServers.insert(candidate.serverURLString)
                group.sharedContext.resetForAnisetteFailoverRetry()
                progress.progress(for: operation)?.completedUnitCount = 0
                await AnisetteProvider.stagePreparedCandidateForNextFetch(candidate)

                debugLog("[PipelineRunner] Pre-baked Server Failover Try #\(attemptIndex): verifying '\(candidate.serverURLString)' with Apple using App ID '\(operation.bundleIdentifier)'...")
                do {
                    let rescued = try await performSinglePipelineAttempt(
                        for: operation,
                        handler: handler,
                        group: group,
                        operationsCount: operationsCount
                    )
                    await AnisetteProvider.commitAppleVerifiedCandidate(candidate)
                    return rescued
                } catch {
                    lastFailoverError = error
                    if PipelineExecutor.isCancellationError(error) || PipelineExecutor.hasPresentedAlert(for: group) || Task.isCancelled {
                        await AnisetteProvider.invalidateHotCache()
                        throw error
                    }
                    await AnisetteProvider.quarantineAppleRejectedServer(candidate.serverURLString)
                    if !AnisetteProvider.isAppleAnisetteRejectionError(error) || (error is AnisetteFailoverExhaustedError) {
                        debugLog("[PipelineRunner] Candidate '\(candidate.serverURLString)' hit terminal/non-Anisette error (\(error.localizedDescription)); stopping rotation safely.")
                        await AnisetteProvider.invalidateHotCache()
                        throw error
                    }
                    debugLog("[PipelineRunner] Candidate '\(candidate.serverURLString)' rejected by Apple for App ID '\(operation.bundleIdentifier)'.")
                    try? await Task.sleep(nanoseconds: 80_000_000)
                }
            }

            // Pha B (Lượt chốt an toàn): Chỉ khi các ngăn adi.pb sẵn có đều bị Apple từ chối VÀ đồng hồ vẫn còn >= 7.0s,
            // mới tạo 1 định danh mới sạch trên máy chủ V3 nhanh nhất (tránh đứt gánh 4-roundtrip GSA ở giây cuối!).
            try Task.checkCancellation()
            let canRunPhaseB = OvernightRefreshBudgetClock.shared.hasAtLeast(7.0)
                && (!isBackgroundRun || (CFAbsoluteTimeGetCurrent() - group.operationStartTime) < 19.0)
            if canRunPhaseB, let freshCandidate = await AnisetteProvider.prepareNextRankedCandidateForAppleVerification(
                excluding: primaryFailedSet,
                forceFreshIdentity: true,
                timeoutPerServer: isBackgroundRun ? 4.5 : 5.0
            ) {
                try Task.checkCancellation()
                group.sharedContext.resetForAnisetteFailoverRetry()
                progress.progress(for: operation)?.completedUnitCount = 0
                await AnisetteProvider.stagePreparedCandidateForNextFetch(freshCandidate)

                debugLog("[PipelineRunner] Final clean identity verification via V3 server '\(freshCandidate.serverURLString)' using App ID '\(operation.bundleIdentifier)'...")
                do {
                    let rescued = try await performSinglePipelineAttempt(
                        for: operation,
                        handler: handler,
                        group: group,
                        operationsCount: operationsCount
                    )
                    await AnisetteProvider.commitAppleVerifiedCandidate(freshCandidate)
                    return rescued
                } catch {
                    lastFailoverError = error
                    await AnisetteProvider.invalidateHotCache()
                    throw error
                }
            }

            await AnisetteProvider.invalidateHotCache()
            throw lastFailoverError
        }
    }

    private func performSinglePipelineAttempt(for operation: AppOperation, handler: PipelineExecutionHandler, group: RefreshGroup, operationsCount: Int = 1) async throws -> InstalledApp
    {
        let pipelineSteps = PipelineStepDefinition.steps(for: operation)
        let resolvedActiveCert = (CertificateManager.shared.activeCertificate ?? (try? CertificateManager.shared.loadActiveCertificate()))?.certificate
        let context = InstallAppOperationContext(
            pipelineSteps: pipelineSteps,
            bundleIdentifier: operation.bundleIdentifier,
            dbBackgroundContext: group.dbContext,
            sharedContext: group.sharedContext,
            handler: handler,
            additionalEntitlements: defaultEntitlements,
            activeSigningCertificate: resolvedActiveCert
        )
        context.isCellularRefreshGroup = group.isCellularRefreshGroup
        context.isAutomatedBackgroundRun = group.sharedContext.isAutomatedBackgroundRun
        context.groupOperationsCount = operationsCount
        
        // Luôn mặc định chỉ xin chứng chỉ/Provisioning Profile cho App chính
        context.useMainProfile = true
        
        switch operation {
            case .install(_, let customID), .reinstall(_, let customID):
                context.customBundleIdentifier = customID
            case .update(_, let customID):
                context.customBundleIdentifier = customID
                context.isStoreUpdate = true
            case .resign(_, let mode):
                context.alternateIconMode = mode
            default:
                break
        }
        
        if let app = operation.app as? InstalledApp {
            context.installedApp = app
            
            let dbContext = group.dbContext
            let (fingerprint, resignedID, customID, fileURL) = await dbContext.perform {
                if !app.useMainProfile {
                    app.useMainProfile = true
                }
                return (
                    app.appBundleFingerprint,
                    app.resignedBundleIdentifier.trimmingCharacters(in: .whitespacesAndNewlines),
                    app.customBundleIdentifier?.trimmingCharacters(in: .whitespacesAndNewlines),
                    app.fileURL
                )
            }
            
            context.appBundleFingerprint = fingerprint
            // Ép cứng luôn dùng Profile của App chính, không bao giờ tạo thêm App ID cho Extensions khi Refresh
            context.useMainProfile = true
            
            // QUAN TRỌNG: Khi Refresh / Resign một InstalledApp đã có sẵn trên máy,
            // ưu tiên lấy trực tiếp resignedBundleIdentifier (đã có đuôi .TEAM_ID)
            // để tuyệt đối không bị mất đuôi TeamID gây lỗi 9120!
            if !resignedID.isEmpty {
                context.customBundleIdentifier = resignedID
                context.appendTeamID = false
            } else {
                context.customBundleIdentifier = customID
                context.appendTeamID = true
            }
            
            context.targetAppBundle = ALTApplication(fileURL: fileURL)
        }
        
        context.beginInstallationHandler = { (installedApp) in
            group.beginInstallationHandler?(installedApp)
        }
        
        var downloadingApp = operation.app
        if let installedApp = operation.app as? InstalledApp {
            if case .resign = operation { downloadingApp = installedApp }
            else if let storeApp = installedApp.storeApp, !FileManager.default.fileExists(atPath: installedApp.fileURL.path) {
                downloadingApp = storeApp
            }
        }
        
        let permissionReviewMode: PermissionReviewMode
        switch operation {
            case .install, .reinstall: permissionReviewMode = .all
            case .update: permissionReviewMode = .added
            default: permissionReviewMode = .none
        }
        
        let permissionsMode = UserDefaults.standard.permissionCheckingDisabled ? .none : permissionReviewMode
        let operationProgress = progress.progress(for: operation)
        return try await PipelineExecutor.shared.executePipeline(
            steps: pipelineSteps,
            context: context,
            operation: operation,
            group: group,
            downloadingApp: downloadingApp,
            permissionsMode: permissionsMode,
            operationProgress: operationProgress
        )
    }
}

extension RefreshGroup {
    var context: StandaloneOperationContext {
        let ctx = StandaloneOperationContext(steps: [], dbBackgroundContext: dbContext)
        ctx.error = self.error
        return ctx
    }
}
