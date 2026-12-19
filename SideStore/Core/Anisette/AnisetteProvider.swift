//
//  AnisetteProvider.swift
//  SideStore
//
//  Created by Magesh K on 8/9/26.
//  Copyright © 2026 SideStore. All rights reserved.
//

import Foundation
import UIKit
import SideSign

private struct UncheckedAnisetteBox: @unchecked Sendable {
    let data: ALTAnisetteData
    let serverURLString: String?

    init(data: ALTAnisetteData, serverURLString: String? = nil) {
        self.data = data
        self.serverURLString = serverURLString
    }
}

private struct SingleServerFetchResult: @unchecked Sendable {
    let data: ALTAnisetteData
    let newAdiBlob: Data?
    let serverURL: URL
}

struct AnisettePreparedCandidate: @unchecked Sendable {
    let serverURL: URL
    var serverURLString: String { serverURL.absoluteString }
    let data: ALTAnisetteData
    let identityIdentifier: UUID
    let newAdiBlob: Data?
    let isFreshProvision: Bool
    let rttMilliseconds: Double
}

// Removed unused ParallelBulletCollector to keep zero compiler warnings

Mục 2: Thêm hàm đọc peekHotCachedData ngắn hạn trong AnisetteFetchCoordinator (hỗ trợ Foreground Sign-In/2FA không dội lại OTP liên tiếp)

private enum FastFailoverTimeoutError: LocalizedError {
    case primaryTimedOut(TimeInterval)
    case candidateTimedOut(String, TimeInterval)

    var errorDescription: String? {
        switch self {
        case .primaryTimedOut(let seconds):
            return "Primary Anisette server timed out after \(String(format: "%.1f", seconds))s."
        case .candidateTimedOut(let host, let seconds):
            return "Candidate Anisette server (\(host)) timed out after \(String(format: "%.1f", seconds))s."
        }
    }
}

private final class SingleResumeGate<T: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<T, Error>?
    private var pendingResult: Result<T, Error>?
    private var isResolved = false

    func attach(_ cont: CheckedContinuation<T, Error>) {
        lock.lock()
        if let result = pendingResult {
            pendingResult = nil
            lock.unlock()
            cont.resume(with: result)
            return
        }
        continuation = cont
        lock.unlock()
    }

    func resolve(_ result: Result<T, Error>) {
        lock.lock()
        guard !isResolved else {
            lock.unlock()
            return
        }
        isResolved = true
        if let cont = continuation {
            continuation = nil
            lock.unlock()
            cont.resume(with: result)
        } else {
            pendingResult = result
            lock.unlock()
        }
    }
}

private struct UncheckedHandlerBox: @unchecked Sendable {
    let handler: AnisetteServerHandler?
}

private enum AnisettePayloadValidationError: LocalizedError {
    case emptyOTPHeaders(String)

    var errorDescription: String? {
        switch self {
        case .emptyOTPHeaders(let host):
            return "Anisette server (\(host)) returned empty OTP or MachineID headers."
        }
    }
}

private struct ProbedCandidate: Sendable {
    let urlString: String
    let tier: Int // 1 = JSON 200 (/v3/client_info or V1 /), 2 = Reachable HTTPS < 500, 3 = Dead/5xx/Unreachable
    let rttMilliseconds: Double
}

private struct PoolVerificationOutcome: @unchecked Sendable {
    let rescuedData: ALTAnisetteData?
    let triedNormalized: Set<String>
    let adiRejectedServers: [String]
    let lastError: Error?
}

private actor AnisetteBadServerQuarantine {
    static let shared = AnisetteBadServerQuarantine()

    private var quarantinedUntil: [String: CFAbsoluteTime] = [:]
    private let defaultTTL: CFAbsoluteTime = 600.0 // 10 minutes quarantine for -45061 / broken servers

    func markFailed(_ urlString: String, ttl: CFAbsoluteTime? = nil) {
        let norm = AnisetteServersManager.normalizeServerURLString(urlString)
        guard !norm.isEmpty else { return }
        quarantinedUntil[norm] = CFAbsoluteTimeGetCurrent() + (ttl ?? defaultTTL)
    }

    func markHealthy(_ urlString: String) {
        let norm = AnisetteServersManager.normalizeServerURLString(urlString)
        guard !norm.isEmpty else { return }
        quarantinedUntil.removeValue(forKey: norm)
    }

    func isQuarantined(_ urlString: String) -> Bool {
        let norm = AnisetteServersManager.normalizeServerURLString(urlString)
        guard let expiry = quarantinedUntil[norm] else { return false }
        if CFAbsoluteTimeGetCurrent() >= expiry {
            quarantinedUntil.removeValue(forKey: norm)
            return false
        }
        return true
    }

    func prioritizeHealthy(_ urls: [String]) -> [String] {
        let now = CFAbsoluteTimeGetCurrent()
        var healthy: [String] = []
        var quarantinedTail: [String] = []

        for raw in urls {
            let norm = AnisetteServersManager.normalizeServerURLString(raw)
            if let expiry = quarantinedUntil[norm] {
                if now < expiry {
                    quarantinedTail.append(raw)
                } else {
                    quarantinedUntil.removeValue(forKey: norm)
                    healthy.append(raw)
                }
            } else {
                healthy.append(raw)
            }
        }
        return healthy + quarantinedTail
    }
}

private actor ParallelProbeCollector {
    private var tier1: [ProbedCandidate] = []
    private var tier2: [ProbedCandidate] = []
    private var tier3Dead: [ProbedCandidate] = []
    private var recordedNormalized = Set<String>()
    private var completedCount: Int = 0
    private let totalCount: Int
    private let minTier1ForEarlyRelease: Int
    private var waitContinuation: CheckedContinuation<Void, Never>?
    private var didRelease = false

    init(totalCount: Int, minTier1ForEarlyRelease: Int = 5) {
        self.totalCount = totalCount
        self.minTier1ForEarlyRelease = max(1, min(minTier1ForEarlyRelease, totalCount))
    }

    func record(originalURL: String, outcome: ProbedCandidate?) {
        completedCount += 1
        let norm = AnisetteServersManager.normalizeServerURLString(originalURL)
        recordedNormalized.insert(norm)

        if let candidate = outcome {
            switch candidate.tier {
            case 1:
                tier1.append(candidate)
            case 2:
                tier2.append(candidate)
            default:
                tier3Dead.append(candidate)
            }
        } else {
            tier3Dead.append(ProbedCandidate(urlString: originalURL, tier: 3, rttMilliseconds: 99_999))
        }

        if !didRelease, (completedCount >= totalCount || tier1.count >= minTier1ForEarlyRelease) {
            didRelease = true
            let cont = waitContinuation
            waitContinuation = nil
            cont?.resume()
        }
    }

    func waitForEnoughCandidatesOrAllDone() async {
        if didRelease || completedCount >= totalCount || tier1.count >= minTier1ForEarlyRelease {
            return
        }
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            if didRelease || completedCount >= totalCount || tier1.count >= minTier1ForEarlyRelease {
                cont.resume()
            } else {
                waitContinuation = cont
            }
        }
    }

    func forceReleaseWaiters() {
        didRelease = true
        let cont = waitContinuation
        waitContinuation = nil
        cont?.resume()
    }

    /// Never drops slower/overseas servers:
    /// 1) Tier 1 sorted by RTT -> 2) Tier 2 sorted by RTT -> 3) Still-in-flight unconfirmed servers -> 4) Dead/5xx tail
    func orderedCandidatesPreservingAll(from originalURLs: [String]) -> [String] {
        let sortedTier1 = tier1.sorted { $0.rttMilliseconds < $1.rttMilliseconds }.map(\.urlString)
        let sortedTier2 = tier2.sorted { $0.rttMilliseconds < $1.rttMilliseconds }.map(\.urlString)
        let inFlight = originalURLs.filter { raw in
            !recordedNormalized.contains(AnisetteServersManager.normalizeServerURLString(raw))
        }
        let sortedDeadTail = tier3Dead.sorted { $0.rttMilliseconds < $1.rttMilliseconds }.map(\.urlString)

        var seen = Set<String>()
        var result: [String] = []
        for url in (sortedTier1 + sortedTier2 + inFlight + sortedDeadTail) {
            let norm = AnisetteServersManager.normalizeServerURLString(url)
            if !norm.isEmpty, seen.insert(norm).inserted {
                result.append(url)
            }
        }
        return result
    }
}

private actor AnisetteFetchCoordinator {
    static let shared = AnisetteFetchCoordinator()

    private var hotCachedBox: UncheckedAnisetteBox?
    private var hotCacheTimestamp: CFAbsoluteTime = 0
    private let unattendedCacheTTL: CFAbsoluteTime = 45.0
    private var stagedCandidateBox: UncheckedAnisetteBox?
    private var stagedCandidateExpiry: CFAbsoluteTime = 0
    private var pendingCandidate: AnisettePreparedCandidate?
    private var rankedInAppPool: [String] = []
    private var rankedInAppPoolTimestamp: CFAbsoluteTime = 0
    private let rankedPoolTTL: CFAbsoluteTime = 45.0
    private var lastServerURLString: String?
    private var inFlightUnattendedTask: Task<UncheckedAnisetteBox, Error>?

    func invalidateCache(clearRankedPool: Bool = false) {
        hotCachedBox = nil
        hotCacheTimestamp = 0
        stagedCandidateBox = nil
        stagedCandidateExpiry = 0
        pendingCandidate = nil
        if clearRankedPool {
            rankedInAppPool = []
            rankedInAppPoolTimestamp = 0
        }
    }

    func storeRankedPool(_ urls: [String]) {
        guard !urls.isEmpty else { return }
        rankedInAppPool = urls
        rankedInAppPoolTimestamp = CFAbsoluteTimeGetCurrent()
    }

    func getValidRankedPool() -> [String]? {
        guard !rankedInAppPool.isEmpty,
              (CFAbsoluteTimeGetCurrent() - rankedInAppPoolTimestamp) < rankedPoolTTL else {
            return nil
        }
        return rankedInAppPool
    }

    func setPendingCandidate(_ candidate: AnisettePreparedCandidate?) {
        pendingCandidate = candidate
        if let candidate {
            lastServerURLString = candidate.serverURLString
        }
    }

    func consumePendingCandidate() -> AnisettePreparedCandidate? {
        let current = pendingCandidate
        pendingCandidate = nil
        return current
    }

    func stageCandidate(_ candidate: AnisettePreparedCandidate, ttl: CFAbsoluteTime = 45.0) {
        let now = CFAbsoluteTimeGetCurrent()
        let box = UncheckedAnisetteBox(data: candidate.data, serverURLString: candidate.serverURLString)
        stagedCandidateBox = box
        stagedCandidateExpiry = now + ttl
        hotCachedBox = box
        hotCacheTimestamp = now
        pendingCandidate = candidate
        lastServerURLString = candidate.serverURLString
    }

    func peekStagedCandidateData() -> ALTAnisetteData? {
        guard let staged = stagedCandidateBox else { return nil }
        if CFAbsoluteTimeGetCurrent() < stagedCandidateExpiry {
            return staged.data
        }
        stagedCandidateBox = nil
        stagedCandidateExpiry = 0
        return nil
    }

    func clearStagedCandidateOnly() {
        stagedCandidateBox = nil
        stagedCandidateExpiry = 0
    }

    func setLastServerURL(_ urlString: String?) {
        guard let trimmed = urlString?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return }
        lastServerURLString = trimmed
    }

    func getLastServerURL() -> String? {
        return lastServerURLString
    }

    func fetchCoalescedUnattended(operation: @Sendable @escaping () async throws -> UncheckedAnisetteBox) async throws -> ALTAnisetteData {
        let now = CFAbsoluteTimeGetCurrent()
        if let staged = stagedCandidateBox, now < stagedCandidateExpiry {
            debugLog("[AnisetteProvider] Returning staged ranked Tier-1 Anisette candidate from RAM (\(staged.serverURLString ?? "unknown")).")
            return staged.data
        }

        if let cached = hotCachedBox, (now - hotCacheTimestamp) < unattendedCacheTTL {
            debugLog("[AnisetteProvider] Returning fresh hot-cached Anisette data (\(String(format: "%.2f", now - hotCacheTimestamp))s old).")
            return cached.data
        }

        if let existingTask = inFlightUnattendedTask {
            debugLog("[AnisetteProvider] Joining in-flight unattended Anisette fetch task...")
            return try await existingTask.value.data
        }

        let task = Task<UncheckedAnisetteBox, Error> {
            try await operation()
        }
        inFlightUnattendedTask = task
        defer { inFlightUnattendedTask = nil }

        let box = try await task.value
        hotCachedBox = box
        hotCacheTimestamp = CFAbsoluteTimeGetCurrent()
        if let s = box.serverURLString, !s.isEmpty {
            lastServerURLString = s
        }
        return box.data
    }

    func storeHotCache(_ data: ALTAnisetteData, serverURLString: String? = nil) {
        let resolvedURL = serverURLString ?? lastServerURLString
        hotCachedBox = UncheckedAnisetteBox(data: data, serverURLString: resolvedURL)
        hotCacheTimestamp = CFAbsoluteTimeGetCurrent()
        if let s = serverURLString, !s.isEmpty {
            lastServerURLString = s
        }
    }

    func peekHotCachedData(maxAge: CFAbsoluteTime) -> ALTAnisetteData? {
        guard let cached = hotCachedBox else { return nil }
        guard (CFAbsoluteTimeGetCurrent() - hotCacheTimestamp) < maxAge else {
            return nil
        }
        return cached.data
    }
}

Mục 3: Bật probe siêu tốc (0.9s) cho getRankedInAppCandidates ngay cả khi chạy ngầm (unattended == true) để chọn đúng máy chủ V3 nhanh nhất thay vì thử mù tuần tự

private actor StaggerSignal {
    private var opened = false
    private var waiters: [CheckedContinuation<Void, Never>] = []

    func open() {
        guard !opened else { return }
        opened = true
        let current = waiters
        waiters.removeAll()
        for cont in current {
            cont.resume()
        }
    }

    func waitUntilOpened() async {
        if opened || Task.isCancelled { return }
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            if opened {
                cont.resume()
            } else {
                waiters.append(cont)
            }
        }
    }
}

private actor RaceFailureTracker {
    private let total: Int
    private var failedCount = 0
    private var lastError: Error?

    init(total: Int) {
        self.total = max(1, total)
    }

    func recordFailure(_ error: Error) -> Error? {
        failedCount += 1
        if !(error is CancellationError) || lastError == nil {
            lastError = error
        }
        return failedCount >= total ? (lastError ?? error) : nil
    }
}

enum AnisetteProvider {
    private static let lastVerifiedServerDefaultsKey = "SideStore.LastAppleVerifiedAnisetteURL"
    private static let primaryUnattendedTimeout: TimeInterval = 3.8
    private static let candidateUnattendedTimeout: TimeInterval = 3.2
    private static let unattendedStaggerDelay: TimeInterval = 2.1
    private static let manualSingleServerTimeout: TimeInterval = 4.8

    static func invalidateHotCache() async {
        await AnisetteFetchCoordinator.shared.invalidateCache()
    }

    /// Pre-warms Anisette in parallel with Database/Minimuxer boot during 6 AM Shortcut runs
    /// so dead primary servers are detected and ranked Tier-1 candidates are staged in RAM before Apple verification.
    static func prewarmForAutomatedRefreshIfNeeded() async {
        guard !UserDefaults.standard.useOnDeviceAnisette else { return }
        do {
            _ = try await fetch(handler: nil)
        } catch {
            debugLog("[AnisetteProvider] Pre-warm attempt finished with error (will retry on demand): \(error.localizedDescription)")
        }
    }

    static func lastDispatchedServerURL() async -> String? {
        if let last = await AnisetteFetchCoordinator.shared.getLastServerURL(), !last.isEmpty {
            return last
        }
        let configured = UserDefaults.standard.menuAnisetteURL.trimmingCharacters(in: .whitespacesAndNewlines)
        return configured.isEmpty ? nil : configured
    }

    static func isAppleAnisetteRejectionError(_ error: Error) -> Bool {
        let rejectedCodes: Set<Int> = [-22410, 22410, -22411, 22411, -36607, 36607, -29004, 29004, -45061]
        var stack: [NSError] = [error as NSError]
        var visited = Set<ObjectIdentifier>()
        while let current = stack.popLast() {
            let id = ObjectIdentifier(current)
            guard visited.insert(id).inserted else { continue }
            if rejectedCodes.contains(current.code) {
                return true
            }
            if let underlying = current.userInfo[NSUnderlyingErrorKey] as? NSError {
                stack.append(underlying)
            }
            if let multiples = current.userInfo[NSMultipleUnderlyingErrorsKey] as? [NSError] {
                stack.append(contentsOf: multiples)
            }
        }
        let combined = "\(error.localizedDescription) \(String(describing: error))".lowercased()
        if combined.contains("-22410")
            || combined.contains("-22411")
            || combined.contains("-36607")
            || combined.contains("-29004")
            || (combined.contains("22410") && combined.contains("could not be completed"))
            || isAdiProvisionError(error) {
            return true
        }
        if error is FastFailoverTimeoutError || error is AnisettePayloadValidationError || error is SideSign.AnisetteError {
            return true
        }
        return false
    }

    @discardableResult
    static func quarantineAppleRejectedServer(_ urlString: String? = nil, ttl: CFAbsoluteTime = 21_600) async -> Bool {
        let resolved: String
        if let explicit = urlString?.trimmingCharacters(in: .whitespacesAndNewlines), !explicit.isEmpty {
            resolved = explicit
        } else if let last = await AnisetteFetchCoordinator.shared.getLastServerURL(), !last.isEmpty {
            resolved = last
        } else {
            resolved = UserDefaults.standard.menuAnisetteURL.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        await AnisetteFetchCoordinator.shared.invalidateCache(clearRankedPool: false)
        AnisetteDataManager.shared.clearCache()
        guard !resolved.isEmpty else { return false }

        let hadStoredAdi = AnisetteConfigManager.shared.invalidateAdiBlob(for: URL(string: resolved))
        if let savedVerified = UserDefaults.standard.string(forKey: Self.lastVerifiedServerDefaultsKey),
           AnisetteServersManager.normalizeServerURLString(savedVerified) == AnisetteServersManager.normalizeServerURLString(resolved) {
            UserDefaults.standard.removeObject(forKey: Self.lastVerifiedServerDefaultsKey)
        }

        await AnisetteBadServerQuarantine.shared.markFailed(resolved, ttl: ttl)
        debugLog("[AnisetteProvider] Quarantined Apple-rejected Anisette server '\(resolved)' for \(Int(ttl / 60))m (purgedStaleAdi: \(hadStoredAdi)).")
        return hadStoredAdi
    }

    static func stagePreparedCandidateForNextFetch(_ candidate: AnisettePreparedCandidate) async {
        await AnisetteFetchCoordinator.shared.stageCandidate(candidate)
    }

    static func commitAppleVerifiedCandidate(_ candidate: AnisettePreparedCandidate) async {
        AnisetteConfigManager.shared.commitIdentity(
            identifier: candidate.identityIdentifier,
            newAdiBlob: candidate.newAdiBlob,
            for: candidate.serverURL,
            clearExistingBlobIfNil: candidate.isFreshProvision
        )
        await AnisetteBadServerQuarantine.shared.markHealthy(candidate.serverURLString)
        await AnisetteServersManager.shared.promoteWorkingServerAsCurrent(candidate.serverURLString)
        UserDefaults.standard.menuAnisetteURL = candidate.serverURLString
        UserDefaults.standard.set(candidate.serverURLString, forKey: Self.lastVerifiedServerDefaultsKey)
        _ = await AnisetteFetchCoordinator.shared.consumePendingCandidate()
        await AnisetteFetchCoordinator.shared.clearStagedCandidateOnly()
        await AnisetteFetchCoordinator.shared.storeHotCache(candidate.data, serverURLString: candidate.serverURLString)
        debugLog("[AnisetteProvider] Apple approved installed App ID using V3 server '\(candidate.serverURLString)' (\(String(format: "%.0f", candidate.rttMilliseconds))ms) -> locked as Sticky Champion!")
    }

    /// Called ONLY after Apple Developer portal approves a real installed App's Bundle ID request.
    /// Commits any pending RAM-provisioned ADI identity and promotes the winning server as Sticky Champion.
    static func confirmDispatchedServerApprovedByApple() async {
        if let pending = await AnisetteFetchCoordinator.shared.consumePendingCandidate() {
            await commitAppleVerifiedCandidate(pending)
            return
        }
        guard !UserDefaults.standard.useOnDeviceAnisette else { return }
        if let lastURL = await AnisetteFetchCoordinator.shared.getLastServerURL(), !lastURL.isEmpty {
            await AnisetteBadServerQuarantine.shared.markHealthy(lastURL)
            await AnisetteServersManager.shared.promoteWorkingServerAsCurrent(lastURL)
            UserDefaults.standard.set(lastURL, forKey: Self.lastVerifiedServerDefaultsKey)
        }
    }

    /// Ranks all in-app servers once (Tier 1 V3 fastest first, zero GitHub download) and caches the ranking for 45s.
    private static func getRankedInAppCandidates(excluding excludedURLs: Set<String>) async -> [String] {
        let excludedNorm = Set(excludedURLs.map { AnisetteServersManager.normalizeServerURLString($0) }.filter { !$0.isEmpty })

        let baseRanked: [String]
        if let cachedRanked = await AnisetteFetchCoordinator.shared.getValidRankedPool() {
            baseRanked = cachedRanked
        } else {
            let inAppCandidates = await AnisetteServersManager.shared.getCachedEmergencyCandidateURLs()
            let healthyFirst = await AnisetteBadServerQuarantine.shared.prioritizeHealthy(inAppCandidates)
            let unattended = await isRunningUnattendedOrBackground()
            let freshlyRanked = await probeAndRankCandidates(
                healthyFirst,
                graceAfterEnoughTier1: unattended ? 0.15 : 0.25,
                hardProbeTimeout: unattended ? 0.9 : 1.5
            )
            await AnisetteFetchCoordinator.shared.storeRankedPool(freshlyRanked)
            baseRanked = freshlyRanked

Mục 4: Sửa lỗi thừa lệnh break làm cụt vòng lặp trong harvestParallelV3CandidatesForAppleFailover, và lưu cô lập adi.pb vào ngăn riêng của máy chủ để không lệch MachineID
        }

        var healthyFiltered: [String] = []
        var quarantinedFallback: [String] = []
        var seen = excludedNorm

        for raw in baseRanked {
            let norm = AnisetteServersManager.normalizeServerURLString(raw)
            guard !norm.isEmpty, seen.insert(norm).inserted else { continue }
            if await AnisetteBadServerQuarantine.shared.isQuarantined(raw) {
                quarantinedFallback.append(raw)
            } else {
                healthyFiltered.append(raw)
            }
        }

        return !healthyFiltered.isEmpty ? healthyFiltered : quarantinedFallback
    }

    /// Picks the fastest remaining Tier-1 server from the in-app ranked pool, prepares its OTP in RAM
    /// using per-server isolated adi.pb (never mixing another server's adi.pb), and stages it for Apple verification.
    static func prepareNextRankedCandidateForAppleVerification(
        excluding excludedURLs: Set<String> = [],
        forceFreshIdentity: Bool = false,
        timeoutPerServer: TimeInterval = 3.4
    ) async -> AnisettePreparedCandidate? {
        let rankedCandidates = await getRankedInAppCandidates(excluding: excludedURLs)
        guard !rankedCandidates.isEmpty else { return nil }

        for rawURL in rankedCandidates {
            if Task.isCancelled { return nil }
            guard let serverURL = URL(string: rawURL) else { continue }

            let serverSnapshot = AnisetteConfigManager.shared.currentIdentitySnapshot(for: serverURL)
            let start = CFAbsoluteTimeGetCurrent()
            let isProvisioningFresh = forceFreshIdentity || (serverSnapshot.adiBlob == nil)
            let initialIdentity: (identifier: UUID, adiBlob: Data?) = forceFreshIdentity
                ? (serverSnapshot.identifier, nil)
                : serverSnapshot

            do {
                let res = try await fetchSingleServerWithHardTimeout(
                    serverURL: serverURL,
                    timeout: timeoutPerServer,
                    isPrimary: false,
                    unattended: true,
                    strictV3Only: true,
                    handlerBox: UncheckedHandlerBox(handler: nil),
                    identityOverride: initialIdentity
                )
                let rtt = (CFAbsoluteTimeGetCurrent() - start) * 1000.0
                let candidate = AnisettePreparedCandidate(
                    serverURL: res.serverURL,
                    data: res.data,
                    identityIdentifier: initialIdentity.identifier,
                    newAdiBlob: res.newAdiBlob,
                    isFreshProvision: isProvisioningFresh,
                    rttMilliseconds: rtt
                )
                await stagePreparedCandidateForNextFetch(candidate)
                debugLog("[AnisetteProvider] Selected top ranked Tier-1 in-app server '\(candidate.serverURLString)' (\(String(format: "%.0f", rtt))ms) -> ready to test App ID with Apple.")
                return candidate
            } catch {
                // If the server's own stored adi.pb expired (-45061), re-provision cleanly using the stable device UUID!
                if !isProvisioningFresh && isAdiProvisionError(error) {
                    AnisetteConfigManager.shared.invalidateAdiBlob(for: serverURL)
                    if let rescued = try? await fetchSingleServerWithHardTimeout(
                        serverURL: serverURL,
                        timeout: timeoutPerServer,
                        isPrimary: false,
                        unattended: true,
                        strictV3Only: true,
                        handlerBox: UncheckedHandlerBox(handler: nil),
                        identityOverride: (serverSnapshot.identifier, nil)
                    ) {
                        let totalRtt = (CFAbsoluteTimeGetCurrent() - start) * 1000.0
                        let candidate = AnisettePreparedCandidate(
                            serverURL: rescued.serverURL,
                            data: rescued.data,
                            identityIdentifier: serverSnapshot.identifier,
                            newAdiBlob: rescued.newAdiBlob,
                            isFreshProvision: true,
                            rttMilliseconds: totalRtt
                        )
                        await stagePreparedCandidateForNextFetch(candidate)
                        debugLog("[AnisetteProvider] Ranked Tier-1 server '\(candidate.serverURLString)' re-provisioned clean adi.pb (\(String(format: "%.0f", totalRtt))ms) -> ready to test App ID with Apple.")
                        return candidate
                    }
                }

                if !(error is CancellationError) {
                    await AnisetteBadServerQuarantine.shared.markFailed(rawURL)
                    debugLog("[AnisetteProvider] Ranked candidate '\(rawURL)' failed OTP check (\(error.localizedDescription)) -> moving to next ranked server...")
                }
            }
        }

        return nil
    }

    static func harvestParallelV3CandidatesForAppleFailover(
        maxCandidates: Int = 4,
        hardTimeout: TimeInterval = 2.6,
        excluding: Set<String> = [],
        forceFreshIdentity: Bool = false
    ) async -> [AnisettePreparedCandidate] {
        var collected: [AnisettePreparedCandidate] = []
        var excluded = excluding
        for _ in 0..<max(1, maxCandidates) {
            guard let next = await prepareNextRankedCandidateForAppleVerification(
                excluding: excluded,
                forceFreshIdentity: forceFreshIdentity,
                timeoutPerServer: hardTimeout
            ) else {
                break
            }
            if next.isFreshProvision, let newBlob = next.newAdiBlob, !newBlob.isEmpty {
                AnisetteConfigManager.shared.commitIdentity(
                    identifier: next.identityIdentifier,
                    newAdiBlob: newBlob,
                    for: next.serverURL
                )
            }
            collected.append(next)
            excluded.insert(next.serverURLString)
        }
        if let first = collected.first {
            await stagePreparedCandidateForNextFetch(first)
        }
        return collected
    }

Mục 5: Cho phép Foreground (handler == nil) tận dụng hotCachedBox trong 18 giây (giữ nguyên cùng 1 OTP/MachineID giữa bước Sign-In và 2FA / Fetch Team)

    static func fetch(handler: AnisetteServerHandler? = nil) async throws -> ALTAnisetteData {
        if let staged = await AnisetteFetchCoordinator.shared.peekStagedCandidateData() {
            debugLog("[AnisetteProvider] Using pre-staged ranked Tier-1 Anisette candidate from RAM for Apple App-ID verification.")
            return staged
        }

        let unattended = await isRunningUnattendedOrBackground()

        if UserDefaults.standard.useOnDeviceAnisette {
            debugLog("[AnisetteProvider] Fetching anisette via On-Device Anisette (ODA)...")
            do {
                return try await OnDeviceAnisetteManager.shared.fetchAnisetteData()
            } catch {
                guard unattended else { throw error }
                debugLog("[AnisetteProvider] ODA failed during unattended background run (\(error.localizedDescription)). Falling back to in-app ranked Anisette pool...")
                return try await AnisetteFetchCoordinator.shared.fetchCoalescedUnattended {
                    let result = try await fetchRemoteVerifiedFailover(unattended: true, handler: nil)
                    let lastURL = await AnisetteFetchCoordinator.shared.getLastServerURL()
                    return UncheckedAnisetteBox(data: result, serverURLString: lastURL)
                }
            }
        }

        if unattended {
            debugLog("[AnisetteProvider] Fetching anisette in unattended/background mode via in-app ranked pool...")
            return try await AnisetteFetchCoordinator.shared.fetchCoalescedUnattended {
                let result = try await fetchRemoteVerifiedFailover(unattended: true, handler: nil)
                let lastURL = await AnisetteFetchCoordinator.shared.getLastServerURL()
                return UncheckedAnisetteBox(data: result, serverURLString: lastURL)
            }
        } else {
            if handler == nil, let recentHot = await AnisetteFetchCoordinator.shared.peekHotCachedData(maxAge: 18.0) {
                debugLog("[AnisetteProvider] Returning recent hot-cached Anisette data in foreground mode.")
                return recentHot
            }
            debugLog("[AnisetteProvider] Fetching anisette via remote server (foreground manual mode)...")
            let data = try await fetchRemoteManual(handler: handler)
            await AnisetteFetchCoordinator.shared.storeHotCache(data)
            return data
        }

Mục 6: Lưu ngay newAdiBlob vào ngăn riêng theo từng máy chủ ở cả nhánh 1A và 1B (để Sign-In/2FA không sinh 2 MachineID khác nhau), nhưng vẫn giữ nguyên việc chưa phong làm Sticky Champion cho tới khi Apple phê duyệt
    }

    private static func isRunningUnattendedOrBackground() async -> Bool {
        if AutomatedExecutionScope.hasActiveAutomatedSession {
            return true
        }
        return await MainActor.run {
            UIApplication.shared.applicationState != .active || !UIApplication.shared.isProtectedDataAvailable
        }
    }

    // MARK: - Foreground Manual Mode (Respects disableAnisetteRotation, Uses Ranked In-App Pool Otherwise)

    private static func fetchRemoteManual(handler: AnisetteServerHandler? = nil) async throws -> ALTAnisetteData {
        if UserDefaults.standard.disableAnisetteRotation {
            let serverUrlStrings = await AnisetteServersManager.shared.getActiveServerURLs()
            let configured = UserDefaults.standard.menuAnisetteURL.trimmingCharacters(in: .whitespacesAndNewlines)
            let chosenString: String
            if !configured.isEmpty {
                chosenString = configured
            } else if let first = serverUrlStrings.first {
                chosenString = first
            } else {
                throw AnisetteError.noServersConfigured
            }
            guard let chosenURL = URL(string: chosenString) else {
                throw AnisetteError.noServersConfigured
            }

            let snapshot = AnisetteConfigManager.shared.currentIdentitySnapshot(for: chosenURL)
            do {
                let res = try await fetchSingleServerWithHardTimeout(
                    serverURL: chosenURL,
                    timeout: 6.0,
                    isPrimary: true,
                    unattended: false,
                    handlerBox: UncheckedHandlerBox(handler: handler),
                    identityOverride: snapshot
                )
                AnisetteConfigManager.shared.commitIdentity(
                    identifier: snapshot.identifier,
                    newAdiBlob: res.newAdiBlob,
                    for: chosenURL
                )
                await AnisetteBadServerQuarantine.shared.markHealthy(res.serverURL.absoluteString)
                UserDefaults.standard.menuAnisetteURL = res.serverURL.absoluteString
                await AnisetteFetchCoordinator.shared.setLastServerURL(res.serverURL.absoluteString)
                return res.data
            } catch {
                if isAdiProvisionError(error) {
                    AnisetteConfigManager.shared.invalidateAdiBlob(for: chosenURL)
                    if let rescued = try? await fetchSingleServerWithHardTimeout(
                        serverURL: chosenURL,
                        timeout: 6.0,
                        isPrimary: true,
                        unattended: false,
                        handlerBox: UncheckedHandlerBox(handler: handler),
                        identityOverride: (snapshot.identifier, nil)
                    ) {
                        AnisetteConfigManager.shared.commitIdentity(
                            identifier: snapshot.identifier,
                            newAdiBlob: rescued.newAdiBlob,
                            for: chosenURL,
                            clearExistingBlobIfNil: true
                        )
                        await AnisetteBadServerQuarantine.shared.markHealthy(rescued.serverURL.absoluteString)
                        await AnisetteFetchCoordinator.shared.setLastServerURL(rescued.serverURL.absoluteString)
                        return rescued.data
                    }
                }
                throw error
            }
        }

        return try await fetchRemoteVerifiedFailover(unattended: false, handler: handler)
    }

    // MARK: - In-App Ranked Pool Failover (Zero GitHub Download, Defers Promotion Until Apple Approves App ID)

    private static func fetchCandidateWithAdiRescue(
        serverURL: URL,
        timeout: TimeInterval,
        isPrimary: Bool,
        unattended: Bool,
        strictV3Only: Bool,
        handlerBox: UncheckedHandlerBox
    ) async throws -> AnisettePreparedCandidate {
        let serverSnapshot = AnisetteConfigManager.shared.currentIdentitySnapshot(for: serverURL)
        let isInitialProvision = (serverSnapshot.adiBlob == nil)
        let effectiveTimeout = isInitialProvision ? max(timeout, 3.8) : timeout
        let start = CFAbsoluteTimeGetCurrent()
        do {
            let result = try await fetchSingleServerWithHardTimeout(
                serverURL: serverURL,
                timeout: effectiveTimeout,
                isPrimary: isPrimary,
                unattended: unattended,
                strictV3Only: strictV3Only,
                handlerBox: handlerBox,
                identityOverride: serverSnapshot
            )
            let rtt = (CFAbsoluteTimeGetCurrent() - start) * 1000.0
            return AnisettePreparedCandidate(
                serverURL: result.serverURL,
                data: result.data,
                identityIdentifier: serverSnapshot.identifier,
                newAdiBlob: result.newAdiBlob,
                isFreshProvision: isInitialProvision,
                rttMilliseconds: rtt
            )
        } catch {
            if !isInitialProvision && isAdiProvisionError(error) && !Task.isCancelled {
                AnisetteConfigManager.shared.invalidateAdiBlob(for: serverURL)
                let elapsed = CFAbsoluteTimeGetCurrent() - start
                let rescueTimeout = max(2.4, effectiveTimeout - elapsed + 1.2)
                let rescued = try await fetchSingleServerWithHardTimeout(
                    serverURL: serverURL,
                    timeout: rescueTimeout,
                    isPrimary: isPrimary,
                    unattended: unattended,
                    strictV3Only: strictV3Only,
                    handlerBox: handlerBox,
                    identityOverride: (serverSnapshot.identifier, nil)
                )
                let totalRtt = (CFAbsoluteTimeGetCurrent() - start) * 1000.0
                return AnisettePreparedCandidate(
                    serverURL: rescued.serverURL,
                    data: rescued.data,
                    identityIdentifier: serverSnapshot.identifier,
                    newAdiBlob: rescued.newAdiBlob,
                    isFreshProvision: true,
                    rttMilliseconds: totalRtt
                )
            }
            throw error
        }
    }

    private static func fetchStaggeredDirectOTPRace(
        raceURLs: [URL],
        primaryNormalized: String,
        staggerDelay: TimeInterval,
        primaryTimeout: TimeInterval,
        backupTimeout: TimeInterval,
        handlerBox: UncheckedHandlerBox
    ) async throws -> AnisettePreparedCandidate {
        try Task.checkCancellation()
        let raceGate = SingleResumeGate<AnisettePreparedCandidate>()
        let staggerSignal = StaggerSignal()
        let failureTracker = RaceFailureTracker(total: raceURLs.count)

        let timerTask = Task<Void, Never> {
            guard raceURLs.count > 1 else { return }
            try? await Task.sleep(nanoseconds: UInt64(staggerDelay * 1_000_000_000))
            await staggerSignal.open()
        }

        let workerTasks: [Task<Void, Never>] = raceURLs.enumerated().map { index, url in
            Task<Void, Never> {
                if index > 0 {
                    await staggerSignal.waitUntilOpened()
                }
                guard !Task.isCancelled else {
                    if let finalErr = await failureTracker.recordFailure(CancellationError()) {
                        raceGate.resolve(.failure(finalErr))
                    }
                    return
                }

                let norm = AnisetteServersManager.normalizeServerURLString(url.absoluteString)
                let isPrimaryCandidate = (!primaryNormalized.isEmpty && norm == primaryNormalized)
                let timeout = isPrimaryCandidate ? primaryTimeout : backupTimeout

                do {
                    let candidate = try await fetchCandidateWithAdiRescue(
                        serverURL: url,
                        timeout: timeout,
                        isPrimary: isPrimaryCandidate,
                        unattended: true,
                        strictV3Only: !isPrimaryCandidate,
                        handlerBox: handlerBox
                    )
                    raceGate.resolve(.success(candidate))
                    await staggerSignal.open()
                } catch {
                    if index == 0 {
                        await staggerSignal.open()
                    }
                    if !Task.isCancelled {
                        let nsErr = error as NSError
                        let isCancelledURL = (nsErr.domain == NSURLErrorDomain && nsErr.code == NSURLErrorCancelled)
                        if !isCancelledURL {
                            let ttl: CFAbsoluteTime? = (error is FastFailoverTimeoutError) ? 120 : nil
                            await AnisetteBadServerQuarantine.shared.markFailed(url.absoluteString, ttl: ttl)
                        }
                    }
                    if let finalErr = await failureTracker.recordFailure(error) {
                        raceGate.resolve(.failure(finalErr))
                    }
                }
            }
        }

        return try await withTaskCancellationHandler {
            let winner = try await withCheckedThrowingContinuation { (cont: CheckedContinuation<AnisettePreparedCandidate, Error>) in
                raceGate.attach(cont)
            }
            timerTask.cancel()
            Task { await staggerSignal.open() }
            for task in workerTasks {
                task.cancel()
            }
            return winner
        } onCancel: {
            raceGate.resolve(.failure(CancellationError()))
            timerTask.cancel()
            Task { await staggerSignal.open() }
            for task in workerTasks {
                task.cancel()
            }
        }
    }

    private static func fetchRemoteVerifiedFailover(
        unattended: Bool,
        handler: AnisetteServerHandler?
    ) async throws -> ALTAnisetteData {
        try Task.checkCancellation()
        let handlerBox = UncheckedHandlerBox(handler: handler)

        var triedNormalized = Set<String>()
        var lastError: Error?

        let primaryTimeout = unattended ? primaryUnattendedTimeout : manualSingleServerTimeout
        let candidateTimeout = unattended ? candidateUnattendedTimeout : manualSingleServerTimeout

        let savedStickyChampion = (UserDefaults.standard.string(forKey: Self.lastVerifiedServerDefaultsKey) ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let configuredPrimary = UserDefaults.standard.menuAnisetteURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let activeURLs = await AnisetteServersManager.shared.getActiveServerURLs()
        let initialURLString: String = {
            if !savedStickyChampion.isEmpty { return savedStickyChampion }
            if !configuredPrimary.isEmpty { return configuredPrimary }
            return activeURLs.first ?? ""
        }()
        let primaryNorm = AnisetteServersManager.normalizeServerURLString(initialURLString)

        // 1A. Unattended Sticky Champion Lane: Give Sticky Champion 2.1s head-start with its own isolated adi.pb before waking 1 backup
        if unattended {
            var raceURLs: [URL] = []
            var raceSeen = Set<String>()

            if !initialURLString.isEmpty,
               let primaryURL = URL(string: initialURLString),
               !(await AnisetteBadServerQuarantine.shared.isQuarantined(initialURLString)),
               !primaryNorm.isEmpty,
               raceSeen.insert(primaryNorm).inserted {
                raceURLs.append(primaryURL)
            }

            if !configuredPrimary.isEmpty,
               let confURL = URL(string: configuredPrimary),
               !(await AnisetteBadServerQuarantine.shared.isQuarantined(configuredPrimary)) {
                let confNorm = AnisetteServersManager.normalizeServerURLString(configuredPrimary)
                if !confNorm.isEmpty, raceSeen.insert(confNorm).inserted {
                    raceURLs.append(confURL)
                }
            }

            let emergencyRaw = await AnisetteServersManager.shared.getCachedEmergencyCandidateURLs(excluding: raceSeen)
            let prioritizedBackups = await AnisetteBadServerQuarantine.shared.prioritizeHealthy(emergencyRaw)
            for raw in prioritizedBackups where raceURLs.count < 2 {
                let norm = AnisetteServersManager.normalizeServerURLString(raw)
                if !norm.isEmpty, let url = URL(string: raw), raceSeen.insert(norm).inserted {
                    raceURLs.append(url)
                }
            }

            if !raceURLs.isEmpty {
                triedNormalized.formUnion(raceSeen)
                do {
                    let winner = try await fetchStaggeredDirectOTPRace(
                        raceURLs: raceURLs,
                        primaryNormalized: primaryNorm,
                        staggerDelay: unattendedStaggerDelay,
                        primaryTimeout: primaryTimeout,
                        backupTimeout: candidateTimeout,
                        handlerBox: handlerBox
                    )
                    if let newBlob = winner.newAdiBlob, !newBlob.isEmpty {
                        AnisetteConfigManager.shared.commitIdentity(
                            identifier: winner.identityIdentifier,
                            newAdiBlob: newBlob,
                            for: winner.serverURL
                        )
                    }
                    await AnisetteBadServerQuarantine.shared.markHealthy(winner.serverURLString)
                    await AnisetteFetchCoordinator.shared.setPendingCandidate(winner)
                    debugLog("[AnisetteProvider] Sticky Champion / Staggered OTP won by '\(winner.serverURLString)' in \(String(format: "%.0f", winner.rttMilliseconds))ms.")
                    return winner.data
                } catch is CancellationError {
                    if Task.isCancelled {
                        throw CancellationError()
                    }
                    lastError = FastFailoverTimeoutError.primaryTimedOut(primaryTimeout)
                } catch {
                    lastError = error
                    debugLog("[AnisetteProvider] Direct OTP race wave failed (\(error.localizedDescription)); trying remaining healthy servers...")
                }
            }
        } else if !initialURLString.isEmpty,
                  let primaryURL = URL(string: initialURLString),
                  !(await AnisetteBadServerQuarantine.shared.isQuarantined(initialURLString)) {
            // 1B. Manual Foreground Mode: Try Sticky Champion / Primary with per-server isolated adi.pb
            triedNormalized.insert(primaryNorm)
            do {
                let primaryCandidate = try await fetchCandidateWithAdiRescue(
                    serverURL: primaryURL,
                    timeout: primaryTimeout,
                    isPrimary: true,
                    unattended: false,
                    strictV3Only: false,
                    handlerBox: handlerBox
                )
                if let newBlob = primaryCandidate.newAdiBlob, !newBlob.isEmpty {
                    AnisetteConfigManager.shared.commitIdentity(
                        identifier: primaryCandidate.identityIdentifier,
                        newAdiBlob: newBlob,
                        for: primaryCandidate.serverURL
                    )
                }

Mục 7: Bật probe siêu tốc (0.9s) cho probeAndVerifyPool khi unattended == true và lưu newAdiBlob cô lập theo host cho ứng viên thắng cuộc
                await AnisetteBadServerQuarantine.shared.markHealthy(primaryCandidate.serverURLString)
                await AnisetteFetchCoordinator.shared.setPendingCandidate(primaryCandidate)
                debugLog("[AnisetteProvider] Primary server returned OTP: \(primaryCandidate.serverURLString)")
                return primaryCandidate.data
            } catch is CancellationError {
                if Task.isCancelled {
                    throw CancellationError()
                }
                lastError = FastFailoverTimeoutError.primaryTimedOut(primaryTimeout)
                await AnisetteBadServerQuarantine.shared.markFailed(initialURLString, ttl: 120)
            } catch {
                let nsErr = error as NSError
                let isSocketHandoffCancel = (nsErr.domain == NSURLErrorDomain && nsErr.code == NSURLErrorCancelled)
                lastError = error
                await AnisetteBadServerQuarantine.shared.markFailed(initialURLString, ttl: isSocketHandoffCancel ? 60 : nil)
            }
        }

        // 2. Fallback to remaining in-app servers
        let inAppCandidates = await AnisetteServersManager.shared.getCachedEmergencyCandidateURLs(excluding: triedNormalized)
        if !inAppCandidates.isEmpty {
            let outcome = try await probeAndVerifyPool(
                candidateURLStrings: inAppCandidates,
                alreadyTried: triedNormalized,
                timeoutPerCandidate: candidateTimeout,
                unattended: unattended,
                handlerBox: handlerBox
            )
            if let err = outcome.lastError {
                lastError = err
            }
            if let rescued = outcome.rescuedData {
                return rescued
            }
        }

        throw lastError ?? AnisetteError.noServersConfigured
    }

    private static func probeAndVerifyPool(
        candidateURLStrings: [String],
        alreadyTried: Set<String>,
        timeoutPerCandidate: TimeInterval,
        unattended: Bool,
        handlerBox: UncheckedHandlerBox
    ) async throws -> PoolVerificationOutcome {
        try Task.checkCancellation()

        var tried = alreadyTried
        var adiRejected: [String] = []
        var latestError: Error?

        let orderedToTry: [String]
        if let cachedRanked = await AnisetteFetchCoordinator.shared.getValidRankedPool() {
            orderedToTry = await AnisetteBadServerQuarantine.shared.prioritizeHealthy(cachedRanked)
        } else {
            let prioritizedPool = await AnisetteBadServerQuarantine.shared.prioritizeHealthy(candidateURLStrings)
            let ranked = await probeAndRankCandidates(
                prioritizedPool,
                graceAfterEnoughTier1: unattended ? 0.15 : 0.25,
                hardProbeTimeout: unattended ? 0.9 : 1.5
            )
            await AnisetteFetchCoordinator.shared.storeRankedPool(ranked)
            orderedToTry = ranked
        }

        for candidateString in orderedToTry {
            try Task.checkCancellation()
            let norm = AnisetteServersManager.normalizeServerURLString(candidateString)
            guard !norm.isEmpty,
                  tried.insert(norm).inserted,
                  let candidateURL = URL(string: candidateString) else {
                continue
            }

            let serverSnapshot = AnisetteConfigManager.shared.currentIdentitySnapshot(for: candidateURL)
            let isInitialProvision = (serverSnapshot.adiBlob == nil)
            let effectiveTimeout = isInitialProvision ? max(timeoutPerCandidate, 3.6) : timeoutPerCandidate
            let start = CFAbsoluteTimeGetCurrent()
            do {
                let result = try await fetchSingleServerWithHardTimeout(
                    serverURL: candidateURL,
                    timeout: effectiveTimeout,
                    isPrimary: false,
                    unattended: unattended,
                    strictV3Only: unattended,
                    handlerBox: handlerBox,
                    identityOverride: serverSnapshot
                )
                let rtt = (CFAbsoluteTimeGetCurrent() - start) * 1000.0
                let pending = AnisettePreparedCandidate(
                    serverURL: result.serverURL,
                    data: result.data,
                    identityIdentifier: serverSnapshot.identifier,
                    newAdiBlob: result.newAdiBlob,
                    isFreshProvision: isInitialProvision,
                    rttMilliseconds: rtt
                )
                if let newBlob = result.newAdiBlob, !newBlob.isEmpty {
                    AnisetteConfigManager.shared.commitIdentity(
                        identifier: serverSnapshot.identifier,
                        newAdiBlob: newBlob,
                        for: result.serverURL
                    )
                }
                // Hold in RAM without promoting to default until Apple approves a real installed App ID!
                await AnisetteFetchCoordinator.shared.setPendingCandidate(pending)

Mục 8: Lưu newAdiBlob cô lập theo host ở nhánh rescued ngay bên dưới trong probeAndVerifyPool
                debugLog("[AnisetteProvider] Picked fastest Tier-1 candidate '\(result.serverURL.absoluteString)' (\(String(format: "%.0f", rtt))ms) -> awaiting Apple App-ID verification.")
                return PoolVerificationOutcome(
                    rescuedData: result.data,
                    triedNormalized: tried,
                    adiRejectedServers: adiRejected,
                    lastError: latestError
                )
            } catch is CancellationError {
                if Task.isCancelled {
                    throw CancellationError()
                }
                let timeoutErr = FastFailoverTimeoutError.candidateTimedOut(candidateURL.host ?? candidateString, effectiveTimeout)
                latestError = timeoutErr
                await AnisetteBadServerQuarantine.shared.markFailed(candidateString, ttl: 120)
                debugLog("[AnisetteProvider] Candidate '\(candidateString)' sub-task interrupted/timed out; trying next ranked server...")
                continue
            } catch {
                // If this server's own stored adi.pb expired (-45061), re-provision cleanly using the stable device UUID!
                if !isInitialProvision && isAdiProvisionError(error) {
                    adiRejected.append(candidateString)
                    AnisetteConfigManager.shared.invalidateAdiBlob(for: candidateURL)
                    if let rescued = try? await fetchSingleServerWithHardTimeout(
                        serverURL: candidateURL,
                        timeout: max(timeoutPerCandidate, 3.6),
                        isPrimary: false,
                        unattended: unattended,
                        strictV3Only: unattended,
                        handlerBox: handlerBox,
                        identityOverride: (serverSnapshot.identifier, nil)
                    ) {
                        let totalRtt = (CFAbsoluteTimeGetCurrent() - start) * 1000.0
                        let pending = AnisettePreparedCandidate(
                            serverURL: rescued.serverURL,
                            data: rescued.data,
                            identityIdentifier: serverSnapshot.identifier,
                            newAdiBlob: rescued.newAdiBlob,
                            isFreshProvision: true,
                            rttMilliseconds: totalRtt
                        )
                        if let newBlob = rescued.newAdiBlob, !newBlob.isEmpty {
                            AnisetteConfigManager.shared.commitIdentity(
                                identifier: serverSnapshot.identifier,
                                newAdiBlob: newBlob,
                                for: rescued.serverURL,
                                clearExistingBlobIfNil: true
                            )
                        }
                        await AnisetteFetchCoordinator.shared.setPendingCandidate(pending)
                        debugLog("[AnisetteProvider] Fastest Tier-1 candidate '\(rescued.serverURL.absoluteString)' re-provisioned clean adi.pb (\(String(format: "%.0f", totalRtt))ms) -> awaiting Apple App-ID verification.")
                        return PoolVerificationOutcome(
                            rescuedData: rescued.data,
                            triedNormalized: tried,
                            adiRejectedServers: adiRejected,
                            lastError: latestError
                        )
                    }
                }

                latestError = error
                await AnisetteBadServerQuarantine.shared.markFailed(candidateString)
                debugLog("[AnisetteProvider] Candidate '\(candidateString)' failed OTP fetch (\(error.localizedDescription)) -> quarantined, trying next ranked server...")
            }
        }

        return PoolVerificationOutcome(
            rescuedData: nil,
            triedNormalized: tried,
            adiRejectedServers: adiRejected,
            lastError: latestError
        )
    }

    // MARK: - Parallel Reachability Ranker (In-App Servers Only, Tier 1 V3 Fastest First)

    private static func probeAndRankCandidates(
        _ urls: [String],
        graceAfterEnoughTier1: TimeInterval,
        hardProbeTimeout: TimeInterval
    ) async -> [String] {
        guard !urls.isEmpty else { return [] }

        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = hardProbeTimeout
        config.timeoutIntervalForResource = hardProbeTimeout
        config.waitsForConnectivity = false
        config.httpMaximumConnectionsPerHost = 2
        let session = URLSession(configuration: config)
        defer { session.finishTasksAndInvalidate() }

        let cappedCandidates = Array(urls.prefix(20))
        let overflowTail = Array(urls.dropFirst(20))
        let collector = ParallelProbeCollector(
            totalCount: cappedCandidates.count,
            minTier1ForEarlyRelease: 8
        )

        let probeTasks: [Task<Void, Never>] = cappedCandidates.map { urlString in
            Task {
                let outcome = await probeSingleCandidate(urlString, session: session, timeout: hardProbeTimeout)
                await collector.record(originalURL: urlString, outcome: outcome)
            }
        }

        let hardCeilingTask = Task {
            try? await Task.sleep(nanoseconds: UInt64(hardProbeTimeout * 1_000_000_000))
            await collector.forceReleaseWaiters()
        }

        await collector.waitForEnoughCandidatesOrAllDone()
        if !Task.isCancelled {
            try? await Task.sleep(nanoseconds: UInt64(graceAfterEnoughTier1 * 1_000_000_000))
        }

        hardCeilingTask.cancel()
        for task in probeTasks {
            task.cancel()
        }

        let ordered = await collector.orderedCandidatesPreservingAll(from: cappedCandidates) + overflowTail
        if !ordered.isEmpty {
            debugLog("[AnisetteProvider] Ranked \(ordered.count) in-app server(s). Top Tier-1 fastest candidate: \(ordered.first ?? "")")
        }
        return ordered
    }

    private static func probeSingleCandidate(
        _ baseURLString: String,
        session: URLSession,
        timeout: TimeInterval
    ) async -> ProbedCandidate? {
        let trimmed = baseURLString.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanBase = trimmed.hasSuffix("/") ? String(trimmed.dropLast()) : trimmed
        guard let v3ClientInfoURL = URL(string: cleanBase + "/v3/client_info"),
              let rootURL = URL(string: cleanBase) else {
            return nil
        }

        let start = CFAbsoluteTimeGetCurrent()

        var v3Req = URLRequest(url: v3ClientInfoURL)
        v3Req.httpMethod = "GET"
        v3Req.timeoutInterval = timeout
        v3Req.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        v3Req.setValue("application/json", forHTTPHeaderField: "Accept")

        do {
            let (data, response) = try await session.data(for: v3Req)
            let rtt = (CFAbsoluteTimeGetCurrent() - start) * 1000.0
            guard let http = response as? HTTPURLResponse else { return nil }

            if (200...299).contains(http.statusCode),
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               (json["client_info"] != nil || json["user_agent"] != nil || json["X-Apple-I-MD"] != nil) {
                return ProbedCandidate(urlString: trimmed, tier: 1, rttMilliseconds: rtt)
            }

            if http.statusCode >= 500 {
                return ProbedCandidate(urlString: trimmed, tier: 3, rttMilliseconds: rtt + 50_000)
            }

            let remaining = max(0.45, timeout - (rtt / 1000.0))
            var v1Req = URLRequest(url: rootURL)
            v1Req.httpMethod = "GET"
            v1Req.timeoutInterval = remaining
            v1Req.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
            if let (v1Data, v1Resp) = try? await session.data(for: v1Req),
               let v1Http = v1Resp as? HTTPURLResponse {
                let totalRtt = (CFAbsoluteTimeGetCurrent() - start) * 1000.0
                if (200...299).contains(v1Http.statusCode),
                   let v1Json = try? JSONSerialization.jsonObject(with: v1Data) as? [String: Any],
                   v1Json["X-Apple-I-MD"] != nil {
                    // Never rank outdated V1 in Tier 1 above V3 servers (V1 causes Apple GSA -22410)
                    return ProbedCandidate(urlString: trimmed, tier: 2, rttMilliseconds: totalRtt + 15_000)
                }
                if v1Http.statusCode >= 500 {
                    return ProbedCandidate(urlString: trimmed, tier: 3, rttMilliseconds: totalRtt + 50_000)
                }
            }

            return ProbedCandidate(urlString: trimmed, tier: 2, rttMilliseconds: rtt)
        } catch {
            return nil
        }
    }

    // MARK: - Hard Wall-Clock Bounded SideSign Fetch + Genuine OTP Header Inspection

    private static func fetchSingleServerWithHardTimeout(
        serverURL: URL,
        timeout: TimeInterval,
        isPrimary: Bool,
        unattended: Bool,
        strictV3Only: Bool = false,
        handlerBox: UncheckedHandlerBox,
        identityOverride: (identifier: UUID, adiBlob: Data?)
    ) async throws -> SingleServerFetchResult {
        try Task.checkCancellation()

        let identifier = identityOverride.identifier
        let existingBlob = identityOverride.adiBlob
        let headers = await AnisetteConfigManager.shared.makeRequestHeaders()
        let gate = SingleResumeGate<SingleServerFetchResult>()

        let workerTask = Task<Void, Never> {
            do {
                let provider = SideSign.AnisetteDataManager.shared
                let (anisetteData, newAdiBlob) = try await provider.fetchAnisetteDataWithFailover(
                    servers: [serverURL],
                    startIndex: 0,
                    identifier: identifier,
                    existingAdiBlob: existingBlob,
                    headers: headers,
                    onError: { error in
                        if let anisetteError = error as? SideSign.AnisetteError,
                           case .outdatedV1Server(let v1URL, _) = anisetteError {
                            // Never auto-approve outdated V1 servers in unattended/Shortcut mode or strict V3 harvests
                            if strictV3Only || unattended {
                                return false
                            }
                            if UserDefaults.standard.defaultServerURL == v1URL.absoluteString {
                                return true
                            }
                            if let handler = handlerBox.handler {
                                let shouldContinue = try await handler.warnOutdatedAnisetteServer()
                                if shouldContinue {
                                    UserDefaults.standard.defaultServerURL = v1URL.absoluteString
                                }
                                return shouldContinue
                            }
                        }
                        return false
                    },
                    onSuccess: { _ in }
                )

                guard isGenuineAnisetteData(anisetteData) else {
                    throw AnisettePayloadValidationError.emptyOTPHeaders(serverURL.host ?? serverURL.absoluteString)
                }

                gate.resolve(.success(SingleServerFetchResult(
                    data: anisetteData,
                    newAdiBlob: newAdiBlob,
                    serverURL: serverURL
                )))
            } catch {
                gate.resolve(.failure(error))
            }
        }

        let timeoutTask = Task<Void, Never> {
            do {
                try await Task.sleep(nanoseconds: UInt64(timeout * 1_000_000_000))
                let err: FastFailoverTimeoutError = isPrimary
                    ? .primaryTimedOut(timeout)
                    : .candidateTimedOut(serverURL.host ?? serverURL.absoluteString, timeout)
                // Bắt buộc chốt cổng Timeout TRƯỚC khi gọi workerTask.cancel() để tránh workerTask ném CancellationError cướp cổng!
                gate.resolve(.failure(err))
                workerTask.cancel()
            } catch {}
        }

        return try await withTaskCancellationHandler {
            let outcome = try await withCheckedThrowingContinuation { (cont: CheckedContinuation<SingleServerFetchResult, Error>) in
                gate.attach(cont)
            }
            timeoutTask.cancel()
            workerTask.cancel()
            return outcome
        } onCancel: {
            gate.resolve(.failure(CancellationError()))
            workerTask.cancel()
            timeoutTask.cancel()
        }
    }

    private static func isGenuineAnisetteData(_ data: ALTAnisetteData) -> Bool {
        // 1. Check Objective-C properties safely if ALTAnisetteData bridges as NSObject
        if let nsObj = (data as Any) as? NSObject {
            let otpSel = NSSelectorFromString("oneTimePassword")
            if nsObj.responds(to: otpSel) {
                if let otp = nsObj.perform(otpSel)?.takeUnretainedValue() as? String {
                    if otp.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        return false
                    }
                } else {
                    return false
                }
            }
            let midSel = NSSelectorFromString("machineID")
            if nsObj.responds(to: midSel) {
                if let mid = nsObj.perform(midSel)?.takeUnretainedValue() as? String {
                    if mid.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        return false
                    }
                } else {
                    return false
                }
            }
        }

        // 2. Check Swift Mirror stored properties if ALTAnisetteData is a native Swift struct/class
        let mirror = Mirror(reflecting: data)
        for child in mirror.children {
            guard let label = child.label else { continue }
            if label == "oneTimePassword" || label == "machineID" {
                if let str = child.value as? String,
                   str.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    return false
                }
            }
        }
        return true
    }

    private static func isAdiProvisionError(_ error: Error) -> Bool {
        let lower = "\(error.localizedDescription) \(String(describing: error))".lowercased()
        return lower.contains("-45061")
            || lower.contains("not provisioned")
            || lower.contains("adiexception")
            || lower.contains("provision.adi")
    }
}