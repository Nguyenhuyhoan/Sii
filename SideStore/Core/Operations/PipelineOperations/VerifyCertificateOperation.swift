//
//  VerifyCertificateOperation.swift
//  SideStore
//
//  Created by Magesh K on 1/8/26.
//  Copyright © 2026 SideStore. All rights reserved.
//

@preconcurrency import UIKit
import Foundation
import CoreData
import SideSign

private struct UncheckedPortalCertListBox: @unchecked Sendable {
    let certificates: [ALTX509Certificate]
}

private struct UncheckedSingleCertBox: @unchecked Sendable {
    let certificate: ALTX509Certificate?
}

private actor PortalCertificateBatchCache {
    static let shared = PortalCertificateBatchCache()

    private var certsByTeamID: [String: (box: UncheckedPortalCertListBox, timestamp: CFAbsoluteTime)] = [:]
    private var ocspBySerial: [String: (status: CertificateStatus, timestamp: CFAbsoluteTime)] = [:]
    private let ttl: CFAbsoluteTime = 35.0

    func getCachedCertificates(teamID: String) -> UncheckedPortalCertListBox? {
        guard !teamID.isEmpty, let entry = certsByTeamID[teamID] else { return nil }
        if (CFAbsoluteTimeGetCurrent() - entry.timestamp) < ttl {
            return entry.box
        }
        certsByTeamID.removeValue(forKey: teamID)
        return nil
    }

    func storeCertificates(_ box: UncheckedPortalCertListBox, teamID: String) {
        guard !teamID.isEmpty else { return }
        certsByTeamID[teamID] = (box, CFAbsoluteTimeGetCurrent())
    }

    func getCachedOCSP(serial: String) -> CertificateStatus? {
        guard !serial.isEmpty, let entry = ocspBySerial[serial] else { return nil }
        if (CFAbsoluteTimeGetCurrent() - entry.timestamp) < ttl {
            return entry.status
        }
        ocspBySerial.removeValue(forKey: serial)
        return nil
    }

    func storeOCSP(_ status: CertificateStatus, serial: String) {
        guard !serial.isEmpty else { return }
        ocspBySerial[serial] = (status, CFAbsoluteTimeGetCurrent())
    }
}

final class VerifyCertificateOperation: BasePipelineOperation<InstallAppOperationContext, Void>, @unchecked Sendable {
    private let willResign: Bool
    
    init(context: InstallAppOperationContext, willResign: Bool = true) throws {
        self.willResign = willResign
        try super.init(context: context)
    }
    
    override func execute(parentProgress: Progress?) async throws {
        let startTime = CFAbsoluteTimeGetCurrent()
        debugLog("[VerifyCertificateOperation] execute() started (willResign: \(self.willResign))")
        defer {
            let elapsed = CFAbsoluteTimeGetCurrent() - startTime
            debugLog("[VerifyCertificateOperation] execute() took: \(String(format: "%.3fs", elapsed))")
        }
        try await super.executePreconditionCheck(parentProgress: parentProgress)
        self.setProgress(10)
        
        let team = try await AuthManager.shared.getAuthenticatedTeam()
        
        let bundleID = self.context.targetBundleIdentifier
        let baseBundleID = self.context.bundleIdentifier
        let appSnapshot = await self.fetchInstalledAppInitialState(targetBundleID: bundleID, baseBundleID: baseBundleID)
        let appName = appSnapshot.name
        let installedAppSerial = appSnapshot.serial
        let initialStatus = appSnapshot.status
        var finalStatus = initialStatus
        
        do {
            // 2. Obtain active portal certificates (reusing in-memory batch snapshot across apps in the same refresh run)
            let teamID = team.identifier
            let portalCertificates: [ALTX509Certificate]
            if let cachedBox = await PortalCertificateBatchCache.shared.getCachedCertificates(teamID: teamID) {
                let targetSerial = self.context.targetSigningCertificate?.serialNumber
                if self.willResign,
                   let serial = targetSerial, !serial.isEmpty,
                   !cachedBox.certificates.contains(where: { $0.serialNumber == serial }) {
                    let fresh = try await DeveloperPortalProxy.shared.fetchCertificates(team: team)
                    await PortalCertificateBatchCache.shared.storeCertificates(UncheckedPortalCertListBox(certificates: fresh), teamID: teamID)
                    portalCertificates = fresh
                } else {
                    debugLog("[VerifyCertificateOperation] Reusing batch-cached portal certificates (\(cachedBox.certificates.count)) for team '\(teamID)' (0 network calls).")
                    portalCertificates = cachedBox.certificates
                }
            } else {
                let fresh = try await DeveloperPortalProxy.shared.fetchCertificates(team: team)
                await PortalCertificateBatchCache.shared.storeCertificates(UncheckedPortalCertListBox(certificates: fresh), teamID: teamID)
                portalCertificates = fresh
            }
            
            self.setProgress(30)
            
            let portalCertificateSerials = Set(portalCertificates.compactMap { $0.serialNumber })
            let signingCertificateSerial = self.context.targetSigningCertificate?.serialNumber
            
            debugLog("""
            [VerifyCertificateOperation] Parameter Accountability for '\(appName)' (\(bundleID)):
              • installedAppSerial           : \(installedAppSerial ?? "nil")
              • overrideCertSerial           : \(self.context.overrideSigningCertificate?.serialNumber ?? "nil")
              • activeCertSerial             : \(self.context.activeSigningCertificate?.serialNumber ?? "nil")
              • targetSigningCertSerial      : \(signingCertificateSerial ?? "nil")
              • portalCertificateSerials (\(portalCertificateSerials.count))  : \(Array(portalCertificateSerials))
              • willResign                   : \(self.willResign)
            """)
            
            if !willResign {
                debugLog("[VerifyCertificateOperation] Running in verification-only mode (!willResign) for '\(appName)'...")
                
                guard let installedApp = self.context.installedApp else {
                    throw OperationError.invalidParameters("VerifyCertificateOperation: installedApp is missing in context.")
                }

                // Đối chiếu sẵn chứng chỉ sống vừa tải từ Apple Portal để dự phòng khi màn hình khóa lúc 6h sáng chặn đọc file .cer trên đĩa
                let matchedPortalX509: ALTX509Certificate? = {
                    if let serial = installedAppSerial, !serial.isEmpty,
                       let match = portalCertificates.first(where: { $0.serialNumber == serial }) {
                        return match
                    }
                    if let targetX509 = self.context.targetSigningCertificate?.x509,
                       let targetSerial = targetX509.serialNumber as String?,
                       !targetSerial.isEmpty,
                       portalCertificates.contains(where: { $0.serialNumber == targetSerial }) {
                        return targetX509
                    }
                    if portalCertificates.count == 1 {
                        return portalCertificates[0]
                    }
                    return self.context.targetSigningCertificate?.x509
                }()

                let resolvedCert: ALTX509Certificate?
                if let certURL = appSnapshot.certURL {
                    resolvedCert = CertificateManager.shared.resolveSigningCertificate(
                        appName: appName,
                        bundleID: appSnapshot.bundleID,
                        isSelf: appSnapshot.isSelf,
                        certURL: certURL,
                        recordedSerial: installedAppSerial,
                        fallbackX509: matchedPortalX509
                    ) ?? matchedPortalX509
                } else {
                    let dbContext = self.context.dbBackgroundContext
                    let objID = installedApp.objectID
                    let localBox: UncheckedSingleCertBox = await dbContext.perform {
                        guard let safeApp = (try? dbContext.existingObject(with: objID) as? InstalledApp) else {
                            return UncheckedSingleCertBox(certificate: nil)
                        }
                        return UncheckedSingleCertBox(certificate: CertificateManager.shared.getSigningCertificate(for: safeApp))
                    }
                    resolvedCert = localBox.certificate ?? matchedPortalX509
                }

                guard let lastSigningCert = resolvedCert else {
                    throw OperationError.invalidParameters("Không tìm thấy chứng chỉ ký của ứng dụng '\(appName)'. Hãy mở khóa màn hình và làm mới lại ứng dụng một lần trong SideStore.")
                }
                
                let result = await validateCertificate(lastSigningCert, portalCertificateSerials: portalCertificateSerials, signingCertificateSerial: signingCertificateSerial)
                finalStatus = result
                self.context.targetCertStatus = result
                try processValidationResult(result, description: "Target bundle binary certificate", appName: appName, team: team)
                
            } else {
                // resigning branch
                debugLog("[VerifyCertificateOperation] Running in signing mode (resigning) for '\(appName)'...")
                
                let certType = self.context.overrideSigningCertificate != nil ? "Override" : "Active"
                guard let target = self.context.targetSigningCertificate else {
                    throw OperationError.invalidParameters("\(certType) certificate is missing.")
                }
                
                let result = await validateCertificate(target.x509, portalCertificateSerials: portalCertificateSerials, signingCertificateSerial: signingCertificateSerial)
                finalStatus = result
                self.context.targetCertStatus = result
                try processValidationResult(result, description: "Target signing certificate", appName: appName, team: team)
            }
            
            await self.persistStateIfChanged(targetBundleID: bundleID, baseBundleID: baseBundleID, status: finalStatus, initialStatus: initialStatus)
            self.setProgress(100)
        } catch {
            await self.persistStateIfChanged(targetBundleID: bundleID, baseBundleID: baseBundleID, status: finalStatus, initialStatus: initialStatus)
            throw error
        }
    }

    private func validateCertificate(_ certificate: ALTX509Certificate,
                                     portalCertificateSerials: Set<String>,
                                     signingCertificateSerial: String?) async -> CertificateStatus {
        if portalCheck(certificate, portalCertificateSerials: portalCertificateSerials) 
        {
            let isCrossSigned = (signingCertificateSerial != nil && !signingCertificateSerial!.isEmpty && certificate.serialNumber != signingCertificateSerial)
            debugLog("[VerifyCertificateOperation] validateCertificate: Found in portal (isCrossSigned: \(isCrossSigned)).")
            return .valid(isCrossSigned: isCrossSigned)
        }
        
        debugLog("[VerifyCertificateOperation] validateCertificate: Not in portal active list. Falling back to OCSP check...")
        return await ocspCheck(certificate)
    }

    private func portalCheck(_ certificate: ALTX509Certificate, portalCertificateSerials: Set<String>) -> Bool {
        return portalCertificateSerials.contains(certificate.serialNumber)
    }

    private func ocspCheck(_ certificate: ALTX509Certificate) async -> CertificateStatus {
        let serial = certificate.serialNumber
        if let cachedStatus = await PortalCertificateBatchCache.shared.getCachedOCSP(serial: serial) {
            debugLog("[VerifyCertificateOperation] ocspCheck: Reusing batch-cached OCSP status for \(serial): \(cachedStatus).")
            return cachedStatus
        }

        let isAutomated = self.context.isAutomatedBackgroundRun || AutomatedExecutionScope.hasActiveAutomatedSession
        if isAutomated && !OvernightRefreshBudgetClock.shared.hasAtLeast(4.5) {
            debugLog("[VerifyCertificateOperation] ocspCheck: Tight overnight budget (<4.5s); skipping HTTP OCSP stall and assuming cross-signed valid.")
            return .valid(isCrossSigned: true)
        }

        let certBox = UncheckedSingleCertBox(certificate: certificate)
        let ocspTimeoutSeconds: TimeInterval = isAutomated ? 2.4 : 6.0

        let resolvedStatus: CertificateStatus = await withTaskGroup(of: CertificateStatus.self) { group in
            group.addTask {
                guard let cert = certBox.certificate else { return .valid(isCrossSigned: true) }
                do {
                    try await OCSPValidator.validate(cert)
                    return .valid(isCrossSigned: true)
                } catch OCSPValidationError.expired {
                    return .expired
                } catch OCSPValidationError.revoked {
                    return .revoked
                } catch {
                    return .valid(isCrossSigned: true)
                }
            }
            group.addTask {
                try? await Task.sleep(nanoseconds: UInt64(ocspTimeoutSeconds * 1_000_000_000))
                return .valid(isCrossSigned: true)
            }
            let first = await group.next() ?? .valid(isCrossSigned: true)
            group.cancelAll()
            return first
        }

        debugLog("[VerifyCertificateOperation] ocspCheck: Resolved status for \(serial) -> \(resolvedStatus)")
        await PortalCertificateBatchCache.shared.storeOCSP(resolvedStatus, serial: serial)
        return resolvedStatus
    }
    
    private struct InstalledAppCertSnapshot: Sendable {
        let name: String
        let bundleID: String
        let isSelf: Bool
        let certURL: URL?
        let serial: String?
        let status: CertificateStatus
    }

    private func fetchInstalledAppInitialState(targetBundleID: String, baseBundleID: String) async -> InstalledAppCertSnapshot {
        let dbContext = self.context.dbBackgroundContext
        let existingObjectID = self.context.installedApp?.objectID

        if let objectID = existingObjectID {
            let fromContext: InstalledAppCertSnapshot? = await dbContext.perform {
                guard let app = try? dbContext.existingObject(with: objectID) as? InstalledApp else { return nil }
                let bID = app.bundleIdentifier
                let isSelf = app.resignedBundleIdentifier.isAltStoreAppID || bID.isAltStoreAppID
                return InstalledAppCertSnapshot(
                    name: app.name,
                    bundleID: bID,
                    isSelf: isSelf,
                    certURL: app.signingCertificateURL,
                    serial: app.certificateSerialNumber,
                    status: app.certificateStatus
                )
            }
            if let fromContext {
                return fromContext
            }
        }

        return await DatabaseManager.shared.persistentContainer.performBackgroundTask { context in
            let predicate = NSPredicate(
                format: "%K == %@ OR %K == %@ OR %K == %@ OR %K == %@",
                #keyPath(InstalledApp.bundleIdentifier), targetBundleID,
                #keyPath(InstalledApp.resignedBundleIdentifier), targetBundleID,
                #keyPath(InstalledApp.bundleIdentifier), baseBundleID,
                #keyPath(InstalledApp.resignedBundleIdentifier), baseBundleID
            )
            if let installedApp = InstalledApp.first(satisfying: predicate, in: context) {
                let bID = installedApp.bundleIdentifier
                let isSelf = installedApp.resignedBundleIdentifier.isAltStoreAppID || bID.isAltStoreAppID
                return InstalledAppCertSnapshot(
                    name: installedApp.name,
                    bundleID: bID,
                    isSelf: isSelf,
                    certURL: installedApp.signingCertificateURL,
                    serial: installedApp.certificateSerialNumber,
                    status: installedApp.certificateStatus
                )
            }
            return InstalledAppCertSnapshot(
                name: targetBundleID,
                bundleID: baseBundleID,
                isSelf: targetBundleID.isAltStoreAppID || baseBundleID.isAltStoreAppID,
                certURL: nil,
                serial: nil,
                status: .valid(isCrossSigned: false)
            )
        }
    }
    
    private func persistStateIfChanged(targetBundleID: String, baseBundleID: String, status: CertificateStatus, initialStatus: CertificateStatus) async {
        guard status != initialStatus else { return }
        
        let dbContext = self.context.dbBackgroundContext
        if let objectID = self.context.installedApp?.objectID {
            await dbContext.perform {
                if let app = try? dbContext.existingObject(with: objectID) as? InstalledApp {
                    app.certificateStatus = status
                }
            }
        }
        
        await DatabaseManager.shared.persistentContainer.performBackgroundTask { context in
            let predicate = NSPredicate(
                format: "%K == %@ OR %K == %@ OR %K == %@ OR %K == %@",
                #keyPath(InstalledApp.bundleIdentifier), targetBundleID,
                #keyPath(InstalledApp.resignedBundleIdentifier), targetBundleID,
                #keyPath(InstalledApp.bundleIdentifier), baseBundleID,
                #keyPath(InstalledApp.resignedBundleIdentifier), baseBundleID
            )
            guard let installedApp = InstalledApp.first(satisfying: predicate, in: context) else {
                self.debugLog("[VerifyCertificateOperation] persistStateIfChanged: App '\(targetBundleID)' not found in database.")
                return
            }
            
            if installedApp.certificateStatus != status {
                self.debugLog("[VerifyCertificateOperation] State changed in database context for \(installedApp.name). New Status: \(status)")
                installedApp.certificateStatus = status
                do {
                    try context.save()
                    self.debugLog("[VerifyCertificateOperation] Saved background context successfully.")
                } catch {
                    self.debugLog("[VerifyCertificateOperation] Failed to save background context: \(error)")
                }
            }
        }
    }
    
    private func processValidationResult(_ result: CertificateStatus, description: String, appName: String, team: ALTTeam) throws {
        // Check if there is a team ID mismatch with the active certificate
        var activeTeamID: String? = nil
        var isCustomCertActive = false
        
        if let activeCert = CertificateManager.shared.activeCertificate?.certificate,
           let data = activeCert.data {
                let details = parseCertificate(derData: data)
                let belongsToAuthenticatedTeam = details.subject.contains(team.identifier) || details.issuer.contains(team.identifier)
                if !belongsToAuthenticatedTeam {
                    isCustomCertActive = true
                    // Try to extract the team ID of the active cert from its Subject
                    // (It is friendly labeled as "Organizational Unit" in the parsed DN string)
                    if let ouPart = details.subject.components(separatedBy: ", ").first(where: { $0.hasPrefix("Organizational Unit=") }) {
                        activeTeamID = ouPart.replacingOccurrences(of: "Organizational Unit=", with: "")
                    }
                }
            }
        
        switch result {
        case .valid(let isCrossSigned):
            if isCrossSigned {
                debugLog("[VerifyCertificateOperation] \(description) is VALID (cross-signed)")
            } else {
                debugLog("[VerifyCertificateOperation] \(description) is VALID")
            }
        case .revoked:
            debugLog("[VerifyCertificateOperation] \(description) is REVOKED")
            if isCustomCertActive {
                throw OperationError.customCertificateRevoked(
                    appName: appName,
                    activeTeam: activeTeamID ?? "Unknown Custom Team"
                )
            }
            throw OperationError.certificateRevoked(appName: appName)
        case .expired:
            debugLog("[VerifyCertificateOperation] \(description) is EXPIRED")
            if isCustomCertActive {
                throw OperationError.customCertificateExpired(
                    appName: appName,
                    activeTeam: activeTeamID ?? "Unknown Custom Team"
                )
            }
            throw OperationError.certificateExpired(appName: appName)
        }
    }
}