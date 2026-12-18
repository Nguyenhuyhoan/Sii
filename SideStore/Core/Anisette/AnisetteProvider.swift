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
}

private struct SingleServerFetchResult: @unchecked Sendable {
    let data: ALTAnisetteData
    let newAdiBlob: Data?
    let serverURL: URL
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

private struct ProbedCandidate: Sendable {
    let urlString: String
    let tier: Int // 1 = Verified Anisette JSON 200, 2 = Reachable HTTPS non-5xx
    let rttMilliseconds: Double
}

private actor ParallelProbeCollector {
    private var tier1: [ProbedCandidate] = []
    private var tier2: [ProbedCandidate] = []
    private var completedCount: Int = 0
    private let totalCount: Int
    private var earlyWaitContinuation: CheckedContinuation<Void, Never>?
    private var didTriggerEarlyRelease = false

    init(totalCount: Int) {
        self.totalCount = totalCount
    }

    func record(_ candidate: ProbedCandidate?) {
        completedCount += 1
        if let candidate = candidate {
            if candidate.tier == 1 {
                tier1.append(candidate)
                if !didTriggerEarlyRelease {
                    didTriggerEarlyRelease = true
                    let cont = earlyWaitContinuation
                    earlyWaitContinuation = nil
                    cont?.resume()
                }
            } else {
                tier2.append(candidate)
            }
        }
        if completedCount >= totalCount, !didTriggerEarlyRelease {
            didTriggerEarlyRelease = true
            let cont = earlyWaitContinuation
            earlyWaitContinuation = nil
            cont?.resume()
        }
    }

    func waitForFirstTier1OrAllDone() async {
        if didTriggerEarlyRelease || completedCount >= totalCount || !tier1.isEmpty {
            return
        }
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            if didTriggerEarlyRelease || completedCount >= totalCount || !tier1.isEmpty {
                cont.resume()
            } else {
                earlyWaitContinuation = cont
            }
        }
    }

    func forceReleaseWaiters() {
        didTriggerEarlyRelease = true
        let cont = earlyWaitContinuation
        earlyWaitContinuation = nil
        cont?.resume()
    }

    func rankedURLs() -> [String] {
        let sortedTier1 = tier1.sorted { $0.rttMilliseconds < $1.rttMilliseconds }.map(\.urlString)
        let sortedTier2 = tier2.sorted { $0.rttMilliseconds < $1.rttMilliseconds }.map(\.urlString)
        return sortedTier1 + sortedTier2
    }
}

private actor AnisetteFetchCoordinator {
    static let shared = AnisetteFetchCoordinator()

    private var hotCachedBox: UncheckedAnisetteBox?
    private var hotCacheTimestamp: CFAbsoluteTime = 0
    private let unattendedCacheTTL: CFAbsoluteTime = 20.0
    private var inFlightUnattendedTask: Task<UncheckedAnisetteBox, Error>?

    func invalidateCache() {
        hotCachedBox = nil
        hotCacheTimestamp = 0
    }

    func fetchCoalescedUnattended(operation: @Sendable @escaping () async throws -> UncheckedAnisetteBox) async throws -> ALTAnisetteData {
        let now = CFAbsoluteTimeGetCurrent()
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
        return box.data
    }

    func storeHotCache(_ data: ALTAnisetteData) {
        hotCachedBox = UncheckedAnisetteBox(data: data)
        hotCacheTimestamp = CFAbsoluteTimeGetCurrent()
    }
}

enum AnisetteProvider {
    private static let primaryUnattendedTimeout: TimeInterval = 2.4
    private static let candidateUnattendedTimeout: TimeInterval = 2.8

    static func invalidateHotCache() async {
        await AnisetteFetchCoordinator.shared.invalidateCache()
    }

    /// Pre-warms Anisette in parallel with Database/Minimuxer boot during 6 AM Shortcut runs
    /// so dead primary servers are detected and replaced before Apple Developer authentication even starts.
    static func prewarmForAutomatedRefreshIfNeeded() async {
        guard !UserDefaults.standard.useOnDeviceAnisette else { return }
        do {
            _ = try await fetch(handler: nil)
        } catch {
            debugLog("[AnisetteProvider] Pre-warm attempt finished with error (will retry on demand): \(error.localizedDescription)")
        }
    }

    static func fetch(handler: AnisetteServerHandler? = nil) async throws -> ALTAnisetteData {
        let unattended = await isRunningUnattendedOrBackground()

        if UserDefaults.standard.useOnDeviceAnisette {
            debugLog("[AnisetteProvider] Fetching anisette via On-Device Anisette (ODA)...")
            do {
                return try await OnDeviceAnisetteManager.shared.fetchAnisetteData()
            } catch {
                guard unattended else { throw error }
                debugLog("[AnisetteProvider] ODA failed during unattended background run (\(error.localizedDescription)). Falling back to emergency remote Anisette race...")
                return try await AnisetteFetchCoordinator.shared.fetchCoalescedUnattended {
                    let result = try await fetchRemoteUnattendedResilient()
                    return UncheckedAnisetteBox(data: result)
                }
            }
        }

        if unattended {
            debugLog("[AnisetteProvider] Fetching anisette in unattended/background mode with fast failover protection...")
            return try await AnisetteFetchCoordinator.shared.fetchCoalescedUnattended {
                let result = try await fetchRemoteUnattendedResilient()
                return UncheckedAnisetteBox(data: result)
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

    // MARK: - Foreground Manual Mode (Respects disableAnisetteRotation)

    private static func fetchRemoteManual(handler: AnisetteServerHandler? = nil) async throws -> ALTAnisetteData {
        let serverUrlStrings = await AnisetteServersManager.shared.getActiveServerURLs()
        let servers = serverUrlStrings.compactMap { URL(string: $0) }
        guard !servers.isEmpty else {
            throw AnisetteError.noServersConfigured
        }

        let lastServer = UserDefaults.standard.menuAnisetteURL
        let normalizedLast = AnisetteServersManager.normalizeServerURLString(lastServer)
        let startIndex = servers.firstIndex(where: {
            AnisetteServersManager.normalizeServerURLString($0.absoluteString) == normalizedLast
        }) ?? 0

        let provider = SideSign.AnisetteDataManager.shared
        let existingBlob = AnisetteConfigManager.shared.anisetteAdiBlob.flatMap { Data(base64Encoded: $0) }
        let identifier = await AnisetteConfigManager.shared.resolveDeviceIdentifier()
        let headers = await AnisetteConfigManager.shared.makeRequestHeaders()

        var winningServerURL: URL?

        do {
            let (anisetteData, newAdiBlob) = try await provider.fetchAnisetteDataWithFailover(
                servers: UserDefaults.standard.disableAnisetteRotation ? [servers[startIndex]] : servers,
                startIndex: UserDefaults.standard.disableAnisetteRotation ? 0 : startIndex,
                identifier: identifier,
                existingAdiBlob: existingBlob,
                headers: headers,
                onError: { error in
                    if let anisetteError = error as? SideSign.AnisetteError,
                       case .outdatedV1Server(let serverURL, _) = anisetteError {
                        if UserDefaults.standard.defaultServerURL == serverURL.absoluteString {
                            return true
                        }
                        if let handler = handler {
                            let shouldContinue = try await handler.warnOutdatedAnisetteServer()
                            if shouldContinue {
                                UserDefaults.standard.defaultServerURL = serverURL.absoluteString
                            }
                            return shouldContinue
                        }
                    }
                    return false
                },
                onSuccess: { successfulServer in
                    winningServerURL = successfulServer
                    UserDefaults.standard.menuAnisetteURL = successfulServer.absoluteString
                    debugLog("[AnisetteProvider] Successfully fetched Anisette data from \(successfulServer.absoluteString)")
                }
            )

            if let freshBlob = newAdiBlob {
                AnisetteConfigManager.shared.anisetteAdiBlob = freshBlob.base64EncodedString()
            }
            if let winner = winningServerURL {
                await AnisetteServersManager.shared.promoteWorkingServerAsCurrent(winner.absoluteString)
            }
            return anisetteData
        } catch {
            Task.detached(priority: .utility) {
                await AnisetteServersManager.shared.syncOnFailureIfNeeded()
            }
            throw error
        }
    }

    // MARK: - 6 AM Unattended / Shortcut Mode (Fast Cap + Emergency Parallel Race + Option A Save)

    private static func fetchRemoteUnattendedResilient() async throws -> ALTAnisetteData {
        var triedNormalized = Set<String>()
        var lastError: Error?

        // 1. Fast-Track Primary Server Probe (2.4s hard wall-clock ceiling)
        let configuredPrimary = UserDefaults.standard.menuAnisetteURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let activeURLs = await AnisetteServersManager.shared.getActiveServerURLs()
        let initialURLString = !configuredPrimary.isEmpty ? configuredPrimary : (activeURLs.first ?? "")

        if !initialURLString.isEmpty, let primaryURL = URL(string: initialURLString) {
            triedNormalized.insert(AnisetteServersManager.normalizeServerURLString(initialURLString))
            do {
                let primaryResult = try await fetchSingleServerWithHardTimeout(
                    serverURL: primaryURL,
                    timeout: primaryUnattendedTimeout,
                    isPrimary: true
                )
                if let freshBlob = primaryResult.newAdiBlob {
                    AnisetteConfigManager.shared.anisetteAdiBlob = freshBlob.base64EncodedString()
                }
                UserDefaults.standard.menuAnisetteURL = primaryResult.serverURL.absoluteString
                debugLog("[AnisetteProvider] Unattended primary server succeeded quickly: \(primaryResult.serverURL.absoluteString)")
                return primaryResult.data
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                lastError = error
                debugLog("[AnisetteProvider] Unattended primary server '\(initialURLString)' failed/slow (\(error.localizedDescription)). Triggering emergency servers.json parallel failover (overriding disableAnisetteRotation if set)...")
            }
        }

        // 2. Emergency Failover: Race local backup candidates immediately while pulling fresh GitHub servers.json in parallel
        let initialExcluded = triedNormalized
        let liveGitHubTask = Task<[String], Never> {
            await AnisetteServersManager.shared.fetchLiveEmergencyCandidateURLs(
                timeout: 2.0,
                excluding: initialExcluded
            )
        }
        defer { liveGitHubTask.cancel() }

        let cachedCandidates = await AnisetteServersManager.shared.getCachedEmergencyCandidateURLs(excluding: triedNormalized)
        if !cachedCandidates.isEmpty {
            if let rescued = try await probeAndFetchFromPool(
                candidateURLStrings: cachedCandidates,
                triedNormalized: &triedNormalized,
                lastError: &lastError
            ) {
                return rescued
            }
        }

        // 3. If cached candidates were exhausted or stale, immediately try newly fetched GitHub servers.json candidates
        let freshGitHubCandidates = await liveGitHubTask.value.filter { raw in
            !triedNormalized.contains(AnisetteServersManager.normalizeServerURLString(raw))
        }

        if !freshGitHubCandidates.isEmpty {
            debugLog("[AnisetteProvider] Trying \(freshGitHubCandidates.count) newly fetched server(s) from GitHub servers.json...")
            if let rescued = try await probeAndFetchFromPool(
                candidateURLStrings: freshGitHubCandidates,
                triedNormalized: &triedNormalized,
                lastError: &lastError
            ) {
                return rescued
            }
        }

        throw lastError ?? AnisetteError.noServersConfigured
    }

    private static func probeAndFetchFromPool(
        candidateURLStrings: [String],
        triedNormalized: inout Set<String>,
        lastError: inout Error?
    ) async throws -> ALTAnisetteData? {
        try Task.checkCancellation()

        let rankedLiveURLs = await probeAndRankCandidates(
            candidateURLStrings,
            graceAfterFirstTier1: 0.18,
            hardProbeTimeout: 1.6
        )

        // Fallback tail: if strict probing found 0 due to unusual proxy behavior, still test up to 2 raw candidates
        var orderedToTry = rankedLiveURLs
        if orderedToTry.isEmpty {
            orderedToTry = Array(candidateURLStrings.prefix(2))
        }

        for candidateString in orderedToTry {
            try Task.checkCancellation()
            let norm = AnisetteServersManager.normalizeServerURLString(candidateString)
            guard triedNormalized.insert(norm).inserted,
                  let candidateURL = URL(string: candidateString) else {
                continue
            }

            do {
                let result = try await fetchSingleServerWithHardTimeout(
                    serverURL: candidateURL,
                    timeout: candidateUnattendedTimeout,
                    isPrimary: false
                )
                if let freshBlob = result.newAdiBlob {
                    AnisetteConfigManager.shared.anisetteAdiBlob = freshBlob.base64EncodedString()
                }
                // Option A: Permanently save the newly discovered fastest working server as current
                await AnisetteServersManager.shared.promoteWorkingServerAsCurrent(result.serverURL.absoluteString)
                debugLog("[AnisetteProvider] Emergency failover rescued refresh using '\(result.serverURL.absoluteString)' and saved as new active server!")
                return result.data
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                lastError = error
                debugLog("[AnisetteProvider] Candidate '\(candidateString)' rejected during full Anisette fetch: \(error.localizedDescription)")
            }
        }

        return nil
    }

    // MARK: - Parallel Low-Latency Anisette Endpoint Prober

    private static func probeAndRankCandidates(
        _ urls: [String],
        graceAfterFirstTier1: TimeInterval,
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

        let cappedCandidates = Array(urls.prefix(12))
        let collector = ParallelProbeCollector(totalCount: cappedCandidates.count)

        let probeTasks: [Task<Void, Never>] = cappedCandidates.map { urlString in
            Task {
                let outcome = await probeSingleCandidate(urlString, session: session, timeout: hardProbeTimeout)
                await collector.record(outcome)
            }
        }

        let hardCeilingTask = Task {
            try? await Task.sleep(nanoseconds: UInt64(hardProbeTimeout * 1_000_000_000))
            await collector.forceReleaseWaiters()
        }

        await collector.waitForFirstTier1OrAllDone()
        if !Task.isCancelled {
            // Brief 180ms grace window so any even-lower-latency server finishing right alongside Winner #1 is captured
            try? await Task.sleep(nanoseconds: UInt64(graceAfterFirstTier1 * 1_000_000_000))
        }

        hardCeilingTask.cancel()
        for task in probeTasks {
            task.cancel()
        }

        let ranked = await collector.rankedURLs()
        if !ranked.isEmpty {
            debugLog("[AnisetteProvider] Parallel probe ranked \(ranked.count)/\(cappedCandidates.count) live server(s). Fastest: \(ranked.first ?? "")")
        }
        return ranked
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

        // 1. Check standard Anisette V3 `/v3/client_info` endpoint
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
               (json["client_info"] != nil || json["user_agent"] != nil) {
                return ProbedCandidate(urlString: trimmed, tier: 1, rttMilliseconds: rtt)
            }

            // Reject server-side / Cloudflare dead origin codes immediately
            if http.statusCode >= 500 {
                return nil
            }

            // If 404/405 on /v3/client_info, check if it's a live V1 server on root `/`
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
                    return ProbedCandidate(urlString: trimmed, tier: 1, rttMilliseconds: totalRtt)
                }
                if v1Http.statusCode >= 500 {
                    return nil
                }
            }

            return ProbedCandidate(urlString: trimmed, tier: 2, rttMilliseconds: rtt)
        } catch {
            return nil
        }
    }

    // MARK: - Hard Wall-Clock Bounded SideSign Fetch

    private static func fetchSingleServerWithHardTimeout(
        serverURL: URL,
        timeout: TimeInterval,
        isPrimary: Bool
    ) async throws -> SingleServerFetchResult {
        try Task.checkCancellation()

        let existingBlob = AnisetteConfigManager.shared.anisetteAdiBlob.flatMap { Data(base64Encoded: $0) }
        let identifier = await AnisetteConfigManager.shared.resolveDeviceIdentifier()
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
                        // During unattended 6 AM refresh, allow functional V1 servers without interactive modal
                        if let anisetteError = error as? SideSign.AnisetteError,
                           case .outdatedV1Server = anisetteError {
                            return true
                        }
                        return false
                    },
                    onSuccess: { _ in }
                )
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
}