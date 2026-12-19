
//
//  RefreshAllAppsIntent.swift
//  AltStore
//
//  Created by Riley Testut on 8/18/23.
//  Copyright © 2023 Riley Testut. All rights reserved.
//

@preconcurrency import UIKit
import Foundation
import AppIntents
import CoreData
import UserNotifications
import Minimuxer
import Network
import Darwin

// MARK: - XPC-Safe IntentError (Pure Swift Struct - Không kế thừa NSError để tránh lỗi NSSecureCoding / MalformedResponse)

@available(iOS 16, tvOS 16, *)
struct IntentError: Error, LocalizedError, CustomLocalizedStringResourceConvertible, Sendable
{
    let message: String
    let errorCode: Int

    var errorDescription: String? {
        self.message
    }

    var localizedStringResource: LocalizedStringResource {
        "\(self.message)"
    }

    init(message: String, code: Int = 2000)
    {
        let cleaned = message
            .replacingOccurrences(of: "\0", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        self.message = cleaned.isEmpty ? "Đã xảy ra lỗi không xác định khi làm mới ứng dụng." : cleaned
        self.errorCode = code
    }

    init(_ error: any Error)
    {
        if let existing = error as? IntentError
        {
            self.message = existing.message
            self.errorCode = existing.errorCode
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
        self.errorCode = nsError.code
    }
}

// MARK: - Thread-Safe One-Shot Continuation Gate (Chống treo FFI quá 30s & chống crash double-resume)

@available(iOS 16, tvOS 16, *)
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

// MARK: - Khóa bảo vệ chống Zombie Task & Set đồng bộ an toàn luồng

@available(iOS 16, tvOS 16, *)
private final class ExecutionLease: @unchecked Sendable
{
    private let lock = NSLock()
    private var active: Bool = true

    var isActive: Bool {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.active
    }

    func invalidate()
    {
        self.lock.lock()
        self.active = false
        self.lock.unlock()
    }

    @discardableResult
    func performIfActive(_ action: () -> Void) -> Bool
    {
        self.lock.lock()
        defer { self.lock.unlock() }
        guard self.active else { return false }
        action()
        return true
    }
}

@available(iOS 16, tvOS 16, *)
private final class LockedStringSet: @unchecked Sendable
{
    private let lock = NSLock()
    private var storage = Set<String>()

    func insert(_ value: String)
    {
        self.lock.lock()
        self.storage.insert(value)
        self.lock.unlock()
    }

    func snapshot() -> Set<String>
    {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.storage
    }
}

/// Xin ngay quyền thực thi nền (`beginBackgroundTask`) + chống bóp xung nhịp CPU/Socket lúc 6h sáng (`ProcessInfo.beginActivity`) ngay từ giây 0.00 của AppIntent
@available(iOS 16, tvOS 16, *)
private final class IntentBackgroundExecutionGuard: @unchecked Sendable
{
    private let lock = NSLock()
    private var bgTaskID: UIBackgroundTaskIdentifier = .invalid
    private var processActivityToken: NSObjectProtocol?
    private let sessionToken: UUID

    init(name: String)
    {
        self.sessionToken = AutomatedExecutionScope.beginSession()
        self.processActivityToken = ProcessInfo.processInfo.beginActivity(
            options: [.userInitiatedAllowingIdleSystemSleep, .latencyCritical],
            reason: name
        )
    }

    func acquireBackgroundAssertion(name: String) async
    {
        let newID = await MainActor.run {
            UIApplication.shared.beginBackgroundTask(withName: name) { [weak self] in
                guard let self else { return }
                Task {
                    await self.releaseBackgroundTaskOnly()
                }
            }
        }
        self.lock.lock()
        self.bgTaskID = newID
        self.lock.unlock()
    }

    private func releaseBackgroundTaskOnly() async
    {
        let idToEnd: UIBackgroundTaskIdentifier = self.lock.withLock {
            let current = self.bgTaskID
            self.bgTaskID = .invalid
            return current
        }
        if idToEnd != .invalid
        {
            await MainActor.run {
                UIApplication.shared.endBackgroundTask(idToEnd)
            }
        }
    }

    func endAll() async
    {
        let tokenToRelease: NSObjectProtocol? = self.lock.withLock {
            let token = self.processActivityToken
            self.processActivityToken = nil
            return token
        }
        if let tokenToRelease
        {
            ProcessInfo.processInfo.endActivity(tokenToRelease)
        }
        AutomatedExecutionScope.endSession(self.sessionToken)
        await self.releaseBackgroundTaskOnly()
    }
}

/// Cầu giữ sống tiến trình SideStore trong RAM (tối đa 15s) giữa cuối Giai đoạn 1 và đầu Giai đoạn 2 để chống iOS Jetsam lúc ngủ qua đêm
@available(iOS 16, tvOS 16, *)
private final class StageTransitionKeepAlive: @unchecked Sendable
{
    static let shared = StageTransitionKeepAlive()

    private let lock = NSLock()
    private var taskID: UIBackgroundTaskIdentifier = .invalid
    private var autoEndTask: Task<Void, Never>?

    func holdForStage2Transition(maxSeconds: TimeInterval = 15.0) async
    {
        await self.end()

        let newID = await MainActor.run {
            UIApplication.shared.beginBackgroundTask(withName: "com.sidestore.shortcut.stage-bridge") {
                Task {
                    await StageTransitionKeepAlive.shared.end()
                }
            }
        }

        guard newID != .invalid else { return }

        let timer = Task {
            try? await Task.sleep(nanoseconds: UInt64(maxSeconds * 1_000_000_000))
            guard !Task.isCancelled else { return }
            await StageTransitionKeepAlive.shared.end()
        }

        self.lock.lock()
        self.taskID = newID
        self.autoEndTask = timer
        self.lock.unlock()
    }

    func end() async
    {
        var idToEnd: UIBackgroundTaskIdentifier = .invalid
        var timerToCancel: Task<Void, Never>?

        self.lock.lock()
        idToEnd = self.taskID
        self.taskID = .invalid
        timerToCancel = self.autoEndTask
        self.autoEndTask = nil
        self.lock.unlock()

        timerToCancel?.cancel()

        if idToEnd != .invalid
        {
            await MainActor.run {
                UIApplication.shared.endBackgroundTask(idToEnd)
            }
        }
    }
}

/// Lưu bền vững gói Profile của Giai đoạn 1 xuống đĩa (AfterFirstUnlock) để nếu iOS Jetsam thu hồi RAM giữa Giai đoạn 1 & 2 lúc 6h sáng thì Giai đoạn 2 vẫn khôi phục và tiêm đủ 100%
@available(iOS 16, tvOS 16, *)
private enum Stage1DiskPersistence
{
    struct PersistedBatchItem: Codable, Sendable
    {
        let bundleID: String
        let profiles: [Data]
    }

    private struct Payload: Codable, Sendable
    {
        let timestamp: TimeInterval
        let items: [PersistedBatchItem]
    }

    private static var fileURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = appSupport.appendingPathComponent("SideStore", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(
                at: dir,
                withIntermediateDirectories: true,
                attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication]
            )
        }
        return dir.appendingPathComponent("SideStore.ShortcutStage1Batches.plist")
    }

    private static var legacyCachesFileURL: URL {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return caches.appendingPathComponent("SideStore.ShortcutStage1Batches.plist")
    }

    static func save(batches: [PendingProfileBatch], timestamp: TimeInterval)
    {
        let items = batches.map { PersistedBatchItem(bundleID: $0.bundleID, profiles: $0.profiles) }
        guard !items.isEmpty else {
            Self.clear()
            return
        }
        let payload = Payload(timestamp: timestamp, items: items)
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        guard let data = try? encoder.encode(payload) else { return }
        try? data.write(to: Self.fileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    static func loadValidItems(maxAgeSeconds: TimeInterval = 180.0, now: TimeInterval = Date().timeIntervalSince1970) -> [PersistedBatchItem]?
    {
        let data = (try? Data(contentsOf: Self.fileURL)) ?? (try? Data(contentsOf: Self.legacyCachesFileURL))
        guard let data,
              let payload = try? PropertyListDecoder().decode(Payload.self, from: data)
        else {
            return nil
        }
        guard payload.timestamp > 0,
              (now - payload.timestamp) < maxAgeSeconds,
              !payload.items.isEmpty
        else {
            Self.clear()
            return nil
        }
        return payload.items
    }

    static func clear()
    {
        try? FileManager.default.removeItem(at: Self.fileURL)
        try? FileManager.default.removeItem(at: Self.legacyCachesFileURL)
    }

Mục 2: Bổ sung bản dịch tiếng Việt cho mã lỗi -45061 trong ShortcutRefreshAuditRecorder.translateToVietnamese
}

// MARK: - Bộ ổn định định tuyến mạng cho cả Giai đoạn 1 (Wi-Fi -> 4G + VPN) và Giai đoạn 2 (Tắt 4G -> LocalDevVPN)

@available(iOS 16, tvOS 16, *)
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

    struct TunnelStatus: Sendable
    {
        var hasLocalDevVPN: Bool = false
        var hasAnyActiveTunnel: Bool = false
        var hasWifiInterface: Bool = false
        var hasCellularInterface: Bool = false
    }

    struct RouteSnapshot: Sendable
    {
        var isSatisfied: Bool
        var usesWifi: Bool
        var usesCellular: Bool
        var tunnels: TunnelStatus
    }

    /// Quét trực tiếp cả interface utun* (LocalDevVPN / VPN) lẫn interface vật lý en0 (Wi-Fi) & pdp_ip* (4G)
    static func inspectTunnelInterfaces() -> TunnelStatus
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
            let family = addr.pointee.sa_family
            guard family == UInt8(AF_INET) || family == UInt8(AF_INET6) else { continue }

            var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            guard getnameinfo(
                addr,
                socklen_t(addr.pointee.sa_len),
                &hostname,
                socklen_t(hostname.count),
                nil,
                0,
                NI_NUMERICHOST
            ) == 0 else { continue }

            let ip = String(cString: hostname).lowercased()
            let isUsableIP: Bool
            if family == UInt8(AF_INET) {
                isUsableIP = !ip.hasPrefix("169.254.") && !ip.hasPrefix("127.") && ip != "0.0.0.0"
            } else {
                isUsableIP = !ip.hasPrefix("fe80:") && ip != "::1" && ip != "::"
            }

            if name.hasPrefix("utun")
            {
                if family == UInt8(AF_INET) && ip.hasPrefix("10.7.")
                {
                    status.hasLocalDevVPN = true
                    status.hasAnyActiveTunnel = true
                }
                else if isUsableIP
                {
                    status.hasAnyActiveTunnel = true
                }
            }
            else if name == "en0" && isUsableIP
            {
                status.hasWifiInterface = true
            }
            else if name == "pdp_ip0" && isUsableIP
            {
                // Chỉ xét pdp_ip0 (kênh dữ liệu 4G/5G chính), bỏ qua pdp_ip1+ (VoLTE/IMS luôn giữ IP kể cả khi đã tắt 4G)
                status.hasCellularInterface = true
            }
        }

        return status
    }

    /// Lấy nhanh trạng thái định tuyến mạng hiện tại (~80ms), tương thích hoàn toàn cả khi bật VPN đè lên 4G/Wi-Fi
    static func currentSnapshot() async -> RouteSnapshot
    {
        let monitor = NWPathMonitor()
        let queue = DispatchQueue(label: "com.sidestore.intent.route-snapshot")
        let box = PathBox()

        monitor.pathUpdateHandler = { path in
            box.update(path)
        }
        monitor.start(queue: queue)
        defer { monitor.cancel() }

        let deadline = CFAbsoluteTimeGetCurrent() + 0.25
        while box.path == nil && CFAbsoluteTimeGetCurrent() < deadline
        {
            try? await Task.sleep(nanoseconds: 25_000_000)
        }

        let path = box.path
        let tunnels = inspectTunnelInterfaces()
        let pathSatisfied = (path?.status == .satisfied)
        let usesWifi = (path?.usesInterfaceType(.wifi) == true) || (pathSatisfied && tunnels.hasWifiInterface)
        let usesCellular = (path?.usesInterfaceType(.cellular) == true) || (pathSatisfied && !usesWifi && tunnels.hasCellularInterface)
        let usesWired = (path?.usesInterfaceType(.wiredEthernet) == true)
        let isSatisfied = pathSatisfied && (usesWifi || usesCellular || usesWired)
        return RouteSnapshot(
            isSatisfied: isSatisfied,
            usesWifi: usesWifi,
            usesCellular: usesCellular,
            tunnels: tunnels
        )
    }

    /// Gửi 1 gói kiểm tra HTTP 24-byte siêu nhẹ để đánh thức hoàn toàn bảng NAT nhà mạng 4G & kênh VPN (nếu có) trước khi gọi Apple
    private static func verifyLiveDataPlaneReady(timeout: TimeInterval) async -> Bool
    {
        guard let url = URL(string: "http://captive.apple.com/hotspot-detect.html") else { return true }
        let config = URLSessionConfiguration.ephemeral
        config.waitsForConnectivity = false
        config.timeoutIntervalForRequest = timeout
        config.timeoutIntervalForResource = timeout
        config.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        let session = URLSession(configuration: config)
        defer { session.invalidateAndCancel() }

        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalAndRemoteCacheData, timeoutInterval: timeout)
        request.httpMethod = "HEAD"
        do {
            let (_, response) = try await session.data(for: request)
            return (response as? HTTPURLResponse) != nil
        } catch {
            return false
        }
    }

    /// Đợi sóng 4G (kể cả khi vừa tắt Wi-Fi trong Phím tắt hoặc đi kèm VPN) hoặc Wi-Fi ổn định thật sự ở đầu Giai đoạn 1
    static func waitForStage1InternetReady(maxWaitSeconds: TimeInterval = 5.0) async -> RouteSnapshot
    {
        let monitor = NWPathMonitor()
        let queue = DispatchQueue(label: "com.sidestore.intent.stage1-stabilizer")
        let box = PathBox()

        monitor.pathUpdateHandler = { path in
            box.update(path)
        }
        monitor.start(queue: queue)
        defer { monitor.cancel() }

        let startTime = CFAbsoluteTimeGetCurrent()

        // Nhịp đệm 450ms đầu tiên cực kỳ quan trọng: Khi người dùng bấm Phím tắt lúc đang bật Wi-Fi
        // ("Tắt Wi-Fi" -> "Bật 4G" -> "Refresh All Apps"), iOS cần ~0.4s-0.8s để rút hẳn IP cũ trên en0.
        // Đợi nhịp này giúp không nhìn nhầm Wi-Fi đang tắt thành Wi-Fi sống và không mở socket trên cổng mạng sắp sập!
        try? await Task.sleep(nanoseconds: 450_000_000)

        var lastModeSignature: String?

        while (CFAbsoluteTimeGetCurrent() - startTime) < maxWaitSeconds
        {
            if Task.isCancelled { break }

            if let path = box.path
            {
                let tunnels = inspectTunnelInterfaces()
                let pathSatisfied = (path.status == .satisfied)
                let usesWifi = path.usesInterfaceType(.wifi) && tunnels.hasWifiInterface
                let usesCellular = path.usesInterfaceType(.cellular) || (pathSatisfied && !usesWifi && tunnels.hasCellularInterface)
                let usesWired = path.usesInterfaceType(.wiredEthernet)

                if pathSatisfied && (usesWifi || usesCellular || usesWired)
                {
                    let currentSignature = "\(usesWifi)-\(usesCellular)-\(tunnels.hasAnyActiveTunnel)"
                    if lastModeSignature == currentSignature
                    {
                        if tunnels.hasAnyActiveTunnel || usesCellular
                        {
                            // Đánh thức thật sự kênh dữ liệu 4G / NAT nhà mạng bằng 1 gói kiểm tra 24-byte (nhanh ~120ms khi sóng tốt)
                            let remaining = maxWaitSeconds - (CFAbsoluteTimeGetCurrent() - startTime)
                            if remaining > 0.45 {
                                let probeOK = await verifyLiveDataPlaneReady(timeout: min(1.15, remaining))
                                if !probeOK && (CFAbsoluteTimeGetCurrent() - startTime + 0.35) < maxWaitSeconds {
                                    try? await Task.sleep(nanoseconds: 250_000_000)
                                    _ = await verifyLiveDataPlaneReady(timeout: 1.0)
                                }
                            }
                        }
                        return RouteSnapshot(
                            isSatisfied: true,
                            usesWifi: usesWifi,
                            usesCellular: usesCellular,
                            tunnels: tunnels
                        )
                    }
                    lastModeSignature = currentSignature
                    try? await Task.sleep(nanoseconds: 220_000_000)
                    continue
                }
                lastModeSignature = nil
            }

            try? await Task.sleep(nanoseconds: 120_000_000)
        }

        let finalPath = box.path
        let finalTunnels = inspectTunnelInterfaces()
        let finalPathSatisfied = (finalPath?.status == .satisfied)
        let finalWifi = (finalPath?.usesInterfaceType(.wifi) == true) || (finalPathSatisfied && finalTunnels.hasWifiInterface)
        let finalCellular = (finalPath?.usesInterfaceType(.cellular) == true) || (finalPathSatisfied && !finalWifi && finalTunnels.hasCellularInterface)
        return RouteSnapshot(
            isSatisfied: finalPathSatisfied && (finalWifi || finalCellular),
            usesWifi: finalWifi,
            usesCellular: finalCellular,
            tunnels: finalTunnels
        )
    }

    /// Đợi iOS rút hẳn giao diện 4G (pdp_ip*) và đợi LocalDevVPN khởi động xong (kể cả khi cold-boot ban đêm) ở Giai đoạn 2
    @discardableResult
    static func waitForPostCellularVPNSettle(maxWaitSeconds: TimeInterval = 6.5) async -> RouteSnapshot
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
            if Task.isCancelled { break }

            let currentPath = box.path
            let tunnels = inspectTunnelInterfaces()
            let cellularPathDropped = (currentPath != nil) && !(currentPath!.usesInterfaceType(.cellular))
            let pdpInterfaceDropped = !tunnels.hasCellularInterface && !CellularRefreshManager.hasActiveCellularInterface()
            let cellularDropped = cellularPathDropped && pdpInterfaceDropped
            let wifiSatisfied = (currentPath?.usesInterfaceType(.wifi) == true) || tunnels.hasWifiInterface
            let elapsed = CFAbsoluteTimeGetCurrent() - startTime

            if (cellularDropped && (tunnels.hasLocalDevVPN || wifiSatisfied))
                || (tunnels.hasLocalDevVPN && elapsed >= 2.2)
            {
                try? await Task.sleep(nanoseconds: 250_000_000)
                debugLog("[NetworkRouteStabilizer] Route settled cleanly in \(String(format: "%.2fs", CFAbsoluteTimeGetCurrent() - startTime))")
                return RouteSnapshot(
                    isSatisfied: wifiSatisfied,
                    usesWifi: wifiSatisfied,
                    usesCellular: false,
                    tunnels: tunnels
                )
            }

            // Chỉ fallback sang tunnel dải IP khác sau 5.0s để tránh nhìn nhầm cổng utun* của VPN 4G cũ còn sót khi LocalDevVPN (10.7.*) đang cold-boot lúc 6h sáng
            if cellularDropped && tunnels.hasAnyActiveTunnel && elapsed >= 5.0
            {
                try? await Task.sleep(nanoseconds: 250_000_000)
                debugLog("[NetworkRouteStabilizer] Custom tunnel route settled in \(String(format: "%.2fs", CFAbsoluteTimeGetCurrent() - startTime))")
                return RouteSnapshot(
                    isSatisfied: wifiSatisfied,
                    usesWifi: wifiSatisfied,
                    usesCellular: false,
                    tunnels: tunnels
                )
            }

            try? await Task.sleep(nanoseconds: 150_000_000)
        }

        debugLog("[NetworkRouteStabilizer] Reached maxWaitSeconds (\(maxWaitSeconds)s), proceeding")
        let finalPath = box.path
        let finalTunnels = inspectTunnelInterfaces()
        let finalWifi = (finalPath?.usesInterfaceType(.wifi) == true) || finalTunnels.hasWifiInterface
        let finalCellular = (finalPath?.usesInterfaceType(.cellular) == true) || finalTunnels.hasCellularInterface
        return RouteSnapshot(
            isSatisfied: (finalPath?.status == .satisfied) && (finalWifi || finalCellular),
            usesWifi: finalWifi,
            usesCellular: finalCellular,
            tunnels: finalTunnels
        )
    }
}

// MARK: - Bộ ghi Lịch Sử Làm Mới (RefreshAttempt), Nhật Ký Lỗi (LoggedError) & Thông Báo Đẩy Khi Lỗi

@available(iOS 16, tvOS 16, *)
private enum ShortcutRefreshAuditRecorder
{
    private static let customErrorDomain = "SideStore.ShortcutRefresh"

    struct FormattedFailureInfo: Sendable
    {
        let domain: String
        let code: Int
        let failingBundleID: String?
        let failingAppName: String?
        let failureKeyTitle: String
        let vietnameseDescription: String
        let vietnameseRecovery: String?
        let fullDisplaySummary: String
    }

    static func translateToVietnamese(_ text: String) -> String
    {
        var result = text
        let phraseReplacements: [(String, String)] = [
            ("The operation couldn’t be completed.", "Thao tác không thể hoàn tất."),
            ("The operation couldn't be completed.", "Thao tác không thể hoàn tất."),
            ("Could not refresh ", "Không thể làm mới "),
            ("Failed to refresh ", "Không thể làm mới "),
            ("Failed to Refresh ", "Không thể làm mới "),
            ("You are not signed in", "Bạn chưa đăng nhập ID Apple"),
            ("There is no active account", "Chưa có tài khoản ID Apple đang hoạt động"),
            ("Could not connect to server.", "Không thể kết nối tới máy chủ."),
            ("The Internet connection appears to be offline.", "Kết nối mạng có vẻ đang bị ngắt."),
            ("A server with the specified hostname could not be found.", "Không tìm thấy máy chủ với tên miền được chỉ định."),
            ("The request timed out.", "Yêu cầu kết nối đã quá thời gian chờ (Timeout)."),
            ("Make sure you are connected to Wi-Fi and your VPN/StosVPN/LocalDevVPN is enabled.", "Hãy đảm bảo bạn đã kết nối LocalDevVPN (StosVPN) hoặc Wi-Fi."),
            ("Unable to connect to device.", "Không thể kết nối với thiết bị. Hãy kiểm tra lại LocalDevVPN hoặc tệp Pairing."),
            ("Invalid pairing file", "Tệp ghép đôi (Pairing file) không hợp lệ hoặc đã hết hạn"),
            ("No pairing file found", "Không tìm thấy tệp ghép đôi (Pairing file)"),
            ("Your session has expired. Please sign in again.", "Phiên đăng nhập ID Apple đã hết hạn. Vui lòng mở SideStore đăng nhập lại."),
            ("Your session has expired. Please log in. (-1)", "Phiên đăng nhập ID Apple đã hết hạn. Vui lòng mở SideStore đăng nhập lại."),
            ("Your session has expired. Please log in.", "Phiên đăng nhập ID Apple đã hết hạn. Vui lòng mở SideStore đăng nhập lại."),
            ("Your session has expired", "Phiên đăng nhập ID Apple đã hết hạn"),
            ("Maximum number of App IDs reached", "Đã đạt giới hạn tối đa 10 App ID của tài khoản Apple miễn phí"),
            ("You cannot activate more than 3 apps", "Tài khoản miễn phí không thể kích hoạt quá 3 ứng dụng cùng lúc"),
            ("The app is invalid.", "Tệp ứng dụng (.ipa) không hợp lệ hoặc bị hỏng."),
            ("Failed to verify code signature", "Xác thực chữ ký số (Code Signature) thất bại"),
            ("Certificate has been revoked", "Chứng chỉ phát triển đã bị thu hồi (Revoked)"),
            ("This action could not be completed. Try again. (-22410)", "Máy chủ Apple tạm thời từ chối dữ liệu xác thực Anisette (-22410) sau khi đã thử qua các máy chủ Hạng 1 nhanh nhất có sẵn trong ứng dụng. Hãy thử lại sau ít phút."),
            ("This action could not be completed. Try again. (-45061)", "Định danh xác thực Anisette bị lệch phiên (-45061). Hệ thống đã tự làm sạch định danh để cấp mới."),
            ("This action could not be completed. Try again.", "Máy chủ Apple tạm thời từ chối yêu cầu xác thực (-22410). Hãy thử lại sau ít phút."),

Mục 3: Bọc IntentBackgroundExecutionGuard và AutomatedExecutionScope cho InstallIPAIntent để cài IPA qua Phím tắt cũng được giữ tiến trình nền và không bị kẹt bởi hộp thoại báo lỗi UI
            ("Anisette error", "Lỗi máy chủ xác thực Anisette"),
            ("Failed to fetch Anisette data", "Không thể lấy dữ liệu xác thực Anisette"),
            ("Primary Anisette server timed out", "Máy chủ Anisette chính phản hồi quá thời gian chờ"),
            ("Candidate Anisette server", "Máy chủ Anisette dự phòng"),
            ("No Anisette servers configured", "Chưa có máy chủ Anisette nào khả dụng")
        ]

        for (en, vi) in phraseReplacements
        {
            result = result.replacingOccurrences(of: en, with: vi)
        }
        return result
    }

    static func extractFailureInfo(from error: any Error) -> FormattedFailureInfo
    {
        if let intentError = error as? IntentError
        {
            let cleanDesc = translateToVietnamese(intentError.message)
            return FormattedFailureInfo(
                domain: Self.customErrorDomain,
                code: intentError.errorCode,
                failingBundleID: nil,
                failingAppName: nil,
                failureKeyTitle: "Failed to Refresh Apps",
                vietnameseDescription: cleanDesc,
                vietnameseRecovery: nil,
                fullDisplaySummary: cleanDesc
            )
        }

        if error is CancellationError || (error as NSError).domain.contains("CancellationError")
        {
            let cleanDesc = "Tác vụ làm mới ứng dụng dưới nền đã chạm giới hạn thời gian an toàn của iOS. Hãy kiểm tra sóng 4G/Wi-Fi hoặc kết nối LocalDevVPN rồi thử lại."
            return FormattedFailureInfo(
                domain: Self.customErrorDomain,
                code: 2005,
                failingBundleID: nil,
                failingAppName: nil,
                failureKeyTitle: "Failed to Refresh Apps",
                vietnameseDescription: cleanDesc,
                vietnameseRecovery: nil,
                fullDisplaySummary: cleanDesc
            )
        }

        let nsError = error as NSError
        let domain = nsError.domain.isEmpty ? Self.customErrorDomain : nsError.domain
        let code = (nsError.code == 0) ? 2000 : nsError.code

        let bundleID = nsError.userInfo[InjectBatchProfilesOperation.failingBundleIDErrorKey] as? String
        let appName = nsError.userInfo[InjectBatchProfilesOperation.failingAppNameErrorKey] as? String

        let rawTitle = (nsError.userInfo[NSLocalizedFailureErrorKey] as? String)
            ?? (appName != nil ? "Failed to Refresh \(appName!)" : "Failed to Refresh Apps")

        let techDetails = PipelineExecutor.extractTechnicalDetails(error)
        var rawDesc = techDetails.detailText.trimmingCharacters(in: .whitespacesAndNewlines)
        if rawDesc.isEmpty
        {
            rawDesc = nsError.localizedDescription.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if let reason = nsError.localizedFailureReason?.trimmingCharacters(in: .whitespacesAndNewlines),
           !reason.isEmpty,
           !rawDesc.localizedCaseInsensitiveContains(reason)
        {
            rawDesc = rawDesc.isEmpty ? reason : "\(rawDesc) (\(reason))"
        }
        if PipelineExecutor.isAppleSessionExpiredError(error)
        {
            rawDesc = "Phiên đăng nhập ID Apple đã hết hạn và không thể tự cấp lại ngầm (tài khoản yêu cầu xác thực 2 yếu tố 2FA). Vui lòng mở ứng dụng SideStore đăng nhập lại 1 lần."
        }
        if rawDesc.isEmpty
        {
            rawDesc = "Thao tác gia hạn ứng dụng không thành công (\(domain) \(code))."
        }

        let viDesc = translateToVietnamese(rawDesc)
        let rawRecovery = nsError.localizedRecoverySuggestion?.trimmingCharacters(in: .whitespacesAndNewlines)
        let viRecovery = (rawRecovery?.isEmpty == false) ? translateToVietnamese(rawRecovery!) : nil

        var summary = viDesc
        if let viRecovery, !summary.localizedCaseInsensitiveContains(viRecovery)
        {
            summary += " \(viRecovery)"
        }
        if summary.count > 500
        {
            summary = String(summary.prefix(500)) + "…"
        }

        return FormattedFailureInfo(
            domain: domain,
            code: code,
            failingBundleID: bundleID,
            failingAppName: appName,
            failureKeyTitle: rawTitle,
            vietnameseDescription: viDesc,
            vietnameseRecovery: viRecovery,
            fullDisplaySummary: summary
        )
    }

    /// Xóa bản ghi "✓ Thành công" sớm do Giai đoạn 1 tạo ra khi mới chỉ lưu tạm Profile chứ chưa tiêm thật vào máy
    static func removePrematureStage1SuccessAttempt(since startDate: Date) async
    {
        try? await DatabaseManager.shared.start()
        let bgContext = DatabaseManager.shared.persistentContainer.newBackgroundContext()
        bgContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
        let cutoff = startDate.addingTimeInterval(-1.0)

        await bgContext.perform {
            let fetchRequest = RefreshAttempt.fetchRequest() as NSFetchRequest<RefreshAttempt>
            fetchRequest.predicate = NSPredicate(format: "%K >= %@", #keyPath(RefreshAttempt.date), cutoff as NSDate)

            if let recentAttempts = try? bgContext.fetch(fetchRequest)
            {
                var didDelete = false
                for attempt in recentAttempts where attempt.isSuccess
                {
                    bgContext.delete(attempt)
                    didDelete = true
                }
                if didDelete && bgContext.hasChanges
                {
                    try? bgContext.save()
                }
            }
        }
    }

    /// Ghi nhận 1 bản ghi "✓ Thành công" duy nhất sau khi Giai đoạn 2 tiêm xong (dọn sạch bản ghi sớm còn sót nếu có từ Giai đoạn 1)
    static func recordStage2Success(stage1Timestamp: TimeInterval = 0) async
    {
        try? await DatabaseManager.shared.start()
        let bgContext = DatabaseManager.shared.persistentContainer.newBackgroundContext()
        bgContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
        let now = Date()

        await bgContext.perform {
            if stage1Timestamp > 0
            {
                let cutoff = Date(timeIntervalSince1970: stage1Timestamp - 5.0)
                let fetchRequest = RefreshAttempt.fetchRequest() as NSFetchRequest<RefreshAttempt>
                fetchRequest.predicate = NSPredicate(format: "%K >= %@", #keyPath(RefreshAttempt.date), cutoff as NSDate)
                if let premature = try? bgContext.fetch(fetchRequest)
                {
                    for item in premature where item.isSuccess
                    {
                        bgContext.delete(item)
                    }
                }
            }

            Self.insertRefreshAttempt(
                isSuccess: true,
                errorDescription: nil,
                date: now,
                in: bgContext
            )
            if bgContext.hasChanges
            {
                do {
                    try bgContext.save()
                } catch {
                    debugLog("[ShortcutRefreshAuditRecorder] Failed to save Stage 2 success RefreshAttempt: \(error)")
                }
            }
        }
    }

    /// Ghi đầy đủ lỗi vào cả RefreshAttempt + LoggedError (chống trùng lặp) và bắn Thông báo đẩy ngay cho người dùng
    static func recordFailureAndNotify(error: any Error, since startDate: Date) async
    {
        // Chờ ngắn 150ms để logger.log(...) và BackgroundRefreshAppsOperation kịp lưu xong vào CoreData, tránh sinh 2 bản ghi trùng
        try? await Task.sleep(nanoseconds: 150_000_000)

        let info = Self.extractFailureInfo(from: error)
        let isGenericTimeoutOrCancel = (error is CancellationError)
            || (error as NSError).domain.contains("CancellationError")
            || info.code == 2003
            || info.code == 2005

        do {
            try await DatabaseManager.shared.start()
            let bgContext = DatabaseManager.shared.persistentContainer.newBackgroundContext()
            bgContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
            let cutoff = startDate.addingTimeInterval(-1.5)
            let now = Date()

            let (resolvedNotificationAppName, resolvedSummary): (String?, String) = await bgContext.perform {
                var detectedAppName: String? = info.failingAppName
                var effectiveSummary: String = info.fullDisplaySummary

                // 1. Đọc LoggedError trước để ưu tiên lấy nguyên nhân lỗi gốc thực sự (nếu tác vụ bị hủy sau khi app đã ghi lỗi thật)
                let errorRequest = LoggedError.fetchRequest() as NSFetchRequest<LoggedError>
                errorRequest.predicate = NSPredicate(format: "%K >= %@", #keyPath(LoggedError.date), cutoff as NSDate)
                errorRequest.sortDescriptors = [NSSortDescriptor(keyPath: \LoggedError.date, ascending: false)]

                let existingErrors = (try? bgContext.fetch(errorRequest)) ?? []
                var validExistingError: LoggedError?

                for item in existingErrors
                {
                    let itemDomain = (item.value(forKey: "domain") as? String) ?? ""
                    let itemCode = (item.value(forKey: "code") as? Int) ?? 0
                    let isRawCancellation = itemDomain.contains("CancellationError")
                        || (itemDomain == NSURLErrorDomain && itemCode == NSURLErrorCancelled)
                        || (itemDomain == NSCocoaErrorDomain && itemCode == NSUserCancelledError)

                    if isRawCancellation
                    {
                        bgContext.delete(item)
                    }
                    else if validExistingError == nil
                    {
                        validExistingError = item
                    }
                }

                if let firstExisting = validExistingError
                {
                    if detectedAppName == nil,
                       let linkedApp = firstExisting.installedApp,
                       let linkedName = (linkedApp.value(forKey: "name") as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
                       !linkedName.isEmpty
                    {
                        detectedAppName = linkedName
                    }

                    if isGenericTimeoutOrCancel
                    {
                        var dbDesc = ((firstExisting.userInfo[NSLocalizedDescriptionKey] as? String) ?? "")
                            .trimmingCharacters(in: .whitespacesAndNewlines)
                        if let dbReason = (firstExisting.userInfo[NSLocalizedFailureReasonErrorKey] as? String)?
                            .trimmingCharacters(in: .whitespacesAndNewlines),
                           !dbReason.isEmpty,
                           !dbDesc.localizedCaseInsensitiveContains(dbReason)
                        {
                            dbDesc = dbDesc.isEmpty ? dbReason : "\(dbDesc) (\(dbReason))"
                        }
                        if let dbRecovery = (firstExisting.userInfo[NSLocalizedRecoverySuggestionErrorKey] as? String)?
                            .trimmingCharacters(in: .whitespacesAndNewlines),
                           !dbRecovery.isEmpty,
                           !dbDesc.localizedCaseInsensitiveContains(dbRecovery)
                        {
                            dbDesc = dbDesc.isEmpty ? dbRecovery : "\(dbDesc) — \(dbRecovery)"
                        }
                        if !dbDesc.isEmpty
                        {
                            var translated = Self.translateToVietnamese(dbDesc)
                            if translated.count > 500
                            {
                                translated = String(translated.prefix(500)) + "…"
                            }
                            effectiveSummary = translated
                        }
                    }
                }
                else
                {
                    let matchedApp = Self.insertLoggedError(info: info, date: now, in: bgContext)
                    if detectedAppName == nil,
                       let matchedApp,
                       let matchedName = (matchedApp.value(forKey: "name") as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
                       !matchedName.isEmpty
                    {
                        detectedAppName = matchedName
                    }
                }

                // 2. Đảm bảo RefreshAttempt ghi đúng trạng thái Thất bại với nội dung lỗi thực tế chuẩn xác nhất
                let attemptRequest = RefreshAttempt.fetchRequest() as NSFetchRequest<RefreshAttempt>
                attemptRequest.predicate = NSPredicate(format: "%K >= %@", #keyPath(RefreshAttempt.date), cutoff as NSDate)
                attemptRequest.sortDescriptors = [NSSortDescriptor(keyPath: \RefreshAttempt.date, ascending: false)]

                let existingAttempts = (try? bgContext.fetch(attemptRequest)) ?? []
                var hasFailedAttempt = false

                for attempt in existingAttempts
                {
                    if attempt.isSuccess
                    {
                        bgContext.delete(attempt)
                    }
                    else if !hasFailedAttempt
                    {
                        hasFailedAttempt = true
                        let currentDesc = attempt.errorDescription?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                        if currentDesc.isEmpty || isGenericTimeoutOrCancel
                        {
                            attempt.setValue(effectiveSummary, forKey: "errorDescription")
                        }
                        else
                        {
                            attempt.setValue(Self.translateToVietnamese(currentDesc), forKey: "errorDescription")
                        }
                    }
                }

                if !hasFailedAttempt
                {
                    Self.insertRefreshAttempt(
                        isSuccess: false,
                        errorDescription: effectiveSummary,
                        date: now,
                        in: bgContext
                    )
                }

                if bgContext.hasChanges
                {
                    do {
                        try bgContext.save()
                    } catch {
                        debugLog("[ShortcutRefreshAuditRecorder] Failed to save failure records: \(error)")
                    }
                }

                return (detectedAppName, effectiveSummary)
            }

            await Self.postFailureLocalNotification(
                appName: resolvedNotificationAppName,
                body: resolvedSummary
            )
        } catch {
            debugLog("[ShortcutRefreshAuditRecorder] Database unavailable when recording failure: \(error)")
            await Self.postFailureLocalNotification(
                appName: info.failingAppName,
                body: info.fullDisplaySummary
            )
        }
    }

    private static func insertRefreshAttempt(
        isSuccess: Bool,
        errorDescription: String?,
        date: Date,
        in context: NSManagedObjectContext
    )
    {
        guard let entityName = RefreshAttempt.entity().name,
              let attempt = NSEntityDescription.insertNewObject(forEntityName: entityName, into: context) as? RefreshAttempt
        else {
            return
        }

        let attrs = attempt.entity.attributesByName
        if attrs["identifier"] != nil {
            attempt.setValue(UUID().uuidString, forKey: "identifier")
        }
        if attrs["date"] != nil {
            attempt.setValue(date, forKey: "date")
        }
        if attrs["isSuccess"] != nil {
            attempt.setValue(isSuccess, forKey: "isSuccess")
        }
        if attrs["errorDescription"] != nil {
            attempt.setValue(isSuccess ? nil : errorDescription, forKey: "errorDescription")
        }

        Self.populateMissingRequiredAttributes(on: attempt, fallbackDate: date)
    }

    @discardableResult
    private static func insertLoggedError(
        info: FormattedFailureInfo,
        date: Date,
        in context: NSManagedObjectContext
    ) -> InstalledApp?
    {
        guard let entityName = LoggedError.entity().name,
              let loggedError = NSEntityDescription.insertNewObject(forEntityName: entityName, into: context) as? LoggedError
        else {
            return nil
        }

        var matchedApp: InstalledApp?
        if let bundleID = info.failingBundleID, !bundleID.isEmpty
        {
            let predicate = NSPredicate(
                format: "%K == %@ OR %K == %@",
                #keyPath(InstalledApp.bundleIdentifier), bundleID,
                #keyPath(InstalledApp.resignedBundleIdentifier), bundleID
            )
            matchedApp = InstalledApp.first(satisfying: predicate, in: context)
        }

        // Nếu lỗi xảy ra trước khi vào từng App cụ thể (Mất mạng, LocalDevVPN, Timeout...),
        // gắn hiển thị về SideStore để ErrorLogViewController hiện đúng tên & icon SideStore thay vì chuỗi UUID ngẫu nhiên
        let sideStorePredicate = NSPredicate(
            format: "%K == %@ OR %K == %@",
            #keyPath(InstalledApp.bundleIdentifier), StoreApp.altstoreAppID,
            #keyPath(InstalledApp.resignedBundleIdentifier), StoreApp.altstoreAppID
        )
        let displayApp = matchedApp ?? InstalledApp.first(satisfying: sideStorePredicate, in: context)

        let specificAppName = info.failingAppName
            ?? (matchedApp?.value(forKey: "name") as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)

        let displayAppName: String = {
            if let specificAppName, !specificAppName.isEmpty {
                return specificAppName
            }
            if let fallbackName = (displayApp?.value(forKey: "name") as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
               !fallbackName.isEmpty
            {
                return fallbackName
            }
            return "SideStore"
        }()

        let displayBundleID: String = {
            if let bundleID = info.failingBundleID, !bundleID.isEmpty {
                return bundleID
            }
            if let fallbackBundleID = (displayApp?.value(forKey: "bundleIdentifier") as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
               !fallbackBundleID.isEmpty
            {
                return fallbackBundleID
            }
            return StoreApp.altstoreAppID
        }()

        let effectiveFailureTitle: String
        if let specificAppName, !specificAppName.isEmpty {
            effectiveFailureTitle = "Không thể làm mới \(specificAppName)"
        } else {
            effectiveFailureTitle = "Không thể làm mới ứng dụng"
        }

        var cleanUserInfo: [String: String] = [
            NSLocalizedFailureErrorKey: effectiveFailureTitle,
            NSLocalizedDescriptionKey: info.vietnameseDescription
        ]
        if let recovery = info.vietnameseRecovery, !recovery.isEmpty
        {
            cleanUserInfo[NSLocalizedRecoverySuggestionErrorKey] = recovery
        }

        let attrs = loggedError.entity.attributesByName
        if attrs["identifier"] != nil {
            loggedError.setValue(UUID().uuidString, forKey: "identifier")
        }
        if attrs["appName"] != nil {
            loggedError.setValue(displayAppName, forKey: "appName")
        }
        if attrs["appBundleID"] != nil {
            loggedError.setValue(displayBundleID, forKey: "appBundleID")
        }
        if attrs["bundleIdentifier"] != nil {
            loggedError.setValue(displayBundleID, forKey: "bundleIdentifier")
        }
        if attrs["domain"] != nil {
            loggedError.setValue(info.domain, forKey: "domain")
        }
        if let codeAttr = attrs["code"] {
            if codeAttr.attributeType == .integer32AttributeType {
                loggedError.setValue(Int32(clamping: info.code), forKey: "code")
            } else {
                loggedError.setValue(info.code, forKey: "code")
            }
        }
        if attrs["date"] != nil {
            loggedError.setValue(date, forKey: "date")
        }

        let skipKeys: Set<String> = ["identifier", "appName", "appBundleID", "bundleIdentifier", "domain", "code", "date"]

        // Tự động tương thích với cả Transformable NSDictionary lẫn Binary Data (NSKeyedArchiver / PropertyList)
        for (attrName, attrDesc) in attrs
        {
            if skipKeys.contains(attrName) {
                continue
            }

            if attrDesc.attributeType == .transformableAttributeType
            {
                loggedError.setValue(cleanUserInfo as NSDictionary, forKey: attrName)
                if loggedError.userInfo[NSLocalizedDescriptionKey] != nil {
                    break
                }
            }
            else if attrDesc.attributeType == .binaryDataAttributeType
            {
                if let archived = try? NSKeyedArchiver.archivedData(
                    withRootObject: cleanUserInfo as NSDictionary,
                    requiringSecureCoding: true
                ) {
                    loggedError.setValue(archived, forKey: attrName)
                    if loggedError.userInfo[NSLocalizedDescriptionKey] != nil {
                        break
                    }
                }

                if let plistData = try? PropertyListSerialization.data(
                    fromPropertyList: cleanUserInfo,
                    format: .binary,
                    options: 0
                ) {
                    loggedError.setValue(plistData, forKey: attrName)
                    if loggedError.userInfo[NSLocalizedDescriptionKey] != nil {
                        break
                    }
                }
            }
        }

        let relationships = loggedError.entity.relationshipsByName
        if let displayApp, relationships["installedApp"] != nil
        {
            loggedError.setValue(displayApp, forKey: "installedApp")
        }

        Self.populateMissingRequiredAttributes(on: loggedError, fallbackDate: date)
        return matchedApp
    }

    private static func populateMissingRequiredAttributes(on object: NSManagedObject, fallbackDate: Date)
    {
        for (key, attr) in object.entity.attributesByName where !attr.isOptional
        {
            guard object.value(forKey: key) == nil else { continue }
            if let defaultValue = attr.defaultValue
            {
                object.setValue(defaultValue, forKey: key)
                continue
            }
            switch attr.attributeType
            {
            case .stringAttributeType:
                object.setValue(key == "identifier" ? UUID().uuidString : "SideStore", forKey: key)
            case .integer16AttributeType, .integer32AttributeType, .integer64AttributeType:
                object.setValue(0, forKey: key)
            case .booleanAttributeType:
                object.setValue(false, forKey: key)
            case .dateAttributeType:
                object.setValue(fallbackDate, forKey: key)
            case .binaryDataAttributeType:
                object.setValue(Data(), forKey: key)
            case .UUIDAttributeType:
                object.setValue(UUID(), forKey: key)
            default:
                break
            }
        }
    }

    private static func postFailureLocalNotification(appName: String?, body: String) async
    {
        #if !os(tvOS)
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        let isForegroundActive = await MainActor.run { UIApplication.shared.applicationState == .active }
        if settings.authorizationStatus == .notDetermined && isForegroundActive
        {
            _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
        }

        let content = UNMutableNotificationContent()
        if let appName, !appName.isEmpty {
            content.title = "⚠️ Lỗi làm mới \(appName)"
        } else {
            content.title = "⚠️ Làm mới ứng dụng thất bại"
        }
        content.body = body
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: "com.sidestore.shortcut.refresh-error.\(UUID().uuidString)",
            content: content,
            trigger: nil
        )

        do {
            try await center.add(request)
        } catch {
            debugLog("[ShortcutRefreshAuditRecorder] Failed to schedule local error notification: \(error)")
        }
        #endif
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
        let executionGuard = IntentBackgroundExecutionGuard(name: "com.sidestore.shortcut.install-ipa")
        await executionGuard.acquireBackgroundAssertion(name: "com.sidestore.shortcut.install-ipa.bg")

        do
        {
            try await AutomatedExecutionScope.$isUnattendedShortcutTask.withValue(true) {
                try await DatabaseManager.shared.start()
                await AppBootManager.shared.performBootSequence()
                AuthManager.shared.warmUpCredentialsCache()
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
            }

            await executionGuard.endAll()
            return .result()
        }
        catch
        {
            await executionGuard.endAll()
            throw IntentError(error)
        }
    }

Mục 4: Tự động chuyển mượt sang chế độ Giai đoạn 1 (tải & lưu tạm Profile trước, chờ Giai đoạn 2 bật LocalDevVPN tiêm sau) ngay cả khi chạy Phím tắt 2 giai đoạn lúc 6h sáng trên mạng Wi-Fi mà LocalDevVPN chưa bật ở Bước 1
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
    private static let stage1FailTimestampKey = "SideStore.ShortcutStage1LastFailTimestamp"
    private static let stage1StagedTimestampKey = "SideStore.ShortcutStage1LastStagedTimestamp"
    private static let stage1NoStageCompleteTimestampKey = "SideStore.ShortcutStage1NoStageCompleteTimestamp"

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

    // KHÔNG throw lỗi ra ngoài để Phím tắt luôn chạy trọn vẹn tới bước cuối (Bật lại 4G, Bật lại Wi-Fi & Ngắt LocalDevVPN),
    // nhưng nếu có lỗi sẽ tự bắn Thông báo đẩy và ghi đầy đủ vào Lịch Sử Làm Mới + Nhật Ký Lỗi Hệ Thống.
    func perform() async throws -> some IntentResult
    {
        let executionGuard = IntentBackgroundExecutionGuard(name: "com.sidestore.shortcut.refresh-intent")
        await executionGuard.acquireBackgroundAssertion(name: "com.sidestore.shortcut.refresh-intent.bg")

        let runStartDate = Date()
        let nowTimestamp = runStartDate.timeIntervalSince1970
        let defaults = UserDefaults.standard

        let stagedTimestamp = defaults.double(forKey: Self.stage1StagedTimestampKey)
        let hasFreshStage1Token = stagedTimestamp > 0 && (nowTimestamp - stagedTimestamp) < 180.0
        let hasMemoryStagedBatches = CellularRefreshManager.shared.hasRecentStagedBatches
            && !CellularRefreshManager.shared.stagedBatches.isEmpty
        let persistedDiskItems = hasFreshStage1Token
            ? Stage1DiskPersistence.loadValidItems(maxAgeSeconds: 180.0, now: nowTimestamp)
            : nil

        let isStage2Injection = hasFreshStage1Token && (hasMemoryStagedBatches || persistedDiskItems != nil)

        if !isStage2Injection
        {
            // Trường hợp 1: Giai đoạn 1 vừa thất bại (đã báo thông báo + ghi lỗi rồi),
            // Phím tắt vẫn đi qua bước Tắt 4G -> gọi lượt 2: Thoát ngay trong 0.01s để Phím tắt bật lại 4G/Wi-Fi & tắt VPN.
            let lastFail = defaults.double(forKey: Self.stage1FailTimestampKey)
            if lastFail > 0 && (nowTimestamp - lastFail) < 180.0
            {
                await StageTransitionKeepAlive.shared.end()
                defaults.removeObject(forKey: Self.stage1FailTimestampKey)
                defaults.removeObject(forKey: Self.stage1StagedTimestampKey)
                Stage1DiskPersistence.clear()
                CellularRefreshManager.shared.stagedBatches = []
                CellularRefreshManager.shared.isShortcutTwoStageMode = false
                debugLog("[RefreshAllAppsIntent] Giai đoạn 1 vừa báo lỗi trước đó, bỏ qua lượt gọi 2 để Phím tắt bật lại 4G/Wi-Fi và tắt VPN ngay.")
                self.markProgressCompleted()
                await executionGuard.endAll()
                return .result()
            }

            // Trường hợp 2: Lượt 1 vừa hoàn tất 100% mà không cần lưu tạm (ví dụ không có app nào hoặc đã tiêm xong trực tiếp qua Wi-Fi),
            // sang Lượt 2: Thoát êm ngay lập tức để tránh chạy lặp lần 2 hoặc sinh lỗi Offline giả.
            let lastNoStageDone = defaults.double(forKey: Self.stage1NoStageCompleteTimestampKey)
            if lastNoStageDone > 0 && (nowTimestamp - lastNoStageDone) < 90.0
            {
                defaults.removeObject(forKey: Self.stage1NoStageCompleteTimestampKey)
                Stage1DiskPersistence.clear()
                debugLog("[RefreshAllAppsIntent] Lượt 1 đã hoàn tất không có gói chờ tiêm, bỏ qua lượt gọi thứ 2.")
                self.markProgressCompleted()
                await executionGuard.endAll()
                return .result()
            }
        }

        await AutomatedExecutionScope.$isUnattendedShortcutTask.withValue(true) {
            do
            {
                if isStage2Injection
                {
                    // Giữ tiếp UIBackgroundTask xuyên suốt Giai đoạn 2 để chống bị iOS suspend socket khi chuyển mạng sang LocalDevVPN
                    await StageTransitionKeepAlive.shared.holdForStage2Transition(maxSeconds: 27.5)

                    // Tiêu thụ khóa Giai đoạn 1 ngay lập tức để không bao giờ bị lặp lại ở các lần chạy sau
                    defaults.removeObject(forKey: Self.stage1StagedTimestampKey)
                    defaults.removeObject(forKey: Self.stage1FailTimestampKey)
                    defaults.removeObject(forKey: Self.stage1NoStageCompleteTimestampKey)
                    Stage1DiskPersistence.clear()

                    // GIAI ĐOẠN 2: Chạy ngầm hoàn toàn với chốt chặn an toàn cứng ở 25.5s (trước ngưỡng 30s SIGKILL của iOS)
                    try await self.runStage2WithHardSafetyTimeout(
                        seconds: 25.5,
                        stage1Timestamp: stagedTimestamp,
                        persistedFallbackItems: persistedDiskItems
                    )
                    await StageTransitionKeepAlive.shared.end()
                }
                else
                {
                    await StageTransitionKeepAlive.shared.end()

                    // Dọn sạch mọi dữ liệu tạm cũ nếu còn sót từ phiên trước để chạy Lượt 1 mới hoàn toàn sạch sẽ
                    defaults.removeObject(forKey: Self.stage1StagedTimestampKey)
                    defaults.removeObject(forKey: Self.stage1FailTimestampKey)
                    defaults.removeObject(forKey: Self.stage1NoStageCompleteTimestampKey)
                    Stage1DiskPersistence.clear()
                    CellularRefreshManager.shared.stagedBatches = []

                    // GIAI ĐOẠN 1 / WI-FI: Giữ ngân sách chạy ngầm 25.5s (cùng 1.6s ghi lỗi = 27.1s < 30.0s XPC trần)
                    // và không bao giờ bung UI giữa chừng để Phím tắt 2 giai đoạn luôn chạy liền mạch tới bước cuối.
                    try await self.runStage1OrWifiWithWatchdog(backgroundSeconds: 25.5, runStartDate: runStartDate)
                }
            }
            catch
            {
                await StageTransitionKeepAlive.shared.end()

                // Dọn sạch trạng thái tạm để không gây lệch pha cho lần chạy sau
                defaults.removeObject(forKey: Self.stage1StagedTimestampKey)
                defaults.removeObject(forKey: Self.stage1NoStageCompleteTimestampKey)
                Stage1DiskPersistence.clear()
                CellularRefreshManager.shared.stagedBatches = []
                CellularRefreshManager.shared.isShortcutTwoStageMode = false
                CellularRefreshManager.shared.isActivelyInjectingInBackground = false

                if !isStage2Injection
                {
                    defaults.set(Date().timeIntervalSince1970, forKey: Self.stage1FailTimestampKey)
                }

                // Ghi lỗi vào cả RefreshAttempt + LoggedError VÀ bắn thông báo đẩy với trần 1.6s để tuyệt đối không chạm mốc 30s XPC kill
                let auditGate = OneShotContinuationGate<Void>()
                let auditWorker = Task {
                    await ShortcutRefreshAuditRecorder.recordFailureAndNotify(error: error, since: runStartDate)
                    auditGate.resumeOnce(returning: ())
                }
                let auditTimeout = Task {
                    try? await Task.sleep(nanoseconds: 1_600_000_000)
                    auditGate.resumeOnce(returning: ())
                }
                try? await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
                    auditGate.install(cont)
                }
                auditTimeout.cancel()
                _ = auditWorker

                let cleanError = IntentError(error)
                debugLog("[RefreshAllAppsIntent] Đã ghi lỗi & bắn thông báo an toàn để Phím tắt chạy tiếp tới cuối (Bật 4G/Wi-Fi & Tắt VPN): \(cleanError.message)")
            }
        }

        self.markProgressCompleted()
        await executionGuard.endAll()
        return .result()
    }

    private func markProgressCompleted()
    {
        if self.progress.completedUnitCount < self.progress.totalUnitCount
        {
            self.progress.completedUnitCount = self.progress.totalUnitCount
        }
    }
}

@available(iOS 17.0, tvOS 17.0, *)
private extension RefreshAllAppsIntent
{
    /// Bảo vệ Giai đoạn 2 khỏi bị iOS SIGKILL ở giây 30 ngay cả khi hàm FFI của Minimuxer bị treo cứng
    func runStage2WithHardSafetyTimeout(
        seconds: TimeInterval,
        stage1Timestamp: TimeInterval,
        persistedFallbackItems: [Stage1DiskPersistence.PersistedBatchItem]?
    ) async throws
    {
        let gate = OneShotContinuationGate<Void>()
        let lease = ExecutionLease()

        let workerTask = Task {
            do
            {
                try await self.performStage2BatchInjection(
                    lease: lease,
                    stage1Timestamp: stage1Timestamp,
                    persistedFallbackItems: persistedFallbackItems
                )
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
                lease.invalidate()
                gate.resumeOnce(
                    throwing: IntentError(
                        message: "Quá thời gian tiêm chứng chỉ ở Giai đoạn 2. Hãy kiểm tra LocalDevVPN đã được kết nối ổn định và tệp ghép đôi (Pairing file) còn hiệu lực.",
                        code: 2002
                    )
                )
                workerTask.cancel()
            }
            catch
            {
                // Timeout task bị hủy bình thường khi workerTask hoàn thành sớm
            }
        }

        defer
        {
            lease.invalidate()
            workerTask.cancel()
            timeoutTask.cancel()
        }

        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                gate.install(continuation)
            }
        } onCancel: {
            lease.invalidate()
            gate.resumeOnce(throwing: IntentError(message: "Tác vụ tiêm chứng chỉ ở Giai đoạn 2 đã bị hủy giữa chừng.", code: 2005))
            workerTask.cancel()
            timeoutTask.cancel()
        }
    }

    /// Bảo vệ Giai đoạn 1 / Wi-Fi: Chuyển lên Foreground ở 24.0s nếu cần, hoặc dừng an toàn và báo lỗi nếu màn hình đang khóa
    func runStage1OrWifiWithWatchdog(backgroundSeconds: TimeInterval, runStartDate: Date) async throws
    {
        let gate = OneShotContinuationGate<Void>()

        let workerTask = Task {
            do
            {
                try await self.performStage1OrWifiRefresh(runStartDate: runStartDate)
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

                // Khi chạy qua Phím tắt tự động hoặc khi màn hình đang khóa: TUYỆT ĐỐI KHÔNG gọi requestToContinueInForeground()
                // vì mở tung giao diện SideStore giữa chừng sẽ làm đứt chuỗi Phím tắt (không chạy tiếp sang Giai đoạn 2 / không bật lại Wi-Fi).
                let isDeviceLocked = await MainActor.run { !UIApplication.shared.isProtectedDataAvailable }
                if isDeviceLocked || AutomatedExecutionScope.hasActiveAutomatedSession
                {
                    gate.resumeOnce(
                        throwing: IntentError(
                            message: "Quá thời gian tải chứng chỉ dưới nền do mạng phản hồi chậm. Phím tắt vẫn tự động khôi phục lại mạng an toàn.",
                            code: 2003
                        )
                    )
                    await self.operationActor.operation?.cancel()
                    workerTask.cancel()
                    return
                }

                let lockScreenFallbackTask = Task {
                    try? await Task.sleep(nanoseconds: 1_500_000_000)
                    guard !Task.isCancelled, !gate.isResolved else { return }
                    gate.resumeOnce(
                        throwing: IntentError(
                            message: "Quá thời gian tải chứng chỉ dưới nền do mạng di động phản hồi chậm. Vui lòng thử lại khi sóng 4G/Wi-Fi ổn định hơn.",
                            code: 2003
                        )
                    )
                    await self.operationActor.operation?.cancel()
                    workerTask.cancel()
                }
                defer { lockScreenFallbackTask.cancel() }

                do
                {
                    try await self.requestToContinueInForeground()
                    lockScreenFallbackTask.cancel()
                    // Đã lên Foreground thành công khi máy đang mở -> gỡ giới hạn 30s chạy ngầm.
                }
                catch
                {
                    lockScreenFallbackTask.cancel()
                    gate.resumeOnce(
                        throwing: IntentError(
                            message: "Quá thời gian tải chứng chỉ dưới nền do mạng di động phản hồi chậm. Vui lòng thử lại khi sóng 4G/Wi-Fi ổn định hơn.",
                            code: 2003
                        )
                    )
                    await self.operationActor.operation?.cancel()
                    workerTask.cancel()
                }
            }
            catch
            {
                // Watchdog bị hủy bình thường khi workerTask hoàn tất trước 24.5s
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
            gate.resumeOnce(throwing: IntentError(message: "Tác vụ làm mới ứng dụng đã bị hủy giữa chừng.", code: 2005))
            Task {
                await self.operationActor.operation?.cancel()
            }
            workerTask.cancel()
            watchdogTask.cancel()
        }
    }

    /// Luồng thực thi chuyên biệt cho Giai đoạn 2 (Tiêm Profile đã lưu tạm sau khi tắt 4G)
    func performStage2BatchInjection(
        lease: ExecutionLease,
        stage1Timestamp: TimeInterval,
        persistedFallbackItems: [Stage1DiskPersistence.PersistedBatchItem]?
    ) async throws
    {
        CellularRefreshManager.shared.isShortcutTwoStageMode = false
        CellularRefreshManager.shared.isActivelyInjectingInBackground = true
        resetRemotePairingPortResolveThrottle()

        defer {
            lease.performIfActive {
                CellularRefreshManager.shared.isActivelyInjectingInBackground = false
                CellularRefreshManager.shared.isShortcutTwoStageMode = false
                CellularRefreshManager.shared.stagedBatches = []
            }
        }

        let rawBatches = CellularRefreshManager.shared.stagedBatches
        let fallbackItems = persistedFallbackItems ?? []
        guard !rawBatches.isEmpty || !fallbackItems.isEmpty else {
            return
        }

        let stage2StartTime = CFAbsoluteTimeGetCurrent()

        // BƯỚC 1: Đợi iOS hạ hẳn giao diện mạng 4G vừa tắt và đợi LocalDevVPN khởi động xong (tối đa 7.0s khi cold-boot qua đêm)
        let settleSnapshot = await NetworkRouteStabilizer.waitForPostCellularVPNSettle(maxWaitSeconds: 7.0)
        try Task.checkCancellation()
        guard lease.isActive else { throw CancellationError() }

        if !settleSnapshot.usesWifi && !settleSnapshot.tunnels.hasAnyActiveTunnel
        {
            throw IntentError(
                message: "Chưa phát hiện kết nối LocalDevVPN (StosVPN) ở Giai đoạn 2. Hãy đảm bảo bước \"Kết nối vào LocalDevVPN\" trong Phím tắt hoạt động bình thường.",
                code: 2001
            )
        }

        // BƯỚC 2: Khởi động DB, nạp Pairing File & cập nhật ngay định tuyến LocalDevVPN mới cho Minimuxer
        try await DatabaseManager.shared.start()
        await AppBootManager.shared.performBootSequence()
        await minimuxer.network.refreshEndpoint()
        try Task.checkCancellation()
        guard lease.isActive else { throw CancellationError() }

        let completedTracker = LockedStringSet()

        let dbContext = DatabaseManager.shared.persistentContainer.newBackgroundContext()
        dbContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy

        // Nạp lại InstalledApp trực tiếp trên dbContext của Giai đoạn 2 (hỗ trợ cả từ RAM lẫn khôi phục từ ổ cứng sau Jetsam)
        let batches: [PendingProfileBatch] = await dbContext.perform {
            if !rawBatches.isEmpty
            {
                return rawBatches.map { batch in
                    let predicate = NSPredicate(
                        format: "%K == %@ OR %K == %@",
                        #keyPath(InstalledApp.bundleIdentifier), batch.bundleID,
                        #keyPath(InstalledApp.resignedBundleIdentifier), batch.bundleID
                    )
                    let resolvedApp = InstalledApp.first(satisfying: predicate, in: dbContext) ?? batch.app
                    return PendingProfileBatch(
                        bundleID: batch.bundleID,
                        profiles: batch.profiles,
                        app: resolvedApp,
                        certStatus: batch.certStatus
                    )
                }
            }
            else
            {
                return fallbackItems.map { item in
                    let predicate = NSPredicate(
                        format: "%K == %@ OR %K == %@",
                        #keyPath(InstalledApp.bundleIdentifier), item.bundleID,
                        #keyPath(InstalledApp.resignedBundleIdentifier), item.bundleID
                    )
                    let resolvedApp = InstalledApp.first(satisfying: predicate, in: dbContext)
                    return PendingProfileBatch(
                        bundleID: item.bundleID,
                        profiles: item.profiles,
                        app: resolvedApp,
                        certStatus: nil
                    )
                }
            }
        }

        let injectContext = StandaloneOperationContext(steps: .injectBatchProfiles, dbBackgroundContext: dbContext)
        let injectOp = try InjectBatchProfilesOperation(
            batches: batches,
            context: injectContext,
            skipCellularToggle: true,
            onAppCompleted: { bundleID in
                completedTracker.insert(bundleID)
            }
        )

        do
        {
            try await injectOp.execute()

            let didCommitCleanly = lease.performIfActive {
                CellularRefreshManager.shared.stagedBatches = []
            }

            if didCommitCleanly
            {
                // Ghi nhận 1 bản ghi "✓ Thành công" duy nhất vào Lịch Sử Làm Mới sau khi đã tiêm xong 100%
                await ShortcutRefreshAuditRecorder.recordStage2Success(stage1Timestamp: stage1Timestamp)

                // Đặt lại lịch thông báo nhắc hết hạn cho SideStore thêm 7 ngày mới
                if let sideStoreApp = batches.first(where: { $0.bundleID == StoreApp.altstoreAppID || $0.bundleID.isAltStoreAppID })?.app
                {
                    do {
                        let notifContext = StandaloneOperationContext(steps: .scheduleExpirationWarningNotification, dbBackgroundContext: dbContext)
                        let scheduleNotifOp = try ScheduleExpirationWarningNotificationOperation(
                            installedApp: sideStoreApp,
                            context: notifContext
                        )
                        try await scheduleNotifOp.execute()
                    } catch {
                        debugLog("[RefreshAllAppsIntent] Non-fatal expiration warning reschedule skipped: \(error)")
                    }
                }

                // Cập nhật dữ liệu Widget
                if (CFAbsoluteTimeGetCurrent() - stage2StartTime) < 18.5
                {
                    await WidgetDataManager.publishCurrentInstalledApps(in: dbContext)
                }
                else
                {
                    Task.detached {
                        let widgetContext = DatabaseManager.shared.persistentContainer.newBackgroundContext()
                        await WidgetDataManager.publishCurrentInstalledApps(in: widgetContext)
                    }
                }
            }
        }
        catch
        {
            // Nếu có một vài app đã tiêm thành công trước khi gặp lỗi ở app tiếp theo, vẫn cập nhật lại Widget cho các app đã xong
            if !completedTracker.snapshot().isEmpty
            {
                Task.detached {
                    let widgetContext = DatabaseManager.shared.persistentContainer.newBackgroundContext()
                    await WidgetDataManager.publishCurrentInstalledApps(in: widgetContext)
                }
            }
            throw error
        }
    }

    /// Luồng thực thi Giai đoạn 1 (Tải Profile qua 4G) hoặc Làm mới trực tiếp qua Wi-Fi
    func performStage1OrWifiRefresh(runStartDate: Date) async throws
    {
        // Đợi tuyến Internet (4G + VPN máy chủ vừa đánh thức sau đêm ngủ sâu hoặc Wi-Fi) thực sự sẵn sàng (tối đa 6.5s để dành trọn >= 19s cho Anisette & Apple)
        let routeSnapshot = await NetworkRouteStabilizer.waitForStage1InternetReady(maxWaitSeconds: 6.5)
        if !routeSnapshot.isSatisfied
        {
            throw IntentError(
                message: "Không có kết nối Internet (Dữ liệu di động 4G hoặc Wi-Fi chưa sẵn sàng) để tải chứng chỉ gia hạn.",
                code: 2006
            )
        }

        // Xả sạch mọi socket TCP cũ còn kẹt từ phiên Wi-Fi trước hoặc đêm qua trước khi mở kết nối tới Anisette & Apple
        await URLSession.shared.reset()

        if !routeSnapshot.usesWifi {
            CellularRefreshManager.shared.isShortcutTwoStageMode = true
        }

        // Khởi chạy song song Sticky Champion Anisette ngay giây 0.00 có mạng (hợp nhất chung khóa TaskChainCoalescer với fetch(), 0ms trễ chờ, 0 kết nối trùng)
        let anisettePrewarmTask = Task(priority: .userInitiated) {
            await AutomatedExecutionScope.$isUnattendedShortcutTask.withValue(true) {
                await AnisetteProvider.prewarmForAutomatedRefreshIfNeeded()
            }
        }
        defer { anisettePrewarmTask.cancel() }

        try await DatabaseManager.shared.start()

        // Đảm bảo Minimuxer đã được nạp Pairing File, nạp sẵn bộ đệm Keychain & cập nhật trạng thái mạng khi gọi ngầm từ Phím tắt
        await AppBootManager.shared.performBootSequence()
        AuthManager.shared.warmUpCredentialsCache()
        await minimuxer.network.refreshEndpoint()

        // Nếu hệ điều hành xác nhận đang dùng Wi-Fi khi vừa cold-boot, chờ tối đa 0.5s để Minimuxer kịp đồng bộ trạng thái Wi-Fi
        if routeSnapshot.usesWifi && !routeSnapshot.usesCellular && !minimuxer.network.isWifiSatisfied {
            for _ in 0..<5 {
                try? await Task.sleep(nanoseconds: 100_000_000)
                await minimuxer.network.refreshEndpoint()
                if minimuxer.network.isWifiSatisfied { break }
            }
        }

        // Đang dùng Wi-Fi 1 giai đoạn thực sự khi tuyến mặc định đi qua Wi-Fi và Minimuxer xác nhận Wi-Fi sẵn sàng
        let isWifiTrulyActive = routeSnapshot.usesWifi
            && !routeSnapshot.usesCellular
            && minimuxer.network.isWifiSatisfied
        var isFourGMode = !isWifiTrulyActive

        if isFourGMode {
            CellularRefreshManager.shared.isShortcutTwoStageMode = true
            CellularRefreshManager.shared.isActivelyInjectingInBackground = false
            CellularRefreshManager.shared.stagedBatches = []
        } else {
            CellularRefreshManager.shared.isShortcutTwoStageMode = false
            CellularRefreshManager.shared.isActivelyInjectingInBackground = true
            resetRemotePairingPortResolveThrottle()
            let muxerReady = await CellularRefreshManager.shared.waitForMinimuxerReady(timeout: 2.2)
            if !muxerReady {
                // Nếu Wi-Fi vừa chuyển sang 4G HOẶC đang chạy Phím tắt 2 giai đoạn trên Wi-Fi mà Bước 1 chưa bật LocalDevVPN -> chuyển sang Giai đoạn 1 lưu tạm để Bước 2 bật LocalDevVPN tiêm!
                let latestRoute = await NetworkRouteStabilizer.currentSnapshot()
                if !latestRoute.usesWifi || latestRoute.usesCellular || !latestRoute.tunnels.hasLocalDevVPN {
                    debugLog("[RefreshAllAppsIntent] Minimuxer not reachable yet (LocalDevVPN=\(latestRoute.tunnels.hasLocalDevVPN), WiFi=\(latestRoute.usesWifi)); switching dynamically to Shortcut Stage 1 staging mode.")
                    isFourGMode = true
                    CellularRefreshManager.shared.isActivelyInjectingInBackground = false
                    CellularRefreshManager.shared.isShortcutTwoStageMode = true
                    CellularRefreshManager.shared.stagedBatches = []
                }
            }

Mục 5: Đồng bộ cùng logic kiểm tra LocalDevVPN / Minimuxer khi Giai đoạn 1 retry sau nhịp rớt mạng đầu tiên
        }
        defer {
            CellularRefreshManager.shared.isActivelyInjectingInBackground = false
        }

        do {
            do {
                let didHaveApps = try await self.executeSingleBackgroundRefreshAttempt(isFourGMode: isFourGMode)
                if !didHaveApps {
                    anisettePrewarmTask.cancel()
                    CellularRefreshManager.shared.isShortcutTwoStageMode = false
                    UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: Self.stage1NoStageCompleteTimestampKey)
                    return
                }
            } catch {
                let elapsedSoFar = Date().timeIntervalSince(runStartDate)
                let canRetryHandoff = !Task.isCancelled
                    && elapsedSoFar < 13.5
                    && Self.shouldRetryStage1AfterEarlyFailure(error)

                guard canRetryHandoff else {
                    throw error
                }

                debugLog("[RefreshAllAppsIntent] Stage 1 hit network hiccup at \(String(format: "%.2fs", elapsedSoFar)) (\(error.localizedDescription)); resetting URLSession & retrying cleanly...")
                await ShortcutRefreshAuditRecorder.removePrematureStage1SuccessAttempt(since: runStartDate)
                await URLSession.shared.reset()
                let errLower = "\(error.localizedDescription) \(String(describing: error))".lowercased()
                if errLower.contains("anisette") {
                    AuthManager.shared.invalidateCachedSession()
                    await AnisetteProvider.invalidateHotCache()
                }
                try? await Task.sleep(nanoseconds: 450_000_000)

                let retryRoute = await NetworkRouteStabilizer.waitForStage1InternetReady(maxWaitSeconds: 2.5)
                await minimuxer.network.refreshEndpoint()
                var retryWifiActive = retryRoute.usesWifi && !retryRoute.usesCellular && minimuxer.network.isWifiSatisfied
                if retryWifiActive && !retryRoute.tunnels.hasLocalDevVPN {
                    let retryMuxerReady = await CellularRefreshManager.shared.waitForMinimuxerReady(timeout: 1.2)
                    if !retryMuxerReady {
                        retryWifiActive = false
                    }
                }
                isFourGMode = !retryWifiActive
                CellularRefreshManager.shared.isShortcutTwoStageMode = isFourGMode
                CellularRefreshManager.shared.isActivelyInjectingInBackground = !isFourGMode
                CellularRefreshManager.shared.stagedBatches = []

                _ = try await self.executeSingleBackgroundRefreshAttempt(isFourGMode: isFourGMode)
            }

            CellularRefreshManager.shared.isShortcutTwoStageMode = false

            if isFourGMode && !CellularRefreshManager.shared.stagedBatches.isEmpty
            {
                // Xóa bản ghi "✓ Thành công" sớm của Giai đoạn 1, lưu gói Profile xuống đĩa phòng Jetsam và giữ sống tiến trình chờ sang Giai đoạn 2
                await ShortcutRefreshAuditRecorder.removePrematureStage1SuccessAttempt(since: runStartDate)
                let stagedNow = Date().timeIntervalSince1970
                Stage1DiskPersistence.save(batches: CellularRefreshManager.shared.stagedBatches, timestamp: stagedNow)
                UserDefaults.standard.set(stagedNow, forKey: Self.stage1StagedTimestampKey)
                await StageTransitionKeepAlive.shared.holdForStage2Transition(maxSeconds: 25.0)
            }
            else
            {
                UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: Self.stage1NoStageCompleteTimestampKey)
            }
        } catch {
            CellularRefreshManager.shared.isShortcutTwoStageMode = false
            CellularRefreshManager.shared.stagedBatches = []
            throw error
        }
    }

    /// Thực thi 1 lượt `AppManager.shared.backgroundRefresh` với danh sách ứng dụng lấy mới từ CoreData. Trả về `false` nếu không có ứng dụng nào cần gia hạn.
    func executeSingleBackgroundRefreshAttempt(isFourGMode: Bool) async throws -> Bool
    {
        let context = DatabaseManager.shared.persistentContainer.newBackgroundContext()
        context.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
        let installedApps = await context.perform { InstalledApp.fetchAppsForRefreshingAll(in: context) }

        guard !installedApps.isEmpty else {
            return false
        }

        let refreshGate = OneShotContinuationGate<Void>()

        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                refreshGate.install(continuation)

                do {
                    let operation = try AppManager.shared.backgroundRefresh(installedApps, presentsNotifications: false) { result in
                        do
                        {
                            let results = try result.get()

                            var firstNonCancelError: (any Error)?
                            var fallbackFailureError: (any Error)?

                            for (_, appResult) in results
                            {
                                guard case let .failure(error) = appResult else { continue }
                                if fallbackFailureError == nil
                                {
                                    fallbackFailureError = error
                                }
                                if !PipelineExecutor.isCancellationError(error) && firstNonCancelError == nil
                                {
                                    firstNonCancelError = error
                                }
                            }

                            if let realError = firstNonCancelError ?? fallbackFailureError
                            {
                                throw realError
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

                    operation.ignoresServerNotFoundError = isFourGMode

                    if self.progress.completedUnitCount == 0 {
                        self.progress.addChild(operation.progress, withPendingUnitCount: 1)
                    }

                    Task {
                        await self.operationActor.set(operation)
                    }
                } catch OperationError.noInstalledApps {
                    refreshGate.resumeOnce(returning: ())
                } catch {
                    refreshGate.resumeOnce(throwing: error)
                }
            }
        } onCancel: {
            Task {
                await self.operationActor.operation?.cancel()
            }
            refreshGate.resumeOnce(throwing: CancellationError())
        }

        return true
    }

    /// Chỉ cho phép thử lại tự động ở Giai đoạn 1 khi lỗi thuộc nhóm chuyển mạng Wi-Fi -> 4G / rớt socket / Minimuxer,
    /// tuyệt đối không thử lại nếu lỗi do sai mật khẩu / hết hạn 2FA / thu hồi chứng chỉ / chạm trần 10 App ID.
    static func shouldRetryStage1AfterEarlyFailure(_ error: any Error) -> Bool
    {
        if PipelineExecutor.isAppleSessionExpiredError(error) || AnisetteProvider.isAppleAnisetteRejectionError(error) {
            return false
        }
        let lower = "\(error.localizedDescription) \(String(describing: error))".lowercased()
        if lower.contains("maximum number of app ids")
            || lower.contains("more than 3 apps")
            || lower.contains("revoked")
            || lower.contains("not signed in")
            || lower.contains("no active account")
            || lower.contains("invalid credentials")
            || lower.contains("incorrect")
        {
            return false
        }
        return true
    }
}
