
//
//  PipelineRunner.swift
//  AltStore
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
                try await self.executePreflightWithAnisetteFailover(
                    unhandledOperations: unhandledOperations,
                    handler: handler,
                    group: group,
                    isRunningInBackgroundOrShortcut: isRunningInBackgroundOrShortcut
                )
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
    
    private func executePreflightWithAnisetteFailover(
        unhandledOperations: [AppOperation],
        handler: PipelineExecutionHandler,
        group: RefreshGroup,
        isRunningInBackgroundOrShortcut: Bool
    ) async throws {
        func runOnce() async throws {
            let preflightContext = StandaloneOperationContext(steps: .preflightChecks, dbBackgroundContext: group.dbContext)
            let validateOp = try PreflightChecksOperation(
                operations: unhandledOperations,
                handler: handler.preflightChecksHandler,
                context: preflightContext
            )
            try await validateOp.execute()
        }

        do {
            try await runOnce()
            await AnisetteProvider.confirmDispatchedServerApprovedByApple()
        } catch {
            let allowRotation = isRunningInBackgroundOrShortcut || !UserDefaults.standard.disableAnisetteRotation
            let canFailover = !Task.isCancelled
                && allowRotation
                && !(error is AnisetteFailoverExhaustedError)
                && !PipelineExecutor.isCancellationError(error)
                && (!UserDefaults.standard.useOnDeviceAnisette || isRunningInBackgroundOrShortcut)
                && OvernightRefreshBudgetClock.shared.hasAtLeast(5.0)
                && AnisetteProvider.isAppleAnisetteRejectionError(error)

            guard canFailover else { throw error }

            var excluded = Set<String>()
            var lastRejectedURL: String?
            if let failedURL = await AnisetteProvider.lastDispatchedServerURL() {
                lastRejectedURL = failedURL
                excluded.insert(failedURL)
                await AnisetteProvider.quarantineAppleRejectedServer(failedURL)
            } else {
                await AnisetteProvider.quarantineAppleRejectedServer(nil)
            }

            if let altCandidate = await AnisetteProvider.nextHedgedStreamCandidate(
                preferredSlot: .primary,
                excluding: excluded,
                forceFreshIdentity: false,
                maxWait: 2.8
            ) {
                await AnisetteProvider.stagePreparedCandidateForNextFetch(altCandidate)
                if let _ = try? await runOnce() {
                    await AnisetteProvider.commitAppleVerifiedCandidate(altCandidate)
                    return
                }
                lastRejectedURL = altCandidate.serverURLString
                excluded.insert(altCandidate.serverURLString)
                await AnisetteProvider.quarantineAppleRejectedServer(altCandidate.serverURLString)
            }

            await AnisetteProvider.quarantineAppleRejectedServer(lastRejectedURL, ttl: 1_800, rejectedSlot: .primary)

            var rescueCandidate = await AnisetteProvider.nextHedgedStreamCandidate(
                preferredSlot: .primary,
                excluding: excluded,
                forceFreshIdentity: true,
                maxWait: 2.5
            )
            if rescueCandidate == nil {
                rescueCandidate = await AnisetteProvider.nextHedgedStreamCandidate(
                    preferredSlot: .primary,
                    excluding: [],
                    forceFreshIdentity: true,
                    maxWait: 4.5
                )
            }

            if let rescueCandidate {
                await AnisetteProvider.stagePreparedCandidateForNextFetch(rescueCandidate)
                try await runOnce()
                await AnisetteProvider.commitAppleVerifiedCandidate(rescueCandidate)
                return
            }

            await AnisetteProvider.invalidateHotCache()
            throw error
        }
    }

    private func resetContextPreservingOtherStagedProfiles(for operation: AppOperation, group: RefreshGroup) {
        let preservedProfiles = group.sharedContext.pendingProfiles.filter { $0.key != operation.bundleIdentifier }
        group.sharedContext.resetForAnisetteFailoverRetry()
        for (bundleID, batch) in preservedProfiles {
            group.sharedContext.pendingProfiles[bundleID] = batch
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
            await AnisetteProvider.confirmDispatchedServerApprovedByApple()
            return verifiedApp
        } catch {
            if error is AnisetteFailoverExhaustedError {
                await AnisetteProvider.invalidateHotCache()
                throw error
            }

            let allowRotation = group.sharedContext.isAutomatedBackgroundRun || !UserDefaults.standard.disableAnisetteRotation
            let canAttemptFailover = !Task.isCancelled
                && allowRotation
                && !PipelineExecutor.isCancellationError(error)
                && !PipelineExecutor.hasPresentedAlert(for: group)
                && (!UserDefaults.standard.useOnDeviceAnisette || group.sharedContext.isAutomatedBackgroundRun)
                && OvernightRefreshBudgetClock.shared.hasAtLeast(5.0)
                && AnisetteProvider.isAppleAnisetteRejectionError(error)

            guard canAttemptFailover else {
                throw error
            }

            var primaryFailedSet = Set<String>()
            var excludedServers = Set<String>()
            var lastRejectedURL: String? = nil
            var lastRejectedIdentifier: UUID? = nil

            if let failedURL = await AnisetteProvider.lastDispatchedServerURL() {
                lastRejectedURL = failedURL
                lastRejectedIdentifier = AnisetteConfigManager.shared.identitySummary(forServerURL: failedURL)?.identifier
                primaryFailedSet.insert(failedURL)
                excludedServers.insert(failedURL)
                await AnisetteProvider.quarantineAppleRejectedServer(failedURL)
                debugLog("[PipelineRunner] Anisette server '\(failedURL)' failed Apple verification for App ID '\(operation.bundleIdentifier)' (\(error.localizedDescription)). Switching instantly to next queued V3 OTP...")
            } else {
                await AnisetteProvider.quarantineAppleRejectedServer(nil)
                debugLog("[PipelineRunner] Current Anisette server failed Apple verification for App ID '\(operation.bundleIdentifier)' (\(error.localizedDescription)). Switching instantly to next queued V3 OTP...")
            }

            var lastFailoverError: Error = error
            let isBackgroundRun = group.sharedContext.isAutomatedBackgroundRun
            var foundAnotherAliveServer = false

            // Pha A: Thử tối đa 1-2 máy chủ V3 khác (nếu có) với khóa .primary để xác định lỗi do IP máy chủ hay do khóa .primary
            let maxPrimarySlotRetries = isBackgroundRun ? 1 : 2
            let streamWaitLimit: TimeInterval = isBackgroundRun ? 2.6 : 3.8

            for attemptIndex in 1...maxPrimarySlotRetries {
                try Task.checkCancellation()
                if !OvernightRefreshBudgetClock.shared.hasAtLeast(4.8)
                    || (isBackgroundRun && (CFAbsoluteTimeGetCurrent() - group.operationStartTime) > 22.5) {
                    debugLog("[PipelineRunner] Overnight budget tight; stopping Phase A failover loop safely.")
                    break
                }
                guard let candidate = await AnisetteProvider.nextHedgedStreamCandidate(
                    preferredSlot: .primary,
                    excluding: excludedServers,
                    forceFreshIdentity: false,
                    maxWait: streamWaitLimit
                ) else {
                    break
                }

                foundAnotherAliveServer = true
                excludedServers.insert(candidate.serverURLString)
                primaryFailedSet.insert(candidate.serverURLString)
                resetContextPreservingOtherStagedProfiles(for: operation, group: group)
                progress.progress(for: operation)?.completedUnitCount = 0
                await AnisetteProvider.stagePreparedCandidateForNextFetch(candidate)

                debugLog("[PipelineRunner] Queued V3 Failover #\(attemptIndex) (slot=primary): verifying '\(candidate.serverURLString)' with Apple using App ID '\(operation.bundleIdentifier)'...")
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
                    lastRejectedURL = candidate.serverURLString
                    lastRejectedIdentifier = candidate.identityIdentifier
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
                }
            }

            // Đánh dấu cooldown cho khóa .primary vừa bị từ chối
            await AnisetteProvider.quarantineAppleRejectedServer(
                lastRejectedURL,
                ttl: 1_800,
                rejectedSlot: .primary
            )

            // Pha B: Xoay sang Chìa khóa Vàng dự phòng (.backup).
            // Nếu chỉ còn ĐÚNG 1 máy chủ sống (!foundAnotherAliveServer), cho phép dùng lại chính máy sống đó với khóa .backup!
            try Task.checkCancellation()
            let hasDistinctBackupKey = AnisetteConfigManager.shared.hasReadyGoldenIdentity(slot: .backup)
            let canRunBackupSlot = hasDistinctBackupKey
                && OvernightRefreshBudgetClock.shared.hasAtLeast(5.2)
                && (!isBackgroundRun || (CFAbsoluteTimeGetCurrent() - group.operationStartTime) < 23.5)

            if canRunBackupSlot {
                var backupSlotCandidate: AnisettePreparedCandidate? = nil
                if foundAnotherAliveServer {
                    backupSlotCandidate = await AnisetteProvider.nextHedgedStreamCandidate(
                        preferredSlot: .backup,
                        excluding: primaryFailedSet,
                        forceFreshIdentity: false,
                        maxWait: isBackgroundRun ? 2.5 : 3.5
                    )
                }
                if backupSlotCandidate == nil {
                    backupSlotCandidate = await AnisetteProvider.nextHedgedStreamCandidate(
                        preferredSlot: .backup,
                        excluding: [],
                        forceFreshIdentity: false,
                        maxWait: isBackgroundRun ? 3.5 : 4.5
                    )
                }

                if let backupSlotCandidate,
                   backupSlotCandidate.identityIdentifier != lastRejectedIdentifier {
                    try Task.checkCancellation()
                    primaryFailedSet.insert(backupSlotCandidate.serverURLString)
                    resetContextPreservingOtherStagedProfiles(for: operation, group: group)
                    progress.progress(for: operation)?.completedUnitCount = 0
                    await AnisetteProvider.stagePreparedCandidateForNextFetch(backupSlotCandidate)

                    debugLog("[PipelineRunner] Backup Golden Key Failover (slot=backup): verifying '\(backupSlotCandidate.serverURLString)' with Apple using App ID '\(operation.bundleIdentifier)'...")
                    do {
                        let rescued = try await performSinglePipelineAttempt(
                            for: operation,
                            handler: handler,
                            group: group,
                            operationsCount: operationsCount
                        )
                        await AnisetteProvider.commitAppleVerifiedCandidate(backupSlotCandidate)
                        return rescued
                    } catch {
                        lastFailoverError = error
                        if PipelineExecutor.isCancellationError(error) || PipelineExecutor.hasPresentedAlert(for: group) || Task.isCancelled {
                            await AnisetteProvider.invalidateHotCache()
                            throw error
                        }
                        await AnisetteProvider.quarantineAppleRejectedServer(
                            backupSlotCandidate.serverURLString,
                            ttl: 1_800,
                            rejectedSlot: .backup
                        )
                        if !AnisetteProvider.isAppleAnisetteRejectionError(error) || (error is AnisetteFailoverExhaustedError) {
                            await AnisetteProvider.invalidateHotCache()
                            throw error
                        }
                    }
                }
            }

            // Pha C: Chốt chặn cuối — Cấp mới định danh sạch (UUID + adi.pb mới tinh).
            // Nếu chỉ có 1 máy chủ sống duy nhất, cấp mới trực tiếp ngay trên máy chủ đó (excluding: [])!
            try Task.checkCancellation()
            let canRunCleanProvision = OvernightRefreshBudgetClock.shared.hasAtLeast(5.5)
                && (!isBackgroundRun || (CFAbsoluteTimeGetCurrent() - group.operationStartTime) < 24.5)
            if canRunCleanProvision {
                var freshCandidate: AnisettePreparedCandidate? = nil
                if foundAnotherAliveServer {
                    freshCandidate = await AnisetteProvider.nextHedgedStreamCandidate(
                        preferredSlot: .primary,
                        excluding: primaryFailedSet,
                        forceFreshIdentity: true,
                        maxWait: isBackgroundRun ? 2.6 : 3.5
                    )
                }
                if freshCandidate == nil {
                    freshCandidate = await AnisetteProvider.nextHedgedStreamCandidate(
                        preferredSlot: .primary,
                        excluding: [],
                        forceFreshIdentity: true,
                        maxWait: isBackgroundRun ? 4.5 : 5.5
                    )
                }

                if let freshCandidate {
                    try Task.checkCancellation()
                    resetContextPreservingOtherStagedProfiles(for: operation, group: group)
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
            context.useMainProfile = true
            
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
