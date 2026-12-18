
//
//  PipelineExecutor.swift
//  SideStore
//
//  Created by Magesh K on 3/8/26.
//  Copyright © 2026 SideStore. All rights reserved.
//

@preconcurrency import UIKit
import SwiftUI
import Foundation
import CoreData
import Darwin
import SideSign
import Minimuxer

final class PipelineExecutor: @unchecked Sendable {
    static let shared = PipelineExecutor()
    private init() {}

    // Executes a flat list of `PipelineExecutionStep` items sequentially.
    // NOTE: Each pipeline step is an atomic operation unit and CANNOT execute another pipeline step
    //       nor trigger any standalone steps. Recursive step nesting or sub-pipeline invocation is strictly disallowed.
    @discardableResult
    func executePipeline(
        steps pipelineSteps: [PipelineExecutionStep],
        context: InstallAppOperationContext,
        operation: AppOperation,
        group: RefreshGroup,
        downloadingApp: AppProtocol,
        permissionsMode: PermissionReviewMode,
        operationProgress: Progress?
    ) async throws -> InstalledApp {
        var finalApp: InstalledApp?
        var didTurnOffCellularInSinglePipeline = false
        
        defer {
            // Đảm bảo nếu luồng đơn lẻ (Refresh 1 app lẻ hoặc Cài IPA lẻ trên 4G) đã tắt 4G
            // mà gặp lỗi dừng sớm trước khi về tới cuối PipelineRunner thì vẫn bật lại 4G an toàn.
            if didTurnOffCellularInSinglePipeline && !group.isCellularRefreshGroup {
                Task {
                    await CellularRefreshManager.shared.turnOnDataIfNeeded()
                }
            }
        }
        
        for pipelineStep in pipelineSteps {
            let step = pipelineStep.step
            
            do {
                if step == .sendApp || (step == .refreshApp && !group.isCellularRefreshGroup) {
                    if !CellularRefreshManager.shared.isShortcutTwoStageMode && CellularRefreshManager.shared.isCellularMode {
                        didTurnOffCellularInSinglePipeline = true
                    }
                }
                
                let stepOutput: InstalledApp?
                do {
                    stepOutput = try await executeStep(
                        step,
                        context: context,
                        appOperation: operation,
                        group: group,
                        downloadingApp: downloadingApp,
                        permissionsMode: permissionsMode,
                        progress: operationProgress
                    )
                } catch {
                    if !Self.isCancellationError(error) && Self.isAppleSessionExpiredError(error) {
                        debugLog("[PipelineExecutor] Detected expired Apple session at step .\(step); recovering session silently and retrying once...")
                        _ = try? await AuthManager.shared.recoverFromExpiredSession()
                        context.prepareForStepRetry(step)
                        stepOutput = try await executeStep(
                            step,
                            context: context,
                            appOperation: operation,
                            group: group,
                            downloadingApp: downloadingApp,
                            permissionsMode: permissionsMode,
                            progress: nil
                        )
                    } else if !Self.isCancellationError(error) && Self.isTransientWakeNetworkError(error, for: step) {
                        debugLog("[PipelineExecutor] Detected transient cold-wake network/VPN hiccup at step .\(step); waiting 1.2s and retrying once...")
                        try? await Task.sleep(nanoseconds: 1_200_000_000)
                        AnisetteDataManager.shared.clearCache()
                        context.prepareForStepRetry(step)
                        stepOutput = try await executeStep(
                            step,
                            context: context,
                            appOperation: operation,
                            group: group,
                            downloadingApp: downloadingApp,
                            permissionsMode: permissionsMode,
                            progress: nil
                        )
                    } else {
                        throw error
                    }
                }
                
                if let result = stepOutput {
                    finalApp = result
                }
            } catch {
                if Self.isCancellationError(error) {
                    throw OperationError.cancelled
                }
                
                if let phase = Self.monitoredPhase(for: step) {
                    let isAppInactive = await MainActor.run { UIApplication.shared.applicationState != .active }
                    let isRunningInBackgroundOrShortcut = CellularRefreshManager.shared.isShortcutTwoStageMode
                        || CellularRefreshManager.shared.isActivelyInjectingInBackground
                        || isAppInactive
                    
                    // Khi chạy ngầm / qua Phím tắt trên màn hình khóa:
                    // KHÔNG bật hộp thoại UI (tránh treo 24s) và ném thẳng lỗi thật về PipelineRunner / RefreshAllAppsIntent
                    // (không ghi trùng LoggedError lần 1 ở đây vì PipelineRunner/ShortcutRefreshAuditRecorder sẽ ghi chuẩn xác nguyên nhân gốc).
                    if isRunningInBackgroundOrShortcut {
                        throw error
                    }

                    let actionTitle = Self.actionFailureTitle(for: operation)
                    
                    // 1. Lưu lỗi trực tiếp vào CoreData (LoggedError) để hiển thị trong ErrorLogViewController (khi mở app trực tiếp)
                    await Self.recordDiagnosticErrorToDatabase(
                        for: group,
                        error: error,
                        phase: phase,
                        stepName: "\(step)",
                        operation: operation
                    )
                    
                    // 2. Hiển thị bảng thông báo lỗi CSS duy nhất 1 lần với Chi tiết kỹ thuật trực tiếp (chỉ khi mở app trực tiếp)
                    await Self.presentDiagnosticErrorAlertOnce(
                        for: group,
                        phase: phase,
                        stepName: "\(step)",
                        appName: actionTitle,
                        error: error
                    )
                    
                    // 3. Ném lỗi cancelled để chặn Alert mặc định của hệ thống hiện trùng lặp
                    throw OperationError.cancelled
                } else {
                    throw error
                }
            }
        }
        
        guard let resultApp = finalApp ?? context.installedApp ?? (operation.app as? InstalledApp) else {
            throw OperationError.invalidParameters("Could not resolve installed app for '\(operation.app.name)'")
        }
        return resultApp
    }

    private func executeStep(
        _ step: PipelineStep,
        context: InstallAppOperationContext,
        appOperation: AppOperation,
        group: RefreshGroup,
        downloadingApp: AppProtocol,
        permissionsMode: PermissionReviewMode,
        progress: Progress?
    ) async throws -> InstalledApp? {
        var result: Any? = "()"
        var loggerType: any OperationLogging.Type
        
        defer {
            logOperationResult(result: result, loggerType: loggerType, operation: step)
        }

        do {
            switch step {
            case .preflightChecks:
                loggerType = PreflightChecksOperation.self
                let handler = context.handler.preflightChecksHandler
                let step = try PreflightChecksOperation(operations: [appOperation],
                                                        handler: handler,
                                                        context: group.context)
                result = try await step.execute(parentProgress: progress)
                return nil
                
            case .userCustomization:
                loggerType = UserCustomizationOperation.self
                let step = try UserCustomizationOperation(context: context)
                result = try await step.execute(parentProgress: progress)
                return nil
                
            case .downloadApp:
                loggerType = DownloadAppOperation.self
                let downloadedAppURL = context.temporaryDirectory.appendingPathComponent("App.app")
                let step = try DownloadAppOperation(app: downloadingApp,
                                                    destinationURL: downloadedAppURL,
                                                    context: context)
                let downloadedAppBundle = try await step.execute(parentProgress: progress)
                context.targetAppBundle = downloadedAppBundle
                result = downloadedAppBundle
                return nil
                
            case .verifyApp:
                loggerType = VerifyAppOperation.self
                let step = try VerifyAppOperation(permissionsMode: permissionsMode, context: context)
                result = try await step.execute(parentProgress: progress)
                return nil
                
            case .cacheApp:
                loggerType = CacheAppOperation.self
                let step = try CacheAppOperation(context: context)
                result = try await step.execute(parentProgress: progress)
                return nil
                
            case .stageApp:
                loggerType = StageAppOperation.self
                let step = try StageAppOperation(context: context)
                result = try await step.execute(parentProgress: progress)
                return nil
                
            case .removeAppExtensions:
                loggerType = RemoveAppExtensionsOperation.self
                let localAppExtensions = (appOperation.app as? ALTApplication)?.appExtensions
                let step = try RemoveAppExtensionsOperation(context: context, localAppExtensions: localAppExtensions)
                result = try await step.execute(parentProgress: progress)
                return nil
                
            case .fetchProvisioningProfiles:
                loggerType = FetchProvisioningProfilesOperation.self
                let step = try FetchProvisioningProfilesOperation(context: context)
                let profiles = try await step.execute(parentProgress: progress)
                context.provisioningProfiles = profiles
                result = profiles
                return nil
                
            case .prepareAppExtensionBundleIDs:
                loggerType = PrepareAppExtensionBundleIDsOperation.self
                let step = try PrepareAppExtensionBundleIDsOperation(context: context)
                try await step.execute(parentProgress: progress)
                return nil
                
            case .changeAppIcon:
                loggerType = ChangeAppIconOperation.self
                let step = try ChangeAppIconOperation(context: context)
                result = try await step.execute(parentProgress: progress)
                return nil
                
            case .resignApp:
                loggerType = ResignAppOperation.self
                let step = try ResignAppOperation(context: context)
                let resignedAppBundle = try await step.execute(parentProgress: progress)
                context.resignedAppBundle = resignedAppBundle
                result = resignedAppBundle
                return nil
                
            case .exportResignedIPA:
                loggerType = ExportResignedIpaOperation.self
                let step = try ExportResignedIpaOperation(context: context)
                result = try await step.execute(parentProgress: progress)
                return nil
                
            case .createIPA:
                loggerType = CreateIpaOperation.self
                let step = try CreateIpaOperation(context: context)
                let ipaURL = try await step.execute(parentProgress: progress)
                context.ipaURL = ipaURL
                result = ipaURL
                return nil
                
            case .sendApp:
                loggerType = SendAppOperation.self
                // Nếu đang cài IPA qua 4G, tự động ngắt 4G sang VPN nội bộ trước khi đẩy IPA
                if !CellularRefreshManager.shared.isShortcutTwoStageMode && CellularRefreshManager.shared.isCellularMode {
                    _ = await CellularRefreshManager.shared.turnOffDataIfNeeded()
                }
                let step = try SendAppOperation(context: context)
                result = try await step.execute(parentProgress: progress)
                return nil
                
            case .installApp:
                loggerType = InstallAppOperation.self
                let step = try InstallAppOperation(context: context, app: appOperation.app)
                let installedApp = try await step.execute(parentProgress: progress)
                context.installedApp = installedApp
                result = installedApp
                if let index = UserDefaults.standard.legacySideloadedApps?.firstIndex(of: installedApp.bundleIdentifier) {
                    UserDefaults.standard.legacySideloadedApps?.remove(at: index)
                }
                return installedApp
                
            case .stageBackupApp:
                loggerType = StageBackupAppOperation.self
                let installedApp = appOperation.app as? InstalledApp
                let step = try StageBackupAppOperation(app: installedApp, context: context)
                let resultApp = try await step.execute(parentProgress: progress)
                context.installedApp = resultApp
                result = resultApp
                return resultApp
                
            case .refreshApp:
                loggerType = RefreshAppOperation.self
                // Nếu đang Refresh 1 app lẻ trực tiếp trên 4G (không nằm trong batch isCellularRefreshGroup),
                // tự động tắt 4G sau khi đã tải xong Provisioning Profile từ Apple để tiêm Profile qua LocalDevVPN.
                if !group.isCellularRefreshGroup &&
                   !CellularRefreshManager.shared.isShortcutTwoStageMode &&
                   CellularRefreshManager.shared.isCellularMode {
                    _ = await CellularRefreshManager.shared.turnOffDataIfNeeded()
                }
                let step = try RefreshAppOperation(context: context)
                let installedApp = try await step.execute(parentProgress: progress)
                context.installedApp = installedApp
                result = installedApp
                return installedApp
                
            case .backupAppData:
                loggerType = PerformBackupRestoreOperation.self
                let step = try PerformBackupRestoreOperation(action: .backup, context: context)
                result = try await step.execute(parentProgress: progress)
                return nil
                
            case .restoreAppData:
                loggerType = PerformBackupRestoreOperation.self
                let step = try PerformBackupRestoreOperation(action: .restore, context: context)
                result = try await step.execute(parentProgress: progress)
                return nil
                
            case .removeBackupData:
                loggerType = RemoveBackupDataOperation.self
                let step = try RemoveBackupDataOperation(context: context)
                result = try await step.execute(parentProgress: progress)
                return nil
                
            case .uninstallApp:
                loggerType = UninstallAppOperation.self
                let step = try UninstallAppOperation(context: context)
                let installedApp = try await step.execute(parentProgress: progress)
                context.installedApp = installedApp
                result = installedApp
                return installedApp

            case .markAppInactive:
                loggerType = MarkAppInactiveOperation.self
                let step = try MarkAppInactiveOperation(context: context)
                let installedApp = try await step.execute(parentProgress: progress)
                context.installedApp = installedApp
                result = installedApp
                return installedApp
                
            case .removeApp:
                loggerType = RemoveAppOperation.self
                let step = try RemoveAppOperation(context: context)
                let installedApp = try await step.execute(parentProgress: progress)
                context.installedApp = installedApp
                result = installedApp
                return installedApp
                
            case .deactivateApp:
                loggerType = DeactivateAppOperation.self
                let app = appOperation.app as? InstalledApp
                let step = try DeactivateAppOperation(app: app, context: context)
                let installedApp = try await step.execute(parentProgress: progress)
                context.installedApp = installedApp
                result = installedApp
                return installedApp
                
            case .cleanStagedApp:
                loggerType = CleanStagedAppOperation.self
                let step = try CleanStagedAppOperation(context: context)
                result = try await step.execute(parentProgress: progress)
                return nil
                
            case .verifyCertificate:
                loggerType = VerifyCertificateOperation.self
                var willResign = true
                if case .refresh = appOperation { willResign = false }
                let step = try VerifyCertificateOperation(context: context, willResign: willResign)
                result = try await step.execute(parentProgress: progress)
                return nil
                
            case .updateAppCertificate:
                loggerType = UpdateAppCertificateOperation.self
                let step = try UpdateAppCertificateOperation(context: context)
                result = try await step.execute(parentProgress: progress)
                return nil
                
            case .embedSigningCert:
                loggerType = EmbedSigningCertOperation.self
                let step = try EmbedSigningCertOperation(context: context)
                result = try await step.execute(parentProgress: progress)
                return nil

            case .cacheSigningCert:
                loggerType = CacheSigningCertOperation.self
                let step = try CacheSigningCertOperation(context: context)
                result = try await step.execute(parentProgress: progress)
                return nil

            case .cacheResignedMetadata:
                loggerType = CacheResignedMetadataOperation.self
                let step = try CacheResignedMetadataOperation(context: context)
                result = try await step.execute(parentProgress: progress)
                return nil

            case .patchInfoPlist:
                loggerType = PatchInfoPlistOperation.self
                let step = try PatchInfoPlistOperation(context: context)
                result = try await step.execute(parentProgress: progress)
                return nil
            }
        } catch {
            result = error
            throw error
        }
    }

    private func logOperationResult(result: Any?, loggerType: any OperationLogging.Type, operation: any OperationStep) {
        if UserDefaults.standard.isVerboseOperationsLoggingEnabled &&
           OperationsLoggingControl.isLoggingEnabled(for: loggerType.self)
        {
            let resultStatus = (result is Error) ? "FAILURE" : "SUCCESS"
            debugLog(
            """
            [PipelineExecutor] ====> OPERATION: .\(operation) completed with: \(resultStatus) <====
                • Component: '\(loggerType)'
                • Result: \(result ?? "nil")
                
            """
            )
        }
    }
}

// MARK: - 🛡️ HỆ THỐNG THÔNG BÁO LỖI TRỰC TIẾP (KHÔNG ĐOÁN MÒ, HIỆN RÕ CHI TIẾT KỸ THUẬT)
extension PipelineExecutor {

    // MARK: - 🔒 CHỐT CHẶN HIỂN THỊ & LƯU LOG 1 LẦN DUY NHẤT
    private static let alertStateLock = NSLock()
    private static var alertedGroupIDs: Set<ObjectIdentifier> = []
    private static var loggedDatabaseGroupIDs: Set<ObjectIdentifier> = []
    private static var loggedDatabaseGroupKeys: Set<String> = []
    private static var isPresentingDiagnosticAlert: Bool = false
    private static var lastAlertDismissTimestamp: CFAbsoluteTime = 0
    private static var lastDatabaseLogTimestamp: CFAbsoluteTime = 0

    /// Kiểm tra xem bản thân `error` có phải là lỗi huỷ hay không (Không dùng `Task.isCancelled` để tránh xoá nhầm lỗi thật)
    static func isCancellationError(_ error: Error) -> Bool {
        if error is CancellationError {
            return true
        }
        let nsErr = error as NSError
        let cancelledNSError = (OperationError.cancelled as Error) as NSError
        if (nsErr.domain == NSCocoaErrorDomain && nsErr.code == NSUserCancelledError) ||
           (nsErr.domain == NSURLErrorDomain && nsErr.code == NSURLErrorCancelled) ||
           (nsErr.domain == cancelledNSError.domain && nsErr.code == cancelledNSError.code) {
            return true
        }
        if let opErr = error as? OperationError, String(describing: opErr).lowercased() == "cancelled" {
            return true
        }
        if let minErr = error as? MinimuxerError, String(describing: minErr).lowercased() == "cancelled" {
            return true
        }
        return false
    }

    /// Kiểm tra lỗi hết hạn phiên đăng nhập Apple ID trên cả tiếng Anh, tiếng Việt và mã lỗi nội bộ
    static func isAppleSessionExpiredError(_ error: Error) -> Bool {
        let tech = Self.extractTechnicalDetails(error)
        let combined = "\(tech.detailText) \(String(describing: error))".lowercased()
        return combined.contains("session has expired")
            || combined.contains("session expired")
            || combined.contains("invalidsession")
            || combined.contains("invalid session")
            || combined.contains("please log in")
            || combined.contains("please sign in")
            || combined.contains("phiên đăng nhập")
            || (combined.contains("phiên") && combined.contains("hết hạn"))
    }

    /// Kiểm tra lỗi rớt gói mạng/DNS/TLS thoáng qua lúc 6h sáng khi sóng 4G + VPN máy chủ vừa thức dậy sau đêm ngủ sâu
    static func isTransientWakeNetworkError(_ error: Error, for step: PipelineStep) -> Bool {
        switch step {
        case .verifyCertificate,
             .fetchProvisioningProfiles,
             .prepareAppExtensionBundleIDs,
             .updateAppCertificate:
            break
        default:
            return false
        }

        let tech = Self.extractTechnicalDetails(error)
        if tech.domain == NSURLErrorDomain {
            let transientCodes: Set<Int> = [
                NSURLErrorTimedOut,
                NSURLErrorCannotFindHost,
                NSURLErrorCannotConnectToHost,
                NSURLErrorNetworkConnectionLost,
                NSURLErrorDNSLookupFailed,
                NSURLErrorNotConnectedToInternet,
                NSURLErrorSecureConnectionFailed
            ]
            if transientCodes.contains(tech.code) {
                return true
            }
        }

        let lower = tech.detailText.lowercased()
        return lower.contains("anisette")
            || lower.contains("timed out")
            || lower.contains("network connection was lost")
            || lower.contains("appears to be offline")
            || lower.contains("could not connect to the server")
            || lower.contains("hostname could not be found")
    }

    /// Kiểm tra xem `RefreshGroup` này đã từng hiển thị bảng thông báo lỗi hay chưa
    static func hasPresentedAlert(for group: RefreshGroup) -> Bool {
        let groupID = ObjectIdentifier(group)
        return alertStateLock.withLock {
            alertedGroupIDs.contains(groupID)
        }
    }

    private static func tryAcquireAlertPresentation(for group: RefreshGroup?) -> Bool {
        return alertStateLock.withLock {
            if isPresentingDiagnosticAlert {
                return false
            }
            if let group = group {
                let groupID = ObjectIdentifier(group)
                if alertedGroupIDs.contains(groupID) {
                    return false
                }
                if alertedGroupIDs.count > 64 {
                    alertedGroupIDs.removeAll()
                }
                alertedGroupIDs.insert(groupID)
            } else {
                let now = CFAbsoluteTimeGetCurrent()
                if now - lastAlertDismissTimestamp < 2.5 {
                    return false
                }
            }
            isPresentingDiagnosticAlert = true
            return true
        }
    }

    private static func releaseAlertPresentation() {
        alertStateLock.withLock {
            isPresentingDiagnosticAlert = false
            lastAlertDismissTimestamp = CFAbsoluteTimeGetCurrent()
        }
    }

    private static func tryAcquireDatabaseLog(for group: RefreshGroup?, identifierKey: String) -> Bool {
        return alertStateLock.withLock {
            if let group = group {
                let groupID = ObjectIdentifier(group)
                if loggedDatabaseGroupIDs.contains(groupID) {
                    return false
                }
                if loggedDatabaseGroupIDs.count > 64 {
                    loggedDatabaseGroupIDs.removeAll()
                }
                loggedDatabaseGroupIDs.insert(groupID)
                return true
            } else {
                let now = CFAbsoluteTimeGetCurrent()
                let key = "no_group_\(identifierKey)"
                if loggedDatabaseGroupKeys.contains(key) && (now - lastDatabaseLogTimestamp < 3.0) {
                    return false
                }
                if loggedDatabaseGroupKeys.count > 128 {
                    loggedDatabaseGroupKeys.removeAll()
                }
                loggedDatabaseGroupKeys.insert(key)
                lastDatabaseLogTimestamp = now
                return true
            }
        }
    }

    enum MonitoredPhase: Sendable {
        case authorization  // BƯỚC 1: Xin cấp phép & Chuẩn bị (10% - 30%)
        case systemPush     // BƯỚC 2: Ký & Đẩy vào hệ thống (70% - 85%)
        
        var title: String {
            switch self {
            case .authorization: return "BƯỚC 1: XIN CẤP PHÉP (10% - 30%)"
            case .systemPush:    return "BƯỚC 2: ĐẨY VÀO HỆ THỐNG (70% - 85%)"
            }
        }
        
        var icon: String {
            switch self {
            case .authorization: return "key.shield.fill"
            case .systemPush:    return "iphone.radiowaves.left.and.right"
            }
        }
    }

    static func monitoredPhase(for step: PipelineStep) -> MonitoredPhase? {
        switch step {
        case .preflightChecks,
             .downloadApp,
             .verifyCertificate,
             .fetchProvisioningProfiles,
             .prepareAppExtensionBundleIDs,
             .updateAppCertificate,
             .embedSigningCert:
            return .authorization
            
        case .verifyApp,
             .stageApp,
             .resignApp,
             .createIPA,
             .sendApp,
             .installApp,
             .refreshApp:
            return .systemPush
            
        default:
            return nil
        }
    }

    // MARK: - 🏷️ TẠO TIÊU ĐỀ TRỰC DIỆN: "Không thể cài đặt...", "Không thể làm mới..."
    static func actionFailureTitle(for operation: AppOperation) -> String {
        let appName = operation.app.name
        switch operation {
        case .install, .reinstall:
            return "Không thể cài đặt \(appName)"
        case .refresh:
            return "Không thể làm mới \(appName)"
        case .update:
            return "Không thể cập nhật \(appName)"
        case .activate:
            return "Không thể kích hoạt \(appName)"
        case .deactivate, .deleteApp:
            return "Không thể tắt kích hoạt \(appName)"
        case .backup:
            return "Không thể sao lưu \(appName)"
        case .restore:
            return "Không thể khôi phục \(appName)"
        case .resign:
            return "Không thể ký lại \(appName)"
        case .removeApp, .removeDeactivatedApp:
            return "Không thể gỡ cài đặt \(appName)"
        }
    }

    static func normalizedFailureTitle(appNameOrTitle: String, stepName: String) -> String {
        let trimmed = appNameOrTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = trimmed.lowercased()
        
        if lower.hasPrefix("không thể") {
            return trimmed
        }
        if lower.hasPrefix("lỗi ") {
            let stripped = String(trimmed.dropFirst(4))
            return "Không thể \(stripped)"
        }
        if lower.hasPrefix("làm mới") || lower.hasPrefix("cài đặt") || lower.hasPrefix("cập nhật") {
            return "Không thể \(trimmed)"
        }
        if stepName.lowercased().contains("refresh") || stepName.lowercased().contains("batch") {
            return "Không thể làm mới \(trimmed)"
        }
        return "Không thể cài đặt \(trimmed)"
    }

    /// Trích xuất đầy đủ chi tiết kỹ thuật thực tế của lỗi (bao gồm cả lỗi con bên trong)
    static func extractTechnicalDetails(_ error: Error) -> (code: Int, domain: String, detailText: String) {
        let nsError = error as NSError
        var deepestCode = nsError.code
        var deepestDomain = nsError.domain
        
        var current: NSError? = nsError
        while let currentError = current {
            if let wrapped = (currentError as? ALTWrappedError)?.wrappedError {
                deepestCode = wrapped.code
                deepestDomain = wrapped.domain
                current = wrapped
            } else if let underlying = currentError.underlyingError as NSError? {
                deepestCode = underlying.code
                deepestDomain = underlying.domain
                current = underlying
            } else {
                break
            }
        }
        
        let fullErrorDesc = ErrorProcessing(.fullError, unique: true, recur: true)
            .getDescription(error: nsError)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        
        let localizedDesc = nsError.localizedDescription.trimmingCharacters(in: .whitespacesAndNewlines)
        
        let resolvedText: String
        if !fullErrorDesc.isEmpty {
            resolvedText = fullErrorDesc
        } else if !localizedDesc.isEmpty {
            resolvedText = localizedDesc
        } else {
            resolvedText = String(describing: error)
        }
        
        return (deepestCode, deepestDomain, resolvedText)
    }

    // MARK: - 💾 LƯU TRỰC TIẾP LỖI VÀO COREDATA (`LoggedError`) CHO `ErrorLogViewController`
    static func recordDiagnosticErrorToDatabase(
        for group: RefreshGroup?,
        error: Error,
        phase: MonitoredPhase,
        stepName: String,
        operation: AppOperation
    ) async {
        let appBundleID = operation.bundleIdentifier
        let appName = operation.app.name
        let loggedOp: LoggedError.Operation = operation.loggedErrorOperation
        let failureTitle = Self.actionFailureTitle(for: operation)
        let fallbackApp = AnyApp(from: operation.app)
        
        await Self.recordDiagnosticErrorToDatabaseCore(
            for: group,
            error: error,
            phase: phase,
            stepName: stepName,
            appName: appName,
            bundleIdentifier: appBundleID,
            failureTitle: failureTitle,
            loggedOperation: loggedOp,
            fallbackApp: fallbackApp
        )
    }

    private static func recordDiagnosticErrorToDatabaseCore(
        for group: RefreshGroup?,
        error: Error,
        phase: MonitoredPhase,
        stepName: String,
        appName: String,
        bundleIdentifier: String?,
        failureTitle: String,
        loggedOperation: LoggedError.Operation,
        fallbackApp: AnyApp?
    ) async {
        guard !Self.isCancellationError(error) else { return }
        
        let identifierKey = bundleIdentifier ?? appName
        guard Self.tryAcquireDatabaseLog(for: group, identifierKey: identifierKey) else {
            return
        }
        
        let nsError = error as NSError
        let techInfo = Self.extractTechnicalDetails(error)
        
        let cleanDomain = nsError.domain.isEmpty ? techInfo.domain : nsError.domain
        let cleanCode = (nsError.code != 0) ? nsError.code : techInfo.code
        
        // Chỉ lưu chuỗi String chuẩn NSSecureCoding vào userInfo để CoreData lưu an toàn 100%
        let cleanUserInfo: [String: Any] = [
            NSLocalizedFailureErrorKey: failureTitle,
            NSLocalizedFailureReasonErrorKey: failureTitle,
            NSLocalizedDescriptionKey: failureTitle,
            NSLocalizedRecoverySuggestionErrorKey: "Chi tiết kỹ thuật (.\(stepName)):\n\(techInfo.detailText)"
        ]
        
        let enrichedError = NSError(domain: cleanDomain, code: cleanCode, userInfo: cleanUserInfo)
        
        struct UncheckedSendableBox<Value>: @unchecked Sendable {
            let value: Value
        }
        let sendableFallbackApp = UncheckedSendableBox(value: fallbackApp)
        let sendableLoggedOp = UncheckedSendableBox(value: loggedOperation)
        
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            DatabaseManager.shared.persistentContainer.performBackgroundTask { bgContext in
                bgContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
                
                var matchedInstalledApp: InstalledApp? = nil
                var matchedStoreApp: StoreApp? = nil
                
                if let bundleID = bundleIdentifier, !bundleID.isEmpty {
                    let installedFetch: NSFetchRequest<InstalledApp> = InstalledApp.fetchRequest()
                    installedFetch.predicate = NSPredicate(format: "%K == %@", #keyPath(InstalledApp.bundleIdentifier), bundleID)
                    installedFetch.fetchLimit = 1
                    matchedInstalledApp = (try? bgContext.fetch(installedFetch))?.first
                    
                    if matchedInstalledApp == nil {
                        let storeFetch: NSFetchRequest<StoreApp> = StoreApp.fetchRequest()
                        storeFetch.predicate = NSPredicate(format: "%K == %@", #keyPath(StoreApp.bundleIdentifier), bundleID)
                        storeFetch.fetchLimit = 1
                        matchedStoreApp = (try? bgContext.fetch(storeFetch))?.first
                    }
                }
                
                if matchedInstalledApp == nil && matchedStoreApp == nil {
                    let byNameFetch: NSFetchRequest<InstalledApp> = InstalledApp.fetchRequest()
                    byNameFetch.predicate = NSPredicate(format: "%K ==[c] %@", #keyPath(InstalledApp.name), appName)
                    byNameFetch.fetchLimit = 1
                    matchedInstalledApp = (try? bgContext.fetch(byNameFetch))?.first
                    
                    if matchedInstalledApp == nil {
                        let anyInstalledFetch: NSFetchRequest<InstalledApp> = InstalledApp.fetchRequest()
                        anyInstalledFetch.predicate = NSPredicate(format: "%K == YES", #keyPath(InstalledApp.isActive))
                        anyInstalledFetch.fetchLimit = 1
                        matchedInstalledApp = (try? bgContext.fetch(anyInstalledFetch))?.first
                    }
                    
                    if matchedInstalledApp == nil {
                        let firstInstalledFetch: NSFetchRequest<InstalledApp> = InstalledApp.fetchRequest()
                        firstInstalledFetch.fetchLimit = 1
                        matchedInstalledApp = (try? bgContext.fetch(firstInstalledFetch))?.first
                    }
                }
                
                let resolvedApp: any AppProtocol
                if let installed = matchedInstalledApp {
                    resolvedApp = installed
                } else if let store = matchedStoreApp {
                    resolvedApp = store
                } else if let fallback = sendableFallbackApp.value {
                    resolvedApp = fallback
                } else {
                    resolvedApp = AnyApp(
                        name: appName,
                        bundleIdentifier: bundleIdentifier ?? "com.sidestore.batch.operation",
                        url: URL(fileURLWithPath: "/"),
                        storeApp: nil
                    )
                }
                
                _ = LoggedError(
                    error: enrichedError,
                    app: resolvedApp,
                    date: Date(),
                    operation: sendableLoggedOp.value,
                    context: bgContext
                )
                
                do {
                    try bgContext.save()
                    debugLog("[PipelineExecutor] ✅ Đã lưu '\(failureTitle)' (.\(stepName)) vào Nhật Ký Lỗi Hệ Thống.")
                } catch {
                    debugLog("[PipelineExecutor] ❌ Không thể lưu LoggedError vào CoreData: \(error)")
                }
                
                continuation.resume()
            }
        }
    }

    /// Hiển thị Bảng Thông Báo Lỗi **CHỈ 1 LẦN DUY NHẤT** cho mỗi `RefreshGroup`
    @MainActor
    static func presentDiagnosticErrorAlertOnce(
        for group: RefreshGroup?,
        phase: MonitoredPhase,
        stepName: String,
        appName: String,
        error: Error
    ) async {
        guard !Self.isCancellationError(error) else {
            return
        }
        
        let displayFailureTitle = Self.normalizedFailureTitle(appNameOrTitle: appName, stepName: stepName)
        
        let inferredOperation: LoggedError.Operation = {
            if stepName.lowercased().contains("refresh") || stepName.lowercased().contains("batch") || displayFailureTitle.lowercased().contains("làm mới") {
                return .refresh
            }
            return .install
        }()
        
        // Đảm bảo lỗi từ cả các bước ngoài executePipeline (như .injectBatchProfiles) cũng được lưu vào CoreData
        await Self.recordDiagnosticErrorToDatabaseCore(
            for: group,
            error: error,
            phase: phase,
            stepName: stepName,
            appName: appName,
            bundleIdentifier: nil,
            failureTitle: displayFailureTitle,
            loggedOperation: inferredOperation,
            fallbackApp: nil
        )
        
        // Tuyệt đối không bật hộp thoại UI chờ bấm nút khi đang chạy ngầm dưới màn hình khóa hoặc chạy qua Phím tắt
        if CellularRefreshManager.shared.isShortcutTwoStageMode
            || CellularRefreshManager.shared.isActivelyInjectingInBackground
            || UIApplication.shared.applicationState != .active
        {
            debugLog("[PipelineExecutor] Skipping interactive error modal in background/Shortcut mode for step: \(stepName)")
            return
        }
        
        guard Self.tryAcquireAlertPresentation(for: group) else {
            debugLog("[PipelineExecutor] Suppressed duplicate diagnostic alert for step: \(stepName)")
            return
        }
        
        defer {
            Self.releaseAlertPresentation()
        }
        
        guard let topVC = Self.topViewController() else {
            return
        }
        
        let techInfo = Self.extractTechnicalDetails(error)
        let rawDetail = "[\(techInfo.domain) : \(techInfo.code)]\n\(techInfo.detailText)"
        
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            let lock = NSLock()
            var didResume = false
            
            let complete: () -> Void = {
                let canResume = lock.withLock {
                    guard !didResume else { return false }
                    didResume = true
                    return true
                }
                guard canResume else { return }
                continuation.resume()
            }
            
            var hostingController: UIHostingController<CSSErrorPromptModalView>?
            
            let modalView = CSSErrorPromptModalView(
                phase: phase,
                stepName: stepName,
                failureTitle: displayFailureTitle,
                rawErrorText: rawDetail,
                onDismiss: {
                    if let hc = hostingController {
                        hc.dismiss(animated: true) { complete() }
                    } else {
                        complete()
                    }
                }
            )
            
            let hc = UIHostingController(rootView: modalView)
            hc.modalPresentationStyle = .overFullScreen
            hc.modalTransitionStyle = .crossDissolve
            hc.view.backgroundColor = .clear
            hc.overrideUserInterfaceStyle = .light
            hostingController = hc
            
            topVC.present(hc, animated: true)
        }
    }

    @MainActor
    static func presentDiagnosticErrorAlert(
        phase: MonitoredPhase,
        stepName: String,
        appName: String,
        error: Error
    ) async {
        await presentDiagnosticErrorAlertOnce(
            for: nil,
            phase: phase,
            stepName: stepName,
            appName: appName,
            error: error
        )
    }

    @MainActor
    private static func topViewController(base: UIViewController? = nil) -> UIViewController? {
        let baseVC = base ?? UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first { $0.isKeyWindow }?.rootViewController
        
        if let nav = baseVC as? UINavigationController {
            return topViewController(base: nav.visibleViewController)
        }
        if let tab = baseVC as? UITabBarController, let selected = tab.selectedViewController {
            return topViewController(base: selected)
        }
        if let presented = baseVC?.presentedViewController {
            return topViewController(base: presented)
        }
        return baseVC
    }
}

// MARK: - 🎨 GIAO DIỆN BẢNG THÔNG BÁO (HIỂN THỊ TRỰC TIẾP TIÊU ĐỀ & CHI TIẾT KỸ THUẬT)
private enum CSSErrorTheme {
    static let cornerRadius: CGFloat = 15.0
    static let primary = SwiftUI.Color(red: 0/255, green: 123/255, blue: 255/255)       // #007bff
    static let secondary = SwiftUI.Color(red: 111/255, green: 66/255, blue: 193/255)    // #6f42c1
    static let red = SwiftUI.Color(red: 220/255, green: 53/255, blue: 69/255)           // #dc3545
    static let pureBlack = SwiftUI.Color.black
    static let cardBackground = SwiftUI.Color.white
    static let innerRowBackground = SwiftUI.Color(red: 246/255, green: 248/255, blue: 251/255)
    static let border = SwiftUI.Color(red: 218/255, green: 224/255, blue: 233/255)

    static var pageGradient: SwiftUI.LinearGradient {
        SwiftUI.LinearGradient(
            colors: [
                SwiftUI.Color(red: 243/255, green: 224/255, blue: 255/255),
                SwiftUI.Color(red: 224/255, green: 247/255, blue: 255/255)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static var heroGradient: SwiftUI.LinearGradient {
        SwiftUI.LinearGradient(
            colors: [
                SwiftUI.Color(red: 0/255, green: 123/255, blue: 255/255).opacity(0.94),
                SwiftUI.Color(red: 111/255, green: 66/255, blue: 193/255).opacity(0.90)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

private struct CSSErrorBounceButtonStyle: SwiftUI.ButtonStyle {
    func makeBody(configuration: Configuration) -> some SwiftUI.View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(.spring(response: 0.25, dampingFraction: 0.65), value: configuration.isPressed)
    }
}

private struct CSSErrorPromptModalView: SwiftUI.View {
    let phase: PipelineExecutor.MonitoredPhase
    let stepName: String
    let failureTitle: String
    let rawErrorText: String
    let onDismiss: () -> Void

    @State private var didTapDismiss: Bool = false

    var body: some SwiftUI.View {
        SwiftUI.ZStack {
            SwiftUI.Color.black.opacity(0.45)
                .ignoresSafeArea()
            
            SwiftUI.VStack(spacing: 12) {
                headerBannerView
                technicalCardView
                dismissButtonView
            }
            .padding(14)
            .background(CSSErrorTheme.pageGradient)
            .clipShape(SwiftUI.RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                SwiftUI.RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(CSSErrorTheme.border, lineWidth: 1.2)
            )
            .shadow(color: SwiftUI.Color.black.opacity(0.22), radius: 18, x: 0, y: 8)
            .padding(.horizontal, 20)
        }
    }

    private var headerBannerView: some SwiftUI.View {
        SwiftUI.HStack(spacing: 8) {
            SwiftUI.Image(systemName: phase.icon)
                .font(.system(size: 16, weight: .heavy))
                .foregroundColor(.white)
            
            SwiftUI.Text(phase.title)
                .font(.system(size: 15, weight: .heavy))
                .foregroundColor(.white)
                .lineLimit(1)
        }
        .padding(.vertical, 11)
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity)
        .background(CSSErrorTheme.heroGradient)
        .clipShape(SwiftUI.RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var technicalCardView: some SwiftUI.View {
        SwiftUI.VStack(alignment: .leading, spacing: 10) {
            SwiftUI.HStack(alignment: .center, spacing: 8) {
                SwiftUI.Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(CSSErrorTheme.red)
                
                SwiftUI.Text(failureTitle)
                    .font(.system(size: 15.5, weight: .heavy))
                    .foregroundColor(CSSErrorTheme.pureBlack)
                    .fixedSize(horizontal: false, vertical: true)
            }
            
            SwiftUI.Divider()
            
            SwiftUI.Text("Chi tiết kỹ thuật (.\(stepName)):")
                .font(.system(size: 12.5, weight: .bold))
                .foregroundColor(CSSErrorTheme.secondary)
            
            SwiftUI.ScrollView {
                SwiftUI.Text(rawErrorText)
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .foregroundColor(CSSErrorTheme.pureBlack.opacity(0.88))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
            .frame(maxHeight: 160)
            .padding(10)
            .background(CSSErrorTheme.innerRowBackground)
            .cornerRadius(10)
        }
        .padding(13)
        .background(CSSErrorTheme.cardBackground)
        .clipShape(SwiftUI.RoundedRectangle(cornerRadius: CSSErrorTheme.cornerRadius, style: .continuous))
        .overlay(
            SwiftUI.RoundedRectangle(cornerRadius: CSSErrorTheme.cornerRadius, style: .continuous)
                .stroke(CSSErrorTheme.border, lineWidth: 1)
        )
    }

    private var dismissButtonView: some SwiftUI.View {
        SwiftUI.Button {
            guard !didTapDismiss else { return }
            didTapDismiss = true
            onDismiss()
        } label: {
            SwiftUI.HStack(spacing: 6) {
                SwiftUI.Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 15, weight: .bold))
                SwiftUI.Text("Tắt Thông Báo")
                    .font(.system(size: 15, weight: .bold))
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(CSSErrorTheme.red)
            .cornerRadius(11)
        }
        .buttonStyle(CSSErrorBounceButtonStyle())
        .disabled(didTapDismiss)
    }
}
//
//  OperationContexts.swift
//  AltStore
//
//  Created by Riley Testut on 6/20/19.
//  Copyright © 2019 Riley Testut. All rights reserved.
//


import Foundation
import CoreData
import Network
import SideSign


enum AlternateIconMode {
    case preserve
    case set(URL)
    case remove
}

fileprivate struct OperationStepItem {
    let step: any OperationStep
    let weight: Int64
    let maxReuse: Int
    let resetProgress: Bool
}

protocol WeightedOperationContext: AnyObject {
    func weightForFirstOccurrence(of step: some OperationStep) -> Int64?
    func weight(for step: some OperationStep, occurrenceNumber: Int) -> Int64?
    func consumeWeight(for step: some OperationStep) throws -> Int64
    func attachProgressSlot(for step: some OperationStep, childProgress: Progress, parentProgress: Progress) throws -> Bool
}

class OperationContext: WeightedOperationContext
{
    var error: Error?
    var dbBackgroundContext: NSManagedObjectContext
    var operationStartTime: CFAbsoluteTime = CFAbsoluteTimeGetCurrent()

    private var stepItems: [OperationStepItem]
    private var currentIndex = 0
    private var remainingReuses: [Int: Int] = [:]
    private var stepProgressSlots: [Int: Progress] = [:]

    fileprivate init(stepItems: [OperationStepItem] = [], error: Error? = nil, dbBackgroundContext: NSManagedObjectContext)
    {
        self.stepItems = stepItems
        self.error = error
        self.dbBackgroundContext = dbBackgroundContext
        self.operationStartTime = CFAbsoluteTimeGetCurrent()
    }

    fileprivate init(context: OperationContext)
    {
        self.stepItems = context.stepItems
        self.currentIndex = context.currentIndex
        self.error = context.error
        self.dbBackgroundContext = context.dbBackgroundContext
        self.remainingReuses = context.remainingReuses
        self.stepProgressSlots = context.stepProgressSlots
        self.operationStartTime = context.operationStartTime
    }

    func weightForFirstOccurrence(of step: some OperationStep) -> Int64? {
        weight(for: step, occurrenceNumber: 1)
    }

    func weight(for step: some OperationStep, occurrenceNumber: Int) -> Int64? {
        guard let target = (step as Any) as? AnyHashable else {
            debugLog("[OperationContext] Failed to cast step '\(step)' to AnyHashable")
            return nil
        }
        var matchCount = 0
        for item in stepItems {
            if let itemTarget = (item.step as Any) as? AnyHashable, itemTarget == target {
                matchCount += 1
                if matchCount == occurrenceNumber {
                    return item.weight
                }
            }
        }
        verboseLog("[OperationContext] Weight not found for step '\(step)' (occurrence \(occurrenceNumber))")
        return nil
    }

    private func findIndex(for step: some OperationStep) -> Int? {
        guard let target = (step as Any) as? AnyHashable else { return nil }
        return stepItems.indices[currentIndex...].first(where: {
            guard let itemTarget = (stepItems[$0].step as Any) as? AnyHashable else { return false }
            return itemTarget == target
        })
    }

    @discardableResult
    func consumeWeight(for step: some OperationStep) throws -> Int64 {
        guard let index = findIndex(for: step) else {
            debugLog("[OperationContext] Failed to consume weight for step '\(step)' from index \(currentIndex)")
            throw OperationError.invalidParameters("Missing progress weight for step '\(step)' in steps list")
        }
        
        let item = stepItems[index]
        guard item.maxReuse > 0 else {
            debugLog("[OperationContext] Invalid maxReuse (\(item.maxReuse)) for step '\(step)'")
            throw OperationError.invalidParameters("Invalid maxReuse (\(item.maxReuse)) for step '\(step)' in steps list")
        }
        
        let remaining: Int
        if let existing = remainingReuses[index] {
            remaining = existing
        } else {
            remaining = item.maxReuse
            remainingReuses[index] = remaining
        }
        
        if remaining > 1 {
            remainingReuses[index] = remaining - 1
            return item.weight
        } else {
            // remaining is 1. Clear it completely from the map and advance currentIndex.
            remainingReuses[index] = nil
            currentIndex = index + 1
            purgeCompletedProgressSlots()
            return item.weight
        }
    }

    /// Khôi phục lại lượt chạy cho bước vừa thất bại để retry an toàn mà không văng lỗi `Missing progress weight`
    func prepareForStepRetry(_ step: some OperationStep) {
        guard let target = (step as Any) as? AnyHashable else { return }
        if currentIndex < stepItems.count,
           let currentTarget = (stepItems[currentIndex].step as Any) as? AnyHashable,
           currentTarget == target
        {
            remainingReuses[currentIndex] = stepItems[currentIndex].maxReuse
            return
        }
        if currentIndex > 0 {
            let prevIndex = currentIndex - 1
            if prevIndex < stepItems.count,
               let itemTarget = (stepItems[prevIndex].step as Any) as? AnyHashable,
               itemTarget == target
            {
                currentIndex = prevIndex
                remainingReuses[prevIndex] = stepItems[prevIndex].maxReuse
            }
        }
    }

    func attachProgressSlot(for step: some OperationStep, childProgress: Progress, parentProgress: Progress) throws -> Bool {
        guard let index = findIndex(for: step) else { return false }
        let item = stepItems[index]
        guard item.resetProgress else { return false }
        
        let slot: Progress
        if let existing = stepProgressSlots[index] {
            slot = existing
        } else {
            slot = Progress.discreteProgress(totalUnitCount: childProgress.totalUnitCount)
            parentProgress.addChild(slot, withPendingUnitCount: item.weight)
            stepProgressSlots[index] = slot
        }
        
        slot.completedUnitCount = 0
        slot.addChild(childProgress, withPendingUnitCount: childProgress.totalUnitCount)
        try consumeWeight(for: step)
        return true
    }

    private func purgeCompletedProgressSlots() {
        for slotIndex in stepProgressSlots.keys where slotIndex < currentIndex {
            stepProgressSlots[slotIndex] = nil
        }
    }
}

class StandaloneOperationContext: OperationContext
{
    let steps: [StandaloneExecutionStep]

    init(steps: [StandaloneExecutionStep], error: Error? = nil, dbBackgroundContext: NSManagedObjectContext)
    {
        self.steps = steps
        super.init(stepItems: steps.map { 
                OperationStepItem(
                    step: $0.step, 
                    weight: $0.weight, 
                    maxReuse: $0.maxReuse, 
                    resetProgress: $0.resetProgress
                ) 
            }, 
            error: error, 
            dbBackgroundContext: dbBackgroundContext
        )
    }

    init(context: StandaloneOperationContext)
    {
        self.steps = context.steps
        super.init(context: context)
    }
}

class PipelineOperationContext: OperationContext
{
    let pipelineSteps: [PipelineExecutionStep]
    let handler: PipelineExecutionHandler

    init(
        pipelineSteps: [PipelineExecutionStep],
        handler: PipelineExecutionHandler,
        error: Error? = nil,
        dbBackgroundContext: NSManagedObjectContext
    ) {
        self.pipelineSteps = pipelineSteps
        self.handler = handler
        super.init(stepItems: pipelineSteps.map { 
                OperationStepItem(
                    step: $0.step, 
                    weight: $0.weight, 
                    maxReuse: 1, 
                    resetProgress: false
                ) 
            }, 
            error: error, 
            dbBackgroundContext: dbBackgroundContext
        )
    }

    init(context: PipelineOperationContext)
    {
        self.pipelineSteps = context.pipelineSteps
        self.handler = context.handler
        super.init(context: context)
    }
}

struct PendingProfileBatch {
    let bundleID: String
    let profiles: [Data]
    let app: InstalledApp?
    let certStatus: CertificateStatus?
}

final class SharedPipelineContext: @unchecked Sendable
{
    private let lock = NSLock()
    private var rawAppIDs: [ALTAppID]?
    private var rawAppGroups: [ALTAppGroup]?

    private var rawPendingProfiles: [String: PendingProfileBatch] = [:]
    private var rawHasInjectedProfiles: Bool = false

    var pendingProfiles: [String: PendingProfileBatch] {
        get { lock.withLock { rawPendingProfiles } }
        set { lock.withLock { rawPendingProfiles = newValue } }
    }

    var hasInjectedProfiles: Bool {
        get { lock.withLock { rawHasInjectedProfiles } }
        set { lock.withLock { rawHasInjectedProfiles = newValue } }
    }

    var appIDs: [ALTAppID]? {
        get { lock.withLock { rawAppIDs } }
        set { lock.withLock { rawAppIDs = newValue } }
    }

    var appGroups: [ALTAppGroup]? {
        get { lock.withLock { rawAppGroups } }
        set { lock.withLock { rawAppGroups = newValue } }
    }

    func appendAppID(_ appID: ALTAppID) {
        lock.withLock { rawAppIDs = (rawAppIDs ?? []) + [appID] }
    }

    func appendAppGroup(_ appGroup: ALTAppGroup) {
        lock.withLock { rawAppGroups = (rawAppGroups ?? []) + [appGroup] }
    }

    func addPendingProfileBatch(_ batch: PendingProfileBatch) {
        lock.withLock { rawPendingProfiles[batch.bundleID] = batch }
    }
}

class InstallAppOperationContext: PipelineOperationContext
{
    var bundleIdentifier: String
    var customBundleIdentifier: String?
    var customInfoPlistByBundleID: [String: [String: any Sendable]] = [:]
    var customEntitlementsByBundleID: [String: [String: any Sendable]] = [:]
    var isStoreUpdate: Bool = false
    var targetAppBundle: ALTApplication?

    var provisioningProfiles: [String: ALTProvisioningProfile]?
    var appexBundleIds: [String: String]?
    var useMainProfile = false
    var isFinished = false
    var isCellularRefreshGroup: Bool = false
    var groupOperationsCount: Int = 1

    var overrideSigningCertificate: ALTCertificate?
    var overrideProvisioningProfile: ALTProvisioningProfile?
    let activeSigningCertificate: ALTCertificate?

    var targetSigningCertificate: ALTCertificate? {
        overrideSigningCertificate ?? activeSigningCertificate
    }

    var targetCertStatus: CertificateStatus?
    var appendTeamID: Bool = true

    let sharedContext: SharedPipelineContext

    var targetBundleIdentifier: String { customBundleIdentifier ?? bundleIdentifier }

    lazy var temporaryDirectory: URL = {
        let temporaryDirectory = FileManager.default.uniqueTemporaryURL()
        do {
            try FileManager.default.createDirectory(at: temporaryDirectory,
                                                    withIntermediateDirectories: true,
                                                    attributes: nil)
        }
        catch { self.error = error }
        return temporaryDirectory
    }()

    var ipaURL: URL?
    var resignedAppBundle: ALTApplication?
    var installedApp: InstalledApp?
    var appBundleFingerprint: String?
    var releaseTrack: ReleaseTrack?
    var additionalEntitlements: [ALTEntitlement: any Sendable] = [:]
    
    var beginInstallationHandler: ((InstalledApp) -> Void)?

    var alternateIconMode: AlternateIconMode = .preserve

    var alternateIconURL: URL? {
        switch self.alternateIconMode {
        case .set(let url):
            return url
        case .preserve:
            if let installedApp = self.installedApp, installedApp.hasAlternateIcon {
                return installedApp.alternateIconURL
            }
            return nil
        case .remove:
            return nil
        }
    }

    // Non-nil when installing from a source.
    @AsyncManaged
    var appVersion: AppVersion?

    init(
        pipelineSteps: [PipelineExecutionStep],
        bundleIdentifier: String,
        dbBackgroundContext: NSManagedObjectContext,
        sharedContext: SharedPipelineContext,
        handler: PipelineExecutionHandler,
        additionalEntitlements: [ALTEntitlement: any Sendable] = [:],
        activeSigningCertificate: ALTCertificate? = nil,
        overrideSigningCertificate: ALTCertificate? = nil
    ) {
        self.bundleIdentifier = bundleIdentifier
        self.sharedContext = sharedContext
        self.additionalEntitlements = additionalEntitlements
        self.activeSigningCertificate = activeSigningCertificate
        self.overrideSigningCertificate = overrideSigningCertificate
        super.init(
            pipelineSteps: pipelineSteps,
            handler: handler,
            error: nil,
            dbBackgroundContext: dbBackgroundContext
        )
    }
}