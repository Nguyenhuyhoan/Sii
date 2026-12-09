
//
//  RefreshAllAppsIntent.swift
//  AltStore
//
//  Created by Riley Testut on 8/18/23.
//  Copyright © 2023 Riley Testut. All rights reserved.
//

import Foundation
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
            text = String(text.prefix(600)) + "…"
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

// MARK: - Bộ ổn định định tuyến mạng sau khi tắt 4G (Tránh bẫy VoLTE pdp_ip1 & đợi LocalDevVPN sẵn sàng)

private enum NetworkRouteStabilizer
{
    private final class PathBox: @unchecked Sendable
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
        let box = PathBox()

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

@available(iOS 17.0, tvOS 17.0, *)
struct RefreshAllAppsIntent: AppIntent, CustomIntentMigratedAppIntent, PredictableIntent, ProgressReportingIntent, ForegroundContinuableIntent
{
    static let intentClassName = "RefreshAllIntent"
    
    // Đổi tên hiển thị duy nhất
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
        
        self.progress.completedUnitCount = 0
        self.progress.totalUnitCount = 1
    }
    
    init()
    {
        self.init(presentsNotifications: false)
    }
    
    // Đã bỏ "& ProvidesDialog" để không ép trả về thông báo văn bản
    func perform() async throws -> some IntentResult
    {
        let isStage2Injection = CellularRefreshManager.shared.hasRecentStagedBatches
            && !CellularRefreshManager.shared.stagedBatches.isEmpty

        do
        {
            if isStage2Injection
            {
                // GIAI ĐOẠN 2: Chạy ngầm hoàn toàn (KHÔNG gọi requestToContinueInForeground để tránh lỗi khi khóa màn hình
                // và không làm gián đoạn bước "Bật lại 4G" tiếp theo trong Phím tắt).
                // Đặt chốt chặn cứng ở 24.0s (trước ngưỡng 30s SIGKILL của iOS) bằng OneShotContinuationGate.
                try await self.runStage2WithHardSafetyTimeout(seconds: 24.0)
            }
            else
            {
                // GIAI ĐOẠN 1 / WI-FI: Cho phép nâng lên Foreground ở 25.5s nếu mạng chậm;
                // nếu máy đang khóa màn hình không lên Foreground được thì hủy sạch ở ~26s trước khi bị iOS giết ở 30s.
                try await self.runStage1OrWifiWithWatchdog(backgroundSeconds: 25.5)
            }

            // Trả về kết quả rỗng (Im lặng tuyệt đối khi thành công)
            return .result()
        }
        catch
        {
            // Mọi lỗi đều đi qua struct IntentError chuẩn XPC, không bao giờ gây LNPerformActionErrorCodeMalformedResponse
            throw IntentError(error)
        }
    }
}

@available(iOS 17.0, tvOS 17.0, *)
private extension RefreshAllAppsIntent
{
    /// Bảo vệ Giai đoạn 2 khỏi bị iOS SIGKILL ở giây 30 ngay cả khi hàm FFI của Minimuxer bị treo cứng
    func runStage2WithHardSafetyTimeout(seconds: TimeInterval) async throws
    {
        let gate = OneShotContinuationGate<Void>()

        let workerTask = Task {
            do
            {
                try await self.performStage2BatchInjection()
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
                workerTask.cancel()
                gate.resumeOnce(
                    throwing: IntentError(
                        message: "Quá thời gian kết nối LocalDevVPN ở Giai đoạn 2. Vui lòng kiểm tra LocalDevVPN đã được bật và kết nối chưa."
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
                // Đổi thành false để ngay cả khi chạy quá thời gian vẫn không bắn thông báo lúc thành công
                operation?.presentsFinishedNotification = false

                do
                {
                    try await self.requestToContinueInForeground()
                    // Khi đã lên Foreground thành công, hệ điều hành gỡ bỏ giới hạn 30s chạy ngầm -> để workerTask chạy tiếp tới khi xong.
                }
                catch
                {
                    // Trường hợp màn hình đang khóa (Tự động hóa ngầm) không thể lên Foreground:
                    // Hủy ngay lập tức ở giây ~26 trước khi iOS SIGKILL tiến trình ở giây 30 gây MalformedResponse!
                    await self.operationActor.operation?.cancel()
                    workerTask.cancel()
                    gate.resumeOnce(
                        throwing: IntentError(
                            message: "Quá thời gian làm mới dưới nền do mạng chậm khi màn hình đang khóa. Vui lòng thử lại khi sóng ổn định hơn."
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
            Task {
                await self.operationActor.operation?.cancel()
            }
            workerTask.cancel()
            watchdogTask.cancel()
            gate.resumeOnce(throwing: CancellationError())
        }
    }

    /// Luồng thực thi chuyên biệt cho Giai đoạn 2 (Tiêm Profile đã lưu tạm sau khi tắt 4G)
    func performStage2BatchInjection() async throws
    {
        defer {
            CellularRefreshManager.shared.isShortcutTwoStageMode = false
        }

        let batches = CellularRefreshManager.shared.stagedBatches
        guard !batches.isEmpty else {
            self.progress.completedUnitCount = 1
            return
        }

        // BƯỚC QUAN TRỌNG NHẤT: Đợi iOS hạ hẳn giao diện mạng 4G vừa tắt từ Phím tắt và ổn định LocalDevVPN
        // TRƯỚC KHI gọi performBootSequence() và minimuxer.network.refreshEndpoint()!
        await NetworkRouteStabilizer.waitForPostCellularVPNSettle(maxWaitSeconds: 3.2)
        try Task.checkCancellation()

        try await DatabaseManager.shared.start()
        await AppBootManager.shared.performBootSequence()
        await minimuxer.network.refreshEndpoint()
        try Task.checkCancellation()

        let completedLock = NSLock()
        var completedBundleIDs = Set<String>()

        let dbContext = DatabaseManager.shared.persistentContainer.newBackgroundContext()
        let injectContext = StandaloneOperationContext(steps: .injectBatchProfiles, dbBackgroundContext: dbContext)
        let injectOp = try InjectBatchProfilesOperation(
            batches: batches,
            context: injectContext,
            onAppCompleted: { bundleID in
                completedLock.lock()
                completedBundleIDs.insert(bundleID)
                completedLock.unlock()
            }
        )

        do
        {
            try await injectOp.execute()

            // Chỉ xóa toàn bộ dữ liệu lưu tạm sau khi đã tiêm thành công 100%
            CellularRefreshManager.shared.stagedBatches = []

            await WidgetDataManager.publishCurrentInstalledApps(in: dbContext)
            self.progress.completedUnitCount = 1
        }
        catch
        {
            // Nếu tiêm được một số app rồi mới gặp lỗi, giữ lại đúng các app chưa tiêm để lần thử lại nhanh hơn
            completedLock.lock()
            let finishedIDs = completedBundleIDs
            completedLock.unlock()

            if !finishedIDs.isEmpty
            {
                let remaining = batches.filter { !finishedIDs.contains($0.bundleID) }
                CellularRefreshManager.shared.stagedBatches = remaining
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

        // TỰ ĐỘNG KIỂM TRA: NẾU KHÔNG CÓ WI-FI -> TỰ ĐỘNG BẬT CHẾ ĐỘNG 4G (LƯU TẠM 2 GIAI ĐOẠN)
        let isFourGMode = !minimuxer.network.isWifiSatisfied
        if isFourGMode {
            CellularRefreshManager.shared.isShortcutTwoStageMode = true
            CellularRefreshManager.shared.stagedBatches = []
        } else {
            // Chế độ Wi-Fi: Mở kết nối thật tới lockdownd trước khi chạy Pipeline
            CellularRefreshManager.shared.isShortcutTwoStageMode = false
            _ = await CellularRefreshManager.shared.waitForMinimuxerReady(timeout: 5.0)
        }

        let context = DatabaseManager.shared.persistentContainer.newBackgroundContext()
        let installedApps = await context.perform { InstalledApp.fetchAppsForRefreshingAll(in: context) }

        let refreshGate = OneShotContinuationGate<Void>()

        do {
            try await withTaskCancellationHandler {
                try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                    refreshGate.install(continuation)

                    // Luôn đặt presentsNotifications: false để tắt thông báo đẩy của hệ thống khi chạy bằng phím tắt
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
                    
                    self.progress.addChild(operation.progress, withPendingUnitCount: 1)
                    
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
            CellularRefreshManager.shared.isShortcutTwoStageMode = false
        } catch {
            CellularRefreshManager.shared.isShortcutTwoStageMode = false
            throw error
        }
    }
}
