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

private actor ParallelBulletCollector {
    private var bullets: [AnisettePreparedCandidate] = []
    private var completedCount: Int = 0
    private let totalCount: Int
    private let targetCount: Int
    private var waitContinuation: CheckedContinuation<Void, Never>?
    private var didRelease = false

    init(totalCount: Int, targetCount: Int) {
        self.totalCount = totalCount
        self.targetCount = max(1, min(targetCount, max(1, totalCount)))
    }

    func record(_ candidate: AnisettePreparedCandidate?) {
        completedCount += 1
        if let candidate {
            bullets.append(candidate)
        }
        if !didRelease, (completedCount >= totalCount || bullets.count >= targetCount) {
            didRelease = true
            let cont = waitContinuation
            waitContinuation = nil
            cont?.resume()
        }
    }

    func waitUntilTargetOrAllDone() async {
        if didRelease || completedCount >= totalCount || bullets.count >= targetCount {
            return
        }
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            if didRelease || completedCount >= totalCount || bullets.count >= targetCount {
                cont.resume()
            } else {
                waitContinuation = cont
            }
        }
    }

    func forceRelease() {
        didRelease = true
        let cont = waitContinuation
        waitContinuation = nil
        cont?.resume()
    }

    func sortedCandidates(limit: Int) -> [AnisettePreparedCandidate] {
        let sorted = bullets.sorted { a, b in
            if a.isFreshProvision != b.isFreshProvision {
                return !a.isFreshProvision
            }
            return a.rttMilliseconds < b.rttMilliseconds
        }
        return Array(sorted.prefix(limit))
    }
}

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

public struct AnisetteFailoverExhaustedError: LocalizedError, Sendable {
    public let underlyingError: Error

    public init(underlyingError: Error) {
        self.underlyingError = underlyingError
    }

    public var errorDescription: String? {
        return underlyingError.localizedDescription
    }
}

/// Strictly serializes every call into `SideSign.AnisetteDataManager.shared` so two servers
/// can NEVER mutate SideSign's internal state or `adi.pb` file concurrently.
private actor SideSignSerialGate {
    static let shared = SideSignSerialGate()

    private var isBusy = false
    private var waiters: [CheckedContinuation<Void, Never>] = []

    private func acquire() async {
        if !isBusy {
            isBusy = true
            return
        }
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            if !isBusy {
                isBusy = true
                cont.resume()
            } else {
                waiters.append(cont)
            }
        }
    }

    private func release() {
        if !waiters.isEmpty {
            let next = waiters.removeFirst()
            next.resume()
        } else {
            isBusy = false
        }
    }

    func withExclusiveAccess<T: Sendable>(_ operation: @Sendable () async throws -> T) async rethrows -> T {
        await acquire()
        defer { release() }
        return try await operation()
    }
}

/// Background Scout running on its own lightweight URLSession at t = 0.95s:
/// Sweeps backups in rolling waves of 3 (#2,#3,#4 -> #5,#6,#7 -> ...) and stops immediately
/// as soon as ONE live V3 server responds so cellular 4G bandwidth stays completely uncongested.
private actor RollingBackupScout {
    private var orderedBackups: [String]
    private var started = false
    private var winnerURLString: String?
    private var scoutTask: Task<String?, Never>?

    init(orderedBackups: [String]) {
        self.orderedBackups = orderedBackups
    }

    func launchAfterDelay(nanoseconds: UInt64) {
        guard !started, !orderedBackups.isEmpty else { return }
        started = true
        let candidates = orderedBackups
        scoutTask = Task<String?, Never> {
            if nanoseconds > 0 {
                do {
                    try await Task.sleep(nanoseconds: nanoseconds)
                } catch {
                    return nil
                }
            }
            guard !Task.isCancelled else { return nil }
            let found = await Self.sweepRollingWaves(candidates: candidates, waveSize: 3, waveTimeout: 0.95)
            await self.storeWinner(found)
            return found
        }
    }

    private func storeWinner(_ url: String?) {
        if let url, winnerURLString == nil {
            winnerURLString = url
        }
    }

    func cancel() {
        scoutTask?.cancel()
        scoutTask = nil
    }

    func awaitBestBackup(maxAdditionalWait: TimeInterval = 0.85) async -> String? {
        if let existing = winnerURLString {
            return existing
        }
        if !started {
            launchAfterDelay(nanoseconds: 0)
        }
        guard let task = scoutTask else { return nil }

        let gate = SingleResumeGate<String?>()
        let waitTask = Task<Void, Never> {
            let res = await task.value
            gate.resolve(.success(res))
        }
        let timerTask = Task<Void, Never> {
            try? await Task.sleep(nanoseconds: UInt64(max(0.15, maxAdditionalWait) * 1_000_000_000))
            gate.resolve(.success(nil))
        }
        let resolved = try? await withCheckedThrowingContinuation { (cont: CheckedContinuation<String?, Error>) in
            gate.attach(cont)
        }
        waitTask.cancel()
        timerTask.cancel()
        return resolved ?? winnerURLString
    }

    private static func sweepRollingWaves(
        candidates: [String],
        waveSize: Int,
        waveTimeout: TimeInterval
    ) async -> String? {
        guard !candidates.isEmpty else { return nil }
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = waveTimeout
        config.timeoutIntervalForResource = waveTimeout
        config.waitsForConnectivity = false
        config.httpMaximumConnectionsPerHost = 1
        let session = URLSession(configuration: config)
        defer { session.finishTasksAndInvalidate() }

        var index = 0
        let step = max(1, waveSize)
        while index < candidates.count && !Task.isCancelled {
            let end = min(candidates.count, index + step)
            let wave = Array(candidates[index..<end])
            if let winner = await probeWaveFirstV3Winner(wave: wave, session: session, timeout: waveTimeout) {
                debugLog("[AnisetteProvider] Scout found live V3 backup '\(winner)' -> stopping further pings immediately!")
                return winner
            }
            index = end
        }
        return nil
    }

    private static func probeWaveFirstV3Winner(
        wave: [String],
        session: URLSession,
        timeout: TimeInterval
    ) async -> String? {
        guard !wave.isEmpty else { return nil }
        return await withTaskGroup(of: String?.self) { group in
            for raw in wave {
                group.addTask {
                    guard !Task.isCancelled else { return nil }
                    let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                    let cleanBase = trimmed.hasSuffix("/") ? String(trimmed.dropLast()) : trimmed
                    guard let v3URL = URL(string: cleanBase + "/v3/client_info") else { return nil }

                    var req = URLRequest(url: v3URL)
                    req.httpMethod = "GET"
                    req.timeoutInterval = timeout
                    req.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
                    req.setValue("application/json", forHTTPHeaderField: "Accept")

                    do {
                        let (data, resp) = try await session.data(for: req)
                        guard let http = resp as? HTTPURLResponse,
                              (200...299).contains(http.statusCode),
                              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                              (json["client_info"] != nil || json["user_agent"] != nil || json["X-Apple-I-MD"] != nil) else {
                            return nil
                        }
                        return trimmed
                    } catch {
                        return nil
                    }
                }
            }

            for await candidate in group {
                if let valid = candidate {
                    group.cancelAll()
                    return valid
                }
            }
            return nil
        }
    }
}

private actor DaytimeAdiPrebakeCoordinator {
    static let shared = DaytimeAdiPrebakeCoordinator()

    private var isPrebaking = false
    private var lastFullPrebakeTimestamp: CFAbsoluteTime = 0
    private let minIntervalBetweenSweeps: CFAbsoluteTime = 900.0 // 15 minutes

    func beginIfEligible(force: Bool) -> Bool {
        guard !isPrebaking else { return false }
        let now = CFAbsoluteTimeGetCurrent()
        if !force && lastFullPrebakeTimestamp > 0 && (now - lastFullPrebakeTimestamp) < minIntervalBetweenSweeps {
            return false
        }
        isPrebaking = true
        return true
    }

    func finish(completedAll: Bool) {
        isPrebaking = false
        if completedAll {
            lastFullPrebakeTimestamp = CFAbsoluteTimeGetCurrent()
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
}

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
    private static let primaryUnattendedProvisionedTimeout: TimeInterval = 2.8
    private static let primaryUnattendedColdProvisionTimeout: TimeInterval = 5.0
    private static let candidateUnattendedProvisionedTimeout: TimeInterval = 2.8
    private static let candidateUnattendedColdProvisionTimeout: TimeInterval = 5.0
    private static let unattendedScoutDelayNanoseconds: UInt64 = 950_000_000 // 0.95s
    private static let manualSingleServerTimeout: TimeInterval = 4.8

    static func invalidateHotCache() async {
        await AnisetteFetchCoordinator.shared.invalidateCache()
    }

    static func isAlreadyFailoverHandledError(_ error: Error) -> Bool {
        if error is AnisetteFailoverExhaustedError || error is FastFailoverTimeoutError || error is AnisettePayloadValidationError || error is SideSign.AnisetteError {
            return true
        }
        return isAppleAnisetteRejectionError(error)
    }

    /// Daytime Pre-Baker & 3-Day Health Maintainer:
    /// Runs ONLY when the user opens the app in foreground (never during 5 AM unattended Shortcuts):
    /// 1) Missing `adi.pb` -> provisions a fresh isolated compartment.
    /// 2) `adi.pb` older than 3 days -> runs a 1-roundtrip warm OTP check:
    ///    - If healthy: keeps the trusted long-lived `adi.pb` and extends its 3-day health timestamp.
    ///    - If broken/rejected (`-45061` or invalid OTP): automatically regenerates a fresh `adi.pb`.
    static func prebakeIdentitiesForAllAliveServersInForeground(force: Bool = false) async {
        guard !UserDefaults.standard.useOnDeviceAnisette else { return }
        guard !(await isRunningUnattendedOrBackground()) else { return }
        guard await DaytimeAdiPrebakeCoordinator.shared.beginIfEligible(force: force) else { return }

        var finishedCleanly = false
        defer {
            Task {
                await DaytimeAdiPrebakeCoordinator.shared.finish(completedAll: finishedCleanly)
            }
        }

        // Let main UI finish rendering smoothly for 2.0s after opening the app
        if !force {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            if Task.isCancelled {
                return
            }
            if await isRunningUnattendedOrBackground() {
                return
            }
        }

        AnisetteBackgroundFileProtection.relaxSideStoreIdentityDirectories()
        let allCandidates = await AnisetteServersManager.shared.getAllCandidateServerURLsForPrebaking()
        guard !allCandidates.isEmpty else {
            finishedCleanly = true
            return
        }

        let maxAdiAge = AnisetteConfigManager.defaultAdiHealthCheckIntervalSeconds
        var targetsToMaintain: [(url: String, hasExistingBlob: Bool)] = []
        for rawURL in allCandidates {
            let status = AnisetteConfigManager.shared.needsForegroundAdiMaintenance(
                forServerURL: rawURL,
                maxAgeSeconds: maxAdiAge
            )
            if force || status.needsAction {
                targetsToMaintain.append((rawURL, status.hasExistingBlob))
            }
        }

        guard !targetsToMaintain.isEmpty else {
            finishedCleanly = true
            return
        }

        let missingCount = targetsToMaintain.filter { !$0.hasExistingBlob }.count
        let staleCount = targetsToMaintain.count - missingCount
        debugLog("[AnisetteProvider] Foreground ADI Maintenance: \(missingCount) missing + \(staleCount) older than 3d to verify...")

        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 2.2
        config.timeoutIntervalForResource = 2.2
        config.waitsForConnectivity = false
        config.httpMaximumConnectionsPerHost = 2
        let pingSession = URLSession(configuration: config)
        defer { pingSession.finishTasksAndInvalidate() }

        // Probe V3 liveness in gentle waves of 4 so offline servers are skipped quickly
        var aliveTargets: [(url: String, hasExistingBlob: Bool, rtt: Double)] = []
        var waveStart = 0
        let waveSize = 4
        while waveStart < targetsToMaintain.count {
            if Task.isCancelled {
                return
            }
            if await isRunningUnattendedOrBackground() {
                return
            }
            let waveEnd = min(targetsToMaintain.count, waveStart + waveSize)
            let slice = Array(targetsToMaintain[waveStart..<waveEnd])
            let waveAlive = await withTaskGroup(of: (String, Bool, ProbedCandidate?)?.self) { group in
                for item in slice {
                    group.addTask {
                        guard !Task.isCancelled else { return nil }
                        let probe = await AnisetteProvider.probeSingleCandidate(
                            item.url,
                            session: pingSession,
                            timeout: 2.0
                        )
                        return (item.url, item.hasExistingBlob, probe)
                    }
                }
                var collected: [(url: String, hasExistingBlob: Bool, rtt: Double)] = []
                for await result in group {
                    if let (url, hasBlob, maybeProbe) = result,
                       let probe = maybeProbe,
                       probe.tier == 1 {
                        collected.append((url, hasBlob, probe.rttMilliseconds))
                    }
                }
                return collected
            }
            aliveTargets.append(contentsOf: waveAlive)
            waveStart = waveEnd
        }

        guard !aliveTargets.isEmpty else {
            finishedCleanly = true
            return
        }

        let activePrimaryURL = UserDefaults.standard.menuAnisetteURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let activePrimaryNorm = AnisetteServersManager.normalizeServerURLString(activePrimaryURL)

        // Prioritize active primary first, then fastest RTT servers
        aliveTargets.sort { lhs, rhs in
            let lPrimary = (!activePrimaryNorm.isEmpty && AnisetteServersManager.normalizeServerURLString(lhs.url) == activePrimaryNorm)
            let rPrimary = (!activePrimaryNorm.isEmpty && AnisetteServersManager.normalizeServerURLString(rhs.url) == activePrimaryNorm)
            if lPrimary != rPrimary { return lPrimary }
            return lhs.rtt < rhs.rtt
        }

        var newlyBakedCount = 0
        var verifiedHealthyCount = 0
        var regeneratedStaleCount = 0

        for target in aliveTargets {
            if Task.isCancelled {
                return
            }
            if await isRunningUnattendedOrBackground() {
                return
            }
            let rawURL = target.url
            guard let serverURL = URL(string: rawURL) else { continue }

            let serverNorm = AnisetteServersManager.normalizeServerURLString(rawURL)
            let isCurrentPrimary = (!activePrimaryNorm.isEmpty && serverNorm == activePrimaryNorm)
            let snapshot = AnisetteConfigManager.shared.identitySnapshot(
                forServerURL: rawURL,
                activateAsCurrent: isCurrentPrimary
            )

            if target.hasExistingBlob, snapshot.adiBlob != nil {
                // Case 1: Existing adi.pb is >= 3 days old -> run fast 1-roundtrip warm OTP check first
                var didHitGSAProvision = false
                do {
                    let res = try await fetchSingleServerWithHardTimeout(
                        serverURL: serverURL,
                        timeout: 3.6,
                        isPrimary: isCurrentPrimary,
                        unattended: false,
                        strictV3Only: true,
                        handlerBox: UncheckedHandlerBox(handler: nil),
                        identityOverride: snapshot
                    )
                    if let blob = res.newAdiBlob ?? snapshot.adiBlob {
                        AnisetteConfigManager.shared.commitIdentity(
                            forServerURL: rawURL,
                            identifier: snapshot.identifier,
                            newAdiBlob: blob,
                            clearExistingBlobIfNil: false,
                            syncAsActiveLegacySlot: isCurrentPrimary
                        )
                    }
                    AnisetteConfigManager.shared.markServerAdiHealthChecked(rawURL)
                    await AnisetteBadServerQuarantine.shared.markHealthy(rawURL)
                    verifiedHealthyCount += 1
                    debugLog("[AnisetteProvider] 3d ADI Health Check: '\(rawURL)' still healthy -> preserved trusted adi.pb.")
                } catch {
                    // Only wipe & recreate adi.pb if the server/Apple rejected the ADI state (-45061 or empty OTP)
                    if isAdiProvisionError(error) || (error is AnisettePayloadValidationError) {
                        didHitGSAProvision = true
                        let freshID = UUID()
                        do {
                            let rescued = try await fetchSingleServerWithHardTimeout(
                                serverURL: serverURL,
                                timeout: 5.5,
                                isPrimary: isCurrentPrimary,
                                unattended: false,
                                strictV3Only: true,
                                handlerBox: UncheckedHandlerBox(handler: nil),
                                identityOverride: (freshID, nil)
                            )
                            if let freshBlob = rescued.newAdiBlob {
                                AnisetteConfigManager.shared.commitIdentity(
                                    forServerURL: rawURL,
                                    identifier: freshID,
                                    newAdiBlob: freshBlob,
                                    clearExistingBlobIfNil: true,
                                    syncAsActiveLegacySlot: isCurrentPrimary
                                )
                                AnisetteConfigManager.shared.markServerAdiHealthChecked(rawURL)
                                await AnisetteBadServerQuarantine.shared.markHealthy(rawURL)
                                regeneratedStaleCount += 1
                                debugLog("[AnisetteProvider] 3d ADI Health Check: Recreated broken adi.pb for '\(rawURL)'.")
                            }
                        } catch {
                            debugLog("[AnisetteProvider] 3d ADI Health Check: Re-provision failed for '\(rawURL)': \(error.localizedDescription)")
                        }
                    } else {
                        debugLog("[AnisetteProvider] 3d ADI Health Check: Transient error on '\(rawURL)' (kept existing adi.pb): \(error.localizedDescription)")
                    }
                }

                AnisetteBackgroundFileProtection.relaxSideStoreIdentityDirectories()
                // Warm OTP check only needs 0.25s pause; full GSA re-provision pauses 1.2s
                let pauseNs: UInt64 = didHitGSAProvision ? 1_200_000_000 : 250_000_000
                try? await Task.sleep(nanoseconds: pauseNs)
            } else {
                // Case 2: Missing adi.pb -> provision a brand-new isolated compartment
                do {
                    let res = try await fetchSingleServerWithHardTimeout(
                        serverURL: serverURL,
                        timeout: 5.5,
                        isPrimary: isCurrentPrimary,
                        unattended: false,
                        strictV3Only: true,
                        handlerBox: UncheckedHandlerBox(handler: nil),
                        identityOverride: snapshot
                    )
                    if let blob = res.newAdiBlob ?? snapshot.adiBlob {
                        AnisetteConfigManager.shared.commitIdentity(
                            forServerURL: rawURL,
                            identifier: snapshot.identifier,
                            newAdiBlob: blob,
                            clearExistingBlobIfNil: false,
                            syncAsActiveLegacySlot: isCurrentPrimary
                        )
                        AnisetteConfigManager.shared.markServerAdiHealthChecked(rawURL)
                        await AnisetteBadServerQuarantine.shared.markHealthy(rawURL)
                        newlyBakedCount += 1
                        debugLog("[AnisetteProvider] Daytime Pre-Bake: Stored isolated adi.pb for '\(rawURL)' (\(newlyBakedCount) baked).")
                    }
                } catch {
                    debugLog("[AnisetteProvider] Daytime Pre-Bake skipped '\(rawURL)': \(error.localizedDescription)")
                }

                AnisetteBackgroundFileProtection.relaxSideStoreIdentityDirectories()
                // Gentle 1.2s spacing so Apple GSA never rate-limits cold provisioning
                try? await Task.sleep(nanoseconds: 1_200_000_000)
            }
        }

        // Restore active primary server's slot into legacy Keychain/Vault pointer when finished
        if !activePrimaryURL.isEmpty {
            _ = AnisetteConfigManager.shared.identitySnapshot(forServerURL: activePrimaryURL, activateAsCurrent: true)
        }
        AnisetteBackgroundFileProtection.relaxSideStoreIdentityDirectories()
        debugLog("[AnisetteProvider] Foreground ADI Maintenance finished: \(verifiedHealthyCount) verified, \(regeneratedStaleCount) recreated, \(newlyBakedCount) newly baked.")
        finishedCleanly = true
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
        if let wrapped = error as? AnisetteFailoverExhaustedError {
            return isAppleAnisetteRejectionError(wrapped.underlyingError)
        }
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

    static func quarantineAppleRejectedServer(_ urlString: String? = nil, ttl: CFAbsoluteTime = 1_800) async {
        let resolved: String
        if let explicit = urlString?.trimmingCharacters(in: .whitespacesAndNewlines), !explicit.isEmpty {
            resolved = explicit
        } else if let last = await AnisetteFetchCoordinator.shared.getLastServerURL(), !last.isEmpty {
            resolved = last
        } else {
            resolved = UserDefaults.standard.menuAnisetteURL.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        await AnisetteFetchCoordinator.shared.invalidateCache(clearRankedPool: false)
        guard !resolved.isEmpty else { return }
        // Deprioritize temporarily WITHOUT deleting its precious adi.pb compartment!
        AnisetteConfigManager.shared.markServerAppleCooldown(resolved, durationSeconds: ttl)
        await AnisetteBadServerQuarantine.shared.markFailed(resolved, ttl: ttl)
        debugLog("[AnisetteProvider] Deprioritized Apple-rejected server '\(resolved)' for \(Int(ttl / 60))m (isolated adi.pb preserved).")
    }

    static func stagePreparedCandidateForNextFetch(_ candidate: AnisettePreparedCandidate) async {
        await AnisetteFetchCoordinator.shared.stageCandidate(candidate)
    }

    static func commitAppleVerifiedCandidate(_ candidate: AnisettePreparedCandidate) async {
        AnisetteConfigManager.shared.commitIdentity(
            forServerURL: candidate.serverURLString,
            identifier: candidate.identityIdentifier,
            newAdiBlob: candidate.newAdiBlob,
            clearExistingBlobIfNil: false,
            syncAsActiveLegacySlot: true
        )
        AnisetteConfigManager.shared.markServerAppleVerified(candidate.serverURLString)
        AnisetteBackgroundFileProtection.relaxSideStoreIdentityDirectories()
        await AnisetteBadServerQuarantine.shared.markHealthy(candidate.serverURLString)
        await AnisetteServersManager.shared.promoteWorkingServerAsCurrent(candidate.serverURLString)
        UserDefaults.standard.menuAnisetteURL = candidate.serverURLString
        _ = await AnisetteFetchCoordinator.shared.consumePendingCandidate()
        await AnisetteFetchCoordinator.shared.clearStagedCandidateOnly()
        await AnisetteFetchCoordinator.shared.storeHotCache(candidate.data, serverURLString: candidate.serverURLString)
        debugLog("[AnisetteProvider] Apple approved installed App ID using V3 server '\(candidate.serverURLString)' (\(String(format: "%.0f", candidate.rttMilliseconds))ms) -> locked as primary!")
    }

    /// Called ONLY after Apple Developer portal approves a real installed App's Bundle ID request.
    /// Commits any pending RAM-provisioned ADI identity and promotes the winning server as default.
    static func confirmDispatchedServerApprovedByApple() async {
        if let pending = await AnisetteFetchCoordinator.shared.consumePendingCandidate() {
            await commitAppleVerifiedCandidate(pending)
            return
        }
        guard !UserDefaults.standard.useOnDeviceAnisette else { return }
        if let lastURL = await AnisetteFetchCoordinator.shared.getLastServerURL(), !lastURL.isEmpty {
            AnisetteConfigManager.shared.markServerAppleVerified(lastURL)
            await AnisetteBadServerQuarantine.shared.markHealthy(lastURL)
            await AnisetteServersManager.shared.promoteWorkingServerAsCurrent(lastURL)
        }
    }

    /// Orders candidate servers so servers that ALREADY have an isolated `adi.pb` (and are not in Apple cooldown)
    /// always come first — guaranteeing 1-roundtrip (~0.8s) OTP fetches at 5 AM!
    private static func prioritizeProvisionedIdentitiesFirst(_ urls: [String]) -> [String] {
        var tierAProvisionedReady: [String] = []
        var tierBUnprovisionedReady: [String] = []
        var tierCCooldownProvisioned: [String] = []
        var tierDCooldownOther: [String] = []

        for raw in urls {
            if let summary = AnisetteConfigManager.shared.identitySummary(forServerURL: raw) {
                if summary.hasAdiBlob {
                    if summary.isInAppleCooldown {
                        tierCCooldownProvisioned.append(raw)
                    } else {
                        tierAProvisionedReady.append(raw)
                    }
                } else if summary.isInAppleCooldown {
                    tierDCooldownOther.append(raw)
                } else {
                    tierBUnprovisionedReady.append(raw)
                }
            } else {
                tierBUnprovisionedReady.append(raw)
            }
        }

        return tierAProvisionedReady + tierBUnprovisionedReady + tierCCooldownProvisioned + tierDCooldownOther
    }

    /// Ranks all in-app servers once (Provisioned `adi.pb` + Tier 1 V3 fastest first, zero GitHub download).
    private static func getRankedInAppCandidates(excluding excludedURLs: Set<String>) async -> [String] {
        let excludedNorm = Set(excludedURLs.map { AnisetteServersManager.normalizeServerURLString($0) }.filter { !$0.isEmpty })

        let baseRanked: [String]
        if let cachedRanked = await AnisetteFetchCoordinator.shared.getValidRankedPool() {
            baseRanked = prioritizeProvisionedIdentitiesFirst(cachedRanked)
        } else {
            let inAppCandidates = await AnisetteServersManager.shared.getCachedEmergencyCandidateURLs()
            let healthyFirst = await AnisetteBadServerQuarantine.shared.prioritizeHealthy(inAppCandidates)
            if await isRunningUnattendedOrBackground() {
                baseRanked = prioritizeProvisionedIdentitiesFirst(healthyFirst)
            } else {
                let freshlyRanked = await probeAndRankCandidates(
                    healthyFirst,
                    graceAfterEnoughTier1: 0.25,
                    hardProbeTimeout: 1.5
                )
                await AnisetteFetchCoordinator.shared.storeRankedPool(freshlyRanked)
                baseRanked = prioritizeProvisionedIdentitiesFirst(freshlyRanked)
            }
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

    /// Picks the fastest remaining V3 server (preferring servers with pre-baked `adi.pb` in Vault),
    /// fetches its OTP cleanly under the budget clock, and stages it for Apple verification.
    static func prepareNextRankedCandidateForAppleVerification(
        excluding excludedURLs: Set<String> = [],
        forceFreshIdentity: Bool = false,
        timeoutPerServer: TimeInterval = 2.8
    ) async -> AnisettePreparedCandidate? {
        let rankedCandidates = await getRankedInAppCandidates(excluding: excludedURLs)
        guard !rankedCandidates.isEmpty else { return nil }

        let unattended = await isRunningUnattendedOrBackground()
        var failedDuringSearch: [String] = []
        var coldProvisionsAttempted = 0

        // Scout ahead in waves of 3 if more than 1 candidate remains
        let scout = RollingBackupScout(orderedBackups: rankedCandidates)
        if unattended && rankedCandidates.count > 1 {
            await scout.launchAfterDelay(nanoseconds: 0)
        }
        defer {
            Task { await scout.cancel() }
        }

        var orderedQueue = rankedCandidates
        if unattended, let scoutedFirst = await scout.awaitBestBackup(maxAdditionalWait: 0.85) {
            let scoutNorm = AnisetteServersManager.normalizeServerURLString(scoutedFirst)
            orderedQueue = [scoutedFirst] + rankedCandidates.filter {
                AnisetteServersManager.normalizeServerURLString($0) != scoutNorm
            }
        }

        for rawURL in orderedQueue {
            if Task.isCancelled { return nil }
            if !OvernightRefreshBudgetClock.shared.hasAtLeast(3.2) {
                debugLog("[AnisetteProvider] Stopping candidate failover search to respect OvernightRefreshBudgetClock.")
                break
            }
            guard let serverURL = URL(string: rawURL) else { continue }

            let serverSnapshot = AnisetteConfigManager.shared.identitySnapshot(
                forServerURL: rawURL,
                activateAsCurrent: false
            )
            let hasExistingAdi = (serverSnapshot.adiBlob != nil) && !forceFreshIdentity

            // Avoid burning overnight budget on multiple 4-roundtrip cold provisions
            if unattended && !hasExistingAdi && coldProvisionsAttempted >= 1 {
                continue
            }
            if !hasExistingAdi {
                coldProvisionsAttempted += 1
            }

            let baseTimeout = hasExistingAdi
                ? max(timeoutPerServer, candidateUnattendedProvisionedTimeout)
                : max(timeoutPerServer, candidateUnattendedColdProvisionTimeout)
            let effectiveTimeout = OvernightRefreshBudgetClock.shared.clampedTimeout(baseTimeout, floor: 1.2)

            let start = CFAbsoluteTimeGetCurrent()
            let initialIdentity: (identifier: UUID, adiBlob: Data?) = forceFreshIdentity
                ? (UUID(), nil)
                : serverSnapshot

            do {
                let res = try await fetchSingleServerWithHardTimeout(
                    serverURL: serverURL,
                    timeout: effectiveTimeout,
                    isPrimary: false,
                    unattended: true,
                    strictV3Only: true,
                    handlerBox: UncheckedHandlerBox(handler: nil),
                    identityOverride: initialIdentity
                )
                let rtt = (CFAbsoluteTimeGetCurrent() - start) * 1000.0
                if let newlyCreatedBlob = res.newAdiBlob {
                    AnisetteConfigManager.shared.commitIdentity(
                        forServerURL: rawURL,
                        identifier: initialIdentity.identifier,
                        newAdiBlob: newlyCreatedBlob,
                        clearExistingBlobIfNil: false,
                        syncAsActiveLegacySlot: false
                    )
                }
                // Relative quarantine: only penalize earlier failed servers AFTER proving cellular 4G works!
                for failedURL in failedDuringSearch {
                    await AnisetteBadServerQuarantine.shared.markFailed(failedURL, ttl: 300)
                }
                let candidate = AnisettePreparedCandidate(
                    serverURL: res.serverURL,
                    data: res.data,
                    identityIdentifier: initialIdentity.identifier,
                    newAdiBlob: res.newAdiBlob ?? initialIdentity.adiBlob,
                    isFreshProvision: !hasExistingAdi,
                    rttMilliseconds: rtt
                )
                await stagePreparedCandidateForNextFetch(candidate)
                debugLog("[AnisetteProvider] Selected top ranked in-app server '\(candidate.serverURLString)' (prebaked=\(hasExistingAdi), \(String(format: "%.0f", rtt))ms).")
                return candidate
            } catch {
                if !forceFreshIdentity && isAdiProvisionError(error) && OvernightRefreshBudgetClock.shared.hasAtLeast(5.2) {
                    let freshID = UUID()
                    let rescueTimeout = OvernightRefreshBudgetClock.shared.clampedTimeout(candidateUnattendedColdProvisionTimeout, floor: 2.0)
                    if let rescued = try? await fetchSingleServerWithHardTimeout(
                        serverURL: serverURL,
                        timeout: rescueTimeout,
                        isPrimary: false,
                        unattended: true,
                        strictV3Only: true,
                        handlerBox: UncheckedHandlerBox(handler: nil),
                        identityOverride: (freshID, nil)
                    ) {
                        let totalRtt = (CFAbsoluteTimeGetCurrent() - start) * 1000.0
                        if let newlyCreatedBlob = rescued.newAdiBlob {
                            AnisetteConfigManager.shared.commitIdentity(
                                forServerURL: rawURL,
                                identifier: freshID,
                                newAdiBlob: newlyCreatedBlob,
                                clearExistingBlobIfNil: true,
                                syncAsActiveLegacySlot: false
                            )
                        }
                        for failedURL in failedDuringSearch {
                            await AnisetteBadServerQuarantine.shared.markFailed(failedURL, ttl: 300)
                        }
                        let candidate = AnisettePreparedCandidate(
                            serverURL: rescued.serverURL,
                            data: rescued.data,
                            identityIdentifier: freshID,
                            newAdiBlob: rescued.newAdiBlob,
                            isFreshProvision: true,
                            rttMilliseconds: totalRtt
                        )
                        await stagePreparedCandidateForNextFetch(candidate)
                        debugLog("[AnisetteProvider] Server '\(candidate.serverURLString)' re-provisioned isolated identity (\(String(format: "%.0f", totalRtt))ms).")
                        return candidate
                    }
                }

                if !(error is CancellationError) {
                    failedDuringSearch.append(rawURL)
                    debugLog("[AnisetteProvider] Candidate '\(rawURL)' failed OTP check (\(error.localizedDescription)) -> moving to next server...")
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
            collected.append(next)
            excluded.insert(next.serverURLString)
            break
        }
        return collected
    }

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
            debugLog("[AnisetteProvider] Fetching anisette via remote server (foreground manual mode)...")
            let data = try await fetchRemoteManual(handler: handler)
            await AnisetteFetchCoordinator.shared.storeHotCache(data)
            return data
        }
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

            let snapshot = AnisetteConfigManager.shared.identitySnapshot(
                forServerURL: chosenString,
                activateAsCurrent: true
            )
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
                    forServerURL: chosenString,
                    identifier: snapshot.identifier,
                    newAdiBlob: res.newAdiBlob ?? snapshot.adiBlob,
                    clearExistingBlobIfNil: false,
                    syncAsActiveLegacySlot: true
                )
                AnisetteBackgroundFileProtection.relaxSideStoreIdentityDirectories()
                await AnisetteBadServerQuarantine.shared.markHealthy(res.serverURL.absoluteString)
                UserDefaults.standard.menuAnisetteURL = res.serverURL.absoluteString
                await AnisetteFetchCoordinator.shared.setLastServerURL(res.serverURL.absoluteString)
                return res.data
            } catch {
                if isAdiProvisionError(error) {
                    let freshID = UUID()
                    if let rescued = try? await fetchSingleServerWithHardTimeout(
                        serverURL: chosenURL,
                        timeout: 6.0,
                        isPrimary: true,
                        unattended: false,
                        handlerBox: UncheckedHandlerBox(handler: handler),
                        identityOverride: (freshID, nil)
                    ) {
                        AnisetteConfigManager.shared.commitIdentity(
                            forServerURL: chosenString,
                            identifier: freshID,
                            newAdiBlob: rescued.newAdiBlob,
                            clearExistingBlobIfNil: true,
                            syncAsActiveLegacySlot: true
                        )
                        AnisetteBackgroundFileProtection.relaxSideStoreIdentityDirectories()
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
        handlerBox: UncheckedHandlerBox,
        identitySnapshot: (identifier: UUID, adiBlob: Data?)
    ) async throws -> AnisettePreparedCandidate {
        let start = CFAbsoluteTimeGetCurrent()
        do {
            let result = try await fetchSingleServerWithHardTimeout(
                serverURL: serverURL,
                timeout: timeout,
                isPrimary: isPrimary,
                unattended: unattended,
                strictV3Only: strictV3Only,
                handlerBox: handlerBox,
                identityOverride: identitySnapshot
            )
            let rtt = (CFAbsoluteTimeGetCurrent() - start) * 1000.0
            return AnisettePreparedCandidate(
                serverURL: result.serverURL,
                data: result.data,
                identityIdentifier: identitySnapshot.identifier,
                newAdiBlob: result.newAdiBlob,
                isFreshProvision: false,
                rttMilliseconds: rtt
            )
        } catch {
            if isAdiProvisionError(error), !Task.isCancelled {
                let elapsed = CFAbsoluteTimeGetCurrent() - start
                let rescueTimeout = max(1.5, timeout - elapsed + 0.6)
                let freshID = UUID()
                let rescued = try await fetchSingleServerWithHardTimeout(
                    serverURL: serverURL,
                    timeout: rescueTimeout,
                    isPrimary: isPrimary,
                    unattended: unattended,
                    strictV3Only: strictV3Only,
                    handlerBox: handlerBox,
                    identityOverride: (freshID, nil)
                )
                let totalRtt = (CFAbsoluteTimeGetCurrent() - start) * 1000.0
                return AnisettePreparedCandidate(
                    serverURL: rescued.serverURL,
                    data: rescued.data,
                    identityIdentifier: freshID,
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
        handlerBox: UncheckedHandlerBox,
        identitySnapshot: (identifier: UUID, adiBlob: Data?)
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
                        handlerBox: handlerBox,
                        identitySnapshot: identitySnapshot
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
        AnisetteBackgroundFileProtection.relaxSideStoreIdentityDirectories()

        var triedNormalized = Set<String>()
        var failedBeforeSuccess: [String] = []
        var lastError: Error?

        let configuredPrimary = UserDefaults.standard.menuAnisetteURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let activeURLs = await AnisetteServersManager.shared.getActiveServerURLs()
        let allEmergency = await AnisetteServersManager.shared.getCachedEmergencyCandidateURLs()
        let healthyAll = await AnisetteBadServerQuarantine.shared.prioritizeHealthy(allEmergency)
        let prioritizedAll = prioritizeProvisionedIdentitiesFirst(healthyAll)

        // Choose Server #1: prefer configured primary if healthy, otherwise top pre-baked server
        let initialURLString: String = {
            if !configuredPrimary.isEmpty {
                return configuredPrimary
            }
            if let first = prioritizedAll.first ?? activeURLs.first {
                return first
            }
            return ""
        }()
        let primaryNorm = AnisetteServersManager.normalizeServerURLString(initialURLString)

        // Build ordered backup list (#2, #3, #4, #5... across ALL servers, pre-baked identities first!)
        let backupURLStrings: [String] = prioritizedAll.filter {
            let norm = AnisetteServersManager.normalizeServerURLString($0)
            return !norm.isEmpty && norm != primaryNorm
        }

        // 1A. Unattended Overnight Strategy:
        // t = 0.0s: Direct OTP fetch on Server #1 (1 single TLS connection, SideSign serialized).
        // t = 0.95s: If #1 hasn't returned yet, launch independent RollingBackupScout (#2,#3,#4 -> #5,#6,#7...)
        //            which halts immediately as soon as 1 live V3 backup responds!
        // t = 2.8s: If #1 fails/times out, jump straight to the Scout's pre-verified winner!
        if unattended {
            let scout = RollingBackupScout(orderedBackups: backupURLStrings)
            defer {
                Task { await scout.cancel() }
            }

            if !initialURLString.isEmpty,
               let primaryURL = URL(string: initialURLString),
               !(await AnisetteBadServerQuarantine.shared.isQuarantined(initialURLString)) {
                triedNormalized.insert(primaryNorm)
                let primarySnapshot = AnisetteConfigManager.shared.identitySnapshot(
                    forServerURL: initialURLString,
                    activateAsCurrent: true
                )
                let hasPrebakedPrimary = (primarySnapshot.adiBlob != nil)
                let rawPrimaryTimeout = hasPrebakedPrimary
                    ? primaryUnattendedProvisionedTimeout
                    : primaryUnattendedColdProvisionTimeout
                let primaryTimeout = OvernightRefreshBudgetClock.shared.clampedTimeout(rawPrimaryTimeout, floor: 1.5)

                if !backupURLStrings.isEmpty {
                    await scout.launchAfterDelay(nanoseconds: unattendedScoutDelayNanoseconds)
                }

                do {
                    let primaryCandidate = try await fetchCandidateWithAdiRescue(
                        serverURL: primaryURL,
                        timeout: primaryTimeout,
                        isPrimary: true,
                        unattended: true,
                        strictV3Only: false,
                        handlerBox: handlerBox,
                        identitySnapshot: primarySnapshot
                    )
                    await scout.cancel()
                    AnisetteConfigManager.shared.commitIdentity(
                        forServerURL: primaryCandidate.serverURLString,
                        identifier: primaryCandidate.identityIdentifier,
                        newAdiBlob: primaryCandidate.newAdiBlob ?? primarySnapshot.adiBlob,
                        clearExistingBlobIfNil: false,
                        syncAsActiveLegacySlot: true
                    )
                    AnisetteBackgroundFileProtection.relaxSideStoreIdentityDirectories()
                    await AnisetteBadServerQuarantine.shared.markHealthy(primaryCandidate.serverURLString)
                    await AnisetteFetchCoordinator.shared.setPendingCandidate(primaryCandidate)
                    debugLog("[AnisetteProvider] Server #1 '\(primaryCandidate.serverURLString)' returned OTP in \(String(format: "%.0f", primaryCandidate.rttMilliseconds))ms (prebaked=\(hasPrebakedPrimary)).")
                    return primaryCandidate.data
                } catch is CancellationError {
                    if Task.isCancelled {
                        throw CancellationError()
                    }
                    lastError = FastFailoverTimeoutError.primaryTimedOut(primaryTimeout)
                    failedBeforeSuccess.append(initialURLString)
                } catch {
                    lastError = error
                    failedBeforeSuccess.append(initialURLString)
                    debugLog("[AnisetteProvider] Server #1 '\(initialURLString)' stalled/failed (\(error.localizedDescription)) -> switching to Scout winner...")
                }
            }

            // Server #1 failed or was quarantined -> ask RollingBackupScout who is awake right now!
            var fallbackQueue = backupURLStrings
            if let scoutWinner = await scout.awaitBestBackup(maxAdditionalWait: 0.90) {
                let winnerNorm = AnisetteServersManager.normalizeServerURLString(scoutWinner)
                fallbackQueue = [scoutWinner] + backupURLStrings.filter {
                    AnisetteServersManager.normalizeServerURLString($0) != winnerNorm
                }
            }
            await scout.cancel()

            let outcome = try await probeAndVerifyPool(
                candidateURLStrings: fallbackQueue,
                alreadyTried: triedNormalized,
                timeoutPerCandidate: candidateUnattendedProvisionedTimeout,
                unattended: true,
                handlerBox: handlerBox,
                previouslyFailedServers: failedBeforeSuccess
            )
            if let err = outcome.lastError {
                lastError = err
            }
            if let rescued = outcome.rescuedData {
                return rescued
            }
            throw AnisetteFailoverExhaustedError(underlyingError: lastError ?? AnisetteError.noServersConfigured)
        }

        // 1B. Manual Foreground Mode: Try Primary with isolated per-server identity
        if !initialURLString.isEmpty,
           let primaryURL = URL(string: initialURLString),
           !(await AnisetteBadServerQuarantine.shared.isQuarantined(initialURLString)) {
            triedNormalized.insert(primaryNorm)
            let primarySnapshot = AnisetteConfigManager.shared.identitySnapshot(
                forServerURL: initialURLString,
                activateAsCurrent: true
            )
            do {
                let primaryCandidate = try await fetchCandidateWithAdiRescue(
                    serverURL: primaryURL,
                    timeout: manualSingleServerTimeout,
                    isPrimary: true,
                    unattended: false,
                    strictV3Only: false,
                    handlerBox: handlerBox,
                    identitySnapshot: primarySnapshot
                )
                AnisetteConfigManager.shared.commitIdentity(
                    forServerURL: primaryCandidate.serverURLString,
                    identifier: primaryCandidate.identityIdentifier,
                    newAdiBlob: primaryCandidate.newAdiBlob ?? primarySnapshot.adiBlob,
                    clearExistingBlobIfNil: false,
                    syncAsActiveLegacySlot: true
                )
                AnisetteBackgroundFileProtection.relaxSideStoreIdentityDirectories()
                await AnisetteBadServerQuarantine.shared.markHealthy(primaryCandidate.serverURLString)
                await AnisetteFetchCoordinator.shared.setPendingCandidate(primaryCandidate)
                debugLog("[AnisetteProvider] Primary server returned OTP: \(primaryCandidate.serverURLString)")
                return primaryCandidate.data
            } catch is CancellationError {
                if Task.isCancelled {
                    throw CancellationError()
                }
                lastError = FastFailoverTimeoutError.primaryTimedOut(manualSingleServerTimeout)
                failedBeforeSuccess.append(initialURLString)
            } catch {
                lastError = error
                failedBeforeSuccess.append(initialURLString)
            }
        }

        // 2. Manual Foreground Fallback to remaining in-app servers
        let inAppCandidates = await AnisetteServersManager.shared.getCachedEmergencyCandidateURLs(excluding: triedNormalized)
        if !inAppCandidates.isEmpty {
            let outcome = try await probeAndVerifyPool(
                candidateURLStrings: inAppCandidates,
                alreadyTried: triedNormalized,
                timeoutPerCandidate: manualSingleServerTimeout,
                unattended: false,
                handlerBox: handlerBox,
                previouslyFailedServers: failedBeforeSuccess
            )
            if let err = outcome.lastError {
                lastError = err
            }
            if let rescued = outcome.rescuedData {
                return rescued
            }
        }

        throw AnisetteFailoverExhaustedError(underlyingError: lastError ?? AnisetteError.noServersConfigured)
    }

    private static func probeAndVerifyPool(
        candidateURLStrings: [String],
        alreadyTried: Set<String>,
        timeoutPerCandidate: TimeInterval,
        unattended: Bool,
        handlerBox: UncheckedHandlerBox,
        previouslyFailedServers: [String] = []
    ) async throws -> PoolVerificationOutcome {
        try Task.checkCancellation()

        var tried = alreadyTried
        var adiRejected: [String] = []
        var failedServers = previouslyFailedServers
        var latestError: Error?
        var coldProvisionsAttempted = 0

        let orderedToTry: [String]
        if unattended {
            // Preserve the Scout's winner at index 0 while keeping pre-baked identities prioritized!
            if let first = candidateURLStrings.first {
                let tail = Array(candidateURLStrings.dropFirst())
                orderedToTry = [first] + prioritizeProvisionedIdentitiesFirst(tail)
            } else {
                orderedToTry = []
            }
        } else if let cachedRanked = await AnisetteFetchCoordinator.shared.getValidRankedPool() {
            let healthy = await AnisetteBadServerQuarantine.shared.prioritizeHealthy(cachedRanked)
            orderedToTry = prioritizeProvisionedIdentitiesFirst(healthy)
        } else {
            let prioritizedPool = await AnisetteBadServerQuarantine.shared.prioritizeHealthy(candidateURLStrings)
            let ranked = await probeAndRankCandidates(
                prioritizedPool,
                graceAfterEnoughTier1: 0.25,
                hardProbeTimeout: 1.5
            )
            await AnisetteFetchCoordinator.shared.storeRankedPool(ranked)
            orderedToTry = prioritizeProvisionedIdentitiesFirst(ranked)
        }

        for candidateString in orderedToTry {
            try Task.checkCancellation()
            if unattended && !OvernightRefreshBudgetClock.shared.hasAtLeast(3.0) {
                debugLog("[AnisetteProvider] Stopping pool OTP sweep to preserve OvernightRefreshBudgetClock safety margin.")
                break
            }

            let norm = AnisetteServersManager.normalizeServerURLString(candidateString)
            guard !norm.isEmpty,
                  tried.insert(norm).inserted,
                  let candidateURL = URL(string: candidateString) else {
                continue
            }

            let serverSnapshot = AnisetteConfigManager.shared.identitySnapshot(
                forServerURL: candidateString,
                activateAsCurrent: false
            )
            let hasPrebaked = (serverSnapshot.adiBlob != nil)

            // During overnight background run, allow at most 1 cold 4-roundtrip GSA provision if pre-baked servers all failed
            if unattended && !hasPrebaked && coldProvisionsAttempted >= 1 {
                continue
            }
            if !hasPrebaked {
                coldProvisionsAttempted += 1
            }

            let preferredTimeout: TimeInterval = {
                if !unattended { return timeoutPerCandidate }
                return hasPrebaked ? candidateUnattendedProvisionedTimeout : candidateUnattendedColdProvisionTimeout
            }()
            let effectiveTimeout = unattended
                ? OvernightRefreshBudgetClock.shared.clampedTimeout(preferredTimeout, floor: 1.2)
                : preferredTimeout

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
                if let newlyCreatedBlob = result.newAdiBlob {
                    AnisetteConfigManager.shared.commitIdentity(
                        forServerURL: candidateString,
                        identifier: serverSnapshot.identifier,
                        newAdiBlob: newlyCreatedBlob,
                        clearExistingBlobIfNil: false,
                        syncAsActiveLegacySlot: false
                    )
                    AnisetteBackgroundFileProtection.relaxSideStoreIdentityDirectories()
                }
                // Relative Quarantine: B succeeded right after A failed -> A is genuinely broken (not a 4G blackout)!
                for brokenURL in failedServers {
                    await AnisetteBadServerQuarantine.shared.markFailed(brokenURL, ttl: 300)
                }

                let pending = AnisettePreparedCandidate(
                    serverURL: result.serverURL,
                    data: result.data,
                    identityIdentifier: serverSnapshot.identifier,
                    newAdiBlob: result.newAdiBlob ?? serverSnapshot.adiBlob,
                    isFreshProvision: !hasPrebaked,
                    rttMilliseconds: rtt
                )
                await AnisetteFetchCoordinator.shared.setPendingCandidate(pending)
                debugLog("[AnisetteProvider] Backup server '\(result.serverURL.absoluteString)' returned OTP in \(String(format: "%.0f", rtt))ms (prebaked=\(hasPrebaked)) -> awaiting Apple verification.")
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
                failedServers.append(candidateString)
                debugLog("[AnisetteProvider] Candidate '\(candidateString)' timed out after \(String(format: "%.1f", effectiveTimeout))s; trying next server...")
                continue
            } catch {
                if isAdiProvisionError(error) && (!unattended || OvernightRefreshBudgetClock.shared.hasAtLeast(5.2)) {
                    adiRejected.append(candidateString)
                    let freshID = UUID()
                    let rescueTimeout = unattended
                        ? OvernightRefreshBudgetClock.shared.clampedTimeout(candidateUnattendedColdProvisionTimeout, floor: 2.0)
                        : timeoutPerCandidate
                    if let rescued = try? await fetchSingleServerWithHardTimeout(
                        serverURL: candidateURL,
                        timeout: rescueTimeout,
                        isPrimary: false,
                        unattended: unattended,
                        strictV3Only: unattended,
                        handlerBox: handlerBox,
                        identityOverride: (freshID, nil)
                    ) {
                        let totalRtt = (CFAbsoluteTimeGetCurrent() - start) * 1000.0
                        if let newlyCreatedBlob = rescued.newAdiBlob {
                            AnisetteConfigManager.shared.commitIdentity(
                                forServerURL: candidateString,
                                identifier: freshID,
                                newAdiBlob: newlyCreatedBlob,
                                clearExistingBlobIfNil: true,
                                syncAsActiveLegacySlot: false
                            )
                            AnisetteBackgroundFileProtection.relaxSideStoreIdentityDirectories()
                        }
                        for brokenURL in failedServers {
                            await AnisetteBadServerQuarantine.shared.markFailed(brokenURL, ttl: 300)
                        }
                        let pending = AnisettePreparedCandidate(
                            serverURL: rescued.serverURL,
                            data: rescued.data,
                            identityIdentifier: freshID,
                            newAdiBlob: rescued.newAdiBlob,
                            isFreshProvision: true,
                            rttMilliseconds: totalRtt
                        )
                        await AnisetteFetchCoordinator.shared.setPendingCandidate(pending)
                        debugLog("[AnisetteProvider] Backup server '\(rescued.serverURL.absoluteString)' repaired isolated identity (\(String(format: "%.0f", totalRtt))ms).")
                        return PoolVerificationOutcome(
                            rescuedData: rescued.data,
                            triedNormalized: tried,
                            adiRejectedServers: adiRejected,
                            lastError: latestError
                        )
                    }
                }

                latestError = error
                failedServers.append(candidateString)
                debugLog("[AnisetteProvider] Candidate '\(candidateString)' failed OTP fetch (\(error.localizedDescription)); trying next server...")
            }
        }

        // Notice: If ALL servers failed, we intentionally DO NOT quarantine any of them because cellular 4G was likely offline!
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
                let fetchResult: SingleServerFetchResult = try await SideSignSerialGate.shared.withExclusiveAccess {
                    try Task.checkCancellation()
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
                    return SingleServerFetchResult(
                        data: anisetteData,
                        newAdiBlob: newAdiBlob,
                        serverURL: serverURL
                    )
                }

                guard isGenuineAnisetteData(fetchResult.data) else {
                    throw AnisettePayloadValidationError.emptyOTPHeaders(serverURL.host ?? serverURL.absoluteString)
                }

                gate.resolve(.success(fetchResult))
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