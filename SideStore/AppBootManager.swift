
//
//  AppBootManager.swift
//  SideStore
//

import Foundation
import UIKit
import Minimuxer

public final class AppBootManager {
    public static let shared = AppBootManager()
    
    private let lock = NSLock()
    
    private var cachedNeedsPairingPrompt = false
    public var needsPairingPrompt: Bool {
        get { lock.withLock { cachedNeedsPairingPrompt } }
        set { lock.withLock { cachedNeedsPairingPrompt = newValue } }
    }
    

    private var cachedNeedsSideJITPrompt = false
    public var needsSideJITPrompt: Bool {
        get { lock.withLock { cachedNeedsSideJITPrompt } }
        set { lock.withLock { cachedNeedsSideJITPrompt = newValue } }
    }

    private var foregroundSyncObserver: NSObjectProtocol?
    
    private init() {
        foregroundSyncObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard UIApplication.shared.applicationState == .active else { return }
            self?.triggerGoldenKeyForegroundWarmup()
        }
    }

    private nonisolated func triggerGoldenKeyForegroundWarmup() {
        Task.detached(priority: .utility) {
            final class WarmupTaskBox: @unchecked Sendable {
                private let lock = NSLock()
                private var id: UIBackgroundTaskIdentifier = .invalid
                func set(_ newID: UIBackgroundTaskIdentifier) { lock.withLock { id = newID } }
                func take() -> UIBackgroundTaskIdentifier {
                    lock.withLock {
                        let current = id
                        id = .invalid
                        return current
                    }
                }
            }

            let box = WarmupTaskBox()
            let taskID = await MainActor.run {
                UIApplication.shared.beginBackgroundTask(withName: "com.sidestore.anisette.golden-prebake") {
                    let expiredID = box.take()
                    if expiredID != .invalid {
                        UIApplication.shared.endBackgroundTask(expiredID)
                    }
                }
            }
            box.set(taskID)

            AnisetteBackgroundFileProtection.relaxSideStoreIdentityDirectories()
            _ = AnisetteConfigManager.shared.currentIdentitySnapshot()
            await AnisetteServersManager.shared.ensureEmergencyBackupOnForegroundOpen()
            await AnisetteProvider.prebakeIdentitiesForAllAliveServersInForeground()

            let finishedID = box.take()
            if finishedID != .invalid {
                await MainActor.run {
                    UIApplication.shared.endBackgroundTask(finishedID)
                }
            }
        }
    }

    public nonisolated func startMinimuxer(pairingFile: String) async throws {
        if UserDefaults.standard.enableEMPforWireguard {
            try await startEMProxy()
        }

        let preferred = PairingFileManager.shared.preferredProtocol
        try await minimuxerStart(pairingFile, preferred: preferred)
        
        do {
            if let udid = try? await fetchUDID(forceLive: false), !udid.isEmpty {
                self.needsPairingPrompt = false
            } else if !CellularRefreshManager.shared.isShortcutTwoStageMode {
                _ = try await fetchUDID(forceLive: true)
                self.needsPairingPrompt = false
            }
        } catch {
            if case MinimuxerError.invalidPairing = error {
                self.needsPairingPrompt = true
                throw error
            }
        }
    }
    
    @MainActor
    public func promptForPairing(on vc: UIViewController) async {
        var isRetry = false
        while true {
            guard let _ = await withCheckedContinuation({ (continuation: CheckedContinuation<URL?, Never>) in
                PairingViewController.shared.presentPairingFileAlert(on: vc, isRetry: isRetry) { selectedURL in
                    continuation.resume(returning: selectedURL)
                }
            }) else {
                break
            }
            
            guard let pairingString = PairingFileManager.shared.fetchPairingFile() else {
                isRetry = true
                continue
            }
            
            do {
                try await self.startMinimuxer(pairingFile: pairingString)
                self.needsPairingPrompt = false
                break
            } catch {
                let didSwitch = await PairingViewController.shared.handlePotentialProtocolMismatch(
                    on: vc,
                    pairingContent: pairingString
                )
                if didSwitch {
                    do {
                        try await self.startMinimuxer(pairingFile: pairingString)
                        self.needsPairingPrompt = false
                        break
                    } catch {}
                }
                isRetry = true
            }
        }
    }
    
    public nonisolated func performBootSequence() async {
        AnisetteBackgroundFileProtection.relaxSideStoreIdentityDirectories()
        _ = AnisetteConfigManager.shared.currentIdentitySnapshot()
        let isForegroundActive = await MainActor.run {
            UIApplication.shared.applicationState == .active
        }
        if isForegroundActive {
            self.triggerGoldenKeyForegroundWarmup()
        }

        PairingFileManager.shared.migratePairingFilesIfNeeded()
        
        guard let pf = PairingFileManager.shared.fetchPairingFile() else {
            #if !targetEnvironment(simulator)
            self.needsPairingPrompt = true
            #endif
            return
        }

        do {
            try await self.startMinimuxer(pairingFile: pf)
        } catch {}
    }
}