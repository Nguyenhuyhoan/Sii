//
//  RefreshAllAppsIntent.swift
//  AltStore
//
//  Created by Riley Testut on 8/18/23.
//  Copyright © 2023 Riley Testut. All rights reserved.
//

import Foundation
import CoreData
import AppIntents
import Minimuxer
import Network
import Darwin

// MARK: - XPC-Safe IntentError (Pure Swift Struct - Không kế thừa NSError để tránh lỗi NSSecureCoding / MalformedResponse)

@available(iOS 16, tvOS 16, *)
struct IntentError: Error, LocalizedError, CustomLocalizedStringResourceConvertible, Sendable
{
    let message: String

    var errorDescription: String? {
        self.message
    }

    var localizedStringResource: LocalizedStringResource {
        "\(self.message)"
    }

    init(message: String)
    {
        let cleaned = message
            .replacingOccurrences(of: "\0", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        self.message = cleaned.isEmpty ? "Đã xảy ra lỗi không xác định khi làm mới ứng dụng." : cleaned
    }

    init(_ error: any Error)
    {
        if let existing = error as? IntentError
        {
            self.message = existing.message
            return
        }

        let nsError = error as NSError
        var text = nsError.localizedDescription.trimmingCharacters(in: .whitespacesAndNewlines)

        if let reason = nsError.localizedFailureReason?.trimmingCharacters(in: .whitespacesAndNewlines),
           !reason.isEmpty,
           !text.localizedCaseInsensitiveContains(reason)
        {
            text = text.isEmpty ? reason : "\(text) (\(reason))"
        }

        if let suggestion = nsError.localizedRecoverySuggestion?.trimmingCharacters(in: .whitespacesAndNewlines),
           !suggestion.isEmpty,
           !text.localizedCaseInsensitiveContains(suggestion)
        {
            text = text.isEmpty ? suggestion : "\(text) \(suggestion)"
        }

        if text.isEmpty
        {
            text = "\(nsError.domain) (Mã lỗi \(nsError.code))"
        }

        text = text.replacingOccurrences(of: "\0", with: "")
        if text.count > 600
        {
            text = String(text.prefix(600)) + "..."
        }

        self.message = text
    }
}

// MARK: - Thread-Safe One-Shot Continuation Gate (Chống treo FFI quá 30s & chống crash double-resume)

private final class OneShotContinuationGate<T: Sendable>: @unchecked Sendable
{
    private enum State
    {
        case idle
        case waiting(CheckedContinuation<T, Error>)
        case resolved(Result<T, Error>)
    }

    private let lock = NSLock()
    private var state: State = .idle

    var isResolved: Bool {
        self.lock.lock()
        defer { self.lock.unlock() }
        if case .resolved = self.state {
            return true
        }
        return false
    }

    func install(_ continuation: CheckedContinuation<T, Error>)
    {
        var immediateResult: Result<T, Error>?

        self.lock.lock()
        switch self.state
        {
        case .idle:
            self.state = .waiting(continuation)
        case .waiting:
            break
        case .resolved(let result):
            immediateResult = result
        }
        self.lock.unlock()

        if let immediateResult
        {
            continuation.resume(with: immediateResult)
        }
    }

    @discardableResult
    func resumeOnce(with result: Result<T, Error>) -> Bool
    {
        var continuationToResume: CheckedContinuation<T, Error>?

        self.lock.lock()
        switch self.state
        {
        case .idle:
            self.state = .resolved(result)
            self.lock.unlock()
            return true
        case .waiting(let continuation):
            self.state = .resolved(result)
            continuationToResume = continuation
            self.lock.unlock()
            continuationToResume?.resume(with: result)
            return true
        case .resolved:
            self.lock.unlock()
            return false
        }
    }

    @discardableResult
    func resumeOnce(returning value: T) -> Bool
    {
        self.resumeOnce(with: .success(value))
    }

    @discardableResult
    func resumeOnce(throwing error: any Error) -> Bool
    {
        self.resumeOnce(with: .failure(error))
    }
}

// MARK: - Quản lý trạng thái Giai đoạn 2 an toàn đa luồng (Chống Zombie FFI Task ghi đè dữ liệu sau Timeout)

private final class Stage2StateTracker: @unchecked Sendable
{
    private enum Lifecycle
    {
        case active
        case finished
    }

    private let lock = NSLock()
    private var lifecycle: Lifecycle = .active
    private var completedIDs = Set<String>()
    private let initialBatches: [PendingProfileBatch]

    init(initialBatches: [PendingProfileBatch])
    {
        self.initialBatches = initialBatches
    }

    /// Ghi nhận 1 app vừa tiêm xong và trả về danh sách còn lại để lưu ngay tức thì (nếu luồng chưa bị hủy/timeout)
    func recordCompleted(_ bundleID: String) -> [PendingProfileBatch]?
    {
        self.lock.lock()
        defer { self.lock.unlock() }

        guard self.lifecycle == .active else { return nil }
        self.completedIDs.insert(bundleID)
        return self.initialBatches.filter { !self.completedIDs.contains($0.bundleID) }
    }

    /// Chốt trạng thái hoàn thành toàn bộ 100% (chỉ thành công đúng 1 lần duy nhất)
    func finishAllSuccessOnce() -> Bool
    {
        self.lock.lock()
        defer { self.lock.unlock() }

        guard self.lifecycle == .active else { return false }
        self.lifecycle = .finished
        return true
    }

    /// Khóa luồng khi gặp lỗi hoặc chạm ngưỡng Timeout 24s, trả về danh sách app chưa tiêm đúng 1 lần duy nhất
    func abandonAndGetRemainingOnce() -> [PendingProfileBatch]?
    {
        self.lock.lock()
        defer { self.lock.unlock() }

        guard self.lifecycle == .active else { return nil }
        self.lifecycle = .finished
        return self.initialBatches.filter { !self.completedIDs.contains($0.bundleID) }
    }
}

// MARK: - Bộ ổn định định tuyến mạng & Nhận diện Giai đoạn 1 lỗi trong chuỗi Phím tắt 2 giai đoạn

fileprivate final class ThreadSafePathBox: @unchecked Sendable
{
    private let lock = NSLock()
    private var _path: NWPath?

    var path: NWPath? {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self._path
    }

    func update(_ newPath: NWPath)
    {
        self.lock.lock()
        self._path = newPath
        self.lock.unlock()
    }
}

private enum Stage1FailureTracker
{
    private static let timestampKey = "com.sidestore.intent.lastStage1FourGFailureTimestamp"

    static func markFailure()
    {
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: Self.timestampKey)
    }

    static func clear()
    {
        UserDefaults.standard.removeObject(forKey: Self.timestampKey)
    }

    private static func hasRecentFailure(within seconds: TimeInterval) -> Bool
    {
        let ts = UserDefaults.standard.double(forKey: Self.timestampKey)
        guard ts > 0 else { return false }
        let age = Date().timeIntervalSince1970 - ts
        return age >= 0 && age <= seconds
    }

    /// Nếu Giai đoạn 1 vừa lỗi nhưng Phím tắt vẫn đi tiếp (nhờ Soft-Fail), tắt 4G rồi gọi Giai đoạn 2 (lúc này stagedBatches đang rỗng):
    /// Hàm này phát hiện máy vừa bị ngắt 4G và không có Wi-Fi để thoát êm trong ~0.4s, giúp Phím tắt bật lại 4G & tắt VPN ngay lập tức.
    static func shouldSkipOfflineStage2Slot() async -> Bool
    {
        guard Self.hasRecentFailure(within: 60.0) else { return false }

        let monitor = NWPathMonitor()
        let queue = DispatchQueue(label: "com.sidestore.intent.stage1-failure-detector")
        let box = ThreadSafePathBox()

        monitor.pathUpdateHandler = { path in
            box.update(path)
        }
        monitor.start(queue: queue)
        defer { monitor.cancel() }

        // Nhịp chờ ngắn 400ms để CommCenter kịp hạ cờ Cellular vừa bị Phím tắt tắt ở bước liền trước
        try? await Task.sleep(nanoseconds: 400_000_000)

        let startTime = CFAbsoluteTimeGetCurrent()
        while (CFAbsoluteTimeGetCurrent() - startTime) < 0.9
        {
            if Task.isCancelled { break }

            if let path = box.path
            {
                let hasPhysicalInternet = path.usesInterfaceType(.wifi)
                    || path.usesInterfaceType(.cellular)
                    || path.usesInterfaceType(.wiredEthernet)

                if !hasPhysicalInternet
                {
                    Self.clear()
                    return true
                }
            }
            try? await Task.sleep(nanoseconds: 150_000_000)
        }

        // Trường hợp máy thật sự đang có Wi-Fi/4G (người dùng chủ động bấm chạy lại khi có mạng), xóa cờ để chạy Giai đoạn 1 bình thường
        Self.clear()
        return false
    }
}

private enum NetworkRouteStabilizer
{
    private struct TunnelStatus
    {
        var hasLocalDevVPN: Bool = false
        var hasAnyActiveTunnel: Bool = false
    }

    /// Quét trực tiếp các interface utun* đang UP & RUNNING để xác nhận LocalDevVPN / StosVPN (10.7.x.x) đã sẵn sàng
    private static func inspectTunnelInterfaces() -> TunnelStatus
    {
        var status = TunnelStatus()
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let firstAddr = ifaddr else { return status }
        defer { freeifaddrs(firstAddr) }

        var ptr: UnsafeMutablePointer<ifaddrs>? = firstAddr
        while let current = ptr
        {
            defer { ptr = current.pointee.ifa_next }

            let flags = Int32(current.pointee.ifa_flags)
            let isUpAndRunning = (flags & IFF_UP) != 0 && (flags & IFF_RUNNING) != 0
            guard isUpAndRunning, let addr = current.pointee.ifa_addr else { continue }

            let name = String(cString: current.pointee.ifa_name)
            guard name.hasPrefix("utun") else { continue }

            let family = addr.pointee.sa_family
            if family == UInt8(AF_INET)
            {
                var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                if getnameinfo(
                    addr,
                    socklen_t(addr.pointee.sa_len),
                    &hostname,
                    socklen_t(hostname.count),
                    nil,
                    0,
                    NI_NUMERICHOST
                ) == 0
                {
                    let ip = String(cString: hostname)
                    if ip.hasPrefix("10.7.")
                    {
                        status.hasLocalDevVPN = true
                        status.hasAnyActiveTunnel = true
                        return status
                    }
                    else if !ip.hasPrefix("169.254.") && !ip.hasPrefix("127.")
                    {
                        status.hasAnyActiveTunnel = true
                    }
                }
            }
            else if family == UInt8(AF_INET6)
            {
                var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                if getnameinfo(
                    addr,
                    socklen_t(addr.pointee.sa_len),
                    &hostname,
                    socklen_t(hostname.count),
                    nil,
                    0,
                    NI_NUMERICHOST
                ) == 0
                {
                    let ip = String(cString: hostname).lowercased()
                    if !ip.hasPrefix("fe80:")
                    {
                        status.hasAnyActiveTunnel = true
                    }
                }
            }
        }

        return status
    }

    /// Đợi iOS rút hẳn định tuyến dữ liệu di động (NECP) và chuyển sang LocalDevVPN trước khi khởi chạy Minimuxer
    static func waitForPostCellularVPNSettle(maxWaitSeconds: TimeInterval = 3.2) async
    {
        let monitor = NWPathMonitor()
        let queue = DispatchQueue(label: "com.sidestore.intent.route-stabilizer")
        let box = ThreadSafePathBox()

        monitor.pathUpdateHandler = { path in
            box.update(path)
        }
        monitor.start(queue: queue)
        defer { monitor.cancel() }

        let startTime = CFAbsoluteTimeGetCurrent()

        // Nhịp nghỉ 350ms đầu tiên để CommCenter kịp nhận lệnh "Tắt Dữ liệu di động" vừa chạy ở bước Phím tắt ngay trước đó
        try? await Task.sleep(nanoseconds: 350_000_000)

        while (CFAbsoluteTimeGetCurrent() - startTime) < maxWaitSeconds
        {
            if Task.isCancelled { return }

            let currentPath = box.path
            let cellularDropped = (currentPath != nil) && !(currentPath!.usesInterfaceType(.cellular))
            let wifiSatisfied = (currentPath?.usesInterfaceType(.wifi) == true)
            let tunnels = inspectTunnelInterfaces()
            let elapsed = CFAbsoluteTimeGetCurrent() - startTime

            if cellularDropped && (tunnels.hasLocalDevVPN || wifiSatisfied)
            {
                // Đệm thêm 250ms để bảng socket kernel ổn định hoàn toàn trước khi Minimuxer bind
                try? await Task.sleep(nanoseconds: 250_000_000)
                debugLog("[NetworkRouteStabilizer] Route settled cleanly in \(String(format: "%.2fs", CFAbsoluteTimeGetCurrent() - startTime))")
                return
            }

            if cellularDropped && tunnels.hasAnyActiveTunnel && elapsed >= 1.0
            {
                try? await Task.sleep(nanoseconds: 250_000_000)
                debugLog("[NetworkRouteStabilizer] Custom tunnel route settled in \(String(format: "%.2fs", CFAbsoluteTimeGetCurrent() - startTime))")
                return
            }

            try? await Task.sleep(nanoseconds: 150_000_000)
        }

        debugLog("[NetworkRouteStabilizer] Reached maxWaitSeconds (\(maxWaitSeconds)s), proceeding")
    }
}

// MARK: - InstallIPAIntent

@available(iOS 17.0, tvOS 17.0, *)
struct InstallIPAIntent: AppIntent, ProgressReportingIntent
{
    static var title: LocalizedStringResource = "Install IPA"
    static var description = IntentDescription("Installs an IPA file with SideStore.")
    static var openAppWhenRun = false

    @Parameter(title: "IPA File")
    var ipaFile: IntentFile

    static var parameterSummary: some ParameterSummary {
        Summary("Install \(\.$ipaFile)")
    }

    init()
    {
        self.progress.completedUnitCount = 0
        self.progress.totalUnitCount = 1
    }

    func perform() async throws -> some IntentResult
    {
        do
        {
            try await DatabaseManager.shared.start()
            await AppBootManager.shared.performBootSequence()
            _ = await CellularRefreshManager.shared.waitForMinimuxerReady(timeout: 5.0)

            let temporaryDirectory = FileManager.default.uniqueTemporaryURL()
            defer { try? FileManager.default.removeItem(at: temporaryDirectory) }

            try FileManager.default.createDirectory(at: temporaryDirectory, withIntermediateDirectories: true)

            let ipaURL = temporaryDirectory.appendingPathComponent("App.ipa")
            try self.ipaFile.data.write(to: ipaURL)

            let intentProgress = self.progress
            let installGate = OneShotContinuationGate<InstalledApp>()

            _ = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<InstalledApp, Error>) in
                installGate.install(continuation)
                let group = AppManager.shared.install(.url(ipaURL)) { result in
                    installGate.resumeOnce(with: result)
                }
                intentProgress.addChild(group.progress, withPendingUnitCount: 1)
            }

            return .result()
        }
        catch
        {
            throw IntentError(error)
        }
    }
}

// MARK: - RefreshAllAppsIntent

@available(iOS 17.0, tvOS 17.0, *)
extension RefreshAllAppsIntent
{
    actor OperationActor
    {
        private(set) var operation: BackgroundRefreshAppsOperation?

        func set(_ operation: BackgroundRefreshAppsOperation?)
        {
            self.operation = operation
        }
    }
}

// Đã gỡ bỏ ProgressReportingIntent và ProvidesDialog để đường truyền XPC nhẹ, sạch và không bao giờ xung đột tiến trình ngầm
@available(iOS 17.0, tvOS 17.0, *)
struct RefreshAllAppsIntent: AppIntent, CustomIntentMigratedAppIntent, PredictableIntent, ForegroundContinuableIntent
{
    static let intentClassName = "RefreshAllIntent"

    static var title: LocalizedStringResource = "Refresh All Apps (Wifi/4G)"
    static var description = IntentDescription("Refreshes your sideloaded apps to prevent them from expiring.")

    static var parameterSummary: some ParameterSummary {
        Summary("Refresh All Apps (Wifi/4G)")
    }

    static var predictionConfiguration: some IntentPredictionConfiguration {
        IntentPrediction {
            DisplayRepresentation(
                title: "Refresh All Apps (Wifi/4G)",
                subtitle: ""
            )
        }
    }

    let presentsNotifications: Bool

    private let operationActor = OperationActor()

    init(presentsNotifications: Bool)
    {
        self.presentsNotifications = presentsNotifications
    }

    init()
    {
        self.init(presentsNotifications: false)
    }

    func perform() async throws -> some IntentResult
    {
        let isStage2Injection = CellularRefreshManager.shared.hasRecentStagedBatches
            && !CellularRefreshManager.shared.stagedBatches.isEmpty

        do
        {
            if isStage2Injection
            {
                Stage1FailureTracker.clear()

                // GIAI ĐOẠN 2: Chạy ngầm hoàn toàn với chốt chặn an toàn ở 24.0s (sâu dưới ngưỡng 30s SIGKILL của iOS)
                try await self.runStage2WithHardSafetyTimeout(seconds: 24.0)
            }
            else
            {
                // Nếu Giai đoạn 1 vừa thất bại và Phím tắt vừa tắt 4G để bước vào ô Giai đoạn 2 (stagedBatches rỗng + không có mạng):
                // Thoát êm ngay lập tức (~0.4s) để Phím tắt chạy thẳng tới bước Bật lại 4G & Tắt VPN.
                if await Stage1FailureTracker.shouldSkipOfflineStage2Slot()
                {
                    debugLog("[RefreshAllAppsIntent] Skipping offline Stage 2 slot after Stage 1 failure so Shortcut can restore 4G & VPN immediately.")
                    return .result()
                }

                Stage1FailureTracker.clear()

                // GIAI ĐOẠN 1 / WI-FI: Cho phép nâng lên Foreground ở 25.5s nếu mạng chậm;
                // nếu máy đang khóa màn hình thì chủ động thoát an toàn ở ~26s trước khi bị iOS SIGKILL ở 30s.
                try await self.runStage1OrWifiWithWatchdog(backgroundSeconds: 25.5)
            }
        }
        catch
        {
            // SOFT-FAIL THÔNG MINH:
            // Ghi nhận log chi tiết nhưng KHÔNG throw lỗi ra ngoài AppIntents/XPC.
            // Đảm bảo dù bất kỳ lỗi gì xảy ra, Phím tắt vẫn luôn chạy hết các câu lệnh cuối để Bật lại 4G và Tắt VPN.
            let cleanError = IntentError(error)
            debugLog("[RefreshAllAppsIntent] Soft-handled error (Shortcut continues to restore 4G & VPN): \(cleanError.message)")
        }

        return .result()
    }
}

@available(iOS 17.0, tvOS 17.0, *)
private extension RefreshAllAppsIntent
{
    /// Bảo vệ Giai đoạn 2 khỏi bị iOS SIGKILL ở giây 30 ngay cả khi hàm FFI của Minimuxer bị treo cứng
    func runStage2WithHardSafetyTimeout(seconds: TimeInterval) async throws
    {
        let initialBatches = CellularRefreshManager.shared.stagedBatches
        guard !initialBatches.isEmpty else {
            CellularRefreshManager.shared.isShortcutTwoStageMode = false
            return
        }

        let tracker = Stage2StateTracker(initialBatches: initialBatches)
        let gate = OneShotContinuationGate<Void>()

        let workerTask = Task {
            do
            {
                try await self.performStage2BatchInjection(batches: initialBatches, tracker: tracker)
                gate.resumeOnce(returning: ())
            }
            catch
            {
                gate.resumeOnce(throwing: error)
            }
        }

        let timeoutTask = Task {
            do
            {
                try await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
                guard !Task.isCancelled else { return }

                // Khóa tracker ngay trước khi thoát để luồng FFI mồ côi (nếu còn kẹt) không thể đụng vào dữ liệu chung về sau
                if let remaining = tracker.abandonAndGetRemainingOnce()
                {
                    if remaining.count != initialBatches.count
                    {
                        CellularRefreshManager.shared.stagedBatches = remaining
                    }
                    CellularRefreshManager.shared.isShortcutTwoStageMode = false
                }

                workerTask.cancel()
                gate.resumeOnce(
                    throwing: IntentError(
                        message: "Quá thời gian kết nối LocalDevVPN ở Giai đoạn 2 (\(Int(seconds))s)."
                    )
                )
            }
            catch
            {
                // Timeout task bị hủy bình thường khi workerTask hoàn thành sớm
            }
        }

        defer
        {
            workerTask.cancel()
            timeoutTask.cancel()
        }

        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                gate.install(continuation)
            }
        } onCancel: {
            if let remaining = tracker.abandonAndGetRemainingOnce()
            {
                if remaining.count != initialBatches.count
                {
                    CellularRefreshManager.shared.stagedBatches = remaining
                }
                CellularRefreshManager.shared.isShortcutTwoStageMode = false
            }
            workerTask.cancel()
            timeoutTask.cancel()
            gate.resumeOnce(throwing: CancellationError())
        }
    }

    /// Bảo vệ Giai đoạn 1 / Wi-Fi: Chuyển lên Foreground ở 25.5s nếu cần, hoặc thoát an toàn nếu màn hình đang khóa
    func runStage1OrWifiWithWatchdog(backgroundSeconds: TimeInterval) async throws
    {
        let gate = OneShotContinuationGate<Void>()

        let workerTask = Task {
            do
            {
                try await self.performStage1OrWifiRefresh()
                gate.resumeOnce(returning: ())
            }
            catch
            {
                gate.resumeOnce(throwing: error)
            }
        }

        let watchdogTask = Task {
            do
            {
                try await Task.sleep(nanoseconds: UInt64(backgroundSeconds * 1_000_000_000))
                guard !Task.isCancelled, !gate.isResolved else { return }

                let operation = await self.operationActor.operation
                operation?.presentsFinishedNotification = false

                do
                {
                    try await self.requestToContinueInForeground()
                    // Khi đã lên Foreground thành công, hệ điều hành gỡ bỏ giới hạn 30s chạy ngầm -> để workerTask chạy tiếp tới khi xong.
                }
                catch
                {
                    // Trường hợp màn hình đang khóa (Tự động hóa ngầm) không thể lên Foreground:
                    // Đánh dấu Giai đoạn 1 thất bại (nếu đang chạy chế độ 4G chưa gom được profile) rồi thoát ngay trước mốc 30s.
                    if CellularRefreshManager.shared.isShortcutTwoStageMode && CellularRefreshManager.shared.stagedBatches.isEmpty
                    {
                        Stage1FailureTracker.markFailure()
                    }
                    CellularRefreshManager.shared.isShortcutTwoStageMode = false

                    await self.operationActor.operation?.cancel()
                    workerTask.cancel()
                    gate.resumeOnce(
                        throwing: IntentError(
                            message: "Quá thời gian làm mới dưới nền do mạng chậm khi màn hình đang khóa."
                        )
                    )
                }
            }
            catch
            {
                // Watchdog bị hủy bình thường khi workerTask hoàn tất trước 25.5s
            }
        }

        defer
        {
            workerTask.cancel()
            watchdogTask.cancel()
        }

        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                gate.install(continuation)
            }
        } onCancel: {
            CellularRefreshManager.shared.isShortcutTwoStageMode = false
            Task {
                await self.operationActor.operation?.cancel()
            }
            workerTask.cancel()
            watchdogTask.cancel()
            gate.resumeOnce(throwing: CancellationError())
        }
    }

    /// Luồng thực thi chuyên biệt cho Giai đoạn 2 (Tiêm Profile đã lưu tạm sau khi tắt 4G)
    func performStage2BatchInjection(batches: [PendingProfileBatch], tracker: Stage2StateTracker) async throws
    {
        // BƯỚC 1: Đợi iOS hạ hẳn giao diện mạng 4G vừa tắt từ Phím tắt và ổn định LocalDevVPN
        // TRƯỚC KHI gọi performBootSequence() và minimuxer.network.refreshEndpoint()
        await NetworkRouteStabilizer.waitForPostCellularVPNSettle(maxWaitSeconds: 3.2)
        try Task.checkCancellation()

        try await DatabaseManager.shared.start()
        await AppBootManager.shared.performBootSequence()
        await minimuxer.network.refreshEndpoint()
        try Task.checkCancellation()

        let dbContext = DatabaseManager.shared.persistentContainer.newBackgroundContext()
        let injectContext = StandaloneOperationContext(steps: .injectBatchProfiles, dbBackgroundContext: dbContext)

        // Truyền skipInitialMinimuxerReset: true để KHÔNG reset Minimuxer lần thứ 2 bên trong InjectBatchProfilesOperation
        let injectOp = try InjectBatchProfilesOperation(
            batches: batches,
            context: injectContext,
            skipInitialMinimuxerReset: true,
            onAppCompleted: { bundleID in
                // Rút ngay app vừa tiêm xong khỏi stagedBatches tức thì (khi tiêm xong SideStore cuối cùng là stagedBatches về [] ngay lập tức)
                if let remaining = tracker.recordCompleted(bundleID)
                {
                    CellularRefreshManager.shared.stagedBatches = remaining
                }
            }
        )

        do
        {
            try await injectOp.execute()

            if tracker.finishAllSuccessOnce()
            {
                CellularRefreshManager.shared.stagedBatches = []
                CellularRefreshManager.shared.isShortcutTwoStageMode = false
            }

            // Cập nhật Widget tách rời hoàn toàn dưới nền bằng context riêng — giữ đủ tính năng nhưng KHÔNG bắt Phím tắt đứng chờ!
            Task.detached(priority: .utility) {
                let widgetContext = DatabaseManager.shared.persistentContainer.newBackgroundContext()
                await WidgetDataManager.publishCurrentInstalledApps(in: widgetContext)
            }
        }
        catch
        {
            // Nếu gặp lỗi giữa chừng (và chưa bị timeout khóa trước đó), giữ lại đúng các app chưa tiêm cho lần thử sau
            if let remaining = tracker.abandonAndGetRemainingOnce()
            {
                if remaining.count != batches.count
                {
                    CellularRefreshManager.shared.stagedBatches = remaining
                }
                CellularRefreshManager.shared.isShortcutTwoStageMode = false
            }
            throw error
        }
    }

    /// Luồng thực thi Giai đoạn 1 (Tải Profile qua 4G) hoặc Làm mới trực tiếp qua Wi-Fi
    func performStage1OrWifiRefresh() async throws
    {
        try await DatabaseManager.shared.start()

        // Đảm bảo Minimuxer đã được nạp Pairing File & cập nhật trạng thái mạng khi gọi ngầm từ Phím tắt
        await AppBootManager.shared.performBootSequence()
        await minimuxer.network.refreshEndpoint()

        // TỰ ĐỘNG KIỂM TRA: NẾU KHÔNG CÓ WI-FI -> TỰ ĐỘNG BẬT CHẾ ĐỘ 4G (LƯU TẠM 2 GIAI ĐOẠN)
        let isFourGMode = !minimuxer.network.isWifiSatisfied
        if isFourGMode
        {
            CellularRefreshManager.shared.isShortcutTwoStageMode = true
            CellularRefreshManager.shared.stagedBatches = []
        }
        else
        {
            // Chế độ Wi-Fi: Mở kết nối thật tới lockdownd trước khi chạy Pipeline
            CellularRefreshManager.shared.isShortcutTwoStageMode = false
            _ = await CellularRefreshManager.shared.waitForMinimuxerReady(timeout: 5.0)
        }

        let context = DatabaseManager.shared.persistentContainer.newBackgroundContext()
        let installedApps = await context.perform { InstalledApp.fetchAppsForRefreshingAll(in: context) }

        let refreshGate = OneShotContinuationGate<Void>()

        do
        {
            try await withTaskCancellationHandler {
                try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                    refreshGate.install(continuation)

                    // Luôn đặt presentsNotifications: false để tắt thông báo đẩy của hệ thống khi chạy bằng Phím tắt
                    let operation = try? AppManager.shared.backgroundRefresh(installedApps, presentsNotifications: false) { result in
                        do
                        {
                            let results = try result.get()

                            for (_, appResult) in results
                            {
                                guard case let .failure(error) = appResult else { continue }
                                throw error
                            }

                            refreshGate.resumeOnce(returning: ())
                        }
                        catch OperationError.noInstalledApps
                        {
                            refreshGate.resumeOnce(returning: ())
                        }
                        catch
                        {
                            refreshGate.resumeOnce(throwing: error)
                        }
                    }

                    guard let operation else {
                        debugLog("[RefreshAllAppsIntent] backgroundRefresh instance is nil")
                        refreshGate.resumeOnce(returning: ())
                        return
                    }

                    operation.ignoresServerNotFoundError = isFourGMode

                    Task {
                        await self.operationActor.set(operation)
                    }
                }
            } onCancel: {
                Task {
                    await self.operationActor.operation?.cancel()
                }
                refreshGate.resumeOnce(throwing: CancellationError())
            }

            if isFourGMode && !installedApps.isEmpty && CellularRefreshManager.shared.stagedBatches.isEmpty
            {
                // Không thu được bất kỳ profile nào ở chế độ 4G -> đánh dấu để ô Giai đoạn 2 phía sau biết và bỏ qua nhanh
                Stage1FailureTracker.markFailure()
            }

            CellularRefreshManager.shared.isShortcutTwoStageMode = false
        }
        catch
        {
            if isFourGMode && CellularRefreshManager.shared.stagedBatches.isEmpty
            {
                Stage1FailureTracker.markFailure()
            }
            CellularRefreshManager.shared.isShortcutTwoStageMode = false
            throw error
        }
    }
}
