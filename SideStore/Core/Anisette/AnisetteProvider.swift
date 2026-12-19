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
    private let unattendedCacheTTL: CFAbsoluteTime = 20.0
    private var stagedCandidateBox: UncheckedAnisetteBox?
    private var stagedCandidateExpiry: CFAbsoluteTime = 0
    private var lastServerURLString: String?
    private var inFlightUnattendedTask: Task<UncheckedAnisetteBox, Error>?

    func invalidateCache() {
        hotCachedBox = nil
        hotCacheTimestamp = 0
        stagedCandidateBox = nil
        stagedCandidateExpiry = 0
    }

    func stageCandidate(_ candidate: AnisettePreparedCandidate, ttl: CFAbsoluteTime = 25.0) {
        let now = CFAbsoluteTimeGetCurrent()
        let box = UncheckedAnisetteBox(data: candidate.data, serverURLString: candidate.serverURLString)
        stagedCandidateBox = box
        stagedCandidateExpiry = now + ttl
        hotCachedBox = box
        hotCacheTimestamp = now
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
            debugLog("[AnisetteProvider] Returning staged failover V3 Anisette candidate from RAM (\(staged.serverURLString ?? "unknown")).")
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

enum AnisetteProvider {
    private static let primaryUnattendedTimeout: TimeInterval = 2.4
    private static let candidateUnattendedTimeout: TimeInterval = 2.6
    private static let manualSingleServerTimeout: TimeInterval = 3.6

    static func invalidateHotCache() async {
        await AnisetteFetchCoordinator.shared.invalidateCache()
    }

    /// Pre-warms Anisette in parallel with Database/Minimuxer boot during 6 AM Shortcut runs
    /// so dead or -45061 primary servers are detected and replaced before Apple Developer authentication starts.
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
        var stack: [NSError] = [error as NSError]
        var visited = Set<ObjectIdentifier>()
        while let current = stack.popLast() {
            let id = ObjectIdentifier(current)
            guard visited.insert(id).inserted else { continue }
            if current.code == -22410 || current.code == 22410 || current.code == -45061 {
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
            || (combined.contains("22410") && combined.contains("could not be completed"))
            || isAdiProvisionError(error) {
            return true
        }
        if error is FastFailoverTimeoutError || error is AnisettePayloadValidationError || error is SideSign.AnisetteError {
            return true
        }
        return false
    }

    static func quarantineAppleRejectedServer(_ urlString: String? = nil, ttl: CFAbsoluteTime = 21_600) async {
        let resolved: String
        if let explicit = urlString?.trimmingCharacters(in: .whitespacesAndNewlines), !explicit.isEmpty {
            resolved = explicit
        } else if let last = await AnisetteFetchCoordinator.shared.getLastServerURL(), !last.isEmpty {
            resolved = last
        } else {
            resolved = UserDefaults.standard.menuAnisetteURL.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        await AnisetteFetchCoordinator.shared.invalidateCache()
        guard !resolved.isEmpty else { return }
        await AnisetteBadServerQuarantine.shared.markFailed(resolved, ttl: ttl)
        debugLog("[AnisetteProvider] Quarantined Apple-rejected (-22410) Anisette server '\(resolved)' for \(Int(ttl / 60))m and invalidated hot cache.")
    }

    static func stagePreparedCandidateForNextFetch(_ candidate: AnisettePreparedCandidate) async {
        await AnisetteFetchCoordinator.shared.stageCandidate(candidate)
    }

    static func commitAppleVerifiedCandidate(_ candidate: AnisettePreparedCandidate) async {
        AnisetteConfigManager.shared.commitIdentity(
            identifier: candidate.identityIdentifier,
            newAdiBlob: candidate.newAdiBlob,
            clearExistingBlobIfNil: candidate.isFreshProvision
        )
        await AnisetteBadServerQuarantine.shared.markHealthy(candidate.serverURLString)
        await AnisetteServersManager.shared.promoteWorkingServerAsCurrent(candidate.serverURLString)
        UserDefaults.standard.menuAnisetteURL = candidate.serverURLString
        await AnisetteFetchCoordinator.shared.clearStagedCandidateOnly()
        await AnisetteFetchCoordinator.shared.storeHotCache(candidate.data, serverURLString: candidate.serverURLString)
        debugLog("[AnisetteProvider] Apple GSA verified Anisette V3 server '\(candidate.serverURLString)' (\(String(format: "%.0f", candidate.rttMilliseconds))ms) -> locked as primary!")
    }

    /// Fires parallel full-OTP fetches across all healthy V3 servers simultaneously (bounded by hardTimeout ~2.6s)
    /// so sequential Apple GSA failover has ready-to-fire Anisette payloads in RAM with zero extra network round-trips.
    static func harvestParallelV3CandidatesForAppleFailover(
        maxCandidates: Int = 4,
        hardTimeout: TimeInterval = 2.6,
        excluding: Set<String> = [],
        forceFreshIdentity: Bool = false
    ) async -> [AnisettePreparedCandidate] {
        let excludedNorm = Set(excluding.map { AnisetteServersManager.normalizeServerURLString($0) }.filter { !$0.isEmpty })
        let activeURLs = await AnisetteServersManager.shared.getActiveServerURLs()
        let cachedBackups = await AnisetteServersManager.shared.getCachedEmergencyCandidateURLs(excluding: excludedNorm)

        var seen = excludedNorm
        var pool: [String] = []
        for raw in (activeURLs + cachedBackups) {
            let norm = AnisetteServersManager.normalizeServerURLString(raw)
            guard !norm.isEmpty, seen.insert(norm).inserted else { continue }
            if !(await AnisetteBadServerQuarantine.shared.isQuarantined(raw)) {
                pool.append(raw)
            }
        }

        if pool.count < maxCandidates {
            let liveGitHub = await AnisetteServersManager.shared.fetchLiveEmergencyCandidateURLs(
                timeout: 1.5,
                excluding: seen
            )
            for raw in liveGitHub {
                let norm = AnisetteServersManager.normalizeServerURLString(raw)
                guard !norm.isEmpty, seen.insert(norm).inserted else { continue }
                if !(await AnisetteBadServerQuarantine.shared.isQuarantined(raw)) {
                    pool.append(raw)
                }
            }
        }

        // Last-resort fallback if every known server was quarantined: allow non-excluded servers rather than returning empty
        if pool.isEmpty {
            var fallbackSeen = excludedNorm
            for raw in (activeURLs + cachedBackups) {
                let norm = AnisetteServersManager.normalizeServerURLString(raw)
                if !norm.isEmpty, fallbackSeen.insert(norm).inserted {
                    pool.append(raw)
                }
            }
        }

        let cappedPool = Array(pool.prefix(10))
        guard !cappedPool.isEmpty else { return [] }

        let snapshot = AnisetteConfigManager.shared.currentIdentitySnapshot()
        let collector = ParallelBulletCollector(totalCount: cappedPool.count, targetCount: maxCandidates)

        debugLog("[AnisetteProvider] Launching parallel V3 OTP harvest across \(cappedPool.count) server(s) (budget: \(String(format: "%.1f", hardTimeout))s)...")

        let tasks: [Task<Void, Never>] = cappedPool.map { rawURL in
            Task {
                guard let serverURL = URL(string: rawURL) else {
                    await collector.record(nil)
                    return
                }
                let start = CFAbsoluteTimeGetCurrent()
                let initialIdentity: (identifier: UUID, adiBlob: Data?) = forceFreshIdentity
                    ? (UUID(), nil)
                    : snapshot

                do {
                    let res = try await fetchSingleServerWithHardTimeout(
                        serverURL: serverURL,
                        timeout: hardTimeout,
                        isPrimary: false,
                        unattended: true,
                        strictV3Only: true,
                        handlerBox: UncheckedHandlerBox(handler: nil),
                        identityOverride: initialIdentity
                    )
                    let rtt = (CFAbsoluteTimeGetCurrent() - start) * 1000.0
                    await collector.record(AnisettePreparedCandidate(
                        serverURL: res.serverURL,
                        data: res.data,
                        identityIdentifier: initialIdentity.identifier,
                        newAdiBlob: res.newAdiBlob,
                        isFreshProvision: forceFreshIdentity,
                        rttMilliseconds: rtt
                    ))
                } catch {
                    if !forceFreshIdentity && isAdiProvisionError(error) {
                        let elapsed = CFAbsoluteTimeGetCurrent() - start
                        let remaining = hardTimeout - elapsed
                        if remaining > 0.85 {
                            let freshID = UUID()
                            if let rescued = try? await fetchSingleServerWithHardTimeout(
                                serverURL: serverURL,
                                timeout: remaining,
                                isPrimary: false,
                                unattended: true,
                                strictV3Only: true,
                                handlerBox: UncheckedHandlerBox(handler: nil),
                                identityOverride: (freshID, nil)
                            ) {
                                let totalRtt = (CFAbsoluteTimeGetCurrent() - start) * 1000.0
                                await collector.record(AnisettePreparedCandidate(
                                    serverURL: rescued.serverURL,
                                    data: rescued.data,
                                    identityIdentifier: freshID,
                                    newAdiBlob: rescued.newAdiBlob,
                                    isFreshProvision: true,
                                    rttMilliseconds: totalRtt
                                ))
                                return
                            }
                        }
                    }
                    if !(error is CancellationError) {
                        await AnisetteBadServerQuarantine.shared.markFailed(rawURL)
                    }
                    await collector.record(nil)
                }
            }
        }

        let ceilingTask = Task {
            try? await Task.sleep(nanoseconds: UInt64(hardTimeout * 1_000_000_000))
            await collector.forceRelease()
        }

        await collector.waitUntilTargetOrAllDone()
        if !Task.isCancelled {
            try? await Task.sleep(nanoseconds: 100_000_000) // 0.10s grace for near-simultaneous fast V3 responses
        }

        ceilingTask.cancel()
        for task in tasks {
            task.cancel()
        }

        let harvested = await collector.sortedCandidates(limit: maxCandidates)
        debugLog("[AnisetteProvider] Parallel V3 harvest collected \(harvested.count) ready-to-fire candidate(s).")
        return harvested
    }

    static func fetch(handler: AnisetteServerHandler? = nil) async throws -> ALTAnisetteData {
        if let staged = await AnisetteFetchCoordinator.shared.peekStagedCandidateData() {
            debugLog("[AnisetteProvider] Using pre-staged V3 Anisette candidate from RAM for Apple GSA verification.")
            return staged
        }

        let unattended = await isRunningUnattendedOrBackground()

        if UserDefaults.standard.useOnDeviceAnisette {
            debugLog("[AnisetteProvider] Fetching anisette via On-Device Anisette (ODA)...")
            do {
                return try await OnDeviceAnisetteManager.shared.fetchAnisetteData()
            } catch {
                guard unattended else { throw error }
                debugLog("[AnisetteProvider] ODA failed during unattended background run (\(error.localizedDescription)). Falling back to emergency remote Anisette race...")
                return try await AnisetteFetchCoordinator.shared.fetchCoalescedUnattended {
                    let result = try await fetchRemoteVerifiedFailover(unattended: true, handler: nil)
                    let lastURL = await AnisetteFetchCoordinator.shared.getLastServerURL()
                    return UncheckedAnisetteBox(data: result, serverURLString: lastURL)
                }
            }
        }

        if unattended {
            debugLog("[AnisetteProvider] Fetching anisette in unattended/background mode with real-OTP verified failover...")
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

    // MARK: - Foreground Manual Mode (Respects disableAnisetteRotation, Uses Verified OTP Failover Otherwise)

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

            let snapshot = AnisetteConfigManager.shared.currentIdentitySnapshot()
            do {
                let res = try await fetchSingleServerWithHardTimeout(
                    serverURL: chosenURL,
                    timeout: 6.0,
                    isPrimary: true,
                    unattended: false,
                    handlerBox: UncheckedHandlerBox(handler: handler),
                    identityOverride: snapshot
                )
                AnisetteConfigManager.shared.commitIdentity(identifier: snapshot.identifier, newAdiBlob: res.newAdiBlob)
                await AnisetteBadServerQuarantine.shared.markHealthy(res.serverURL.absoluteString)
                UserDefaults.standard.menuAnisetteURL = res.serverURL.absoluteString
                await AnisetteFetchCoordinator.shared.setLastServerURL(res.serverURL.absoluteString)
                return res.data
            } catch {
                // If rotation is disabled by user and local adi.pb got rejected (-45061), try one clean RAM re-provision on this server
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
                            identifier: freshID,
                            newAdiBlob: rescued.newAdiBlob,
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

        do {
            return try await fetchRemoteVerifiedFailover(unattended: false, handler: handler)
        } catch {
            Task.detached(priority: .utility) {
                await AnisetteServersManager.shared.syncOnFailureIfNeeded()
            }
            throw error
        }
    }

    // MARK: - 100% Real-OTP Verified Multi-Server Failover (Unattended 6 AM + Manual Rotation)

    private static func fetchRemoteVerifiedFailover(
        unattended: Bool,
        handler: AnisetteServerHandler?
    ) async throws -> ALTAnisetteData {
        let handlerBox = UncheckedHandlerBox(handler: handler)
        let snapshot = AnisetteConfigManager.shared.currentIdentitySnapshot()

        var triedNormalized = Set<String>()
        var adiRejectedServers: [String] = []
        var lastError: Error?

        let primaryTimeout = unattended ? primaryUnattendedTimeout : manualSingleServerTimeout
        let candidateTimeout = unattended ? candidateUnattendedTimeout : manualSingleServerTimeout

        // 1. Fast-Track Primary Server (Skipped immediately if already quarantined from -45061)
        let configuredPrimary = UserDefaults.standard.menuAnisetteURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let activeURLs = await AnisetteServersManager.shared.getActiveServerURLs()
        let initialURLString = !configuredPrimary.isEmpty ? configuredPrimary : (activeURLs.first ?? "")

        if !initialURLString.isEmpty,
           let primaryURL = URL(string: initialURLString),
           !(await AnisetteBadServerQuarantine.shared.isQuarantined(initialURLString)) {
            triedNormalized.insert(AnisetteServersManager.normalizeServerURLString(initialURLString))
            do {
                let primaryResult = try await fetchSingleServerWithHardTimeout(
                    serverURL: primaryURL,
                    timeout: primaryTimeout,
                    isPrimary: true,
                    unattended: unattended,
                    handlerBox: handlerBox,
                    identityOverride: snapshot
                )
                AnisetteConfigManager.shared.commitIdentity(
                    identifier: snapshot.identifier,
                    newAdiBlob: primaryResult.newAdiBlob
                )
                await AnisetteBadServerQuarantine.shared.markHealthy(primaryResult.serverURL.absoluteString)
                UserDefaults.standard.menuAnisetteURL = primaryResult.serverURL.absoluteString
                await AnisetteFetchCoordinator.shared.setLastServerURL(primaryResult.serverURL.absoluteString)
                debugLog("[AnisetteProvider] Primary server verified with genuine OTP: \(primaryResult.serverURL.absoluteString)")
                return primaryResult.data
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                lastError = error
                await AnisetteBadServerQuarantine.shared.markFailed(initialURLString)
                if isAdiProvisionError(error) {
                    adiRejectedServers.append(initialURLString)
                }
                debugLog("[AnisetteProvider] Primary server '\(initialURLString)' failed real OTP check (\(error.localizedDescription)). Quarantine applied; launching full pool failover...")
            }
        }

        // 2. Pull fresh GitHub servers.json in background while immediately testing all active + cached backup servers
        let initialExcluded = triedNormalized
        let liveGitHubTask = Task<[String], Never> {
            await AnisetteServersManager.shared.fetchLiveEmergencyCandidateURLs(
                timeout: 2.2,
                excluding: initialExcluded
            )
        }
        defer { liveGitHubTask.cancel() }

        var localPool: [String] = []
        var localSeen = triedNormalized
        for raw in activeURLs {
            let norm = AnisetteServersManager.normalizeServerURLString(raw)
            if !norm.isEmpty, localSeen.insert(norm).inserted {
                localPool.append(raw)
            }
        }
        let cachedBackups = await AnisetteServersManager.shared.getCachedEmergencyCandidateURLs(excluding: localSeen)
        for raw in cachedBackups {
            let norm = AnisetteServersManager.normalizeServerURLString(raw)
            if !norm.isEmpty, localSeen.insert(norm).inserted {
                localPool.append(raw)
            }
        }

        if !localPool.isEmpty {
            let pass1Local = try await probeAndVerifyPool(
                candidateURLStrings: localPool,
                alreadyTried: triedNormalized,
                timeoutPerCandidate: candidateTimeout,
                unattended: unattended,
                handlerBox: handlerBox,
                identitySnapshot: snapshot
            )
            triedNormalized = pass1Local.triedNormalized
            adiRejectedServers.append(contentsOf: pass1Local.adiRejectedServers)
            if let err = pass1Local.lastError {
                lastError = err
            }
            if let rescued = pass1Local.rescuedData {
                return rescued
            }
        }

        // 3. Test any newly discovered servers from live GitHub servers.json
        let freshGitHubCandidates = await liveGitHubTask.value.filter { raw in
            let norm = AnisetteServersManager.normalizeServerURLString(raw)
            return !norm.isEmpty && !triedNormalized.contains(norm)
        }

        if !freshGitHubCandidates.isEmpty {
            debugLog("[AnisetteProvider] Testing \(freshGitHubCandidates.count) newly fetched server(s) from GitHub servers.json...")
            let pass1Remote = try await probeAndVerifyPool(
                candidateURLStrings: freshGitHubCandidates,
                alreadyTried: triedNormalized,
                timeoutPerCandidate: candidateTimeout,
                unattended: unattended,
                handlerBox: handlerBox,
                identitySnapshot: snapshot
            )
            triedNormalized = pass1Remote.triedNormalized
            adiRejectedServers.append(contentsOf: pass1Remote.adiRejectedServers)
            if let err = pass1Remote.lastError {
                lastError = err
            }
            if let rescued = pass1Remote.rescuedData {
                return rescued
            }
        }

        // 4. Pass 2 Safety Net: If EVERY live server failed and at least one threw -45061 / not provisioned,
        // our local adi.pb itself may be stale/corrupted. Re-provision in RAM without touching saved identity unless it succeeds!
        if !adiRejectedServers.isEmpty {
            var uniqueAdiCandidates: [String] = []
            var seenAdi = Set<String>()
            // Prefer alternative servers over the originally broken primary first
            for urlStr in (adiRejectedServers.dropFirst() + adiRejectedServers.prefix(1)) {
                let norm = AnisetteServersManager.normalizeServerURLString(urlStr)
                if !norm.isEmpty, seenAdi.insert(norm).inserted {
                    uniqueAdiCandidates.append(urlStr)
                }
            }

            debugLog("[AnisetteProvider] All servers exhausted with ADI -45061 rejection. Attempting clean in-RAM ADI re-provision across \(min(4, uniqueAdiCandidates.count)) reachable V3 server(s)...")
            for candidateString in uniqueAdiCandidates.prefix(4) {
                try Task.checkCancellation()
                guard let candidateURL = URL(string: candidateString) else { continue }
                let freshID = UUID()
                do {
                    let rescued = try await fetchSingleServerWithHardTimeout(
                        serverURL: candidateURL,
                        timeout: candidateTimeout,
                        isPrimary: false,
                        unattended: unattended,
                        handlerBox: handlerBox,
                        identityOverride: (freshID, nil)
                    )
                    AnisetteConfigManager.shared.commitIdentity(
                        identifier: freshID,
                        newAdiBlob: rescued.newAdiBlob,
                        clearExistingBlobIfNil: true
                    )
                    await AnisetteBadServerQuarantine.shared.markHealthy(rescued.serverURL.absoluteString)
                    await AnisetteServersManager.shared.promoteWorkingServerAsCurrent(rescued.serverURL.absoluteString)
                    await AnisetteFetchCoordinator.shared.setLastServerURL(rescued.serverURL.absoluteString)
                    debugLog("[AnisetteProvider] Clean in-RAM re-provision succeeded on '\(rescued.serverURL.absoluteString)' and saved as active server!")
                    return rescued.data
                } catch is CancellationError {
                    throw CancellationError()
                } catch {
                    lastError = error
                }
            }
        }

        throw lastError ?? AnisetteError.noServersConfigured
    }

    private static func probeAndVerifyPool(
        candidateURLStrings: [String],
        alreadyTried: Set<String>,
        timeoutPerCandidate: TimeInterval,
        unattended: Bool,
        handlerBox: UncheckedHandlerBox,
        identitySnapshot: (identifier: UUID, adiBlob: Data?)
    ) async throws -> PoolVerificationOutcome {
        try Task.checkCancellation()

        var tried = alreadyTried
        var adiRejected: [String] = []
        var latestError: Error?

        let prioritizedPool = await AnisetteBadServerQuarantine.shared.prioritizeHealthy(candidateURLStrings)
        let orderedToTry = await probeAndRankCandidates(
            prioritizedPool,
            graceAfterEnoughTier1: 0.22,
            hardProbeTimeout: 1.5
        )

        for candidateString in orderedToTry {
            try Task.checkCancellation()
            let norm = AnisetteServersManager.normalizeServerURLString(candidateString)
            guard !norm.isEmpty,
                  tried.insert(norm).inserted,
                  let candidateURL = URL(string: candidateString) else {
                continue
            }

            do {
                let result = try await fetchSingleServerWithHardTimeout(
                    serverURL: candidateURL,
                    timeout: timeoutPerCandidate,
                    isPrimary: false,
                    unattended: unattended,
                    handlerBox: handlerBox,
                    identityOverride: identitySnapshot
                )
                AnisetteConfigManager.shared.commitIdentity(
                    identifier: identitySnapshot.identifier,
                    newAdiBlob: result.newAdiBlob
                )
                await AnisetteBadServerQuarantine.shared.markHealthy(result.serverURL.absoluteString)
                await AnisetteServersManager.shared.promoteWorkingServerAsCurrent(result.serverURL.absoluteString)
                await AnisetteFetchCoordinator.shared.setLastServerURL(result.serverURL.absoluteString)
                debugLog("[AnisetteProvider] Verified live server with genuine OTP: '\(result.serverURL.absoluteString)' -> promoted as new active server!")
                return PoolVerificationOutcome(
                    rescuedData: result.data,
                    triedNormalized: tried,
                    adiRejectedServers: adiRejected,
                    lastError: latestError
                )
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                latestError = error
                await AnisetteBadServerQuarantine.shared.markFailed(candidateString)
                if isAdiProvisionError(error) {
                    adiRejected.append(candidateString)
                }
                debugLog("[AnisetteProvider] Candidate '\(candidateString)' failed real OTP fetch (\(error.localizedDescription)) -> quarantined, trying next...")
            }
        }

        return PoolVerificationOutcome(
            rescuedData: nil,
            triedNormalized: tried,
            adiRejectedServers: adiRejected,
            lastError: latestError
        )
    }

    // MARK: - Parallel Reachability Ranker (Preserves 100% of Candidates)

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
            minTier1ForEarlyRelease: 5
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
            debugLog("[AnisetteProvider] Ranked \(ordered.count) candidate server(s) for real-OTP verification. Top candidate: \(ordered.first ?? "")")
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
                workerTask.cancel()
                let err: FastFailoverTimeoutError = isPrimary
                    ? .primaryTimedOut(timeout)
                    : .candidateTimedOut(serverURL.host ?? serverURL.absoluteString, timeout)
                gate.resolve(.failure(err))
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
            workerTask.cancel()
            timeoutTask.cancel()
            gate.resolve(.failure(CancellationError()))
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