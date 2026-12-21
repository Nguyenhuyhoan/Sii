//
//  AnisetteProvider.swift
//  SideStore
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
    let goldenSlot: GoldenAnisetteSlot
    let clientInfo: String?

    init(
        serverURL: URL,
        data: ALTAnisetteData,
        identityIdentifier: UUID,
        newAdiBlob: Data?,
        isFreshProvision: Bool,
        rttMilliseconds: Double,
        goldenSlot: GoldenAnisetteSlot = .primary,
        clientInfo: String? = nil
    ) {
        self.serverURL = serverURL
        self.data = data
        self.identityIdentifier = identityIdentifier
        self.newAdiBlob = newAdiBlob
        self.isFreshProvision = isFreshProvision
        self.rttMilliseconds = rttMilliseconds
        self.goldenSlot = goldenSlot
        self.clientInfo = clientInfo
    }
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
    case clockSkewed(String, TimeInterval)

    var errorDescription: String? {
        switch self {
        case .emptyOTPHeaders(let host):
            return "Anisette server (\(host)) returned empty OTP or MachineID headers."
        case .clockSkewed(let host, let skew):
            return "Anisette server (\(host)) clock skewed by \(Int(skew))s."
        }
    }
}

private actor ActiveHedgedRaceSession {
    private struct Waiter {
        let id: UUID
        let excludedNorm: Set<String>
        let continuation: CheckedContinuation<AnisettePreparedCandidate?, Never>
    }

    let slot: GoldenAnisetteSlot
    let forceFreshIdentity: Bool
    let createdAt: CFAbsoluteTime = CFAbsoluteTimeGetCurrent()

    private var readyQueue: [(candidate: AnisettePreparedCandidate, storedAt: CFAbsoluteTime)] = []
    private var seenNormalizedServers = Set<String>()
    private var waiters: [Waiter] = []
    private var isFinished = false
    private var isCancelled = false
    private var inFlightColdProvisions = 0
    private var succeededColdProvisions = 0
    private var coldProvisionWaiters: [CheckedContinuation<Bool, Never>] = []
    private var anyHTTPReached = false
    private var transientFailedURLs: [String] = []
    private var producerTask: Task<Void, Never>?

    init(slot: GoldenAnisetteSlot, forceFreshIdentity: Bool) {
        self.slot = slot
        self.forceFreshIdentity = forceFreshIdentity
    }

    func isUsable(maxAge: CFAbsoluteTime = 38.0) -> Bool {
        if isCancelled { return false }
        if (CFAbsoluteTimeGetCurrent() - createdAt) > maxAge { return false }
        if isFinished && readyQueue.isEmpty { return false }
        return true
    }

    func start(rankedURLs: [String]) {
        guard producerTask == nil else { return }
        let slotCopy = self.slot
        let forceFreshCopy = self.forceFreshIdentity

        producerTask = Task.detached(priority: .userInitiated) { [weak self] in
            guard let self else { return }
            guard !rankedURLs.isEmpty else {
                await self.finishProducer()
                return
            }

            let config = URLSessionConfiguration.ephemeral
            config.timeoutIntervalForRequest = 9.5
            config.timeoutIntervalForResource = 9.5
            config.waitsForConnectivity = false
            config.allowsCellularAccess = true
            config.allowsExpensiveNetworkAccess = true
            config.allowsConstrainedNetworkAccess = true
            config.httpMaximumConnectionsPerHost = 2
            let session = URLSession(configuration: config)
            defer { session.finishTasksAndInvalidate() }

            await withTaskGroup(of: Void.self) { group in
                for (index, rawURL) in rankedURLs.enumerated() {
                    group.addTask { [weak self] in
                        guard let self else { return }
                        // Phân tầng bắn cách nhau đúng 350ms mỗi đợt:
                        // 0ms (4 máy) -> +350ms (4 máy) -> +350ms (4 máy) -> +350ms (4 máy) -> +350ms (4 máy) -> +350ms (tất cả còn lại)
                        let waveIndex = min(index / 4, 5)
                        if waveIndex > 0 {
                            let delayNanoseconds = UInt64(waveIndex) * 350_000_000
                            do {
                                try await Task.sleep(nanoseconds: delayNanoseconds)
                            } catch {
                                return
                            }
                        }

                        if Task.isCancelled { return }
                        if await self.checkCancelled() { return }
                        if !OvernightRefreshBudgetClock.shared.hasAtLeast(3.4) {
                            return
                        }

                        let perServerTimeout = OvernightRefreshBudgetClock.shared.clampedTimeout(
                            9.5,
                            floor: 1.6,
                            safetyMargin: 3.2
                        )

                        if let candidate = await AnisetteProvider.fetchHedgedSingleV3Candidate(
                            rawURL: rawURL,
                            session: session,
                            slot: slotCopy,
                            forceFreshIdentity: forceFreshCopy,
                            timeout: perServerTimeout,
                            raceSession: self
                        ) {
                            await self.push(candidate)
                        }
                    }
                }
                await group.waitForAll()
            }

            await self.finishProducer()
        }
    }

    func checkCancelled() -> Bool {
        return isCancelled
    }

    func recordHTTPReached() {
        anyHTTPReached = true
    }

    func recordTransientNetworkFailure(_ rawURL: String) {
        transientFailedURLs.append(rawURL)
    }

    func shouldFetchMoreOTPs() -> Bool {
        if isCancelled || isFinished { return false }
        return !waiters.isEmpty || readyQueue.count < 4
    }

    func acquireColdProvisionSlot(maxConcurrent: Int = 2, maxSucceeded: Int = 2) async -> Bool {
        if isCancelled || isFinished || succeededColdProvisions >= maxSucceeded {
            return false
        }
        if inFlightColdProvisions < maxConcurrent {
            inFlightColdProvisions += 1
            return true
        }
        return await withCheckedContinuation { (cont: CheckedContinuation<Bool, Never>) in
            if self.isCancelled || self.isFinished || self.succeededColdProvisions >= maxSucceeded {
                cont.resume(returning: false)
                return
            }
            if self.inFlightColdProvisions < maxConcurrent {
                self.inFlightColdProvisions += 1
                cont.resume(returning: true)
                return
            }
            self.coldProvisionWaiters.append(cont)
        }
    }

    func releaseColdProvisionSlot(succeeded: Bool, maxSucceeded: Int = 2) {
        inFlightColdProvisions = max(0, inFlightColdProvisions - 1)
        if succeeded {
            succeededColdProvisions += 1
        }
        if isCancelled || isFinished || succeededColdProvisions >= maxSucceeded {
            let pending = coldProvisionWaiters
            coldProvisionWaiters.removeAll()
            for w in pending {
                w.resume(returning: false)
            }
            return
        }
        if !coldProvisionWaiters.isEmpty {
            inFlightColdProvisions += 1
            let next = coldProvisionWaiters.removeFirst()
            next.resume(returning: true)
        }
    }

    private func push(_ candidate: AnisettePreparedCandidate) {
        guard !isCancelled else { return }
        let norm = AnisetteServersManager.normalizeServerURLString(candidate.serverURLString)
        guard seenNormalizedServers.insert(norm).inserted else { return }

        if let waiterIdx = waiters.firstIndex(where: { !$0.excludedNorm.contains(norm) }) {
            let matched = waiters.remove(at: waiterIdx)
            matched.continuation.resume(returning: candidate)
            return
        }

        if readyQueue.count < 12 {
            readyQueue.append((candidate: candidate, storedAt: CFAbsoluteTimeGetCurrent()))
        }
    }

    private func finishProducer() {
        // Chống phạt oan khi mất sóng 4G hoàn toàn: Chỉ giảm nhẹ điểm máy timeout NẾU có ít nhất 1 máy bắt được HTTP!
        if anyHTTPReached && !transientFailedURLs.isEmpty {
            for failedURL in transientFailedURLs {
                AnisetteConfigManager.shared.recordServerTransientNetworkFailure(forServerURL: failedURL)
            }
        }
        transientFailedURLs.removeAll()
        isFinished = true
        let pending = waiters
        waiters.removeAll()
        for w in pending {
            w.continuation.resume(returning: nil)
        }
        let pendingCold = coldProvisionWaiters
        coldProvisionWaiters.removeAll()
        for cw in pendingCold {
            cw.resume(returning: false)
        }
    }

    func nextCandidate(excluding excludedNorm: Set<String>, maxWait: TimeInterval) async -> AnisettePreparedCandidate? {
        let now = CFAbsoluteTimeGetCurrent()
        readyQueue.removeAll { (now - $0.storedAt) > 38.0 }

        if let idx = readyQueue.firstIndex(where: {
            let norm = AnisetteServersManager.normalizeServerURLString($0.candidate.serverURLString)
            return !excludedNorm.contains(norm)
        }) {
            return readyQueue.remove(at: idx).candidate
        }

        if isFinished || isCancelled || maxWait <= 0.05 {
            return nil
        }

        let waiterID = UUID()
        let timeoutTask = Task<Void, Never> { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(maxWait * 1_000_000_000))
            await self?.expireWaiter(id: waiterID)
        }
        defer { timeoutTask.cancel() }

        return await withCheckedContinuation { (cont: CheckedContinuation<AnisettePreparedCandidate?, Never>) in
            if self.isFinished || self.isCancelled {
                cont.resume(returning: nil)
                return
            }
            if let idx = self.readyQueue.firstIndex(where: {
                let norm = AnisetteServersManager.normalizeServerURLString($0.candidate.serverURLString)
                return !excludedNorm.contains(norm)
            }) {
                let hit = self.readyQueue.remove(at: idx).candidate
                cont.resume(returning: hit)
                return
            }
            self.waiters.append(Waiter(id: waiterID, excludedNorm: excludedNorm, continuation: cont))
        }
    }

    private func expireWaiter(id: UUID) {
        guard let idx = waiters.firstIndex(where: { $0.id == id }) else { return }
        let expired = waiters.remove(at: idx)
        expired.continuation.resume(returning: nil)
    }

    func cancel() {
        guard !isCancelled else { return }
        isCancelled = true
        isFinished = true
        producerTask?.cancel()
        producerTask = nil
        readyQueue.removeAll()
        let pending = waiters
        waiters.removeAll()
        for w in pending {
            w.continuation.resume(returning: nil)
        }
        let pendingCold = coldProvisionWaiters
        coldProvisionWaiters.removeAll()
        for cw in pendingCold {
            cw.resume(returning: false)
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
            self.storeWinner(found)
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
    private let minIntervalBetweenSweeps: CFAbsoluteTime = 900.0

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
    let tier: Int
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
    private let defaultTTL: CFAbsoluteTime = 600.0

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
    private var activeRaceBySlot: [GoldenAnisetteSlot: ActiveHedgedRaceSession] = [:]

    func getOrStartRaceSession(
        slot: GoldenAnisetteSlot,
        forceFreshIdentity: Bool,
        rankedURLs: [String]
    ) async -> ActiveHedgedRaceSession {
        if !forceFreshIdentity,
           let existing = activeRaceBySlot[slot],
           existing.forceFreshIdentity == forceFreshIdentity,
           await existing.isUsable() {
            return existing
        }
        if let old = activeRaceBySlot[slot] {
            await old.cancel()
        }
        let freshSession = ActiveHedgedRaceSession(slot: slot, forceFreshIdentity: forceFreshIdentity)
        activeRaceBySlot[slot] = freshSession
        await freshSession.start(rankedURLs: rankedURLs)
        return freshSession
    }

    func peekHotCachedData(maxAge: CFAbsoluteTime) -> ALTAnisetteData? {
        guard let cached = hotCachedBox,
              (CFAbsoluteTimeGetCurrent() - hotCacheTimestamp) < maxAge else {
            return nil
        }
        return cached.data
    }

    func cancelAllRaceSessions() async {
        let sessions = Array(activeRaceBySlot.values)
        activeRaceBySlot.removeAll()
        for s in sessions {
            await s.cancel()
        }
    }

    func invalidateCache(clearRankedPool: Bool = false) {
        hotCachedBox = nil
        hotCacheTimestamp = 0
        stagedCandidateBox = nil
        stagedCandidateExpiry = 0
        pendingCandidate = nil
        if clearRankedPool {
            rankedInAppPool = []
            rankedInAppPoolTimestamp = 0
            let sessions = Array(activeRaceBySlot.values)
            activeRaceBySlot.removeAll()
            for s in sessions {
                Task { await s.cancel() }
            }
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
    private static let unattendedScoutDelayNanoseconds: UInt64 = 950_000_000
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

        AnisetteBackgroundFileProtection.relaxSideStoreIdentityDirectories()
        // Tải sẵn maychu.json vào bộ nhớ máy khi đang mở App để lúc chạy 4G + Phím tắt lấy ra dùng ngay
        _ = await AnisetteConfigManager.shared.preloadRemoteServerCatalogIfPossible(force: force)
        let baseCandidates = await AnisetteServersManager.shared.getAllCandidateServerURLsForPrebaking()
        let allCandidates = AnisetteConfigManager.shared.mergedServerURLs(baseURLs: baseCandidates)
        guard !allCandidates.isEmpty else {
            finishedCleanly = true
            return
        }

        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 3.2
        config.timeoutIntervalForResource = 3.2
        config.waitsForConnectivity = false
        config.allowsCellularAccess = true
        config.allowsExpensiveNetworkAccess = true
        config.allowsConstrainedNetworkAccess = true
        let pingSession = URLSession(configuration: config)
        defer { pingSession.finishTasksAndInvalidate() }

        // 1. Quét song song cả danh sách (kể cả V1 cũ) để cập nhật client_info V3 mới nhất hoặc phát hiện V1 đã lên V3!
        let liveV3URLs: [String] = await withTaskGroup(of: (String, Double)?.self) { group in
            for rawURL in allCandidates {
                group.addTask {
                    guard let probe = await probeSingleCandidate(rawURL, session: pingSession, timeout: 3.0),
                          probe.tier == 1 else {
                        return nil
                    }
                    return (rawURL, probe.rttMilliseconds)
                }
            }
            var alive: [(String, Double)] = []
            for await item in group {
                if let valid = item {
                    alive.append(valid)
                }
            }
            return alive.sorted { $0.1 < $1.1 }.map(\.0)
        }

        guard !liveV3URLs.isEmpty else {
            finishedCleanly = true
            return
        }

        let hasPrimaryGolden = AnisetteConfigManager.shared.hasReadyGoldenIdentity(slot: .primary)
        let hasBackupGolden = AnisetteConfigManager.shared.hasReadyGoldenIdentity(slot: .backup)

        // 2. Đảm bảo luôn ủ sẵn đủ 2 Chìa khóa Vàng (.primary & .backup) để chạy chung cho cả 13+ máy trên 4G!
        var slotsNeeded: [GoldenAnisetteSlot] = []
        if !hasPrimaryGolden { slotsNeeded.append(.primary) }
        if !hasBackupGolden { slotsNeeded.append(.backup) }

        for slot in slotsNeeded {
            for rawURL in liveV3URLs {
                if Task.isCancelled { return }
                if await isRunningUnattendedOrBackground() { return }
                guard let serverURL = URL(string: rawURL) else { continue }
                let freshID = UUID()
                do {
                    let res = try await fetchSingleServerWithHardTimeout(
                        serverURL: serverURL,
                        timeout: 5.5,
                        isPrimary: slot == .primary,
                        unattended: false,
                        strictV3Only: true,
                        handlerBox: UncheckedHandlerBox(handler: nil),
                        identityOverride: (freshID, nil)
                    )
                    if let blob = res.newAdiBlob {
                        let cInfo = AnisetteConfigManager.shared.cachedV3ClientMeta(forServerURL: rawURL)?.clientInfo
                        AnisetteConfigManager.shared.storeGoldenIdentity(
                            slot: slot,
                            identifier: freshID,
                            adiBlob: blob,
                            clientInfo: cInfo,
                            sourceServerURL: rawURL,
                            appleVerified: false
                        )
                        if slot == .primary {
                            AnisetteConfigManager.shared.commitIdentity(
                                forServerURL: rawURL,
                                identifier: freshID,
                                newAdiBlob: blob,
                                clearExistingBlobIfNil: false,
                                syncAsActiveLegacySlot: true
                            )
                        }
                        debugLog("[AnisetteProvider] Daytime Pre-Bake: Baked Portable Golden '\(slot.rawValue)' adi.pb via '\(rawURL)'.")
                        break
                    }
                } catch {
                    continue
                }
            }
        }

        AnisetteBackgroundFileProtection.relaxSideStoreIdentityDirectories()
        finishedCleanly = true
    }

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

    static func quarantineAppleRejectedServer(
        _ urlString: String? = nil,
        ttl: CFAbsoluteTime = 1_800,
        rejectedSlot: GoldenAnisetteSlot? = nil
    ) async {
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
        AnisetteConfigManager.shared.markServerAppleCooldown(resolved, durationSeconds: ttl)
        if let slot = rejectedSlot {
            let cInfo = AnisetteConfigManager.shared.cachedV3ClientMeta(forServerURL: resolved)?.clientInfo
            AnisetteConfigManager.shared.markGoldenSlotCooldownAndRotateIfPossible(
                slot: slot,
                clientInfo: cInfo,
                durationSeconds: ttl
            )
        }
        await AnisetteBadServerQuarantine.shared.markFailed(resolved, ttl: ttl)
        debugLog("[AnisetteProvider] Deprioritized Apple-rejected server '\(resolved)' for \(Int(ttl / 60))m.")
    }

    static func stagePreparedCandidateForNextFetch(_ candidate: AnisettePreparedCandidate) async {
        await AnisetteFetchCoordinator.shared.stageCandidate(candidate)
    }

    static func commitAppleVerifiedCandidate(_ candidate: AnisettePreparedCandidate) async {
        if let blob = candidate.newAdiBlob {
            AnisetteConfigManager.shared.storeGoldenIdentity(
                slot: candidate.goldenSlot,
                identifier: candidate.identityIdentifier,
                adiBlob: blob,
                clientInfo: candidate.clientInfo,
                sourceServerURL: candidate.serverURLString,
                appleVerified: true
            )
        }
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
        await AnisetteFetchCoordinator.shared.cancelAllRaceSessions()
        await AnisetteFetchCoordinator.shared.storeHotCache(candidate.data, serverURLString: candidate.serverURLString)
        debugLog("[AnisetteProvider] Apple approved using V3 server '\(candidate.serverURLString)' (\(String(format: "%.0f", candidate.rttMilliseconds))ms, slot=\(candidate.goldenSlot.rawValue)) -> locked as primary & cancelled remaining race!")
    }

    static func confirmDispatchedServerApprovedByApple() async {
        if let pending = await AnisetteFetchCoordinator.shared.consumePendingCandidate() {
            await commitAppleVerifiedCandidate(pending)
            return
        }
        await AnisetteFetchCoordinator.shared.cancelAllRaceSessions()
        guard !UserDefaults.standard.useOnDeviceAnisette else { return }
        if let lastURL = await AnisetteFetchCoordinator.shared.getLastServerURL(), !lastURL.isEmpty {
            AnisetteConfigManager.shared.markServerAppleVerified(lastURL)
            await AnisetteBadServerQuarantine.shared.markHealthy(lastURL)
            await AnisetteServersManager.shared.promoteWorkingServerAsCurrent(lastURL)
        }
    }

    private static func prioritizeProvisionedIdentitiesFirst(_ urls: [String]) -> [String] {
        return AnisetteConfigManager.shared.rankServersForHedgedV3Stream(
            urls,
            preferredCurrentURL: UserDefaults.standard.menuAnisetteURL
        )
    }

    private static func getRankedInAppCandidates(excluding excludedURLs: Set<String>) async -> [String] {
        let excludedNorm = Set(excludedURLs.map { AnisetteServersManager.normalizeServerURLString($0) }.filter { !$0.isEmpty })
        let baseRanked = await AnisetteServersManager.shared.getRankedCandidateURLsForHedgedStream()
        // Gộp thêm các máy chủ từ maychu.json ĐÃ LƯU SẴN TRONG MÁY (0ms đọc đĩa, không gọi GitHub khi chạy 4G + Phím tắt)
        let mergedAll = AnisetteConfigManager.shared.mergedServerURLs(baseURLs: baseRanked)
        let rankedAll = AnisetteConfigManager.shared.rankServersForHedgedV3Stream(
            mergedAll,
            preferredCurrentURL: UserDefaults.standard.menuAnisetteURL
        )

        var healthyFiltered: [String] = []
        var quarantinedFallback: [String] = []
        var seen = excludedNorm

        for raw in rankedAll {
            let norm = AnisetteServersManager.normalizeServerURLString(raw)
            guard !norm.isEmpty, seen.insert(norm).inserted else { continue }
            if await AnisetteBadServerQuarantine.shared.isQuarantined(raw) {
                quarantinedFallback.append(raw)
            } else {
                healthyFiltered.append(raw)
            }
        }

        // Luôn giữ phần đuôi để lỡ tất cả đều từng bị phạt ngắn hạn thì vẫn đua tiếp ở cuối!
        return healthyFiltered + quarantinedFallback
    }

    static func nextHedgedStreamCandidate(
        preferredSlot: GoldenAnisetteSlot = .primary,
        excluding excludedURLs: Set<String> = [],
        forceFreshIdentity: Bool = false,
        maxWait: TimeInterval = 9.5
    ) async -> AnisettePreparedCandidate? {
        let ranked = await getRankedInAppCandidates(excluding: [])
        guard !ranked.isEmpty else { return nil }

        let excludedNorm = Set(excludedURLs.map { AnisetteServersManager.normalizeServerURLString($0) }.filter { !$0.isEmpty })
        let hasRemainingServer = ranked.contains { raw in
            let norm = AnisetteServersManager.normalizeServerURLString(raw)
            return !norm.isEmpty && !excludedNorm.contains(norm)
        }
        guard hasRemainingServer else { return nil }

        let session = await AnisetteFetchCoordinator.shared.getOrStartRaceSession(
            slot: preferredSlot,
            forceFreshIdentity: forceFreshIdentity,
            rankedURLs: ranked
        )

        let effectiveWait = OvernightRefreshBudgetClock.shared.clampedTimeout(
            maxWait,
            floor: 1.2,
            safetyMargin: 3.0
        )
        if let candidate = await session.nextCandidate(excluding: excludedNorm, maxWait: effectiveWait) {
            await stagePreparedCandidateForNextFetch(candidate)
            return candidate
        }
        return nil
    }

    static func streamHedgedV3Candidates(
        preferredSlot: GoldenAnisetteSlot = .primary,
        excluding initialExcludedURLs: Set<String> = [],
        forceFreshIdentity: Bool = false
    ) -> AsyncStream<AnisettePreparedCandidate> {
        return AsyncStream { continuation in
            let consumerTask = Task {
                var excluded = initialExcludedURLs
                while !Task.isCancelled && OvernightRefreshBudgetClock.shared.hasAtLeast(3.8) {
                    guard let next = await nextHedgedStreamCandidate(
                        preferredSlot: preferredSlot,
                        excluding: excluded,
                        forceFreshIdentity: forceFreshIdentity,
                        maxWait: 9.5
                    ) else {
                        break
                    }
                    excluded.insert(next.serverURLString)
                    continuation.yield(next)
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in
                consumerTask.cancel()
            }
        }
    }

    static func prepareNextRankedCandidateForAppleVerification(
        excluding excludedURLs: Set<String> = [],
        forceFreshIdentity: Bool = false,
        timeoutPerServer: TimeInterval = 2.8,
        preferredSlot: GoldenAnisetteSlot = .primary
    ) async -> AnisettePreparedCandidate? {
        return await nextHedgedStreamCandidate(
            preferredSlot: preferredSlot,
            excluding: excludedURLs,
            forceFreshIdentity: forceFreshIdentity,
            maxWait: max(timeoutPerServer, 6.5)
        )
    }

    static func harvestParallelV3CandidatesForAppleFailover(
        maxCandidates: Int = 4,
        hardTimeout: TimeInterval = 2.6,
        excluding: Set<String> = [],
        forceFreshIdentity: Bool = false,
        preferredSlot: GoldenAnisetteSlot = .primary
    ) async -> [AnisettePreparedCandidate] {
        var collected: [AnisettePreparedCandidate] = []
        var excluded = excluding
        for idx in 0..<max(1, maxCandidates) {
            let waitLimit = (idx == 0) ? max(hardTimeout, 6.5) : 0.15
            guard let next = await nextHedgedStreamCandidate(
                preferredSlot: preferredSlot,
                excluding: excluded,
                forceFreshIdentity: forceFreshIdentity,
                maxWait: waitLimit
            ) else {
                break
            }
            collected.append(next)
            excluded.insert(next.serverURLString)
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
            if !UserDefaults.standard.disableAnisetteRotation,
               let recentCached = await AnisetteFetchCoordinator.shared.peekHotCachedData(maxAge: 25.0) {
                debugLog("[AnisetteProvider] Reusing fresh verified Anisette OTP for multi-app foreground batch.")
                return recentCached
            }
            debugLog("[AnisetteProvider] Fetching anisette via remote server (foreground manual mode)...")
            Task.detached(priority: .utility) {
                _ = await AnisetteConfigManager.shared.preloadRemoteServerCatalogIfPossible(force: false)
            }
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
        AnisetteBackgroundFileProtection.relaxSideStoreIdentityDirectories()

        // Đua phân tầng V3 (0ms Top 4 -> 350ms 4 máy kế -> 900ms toàn bộ máy còn lại, dùng chung Chìa khóa Vàng adi.pb)
        if let winner = await nextHedgedStreamCandidate(
            preferredSlot: .primary,
            excluding: [],
            forceFreshIdentity: false,
            maxWait: unattended ? 9.5 : 10.5
        ) {
            AnisetteBackgroundFileProtection.relaxSideStoreIdentityDirectories()
            await AnisetteBadServerQuarantine.shared.markHealthy(winner.serverURLString)
            await AnisetteFetchCoordinator.shared.setPendingCandidate(winner)
            await AnisetteFetchCoordinator.shared.setLastServerURL(winner.serverURLString)
            debugLog("[AnisetteProvider] Hedged V3 race winner '\(winner.serverURLString)' returned verified OTP in \(String(format: "%.0f", winner.rttMilliseconds))ms.")
            return winner.data
        }

        // Dự phòng cho chế độ bấm tay thủ công nếu người dùng ép dùng máy chủ đặc biệt có handler cảnh báo
        if !unattended {
            let handlerBox = UncheckedHandlerBox(handler: handler)
            let baseEmergency = await AnisetteServersManager.shared.getCachedEmergencyCandidateURLs()
            let inAppCandidates = AnisetteConfigManager.shared.mergedServerURLs(baseURLs: baseEmergency)
            if !inAppCandidates.isEmpty {
                let outcome = try await probeAndVerifyPool(
                    candidateURLStrings: inAppCandidates,
                    alreadyTried: [],
                    timeoutPerCandidate: manualSingleServerTimeout,
                    unattended: false,
                    handlerBox: handlerBox,
                    previouslyFailedServers: []
                )
                if let rescued = outcome.rescuedData {
                    return rescued
                }
                if let err = outcome.lastError {
                    throw AnisetteFailoverExhaustedError(underlyingError: err)
                }
            }
        }

        throw AnisetteFailoverExhaustedError(
            underlyingError: FastFailoverTimeoutError.primaryTimedOut(9.5)
        )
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

        return PoolVerificationOutcome(
            rescuedData: nil,
            triedNormalized: tried,
            adiRejectedServers: adiRejected,
            lastError: latestError
        )
    }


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

    fileprivate static func fetchHedgedSingleV3Candidate(
        rawURL: String,
        session: URLSession,
        slot: GoldenAnisetteSlot,
        forceFreshIdentity: Bool,
        timeout: TimeInterval,
        raceSession: ActiveHedgedRaceSession
    ) async -> AnisettePreparedCandidate? {
        let trimmed = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanBase = trimmed.hasSuffix("/") ? String(trimmed.dropLast()) : trimmed
        guard let serverURL = URL(string: cleanBase),
              let v3ClientInfoURL = URL(string: cleanBase + "/v3/client_info") else {
            return nil
        }

        let overallStart = CFAbsoluteTimeGetCurrent()

        // Bước 1: Kiểm tra thức tỉnh V3 song song không khóa (kèm chống hụt DNS 4G < 350ms + tự nhận diện nếu V1 đã lên V3)
        var detectedClientMeta: CachedV3ServerClientMeta?
        for bounceAttempt in 0..<2 {
            if Task.isCancelled { return nil }
            if await raceSession.checkCancelled() { return nil }
            let attemptStart = CFAbsoluteTimeGetCurrent()
            let elapsed = attemptStart - overallStart
            let reqTimeout = max(1.2, timeout - elapsed)

            var req = URLRequest(url: v3ClientInfoURL)
            req.httpMethod = "GET"
            req.timeoutInterval = reqTimeout
            req.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
            req.allowsCellularAccess = true
            req.allowsExpensiveNetworkAccess = true
            req.allowsConstrainedNetworkAccess = true
            req.setValue("application/json", forHTTPHeaderField: "Accept")

            do {
                let (data, resp) = try await session.data(for: req)
                await raceSession.recordHTTPReached()
                guard let http = resp as? HTTPURLResponse else { return nil }

                if (200...299).contains(http.statusCode),
                   let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                    let cInfo = (json["client_info"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                    let uAgent = (json["user_agent"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                    if let cInfo, !cInfo.isEmpty {
                        let meta = CachedV3ServerClientMeta(
                            clientInfo: cInfo,
                            userAgent: uAgent ?? AppConstants.Anisette.defaultUserAgent
                        )
                        AnisetteConfigManager.shared.saveCachedV3ClientMeta(meta, forServerURL: trimmed)
                        detectedClientMeta = meta
                        break
                    } else if uAgent != nil {
                        let meta = CachedV3ServerClientMeta(
                            clientInfo: AppConstants.Anisette.defaultClientInfo,
                            userAgent: uAgent!
                        )
                        AnisetteConfigManager.shared.saveCachedV3ClientMeta(meta, forServerURL: trimmed)
                        detectedClientMeta = meta
                        break
                    }
                }

                // Nếu trả 404/405/400 trên /v3/client_info -> Đang là V1: Xếp xuống cuối (900ms), KHÔNG khai tử để mai mốt lên V3 tự chạy!
                if http.statusCode == 404 || http.statusCode == 405 || http.statusCode == 400 || (200...299).contains(http.statusCode) {
                    AnisetteConfigManager.shared.markServerCurrentlyLegacyV1(forServerURL: trimmed)
                    return nil
                }

                await raceSession.recordTransientNetworkFailure(trimmed)
                return nil
            } catch {
                if Task.isCancelled { return nil }
                let bounceElapsed = CFAbsoluteTimeGetCurrent() - attemptStart
                // Bounce Guard: Vừa bật 4G chưa kịp có DNS làm văng lỗi < 350ms -> nghỉ 450ms rồi thử lại 1 lần!
                if bounceAttempt == 0 && bounceElapsed < 0.35 {
                    try? await Task.sleep(nanoseconds: 450_000_000)
                    continue
                }
                await raceSession.recordTransientNetworkFailure(trimmed)
                return nil
            }
        }

        guard let clientMeta = detectedClientMeta,
              !Task.isCancelled,
              !(await raceSession.checkCancelled()),
              await raceSession.shouldFetchMoreOTPs() else {
            return nil
        }

        // Bước 2: Lấy Chìa khóa Vàng adi.pb dùng chung (mượn vé có hoàn trả để nếu máy đầu lỗi thì máy sống cuối cùng vẫn lấy được vé 100%)
        let initialIdentity: (identifier: UUID, adiBlob: Data?)
        let isColdProvision: Bool
        if forceFreshIdentity {
            guard await raceSession.acquireColdProvisionSlot() else { return nil }
            initialIdentity = (UUID(), nil)
            isColdProvision = true
        } else {
            let resolved = AnisetteConfigManager.shared.resolvePortableIdentity(
                forServerURL: trimmed,
                clientInfo: clientMeta.clientInfo,
                preferredSlot: slot
            )
            if resolved.adiBlob == nil {
                guard await raceSession.acquireColdProvisionSlot() else { return nil }
                isColdProvision = true
            } else {
                isColdProvision = false
            }
            initialIdentity = (resolved.identifier, resolved.adiBlob)
        }

        var coldSlotSucceeded = false
        defer {
            if isColdProvision {
                let ok = coldSlotSucceeded
                Task {
                    await raceSession.releaseColdProvisionSlot(succeeded: ok)
                }
            }
        }

        guard !Task.isCancelled,
              !(await raceSession.checkCancelled()),
              await raceSession.shouldFetchMoreOTPs() else {
            return nil
        }

        // Bước 3: Máy V3 này đã thức -> Giới hạn timeout gọn (2.8s nếu có sẵn adi.pb, 4.8s nếu tạo mới) để không bao giờ kẹt cổng
        let idealStepTimeout: TimeInterval = isColdProvision ? 4.8 : 2.8
        let otpTimeout = OvernightRefreshBudgetClock.shared.clampedTimeout(
            idealStepTimeout,
            floor: 1.4,
            safetyMargin: 2.8
        )

        do {
            let res = try await fetchSingleServerWithHardTimeout(
                serverURL: serverURL,
                timeout: otpTimeout,
                isPrimary: false,
                unattended: true,
                strictV3Only: true,
                handlerBox: UncheckedHandlerBox(handler: nil),
                identityOverride: initialIdentity
            )
            let totalSeconds = max(0.02, CFAbsoluteTimeGetCurrent() - overallStart)
            let rttMs = totalSeconds * 1000.0
            let effectiveBlob = res.newAdiBlob ?? initialIdentity.adiBlob

            if let newlyCreated = res.newAdiBlob {
                AnisetteConfigManager.shared.storeGoldenIdentity(
                    slot: slot,
                    identifier: initialIdentity.identifier,
                    adiBlob: newlyCreated,
                    clientInfo: clientMeta.clientInfo,
                    sourceServerURL: trimmed,
                    appleVerified: false
                )
                AnisetteConfigManager.shared.commitIdentity(
                    forServerURL: trimmed,
                    identifier: initialIdentity.identifier,
                    newAdiBlob: newlyCreated,
                    clearExistingBlobIfNil: false,
                    syncAsActiveLegacySlot: false
                )
            }

            AnisetteConfigManager.shared.recordServerV3OTPResponse(
                forServerURL: trimmed,
                latencySeconds: totalSeconds
            )
            coldSlotSucceeded = true

            return AnisettePreparedCandidate(
                serverURL: res.serverURL,
                data: res.data,
                identityIdentifier: initialIdentity.identifier,
                newAdiBlob: effectiveBlob,
                isFreshProvision: isColdProvision,
                rttMilliseconds: rttMs,
                goldenSlot: slot,
                clientInfo: clientMeta.clientInfo
            )
        } catch {
            // Nếu máy V3 này không tương thích với adi.pb chung (-45061) -> Cấp mới ngay trên máy đang thức này!
            if !forceFreshIdentity && isAdiProvisionError(error) && OvernightRefreshBudgetClock.shared.hasAtLeast(4.8) {
                let freshID = UUID()
                let rescueTimeout = OvernightRefreshBudgetClock.shared.clampedTimeout(4.2, floor: 1.8, safetyMargin: 2.8)
                if let rescued = try? await fetchSingleServerWithHardTimeout(
                    serverURL: serverURL,
                    timeout: rescueTimeout,
                    isPrimary: false,
                    unattended: true,
                    strictV3Only: true,
                    handlerBox: UncheckedHandlerBox(handler: nil),
                    identityOverride: (freshID, nil)
                ) {
                    let totalSeconds = max(0.02, CFAbsoluteTimeGetCurrent() - overallStart)
                    if let newlyCreated = rescued.newAdiBlob {
                        AnisetteConfigManager.shared.storeGoldenIdentity(
                            slot: slot,
                            identifier: freshID,
                            adiBlob: newlyCreated,
                            clientInfo: clientMeta.clientInfo,
                            sourceServerURL: trimmed,
                            appleVerified: false
                        )
                        AnisetteConfigManager.shared.commitIdentity(
                            forServerURL: trimmed,
                            identifier: freshID,
                            newAdiBlob: newlyCreated,
                            clearExistingBlobIfNil: true,
                            syncAsActiveLegacySlot: false
                        )
                    }
                    AnisetteConfigManager.shared.recordServerV3OTPResponse(
                        forServerURL: trimmed,
                        latencySeconds: totalSeconds
                    )
                    coldSlotSucceeded = true
                    return AnisettePreparedCandidate(
                        serverURL: rescued.serverURL,
                        data: rescued.data,
                        identityIdentifier: freshID,
                        newAdiBlob: rescued.newAdiBlob,
                        isFreshProvision: true,
                        rttMilliseconds: totalSeconds * 1000.0,
                        goldenSlot: slot,
                        clientInfo: clientMeta.clientInfo
                    )
                }
            }

            if error is AnisettePayloadValidationError {
                AnisetteConfigManager.shared.markServerAppleCooldown(trimmed, durationSeconds: 1800)
            } else if !(error is CancellationError) {
                await raceSession.recordTransientNetworkFailure(trimmed)
            }
            return nil
        }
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
        v3Req.allowsCellularAccess = true
        v3Req.allowsExpensiveNetworkAccess = true
        v3Req.allowsConstrainedNetworkAccess = true
        v3Req.setValue("application/json", forHTTPHeaderField: "Accept")

        do {
            let (data, response) = try await session.data(for: v3Req)
            let rtt = (CFAbsoluteTimeGetCurrent() - start) * 1000.0
            guard let http = response as? HTTPURLResponse else { return nil }

            if (200...299).contains(http.statusCode),
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               (json["client_info"] != nil || json["user_agent"] != nil || json["X-Apple-I-MD"] != nil) {
                let cInfo = (json["client_info"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? AppConstants.Anisette.defaultClientInfo
                let uAgent = (json["user_agent"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? AppConstants.Anisette.defaultUserAgent
                AnisetteConfigManager.shared.saveCachedV3ClientMeta(
                    CachedV3ServerClientMeta(clientInfo: cInfo, userAgent: uAgent),
                    forServerURL: trimmed
                )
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
            v1Req.allowsCellularAccess = true
            v1Req.allowsExpensiveNetworkAccess = true
            v1Req.allowsConstrainedNetworkAccess = true
            if let (v1Data, v1Resp) = try? await session.data(for: v1Req),
               let v1Http = v1Resp as? HTTPURLResponse {
                let totalRtt = (CFAbsoluteTimeGetCurrent() - start) * 1000.0
                if (200...299).contains(v1Http.statusCode),
                   let v1Json = try? JSONSerialization.jsonObject(with: v1Data) as? [String: Any],
                   v1Json["X-Apple-I-MD"] != nil {
                    AnisetteConfigManager.shared.markServerCurrentlyLegacyV1(forServerURL: trimmed)
                    return ProbedCandidate(urlString: trimmed, tier: 2, rttMilliseconds: totalRtt + 15_000)
                }
                if v1Http.statusCode >= 500 {
                    return ProbedCandidate(urlString: trimmed, tier: 3, rttMilliseconds: totalRtt + 50_000)
                }
            }

            AnisetteConfigManager.shared.markServerCurrentlyLegacyV1(forServerURL: trimmed)
            return ProbedCandidate(urlString: trimmed, tier: 2, rttMilliseconds: rtt)
        } catch {
            return nil
        }
    }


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

        return try await SideSignSerialGate.shared.withExclusiveAccess {
            try Task.checkCancellation()
            let gate = SingleResumeGate<SingleServerFetchResult>()

            let workerTask = Task<Void, Never> {
                do {
                    try Task.checkCancellation()
                    let provider = SideSign.AnisetteDataManager.shared
                    provider.clearCache()
                    let (anisetteData, newAdiBlob) = try await provider.fetchAnisetteDataWithFailover(
                        servers: [serverURL],
                        startIndex: 0,
                        identifier: identifier,
                        existingAdiBlob: existingBlob,
                        headers: headers,
                        onError: { error in
                            if let anisetteError = error as? SideSign.AnisetteError,
                               case .outdatedV1Server(let v1URL, _) = anisetteError {
                                AnisetteConfigManager.shared.markServerCurrentlyLegacyV1(forServerURL: v1URL.absoluteString)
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
                    let fetchResult = SingleServerFetchResult(
                        data: anisetteData,
                        newAdiBlob: newAdiBlob,
                        serverURL: serverURL
                    )

                    guard isGenuineAnisetteData(fetchResult.data) else {
                        throw AnisettePayloadValidationError.emptyOTPHeaders(serverURL.host ?? serverURL.absoluteString)
                    }

                    // Chặn đứng các VPS bị trôi lệch đồng hồ > 120 giây ngay trên iPhone trước khi gửi lên Apple!
                    if let skew = anisetteClockSkewSeconds(fetchResult.data), abs(skew) > 120.0 {
                        throw AnisettePayloadValidationError.clockSkewed(serverURL.host ?? serverURL.absoluteString, skew)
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
    }

    private static func anisetteClockSkewSeconds(_ data: ALTAnisetteData) -> TimeInterval? {
        if let nsObj = (data as Any) as? NSObject {
            let dateSel = NSSelectorFromString("date")
            if nsObj.responds(to: dateSel),
               let rawDate = nsObj.perform(dateSel)?.takeUnretainedValue() as? Date {
                return rawDate.timeIntervalSinceNow
            }
        }
        let mirror = Mirror(reflecting: data)
        for child in mirror.children where child.label == "date" {
            if let rawDate = child.value as? Date {
                return rawDate.timeIntervalSinceNow
            }
        }
        return nil
    }

    private static func isGenuineAnisetteData(_ data: ALTAnisetteData) -> Bool {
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