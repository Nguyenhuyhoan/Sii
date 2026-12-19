
//
//  CellularRefreshManager.swift
//  SideStore
//
//  Created by Magesh K on 4/9/26.
//  Copyright © 2026 SideStore. All rights reserved.
//

import Foundation
import UIKit
import Darwin
import Minimuxer

private struct PersistedProfileBatch: Codable {
    let bundleID: String
    let profiles: [Data]
    let timestamp: TimeInterval
}

/// Theo dõi chu kỳ SideStore nhường màn hình cho Phím tắt và quay trở lại Foreground
private final class ShortcutTransitionTracker: @unchecked Sendable {
    private let lock = NSLock()
    private var _didResignActive = false
    private var _didBecomeActiveAfterResign = false
    private var observers: [NSObjectProtocol] = []

    var didResignActive: Bool { lock.withLock { _didResignActive } }
    var didBecomeActiveAfterResign: Bool { lock.withLock { _didBecomeActiveAfterResign } }

    @MainActor
    func start() {
        let nc = NotificationCenter.default
        let resignObs = nc.addObserver(
            forName: UIApplication.willResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.lock.withLock { self?._didResignActive = true }
        }
        let activeObs = nc.addObserver(
            forName: UIApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            self.lock.withLock {
                if self._didResignActive {
                    self._didBecomeActiveAfterResign = true
                }
            }
        }
        self.observers = [resignObs, activeObs]
    }

    @MainActor
    func stop() {
        observers.forEach { NotificationCenter.default.removeObserver($0) }
        observers.removeAll()
    }
}

public final class CellularRefreshManager: @unchecked Sendable {
    public static let shared = CellularRefreshManager()

    private let lock = NSLock()
    private var cachedDidTurnOffData = false
    private var didTurnOffData: Bool {
        get { lock.withLock { cachedDidTurnOffData } }
        set { lock.withLock { cachedDidTurnOffData = newValue } }
    }

    // --- LƯU TRỮ TẠM CHO SHORTCUT 2 GIAI ĐOẠN ---
    private var cachedShortcutMode = false
    public var isShortcutTwoStageMode: Bool {
        get { lock.withLock { cachedShortcutMode } }
        set { lock.withLock { cachedShortcutMode = newValue } }
    }

    private var cachedActivelyInjectingInBackground = false
    public var isActivelyInjectingInBackground: Bool {
        get { lock.withLock { cachedActivelyInjectingInBackground } }
        set { lock.withLock { cachedActivelyInjectingInBackground = newValue } }
    }

    private var inMemoryStagedSnapshot: (batches: [PendingProfileBatch], timestamp: TimeInterval)?

    private var stagedBatchesFileURL: URL {
        let fm = FileManager.default
        if let cacheDir = fm.urls(for: .cachesDirectory, in: .userDomainMask).first {
            if !fm.fileExists(atPath: cacheDir.path) {
                try? fm.createDirectory(
                    at: cacheDir,
                    withIntermediateDirectories: true,
                    attributes: [.protectionKey: FileProtectionType.none]
                )
            } else {
                try? fm.setAttributes([.protectionKey: FileProtectionType.none], ofItemAtPath: cacheDir.path)
            }
            return cacheDir.appendingPathComponent("cellular_staged_batches.json")
        }
        return fm.temporaryDirectory.appendingPathComponent("cellular_staged_batches.json")
    }

    public var hasRecentStagedBatches: Bool {
        !stagedBatches.isEmpty
    }

    internal var stagedBatches: [PendingProfileBatch] {
        get {
            lock.withLock {
                let now = Date().timeIntervalSince1970
                let maxAge: TimeInterval = 300

                // Ưu tiên đọc từ RAM trước để giữ trọn vẹn certStatus giữa Giai đoạn 1 và Giai đoạn 2
                if let mem = inMemoryStagedSnapshot {
                    if (now - mem.timestamp) <= maxAge {
                        return mem.batches
                    } else {
                        inMemoryStagedSnapshot = nil
                    }
                }

                let fileURL = stagedBatchesFileURL
                try? FileManager.default.setAttributes([.protectionKey: FileProtectionType.none], ofItemAtPath: fileURL.path)
                guard let data = try? Data(contentsOf: fileURL),
                      let persisted = try? JSONDecoder().decode([PersistedProfileBatch].self, from: data),
                      let first = persisted.first else {
                    return []
                }
                guard (now - first.timestamp) <= maxAge else {
                    try? FileManager.default.removeItem(at: fileURL)
                    return []
                }
                return persisted.map {
                    PendingProfileBatch(bundleID: $0.bundleID, profiles: $0.profiles, app: nil, certStatus: nil)
                }
            }
        }
        set {
            lock.withLock {
                let fileURL = stagedBatchesFileURL
                let fm = FileManager.default
                if newValue.isEmpty {
                    inMemoryStagedSnapshot = nil
                    try? fm.removeItem(at: fileURL)
                } else {
                    let now = Date().timeIntervalSince1970
                    // Xóa tham chiếu NSManagedObject (app: nil) để an toàn khác Context ở Giai đoạn 2 nhưng giữ nguyên certStatus
                    let cleanBatches = newValue.map {
                        PendingProfileBatch(bundleID: $0.bundleID, profiles: $0.profiles, app: nil, certStatus: $0.certStatus)
                    }
                    inMemoryStagedSnapshot = (batches: cleanBatches, timestamp: now)

                    let persisted = cleanBatches.map {
                        PersistedProfileBatch(bundleID: $0.bundleID, profiles: $0.profiles, timestamp: now)
                    }
                    if let data = try? JSONEncoder().encode(persisted) {
                        do {
                            try data.write(to: fileURL, options: [.atomic, .noFileProtection])
                        } catch {
                            try? fm.removeItem(at: fileURL)
                            try? data.write(to: fileURL, options: [.noFileProtection])
                        }
                        try? fm.setAttributes([.protectionKey: FileProtectionType.none], ofItemAtPath: fileURL.path)
                    }
                }
            }
        }
    }

    private init() {}

    // --- CẤU HÌNH & TRẠNG THÁI ---
    public var isSupported: Bool {
        #if os(tvOS)
        return false
        #else
        return true
        #endif
    }

    public var isEnabled: Bool {
        UserDefaults.standard.isCellularRefreshEnabled
    }

    public var isCellularMode: Bool {
        if isShortcutTwoStageMode { return true }
        guard isSupported && isEnabled else { return false }
        return !minimuxer.network.isWifiSatisfied
    }

    public func setEnabled(_ enabled: Bool) {
        UserDefaults.standard.isCellularRefreshEnabled = enabled
    }

    // --- QUẢN LÝ PHÍM TẮT (SHORTCUTS) ---
    public static func sanitizeShortcutName(_ name: String, fallback: String = "") -> String {
        let cleaned = name.components(separatedBy: .controlCharacters).joined()
                          .trimmingCharacters(in: .whitespacesAndNewlines)
        let limited = String(cleaned.prefix(100)).trimmingCharacters(in: .whitespacesAndNewlines)
        return limited.isEmpty ? fallback : limited
    }

    public var turnOffDataShortcutName: String {
        Self.sanitizeShortcutName(UserDefaults.standard.turnOffDataShortcutName,
                                  fallback: AppConstants.Shortcuts.defaultTurnOffDataShortcutName)
    }

    public var turnOnDataShortcutName: String {
        Self.sanitizeShortcutName(UserDefaults.standard.turnOnDataShortcutName,
                                  fallback: AppConstants.Shortcuts.defaultTurnOnDataShortcutName)
    }

    public func setTurnOffDataShortcutName(_ name: String) {
        UserDefaults.standard.turnOffDataShortcutName = Self.sanitizeShortcutName(
            name, fallback: AppConstants.Shortcuts.defaultTurnOffDataShortcutName
        )
    }

    public func setTurnOnDataShortcutName(_ name: String) {
        UserDefaults.standard.turnOnDataShortcutName = Self.sanitizeShortcutName(
            name, fallback: AppConstants.Shortcuts.defaultTurnOnDataShortcutName
        )
    }

    public func shortcutURL(for name: String, fallback: String) -> URL {
        let sanitized = Self.sanitizeShortcutName(name, fallback: fallback)
        var components = URLComponents()
        components.scheme = "shortcuts"
        components.host = "run-shortcut"
        components.queryItems = [URLQueryItem(name: "name", value: sanitized)]
        return components.url ?? URL(string: "shortcuts://run-shortcut?name=\(fallback)")!
    }

    @MainActor
    private func openShortcut(url: URL) async -> Bool {
        debugLog("[CellularRefreshManager] Opening shortcut URL: \(url.absoluteString)")
        return await UIApplication.shared.open(url)
    }

    @discardableResult
    private func turnOffData() async -> Bool {
        let url = shortcutURL(for: turnOffDataShortcutName, fallback: AppConstants.Shortcuts.defaultTurnOffDataShortcutName)
        return await openShortcut(url: url)
    }

    @discardableResult
    private func turnOnData() async -> Bool {
        let url = shortcutURL(for: turnOnDataShortcutName, fallback: AppConstants.Shortcuts.defaultTurnOnDataShortcutName)
        return await openShortcut(url: url)
    }

    // --- CẤU HÌNH ĐỘ TRỄ (GIỮ LẠI ĐỂ TƯƠNG THÍCH UI SETTINGS) ---
    public var turnOffDataBaseDelayOverride: TimeInterval? {
        (UserDefaults.standard.object(forKey: "turnOffDataBaseDelayOverride") as? Double).map { max(0, $0) }
    }

    public var turnOnDataBaseDelayOverride: TimeInterval? {
        (UserDefaults.standard.object(forKey: "turnOnDataBaseDelayOverride") as? Double).map { max(0, $0) }
    }

    public func setTurnOffDataBaseDelayOverride(_ delay: TimeInterval?) {
        if let delay {
            UserDefaults.standard.set(max(0, delay), forKey: "turnOffDataBaseDelayOverride")
        } else {
            UserDefaults.standard.removeObject(forKey: "turnOffDataBaseDelayOverride")
        }
    }

    public func setTurnOnDataBaseDelayOverride(_ delay: TimeInterval?) {
        if let delay {
            UserDefaults.standard.set(max(0, delay), forKey: "turnOnDataBaseDelayOverride")
        } else {
            UserDefaults.standard.removeObject(forKey: "turnOnDataBaseDelayOverride")
        }
    }

    public func resetToDefaults() {
        setTurnOffDataShortcutName(AppConstants.Shortcuts.defaultTurnOffDataShortcutName)
        setTurnOnDataShortcutName(AppConstants.Shortcuts.defaultTurnOnDataShortcutName)
        setTurnOffDataBaseDelayOverride(nil)
        setTurnOnDataBaseDelayOverride(nil)
    }

    private func sleep(_ seconds: TimeInterval) async {
        guard seconds > 0 else { return }
        try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
    }

    // --- KIỂM TRA MẠNG & MINIMUXER ---
    /// Kiểm tra tầng nhân iOS xem giao diện dữ liệu di động chính (`pdp_ip0`) còn giữ IP hay đã ngắt hoàn toàn
    /// (Bỏ qua pdp_ip1, pdp_ip2... vì đó là cổng VoLTE/IMS luôn giữ IP kể cả khi đã tắt 4G)
    public static func hasActiveCellularInterface() -> Bool {
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let firstAddr = ifaddr else { return false }
        defer { freeifaddrs(ifaddr) }

        var ptr: UnsafeMutablePointer<ifaddrs>? = firstAddr
        while let current = ptr {
            let flags = Int32(current.pointee.ifa_flags)
            let isUp = (flags & IFF_UP) != 0 && (flags & IFF_RUNNING) != 0
            if isUp, let namePtr = current.pointee.ifa_name, let addr = current.pointee.ifa_addr {
                if String(cString: namePtr) == "pdp_ip0" {
                    let family = Int32(addr.pointee.sa_family)
                    if family == AF_INET {
                        let sin = addr.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { $0.pointee }
                        if sin.sin_addr.s_addr != 0 { return true }
                    } else if family == AF_INET6 {
                        let sin6 = addr.withMemoryRebound(to: sockaddr_in6.self, capacity: 1) { $0.pointee }
                        let bytes = withUnsafeBytes(of: sin6.sin6_addr) { Array($0) }
                        let isLinkLocal = bytes.count >= 2 && bytes[0] == 0xfe && (bytes[1] & 0xc0) == 0x80
                        let isUnspecified = bytes.allSatisfy { $0 == 0 }
                        if !isLinkLocal && !isUnspecified { return true }
                    }
                }
            }
            ptr = current.pointee.ifa_next
        }
        return false
    }

    /// Mở Phím tắt và chờ chu trình: SideStore -> Phím tắt -> Quay lại SideStore (.active)
    private func runShortcutWithRoundTrip(_ action: () async -> Bool) async -> Bool {
        let wasActive = await MainActor.run { UIApplication.shared.applicationState == .active }
        let tracker = ShortcutTransitionTracker()
        if wasActive { await tracker.start() }
        defer { Task { @MainActor in tracker.stop() } }

        let success = await action()
        guard success, wasActive else { return success }

        // 1. Đợi tối đa 1.5s để chuyển sang Phím tắt
        let leaveDeadline = Date().addingTimeInterval(1.5)
        while !tracker.didResignActive && Date() < leaveDeadline {
            await sleep(0.08)
        }

        // 2. Đợi Phím tắt chạy xong và đưa SideStore trở lại trạng thái .active (tối đa 10s)
        if tracker.didResignActive {
            let returnDeadline = Date().addingTimeInterval(10.0)
            while Date() < returnDeadline {
                let isActive = await MainActor.run { UIApplication.shared.applicationState == .active }
                if tracker.didBecomeActiveAfterResign && isActive { break }
                await sleep(0.12)
            }
        }
        return true
    }

    public func waitForMinimuxerReady(timeout: TimeInterval) async -> Bool {
        guard !Task.isCancelled else { return false }
        let deadline = Date().addingTimeInterval(timeout)

        if case .success(true) = await minimuxer.core.isReady(withNetworkCheck: false) {
            // Đã sẵn sàng
        } else if let pf = PairingFileManager.shared.fetchPairingFile() {
            try? await AppBootManager.shared.startMinimuxer(pairingFile: pf)
        }

        let isAutomated = AutomatedExecutionScope.hasActiveAutomatedSession
        let settleDelay: TimeInterval = isAutomated ? 0.15 : 0.25
        let pollInterval: TimeInterval = isAutomated ? 0.25 : 0.4

        while !Task.isCancelled && Date() < deadline {
            await minimuxer.network.refreshEndpoint()
            if (try? await fetchUDID(forceLive: true)) != nil {
                // Thêm đệm ngắn sau khi lockdown thông suốt để các dịch vụ con (RwAfc/misagent) ổn định hẳn
                await sleep(settleDelay)
                debugLog("[CellularRefreshManager] Minimuxer live lockdown connection is ready.")
                return true
            }
            await sleep(pollInterval)
        }
        debugLog("[CellularRefreshManager] Timed out waiting for minimuxer to become ready.")
        return false
    }

    @discardableResult
    public func resetAndPrepareMinimuxer(timeout: TimeInterval = 8.0) async -> Bool {
        guard !Task.isCancelled else { return false }
        debugLog("[CellularRefreshManager] Resetting Minimuxer session for LocalDevVPN...")
        resetRemotePairingPortResolveThrottle()
        try? await minimuxerStop()
        // Đợi ngắn để OS thu hồi hoàn toàn các file descriptor / socket cũ tránh lỗi MinimuxerError 35 (EAGAIN)
        let stopCooldown: TimeInterval = AutomatedExecutionScope.hasActiveAutomatedSession ? 0.22 : 0.35
        await sleep(stopCooldown)
        guard !Task.isCancelled else { return false }
        // Giao trực tiếp cho waitForMinimuxerReady gọi startMinimuxer đúng 1 lần duy nhất (tránh gọi startMinimuxer chồng chéo 2 lần)
        return await waitForMinimuxerReady(timeout: timeout)
    }

    // --- PUBLIC APIS ---
    @discardableResult
    public func turnOffDataIfNeeded(addOnDelay: TimeInterval = 0) async -> Bool {
        guard !isShortcutTwoStageMode, isSupported, isEnabled else {
            return false
        }

        // CHỐT CHẶN CHỐNG TẮT 4G 2 LẦN:
        // Khi PipelineExecutor vừa gọi turnOffDataIfNeeded() xong, đến lượt SendAppOperation gọi lại,
        // cờ didTurnOffData đã là true -> Tuyệt đối không mở Phím tắt lần 2, chỉ đảm bảo Minimuxer sẵn sàng!
        if didTurnOffData {
            _ = await waitForMinimuxerReady(timeout: 5.0)
            return false
        }

        guard !minimuxer.network.isWifiSatisfied else {
            return false
        }

        let success = await runShortcutWithRoundTrip { await self.turnOffData() }
        guard success else { return false }

        didTurnOffData = true

        // Đợi iOS thu hồi hoàn toàn địa chỉ IP khỏi cổng 4G chính pdp_ip0 (tối đa 5s)
        let dropDeadline = Date().addingTimeInterval(5.0)
        while Self.hasActiveCellularInterface() && Date() < dropDeadline {
            await sleep(0.2)
        }

        // Nghỉ đệm để bảng định tuyến chuyển hẳn sang utun (LocalDevVPN)
        let customDelay = turnOffDataBaseDelayOverride ?? 1.0
        await sleep(max(1.0, customDelay) + addOnDelay)

        _ = await resetAndPrepareMinimuxer(timeout: 8.0)
        return true
    }

    @discardableResult
    public func turnOnDataIfNeeded(addOnDelay: TimeInterval = 0) async -> Bool {
        guard !isShortcutTwoStageMode, didTurnOffData else { return false }

        // Đảm bảo app đang ở trạng thái .active trước khi gọi mở URL Phím tắt (tối đa 2.25s)
        for _ in 0..<15 {
            if await MainActor.run(body: { UIApplication.shared.applicationState == .active }) {
                break
            }
            await sleep(0.15)
        }

        didTurnOffData = false
        let success = await turnOnData()

        if success, let customDelay = turnOnDataBaseDelayOverride, (customDelay + addOnDelay) > 0 {
            await sleep(customDelay + addOnDelay)
        }
        return success
    }
}
