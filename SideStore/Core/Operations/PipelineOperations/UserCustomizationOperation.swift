
//
//  UserCustomizationOperation.swift
//  SideStore
//
//  Created by Magesh K on 30/07/26.
//  Copyright © 2026 AltStore. All rights reserved.
//

import Foundation
import CoreData
import SideSign

/// Thông tin một App ID rảnh rỗi có thể tái sử dụng ngay (tốn 0 slot ID mới)
public struct ReusableAppIDCandidate: Identifiable, Hashable, Sendable {
    public var id: String { fullBundleIdentifier }
    public let name: String
    /// Bundle ID đầy đủ chính xác trên Apple Portal (ví dụ: com.alone.37D6PWG5PP)
    public let fullBundleIdentifier: String
    /// Bundle ID đã bỏ đuôi Team ID để hiển thị gọn gàng trên UI (ví dụ: com.alone)
    public let baseBundleIdentifier: String
    public let requiresAppendingTeamID: Bool
    public let expirationDate: Date?

    public init(
        name: String,
        fullBundleIdentifier: String,
        baseBundleIdentifier: String? = nil,
        requiresAppendingTeamID: Bool = false,
        expirationDate: Date?
    ) {
        self.name = name
        self.fullBundleIdentifier = fullBundleIdentifier
        self.baseBundleIdentifier = baseBundleIdentifier ?? fullBundleIdentifier
        self.requiresAppendingTeamID = requiresAppendingTeamID
        self.expirationDate = expirationDate
    }
}

/// Thông tin một App đang sống trên máy có thể chọn để cài đè trực tiếp (lấy ID của app đó gán cho IPA mới và mở rộng của IPA mới)
public struct OverwritableAppCandidate: Identifiable, Hashable, Sendable {
    public var id: String { fullBundleIdentifier }
    public let name: String
    /// Bundle ID đầy đủ có kèm Team ID đang dùng để ký app đó (ví dụ: com.example.app.37D6PWG5PP)
    public let fullBundleIdentifier: String
    /// Bundle ID đã cắt đuôi Team ID để hiển thị gọn gàng trên giao diện
    public let baseBundleIdentifier: String
    public let version: String?
    public let expirationDate: Date?

    public init(
        name: String,
        fullBundleIdentifier: String,
        baseBundleIdentifier: String? = nil,
        version: String? = nil,
        expirationDate: Date? = nil
    ) {
        self.name = name
        self.fullBundleIdentifier = fullBundleIdentifier
        self.baseBundleIdentifier = baseBundleIdentifier ?? fullBundleIdentifier
        self.version = version
        self.expirationDate = expirationDate
    }
}

final class UserCustomizationOperation: BasePipelineOperation<InstallAppOperationContext, String?>, @unchecked Sendable {

    override func execute(parentProgress: Progress?) async throws -> String? {
        let startTime = CFAbsoluteTimeGetCurrent()
        debugLog("[UserCustomizationOperation] execute() started")
        defer {
            let elapsed = CFAbsoluteTimeGetCurrent() - startTime
            debugLog("[UserCustomizationOperation] execute() took: \(String(format: "%.3fs", elapsed))")
        }
        try await super.executePreconditionCheck(parentProgress: parentProgress)
        self.setProgress(10)

        guard let targetAppBundle = context.targetAppBundle else {
            throw OperationError.invalidParameters("UserCustomizationOperation: context.targetAppBundle is nil")
        }

        let authTeam = try await AuthManager.shared.getAuthenticatedTeam()
        let teamID = authTeam.identifier
        guard !teamID.isEmpty else {
            debugLog("[UserCustomizationOperation] FAILED: authTeamID is empty")
            throw OperationError.invalidParameters("Active developer team identifier is missing.")
        }

        let hostBundleIDs = Self.currentHostBundleIDs()

        // 1. CHỈ khi gói IPA đang cài là chính LC+SS / LiveContainer / SideStore / AltStore thì tự cập nhật thẳng, không hỏi
        if Self.isSelfCoreAppBundle(targetAppBundle, hostBundleIDs: hostBundleIDs, teamID: teamID) {
            self.setProgress(100)
            return context.customBundleIdentifier != nil ? context.targetBundleIdentifier : nil
        }

        // Luôn bật cờ gộp chung 1 Provisioning Profile của App chính cho mọi phần mở rộng của các app ngoài
        self.context.useMainProfile = true

        // 2. MỌI IPA KHÁC ĐỀU HIỆN BẢNG HỎI (chỉ quan tâm Bundle ID, không quan tâm tên app)
        let trueOriginalBundleID = targetAppBundle.bundleIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
        let installedSnap = fetchInstalledAppSnapshots(teamID: teamID, hostBundleIDs: hostBundleIDs)

        // Reset trạng thái cũ trước khi hỏi người dùng
        context.installedApp = nil
        context.customBundleIdentifier = nil

        let handler = context.handler.userCustomizationHandler
        var didCustomizeBundleID = false

        if UserDefaults.standard.customizeInfoPlist {
            let installedApps: [InstalledApp] = context.dbBackgroundContext.performAndWait {
                InstalledApp.fetchActiveApps(in: context.dbBackgroundContext)
            }
            let installedAppIdentities = Dictionary(
                installedApps.compactMap { app -> (String, String)? in
                    (app.bundleIdentifier, app.name)
                },
                uniquingKeysWith: { first, _ in first }
            )

            let initialBundleID = trueOriginalBundleID
            var targets: [InfoPlistTarget] = [
                InfoPlistTarget(id: initialBundleID, name: targetAppBundle.name, isExtension: false, initialPlist: targetAppBundle.infoPlist)
            ]
            for ext in targetAppBundle.allAppBundles where ext.isExtension {
                targets.append(InfoPlistTarget(id: ext.bundleIdentifier, name: ext.name, isExtension: true, initialPlist: ext.infoPlist))
            }

            self.setProgress(40)

            guard let result = try await handler.resolveInfoPlistCustomization(
                targets: targets,
                initialBundleID: initialBundleID,
                appendTeamID: true,
                installedAppIdentities: installedAppIdentities,
                teamID: teamID
            ) else {
                throw OperationError.cancelled
            }

            let mainModifiedPlist = result.modifiedPlists[initialBundleID] ?? [:]
            let customID = (InfoPlistParser(dictionary: mainModifiedPlist).bundleIdentifier ?? "")
                .trimmingCharacters(in: .whitespacesAndNewlines)

            if customID.isEmpty || customID.caseInsensitiveCompare(initialBundleID) == .orderedSame {
                let alreadyHasTeamID = initialBundleID.lowercased().hasSuffix(".\(teamID.lowercased())")
                context.customBundleIdentifier = nil
                context.appendTeamID = !alreadyHasTeamID
                didCustomizeBundleID = false
            } else {
                let resolvedBaseID = Self.stripTrailingTeamID(from: customID, teamID: teamID)
                context.appendTeamID = false
                context.customBundleIdentifier = "\(resolvedBaseID).\(teamID)"
                didCustomizeBundleID = true
            }

            // Chặn tuyệt đối không cho cài đè nhầm ứng dụng chủ (LC+SS / SideStore)
            try ensureFinalBundleIDDoesNotTargetProtectedHost(
                teamID: teamID,
                hostBundleIDs: hostBundleIDs,
                installedSnap: installedSnap
            )

            for (targetID, plist) in result.modifiedPlists {
                let key = (targetID == initialBundleID) ? context.targetBundleIdentifier : targetID
                context.customInfoPlistByBundleID[key] = plist
            }

            syncInstalledAppWithFinalChosenBundleID(teamID: teamID, installedSnap: installedSnap)
        } else {
            self.setProgress(35)
            let reusableCandidates = await fetchReusableAppIDCandidates(
                authTeam: authTeam,
                teamID: teamID,
                hostBundleIDs: hostBundleIDs,
                excludedBaseOrFullIDsLowercased: installedSnap.activeAndProtectedIDsLowercased
            )

            let initialBundleID = trueOriginalBundleID
            self.setProgress(50)

            guard let result = try await handler.resolveBundleIDOverride(
                initialBundleID: initialBundleID,
                appName: targetAppBundle.name,
                teamID: teamID,
                reusableAppIDs: reusableCandidates,
                overwritableApps: installedSnap.overwritableCandidates
            ) else {
                throw OperationError.cancelled
            }

            let chosenRawID = result.customID.trimmingCharacters(in: .whitespacesAndNewlines)

            if chosenRawID.isEmpty || chosenRawID.caseInsensitiveCompare(initialBundleID) == .orderedSame {
                // 1. DÙNG BUNDLE ID GỐC CỦA IPA: cài thẳng, không mod Bundle ID
                let alreadyHasTeamID = initialBundleID.lowercased().hasSuffix(".\(teamID.lowercased())")
                context.customBundleIdentifier = nil
                context.appendTeamID = !alreadyHasTeamID
                didCustomizeBundleID = false
            } else if let matchedOverwrite = installedSnap.overwritableCandidates.first(where: {
                $0.fullBundleIdentifier.caseInsensitiveCompare(chosenRawID) == .orderedSame ||
                $0.baseBundleIdentifier.caseInsensitiveCompare(chosenRawID) == .orderedSame
            }) {
                // 2. CÀI ĐÈ APP ĐANG SỐNG: lấy nguyên Bundle ID đã ký của app đó mod vào IPA và cài
                context.appendTeamID = false
                context.customBundleIdentifier = matchedOverwrite.fullBundleIdentifier
                didCustomizeBundleID = true
            } else if let matchedReusable = reusableCandidates.first(where: {
                $0.fullBundleIdentifier.caseInsensitiveCompare(chosenRawID) == .orderedSame ||
                $0.baseBundleIdentifier.caseInsensitiveCompare(chosenRawID) == .orderedSame
            }) {
                // 3. DÙNG LẠI ID CŨ: lấy nguyên Bundle ID cũ trên Apple Portal mod vào IPA và cài
                context.appendTeamID = false
                context.customBundleIdentifier = matchedReusable.fullBundleIdentifier
                didCustomizeBundleID = true
            } else {
                // 4. THAY BUNDLE ID MỚI: cắt dấu chấm thừa + chuẩn hóa gắn đúng 1 lần .TeamID, mod vào IPA và cài
                let cleanCustomID = Self.stripTrailingTeamID(from: chosenRawID, teamID: teamID)
                    .trimmingCharacters(in: CharacterSet(charactersIn: ". "))
                guard !cleanCustomID.isEmpty else {
                    throw OperationError.invalidParameters("Bundle ID không hợp lệ.")
                }
                context.appendTeamID = false
                context.customBundleIdentifier = "\(cleanCustomID).\(teamID)"
                didCustomizeBundleID = true
            }

            // Chặn tuyệt đối không cho cài đè nhầm lên ứng dụng chủ (LC+SS / SideStore)
            try ensureFinalBundleIDDoesNotTargetProtectedHost(
                teamID: teamID,
                hostBundleIDs: hostBundleIDs,
                installedSnap: installedSnap
            )

            // Đồng bộ installedApp theo đúng Bundle ID cuối cùng (chỉ gắn khi trùng app thường đang sống, không bao giờ gắn app chủ)
            syncInstalledAppWithFinalChosenBundleID(teamID: teamID, installedSnap: installedSnap)
        }

        if UserDefaults.standard.customizeEntitlements {
            let mainTargetID = context.targetBundleIdentifier
            self.setProgress(70)

            var targets: [EntitlementsTarget] = [
                EntitlementsTarget(
                    id: mainTargetID,
                    name: targetAppBundle.name,
                    isExtension: false,
                    initialEntitlements: targetAppBundle.entitlements
                )
            ]

            for ext in targetAppBundle.allAppBundles where ext.isExtension {
                targets.append(
                    EntitlementsTarget(
                        id: ext.bundleIdentifier,
                        name: ext.name,
                        isExtension: true,
                        initialEntitlements: ext.entitlements
                    )
                )
            }

            guard let result = try await handler.resolveEntitlementsCustomization(
                targets: targets,
                teamType: authTeam.type
            ) else {
                throw OperationError.cancelled
            }

            for (targetID, targetEntitlements) in result {
                context.customEntitlementsByBundleID[targetID] = targetEntitlements
            }

            if let mainEntitlements = result[mainTargetID] {
                for (key, value) in mainEntitlements {
                    context.additionalEntitlements[ALTEntitlement(key)] = value
                }
            }
        }

        if UserDefaults.standard.customizeAppIcon {
            self.setProgress(85)
            if let iconURL = try await handler.resolveAppIconCustomization(appName: targetAppBundle.name) {
                context.alternateIconMode = .set(iconURL)
            }
        }

        if UserDefaults.standard.customizeProvisioningProfile {
            self.setProgress(95)
            let effectiveBundleID = context.customBundleIdentifier ?? context.targetBundleIdentifier
            let choice = try await handler.resolveProvisioningProfileCustomization(
                appName: targetAppBundle.name,
                bundleID: effectiveBundleID
            )
            switch choice {
            case .profile(let profile):
                context.overrideProvisioningProfile = profile
                ProfileManager.shared.assignProfile(uuid: profile.uuid, for: effectiveBundleID)
            case .defaultProfile, .none:
                break
            }
        }

        self.setProgress(100)
        if didCustomizeBundleID || UserDefaults.standard.customizeInfoPlist || UserDefaults.standard.customizeAppId || UserDefaults.standard.customizeAppIcon || UserDefaults.standard.customizeProvisioningProfile {
            return context.targetBundleIdentifier
        } else {
            return nil
        }
    }

    // MARK: - Helpers: Chỉ xử lý theo Bundle ID & Bảo vệ App chủ (LC+SS / SideStore)

    /// Lấy toàn bộ Bundle ID của ứng dụng chủ đang chạy (hỗ trợ cả SideStore độc lập lẫn LC+SS)
    private static func currentHostBundleIDs() -> Set<String> {
        var ids = Set<String>()
        if let mainID = Bundle.main.bundleIdentifier?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
           !mainID.isEmpty {
            ids.insert(mainID)
        }
        if let activeBundle = Bundle(url: Bundle.Info.activeBundleURL),
           let activeID = activeBundle.bundleIdentifier?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
           !activeID.isEmpty {
            ids.insert(activeID)
        }
        return ids
    }

    /// Kiểm tra gói IPA đang cài có phải chính LC+SS / LiveContainer / SideStore / AltStore không (chỉ kiểm tra bằng Bundle ID)
    private static func isSelfCoreAppBundle(
        _ bundle: ALTApplication,
        hostBundleIDs: Set<String>,
        teamID: String
    ) -> Bool {
        if bundle.isAltStoreApp || bundle.bundleIdentifier.isAltStoreAppID {
            return true
        }

        if isProtectedHostOrCoreBundleID(bundle.bundleIdentifier, hostBundleIDs: hostBundleIDs, teamID: teamID) {
            return true
        }

        // Kiểm tra các Extension (.appex) bên trong IPA:
        // LC+SS nhúng SideStore dưới dạng Extension -> nhận diện chuẩn 100% kể cả khi đổi ID chính
        for ext in bundle.allAppBundles where ext.isExtension {
            if ext.bundleIdentifier.isAltStoreAppID ||
               isProtectedHostOrCoreBundleID(ext.bundleIdentifier, hostBundleIDs: hostBundleIDs, teamID: teamID) {
                return true
            }
        }

        return false
    }

    /// Kiểm tra một bản ghi `InstalledApp` trong Database có đang kích hoạt (`isActive`) trên thiết bị hay không.
    /// Không loại bỏ theo cache file cục bộ hay trạng thái `revoked`, vì trên iOS ứng dụng vẫn đang nằm trên Màn hình chính
    /// và nếu bỏ sót sẽ khiến Bundle ID của nó lọt vào mục "Dùng lại ID cũ" gây cài đè nhầm.
    private static func isTrulyLiveInstalledApp(_ app: InstalledApp) -> Bool {
        if app.isDeleted { return false }
        guard app.isActive else { return false }
        let resigned = app.resignedBundleIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
        let custom = (app.customBundleIdentifier ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let raw = app.bundleIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
        return !resigned.isEmpty || !custom.isEmpty || !raw.isEmpty
    }

    /// Kiểm tra xem một `InstalledApp` có phải là SideStore, AltStore hoặc LiveContainer (LC+SS) không (chỉ kiểm tra bằng Bundle ID & Extension)
    private static func isProtectedInstalledApp(
        _ app: InstalledApp,
        hostBundleIDs: Set<String>,
        teamID: String
    ) -> Bool {
        if app.bundleIdentifier == StoreApp.altstoreAppID ||
           app.bundleIdentifier.isAltStoreAppID ||
           app.resignedBundleIdentifier.isAltStoreAppID ||
           (app.customBundleIdentifier?.isAltStoreAppID == true) {
            return true
        }

        if app.fileURL.standardizedFileURL == Bundle.Info.activeBundleURL.standardizedFileURL {
            return true
        }

        let rawID = app.bundleIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
        let resignedID = app.resignedBundleIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
        let customID = (app.customBundleIdentifier ?? "").trimmingCharacters(in: .whitespacesAndNewlines)

        if isProtectedHostOrCoreBundleID(rawID, hostBundleIDs: hostBundleIDs, teamID: teamID) ||
           isProtectedHostOrCoreBundleID(resignedID, hostBundleIDs: hostBundleIDs, teamID: teamID) ||
           (!customID.isEmpty && isProtectedHostOrCoreBundleID(customID, hostBundleIDs: hostBundleIDs, teamID: teamID)) {
            return true
        }

        // Kiểm tra các App Extension (.appex) bên trong (nhận diện LC+SS nhúng SideStore)
        for ext in app.appExtensions {
            if ext.bundleIdentifier.isAltStoreAppID || ext.resignedBundleIdentifier.isAltStoreAppID {
                return true
            }
            if isProtectedHostOrCoreBundleID(ext.bundleIdentifier, hostBundleIDs: hostBundleIDs, teamID: teamID) ||
               isProtectedHostOrCoreBundleID(ext.resignedBundleIdentifier, hostBundleIDs: hostBundleIDs, teamID: teamID) {
                return true
            }
        }

        return false
    }

    /// Tính ra Bundle ID cuối cùng sẽ dùng để ký IPA
    private func resolvedFinalBundleID(teamID: String) -> String {
        let baseChosen = (context.customBundleIdentifier ?? context.targetBundleIdentifier)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanTeamID = teamID.trimmingCharacters(in: .whitespacesAndNewlines)
        if context.appendTeamID && !cleanTeamID.isEmpty && !baseChosen.lowercased().hasSuffix(".\(cleanTeamID.lowercased())") {
            return "\(baseChosen).\(cleanTeamID)"
        }
        return baseChosen
    }

    /// Chặn tuyệt đối không cho bất kỳ lựa chọn nào (cài đè / ID cũ / ID gốc / nhập ID mới) cài đè nhầm lên app chủ (LC+SS / SideStore)
    private func ensureFinalBundleIDDoesNotTargetProtectedHost(
        teamID: String,
        hostBundleIDs: Set<String>,
        installedSnap: InstalledAppSnapshot
    ) throws {
        let finalFullID = resolvedFinalBundleID(teamID: teamID)
        let lowerFinal = finalFullID.lowercased()
        let lowerBase = Self.stripTrailingTeamID(from: finalFullID, teamID: teamID).lowercased()

        let hitsProtectedSet = installedSnap.protectedHostIDsLowercased.contains { protectedID in
            lowerFinal == protectedID ||
            lowerFinal.hasPrefix(protectedID + ".") ||
            lowerBase == protectedID ||
            lowerBase.hasPrefix(protectedID + ".")
        }

        if hitsProtectedSet ||
           Self.isProtectedHostOrCoreBundleID(lowerFinal, hostBundleIDs: hostBundleIDs, teamID: teamID) ||
           Self.isProtectedHostOrCoreBundleID(lowerBase, hostBundleIDs: hostBundleIDs, teamID: teamID) {
            throw OperationError.invalidParameters(
                "Không được phép sử dụng Bundle ID '\(finalFullID)' vì trùng với ứng dụng chủ (LiveContainer / SideStore)."
            )
        }
    }

    /// Đồng bộ `context.installedApp` với Bundle ID cuối cùng sau khi người dùng chọn trên bảng hỏi.
    /// Chỉ gán khi trùng 1 app thường đang sống; nếu chọn ID rảnh hoặc ID mới thì để `nil`.
    private func syncInstalledAppWithFinalChosenBundleID(teamID: String, installedSnap: InstalledAppSnapshot) {
        let finalFullID = resolvedFinalBundleID(teamID: teamID)
        let lowerFinal = finalFullID.lowercased()
        let lowerBase = Self.stripTrailingTeamID(from: finalFullID, teamID: teamID).lowercased()

        if let matchedID = installedSnap.objectIDByActiveBundleID[lowerFinal] ?? installedSnap.objectIDByActiveBundleID[lowerBase] {
            context.dbBackgroundContext.performAndWait {
                self.context.installedApp = try? context.dbBackgroundContext.existingObject(with: matchedID) as? InstalledApp
            }
        } else {
            context.installedApp = nil
        }
    }

    private struct InstalledAppSnapshot {
        /// Toàn bộ ID của ứng dụng chủ (SideStore / AltStore / LC+SS) và các extension của nó -> dùng để chặn tuyệt đối cài đè nhầm
        let protectedHostIDsLowercased: Set<String>
        /// Toàn bộ ID của các App đang sống + ứng dụng chủ -> dùng để loại trừ khỏi "Dùng lại ID cũ"
        let activeAndProtectedIDsLowercased: Set<String>
        /// Danh sách các App thường đang sống có thể cài đè (đã loại trừ tuyệt đối app chủ)
        let overwritableCandidates: [OverwritableAppCandidate]
        /// Bản đồ Bundle ID của App thường đang sống -> ObjectID
        let objectIDByActiveBundleID: [String: NSManagedObjectID]
    }

    private func fetchInstalledAppSnapshots(teamID: String, hostBundleIDs: Set<String>) -> InstalledAppSnapshot {
        context.dbBackgroundContext.performAndWait {
            // Đọc mới trực tiếp từ SQLite (shouldRefreshRefetchedObjects = true) để không bao giờ lấy nhầm cache cũ
            let freshActiveRequest: NSFetchRequest<InstalledApp> = InstalledApp.fetchRequest()
            freshActiveRequest.predicate = NSPredicate(format: "%K == YES", #keyPath(InstalledApp.isActive))
            freshActiveRequest.shouldRefreshRefetchedObjects = true
            freshActiveRequest.includesPendingChanges = true

            var seenObjectIDs = Set<NSManagedObjectID>()
            var allFetchedApps: [InstalledApp] = []
            let directActiveApps = (try? context.dbBackgroundContext.fetch(freshActiveRequest)) ?? []
            for app in directActiveApps where seenObjectIDs.insert(app.objectID).inserted {
                allFetchedApps.append(app)
            }
            for app in InstalledApp.fetchActiveApps(in: context.dbBackgroundContext) where seenObjectIDs.insert(app.objectID).inserted {
                allFetchedApps.append(app)
            }

            var protectedHostIDs = Set<String>()
            var activeAndProtectedIDs = Set<String>()
            var overwritableList: [OverwritableAppCandidate] = []
            var seenOverwritableBaseIDs = Set<String>()
            var mapByActiveBundleID: [String: NSManagedObjectID] = [:]

            let cleanTeam = teamID.trimmingCharacters(in: .whitespacesAndNewlines)
            let lowerTeam = cleanTeam.lowercased()

            let insertForms: (String, inout Set<String>) -> Void = { raw, target in
                let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { return }
                let lower = trimmed.lowercased()
                let baseLower = Self.stripTrailingTeamID(from: trimmed, teamID: teamID).lowercased()

                target.insert(lower)
                target.insert(baseLower)
                if !lowerTeam.isEmpty {
                    target.insert("\(baseLower).\(lowerTeam)")
                }
            }

            let insertProtected: (String) -> Void = { raw in
                insertForms(raw, &protectedHostIDs)
                insertForms(raw, &activeAndProtectedIDs)
            }

            // Luôn bảo vệ StoreApp.altstoreAppID và ứng dụng chủ đang chạy (SideStore / LC+SS) cùng các App Extension của nó
            insertProtected(StoreApp.altstoreAppID)
            for hostID in hostBundleIDs {
                insertProtected(hostID)
            }
            if let plugInsURL = Bundle.main.builtInPlugInsURL,
               let pluginURLs = try? FileManager.default.contentsOfDirectory(at: plugInsURL, includingPropertiesForKeys: nil) {
                for url in pluginURLs where url.pathExtension.lowercased() == "appex" {
                    if let extBundle = Bundle(url: url), let extID = extBundle.bundleIdentifier {
                        insertProtected(extID)
                    }
                }
            }

            if let altStoreApp = InstalledApp.fetchAltStore(in: context.dbBackgroundContext) {
                insertProtected(altStoreApp.bundleIdentifier)
                insertProtected(altStoreApp.resignedBundleIdentifier)
                if let custom = altStoreApp.customBundleIdentifier {
                    insertProtected(custom)
                }
                for ext in altStoreApp.appExtensions {
                    insertProtected(ext.bundleIdentifier)
                    insertProtected(ext.resignedBundleIdentifier)
                }
            }

            var liveUserApps: [InstalledApp] = []

            for app in allFetchedApps {
                let rawID = app.bundleIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
                let resignedID = app.resignedBundleIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
                let customID = (app.customBundleIdentifier ?? "").trimmingCharacters(in: .whitespacesAndNewlines)

                // 1. Nếu là app chủ (SideStore / AltStore / LC+SS) -> bảo vệ tuyệt đối, KHÔNG BAO GIỜ đưa vào danh sách cài đè
                if Self.isProtectedInstalledApp(app, hostBundleIDs: hostBundleIDs, teamID: teamID) {
                    for idVariant in [rawID, resignedID, customID] where !idVariant.isEmpty {
                        insertProtected(idVariant)
                    }
                    for ext in app.appExtensions {
                        insertProtected(ext.bundleIdentifier)
                        insertProtected(ext.resignedBundleIdentifier)
                    }
                    continue
                }

                // 2. Giữ lại toàn bộ App thường đang kích hoạt trên thiết bị (không bỏ sót app mất cache hay revoked)
                guard Self.isTrulyLiveInstalledApp(app) else {
                    continue
                }

                liveUserApps.append(app)
            }

            liveUserApps.sort { lhs, rhs in
                if lhs.refreshedDate != rhs.refreshedDate {
                    return lhs.refreshedDate > rhs.refreshedDate
                }
                return lhs.installedDate > rhs.installedDate
            }

            for app in liveUserApps {
                let rawID = app.bundleIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
                let resignedID = app.resignedBundleIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
                let customID = (app.customBundleIdentifier ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                let appName = app.name.trimmingCharacters(in: .whitespacesAndNewlines)

                // Lấy đúng Bundle ID thực tế đang sống trên iOS (ưu tiên resignedID -> customID -> rawID + TeamID)
                let effectiveIDSource: String
                if !resignedID.isEmpty {
                    effectiveIDSource = resignedID
                } else if !customID.isEmpty {
                    effectiveIDSource = customID
                } else if !cleanTeam.isEmpty && !rawID.isEmpty && !rawID.lowercased().hasSuffix(".\(lowerTeam)") {
                    effectiveIDSource = "\(rawID).\(cleanTeam)"
                } else {
                    effectiveIDSource = rawID
                }
                guard !effectiveIDSource.isEmpty else { continue }

                // Loại trừ sạch ID thực tế đang sống (cả resignedID lẫn customID nếu có) + mọi ID mở rộng (.appex) khỏi "Dùng lại ID cũ"
                insertForms(effectiveIDSource, &activeAndProtectedIDs)
                if !customID.isEmpty {
                    insertForms(customID, &activeAndProtectedIDs)
                }
                for ext in app.appExtensions {
                    let extLiveID = ext.resignedBundleIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
                    let extEffectiveID = !extLiveID.isEmpty ? extLiveID : ext.bundleIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !extEffectiveID.isEmpty {
                        insertForms(extEffectiveID, &activeAndProtectedIDs)
                    }
                }

                // Ghi nhận bảng tra cứu theo đúng Bundle ID thực tế đang sống cho bước đồng bộ cài đè
                let lowerEffective = effectiveIDSource.lowercased()
                let cleanBase = Self.stripTrailingTeamID(from: effectiveIDSource, teamID: teamID)
                let lowerBaseKey = cleanBase.lowercased()

                mapByActiveBundleID[lowerEffective] = app.objectID
                mapByActiveBundleID[lowerBaseKey] = app.objectID
                if !lowerTeam.isEmpty {
                    mapByActiveBundleID["\(lowerBaseKey).\(lowerTeam)"] = app.objectID
                }
                if !customID.isEmpty {
                    let customBase = Self.stripTrailingTeamID(from: customID, teamID: teamID).lowercased()
                    mapByActiveBundleID[customID.lowercased()] = app.objectID
                    mapByActiveBundleID[customBase] = app.objectID
                    if !lowerTeam.isEmpty {
                        mapByActiveBundleID["\(customBase).\(lowerTeam)"] = app.objectID
                    }
                }

                if !seenOverwritableBaseIDs.contains(lowerBaseKey) {
                    seenOverwritableBaseIDs.insert(lowerBaseKey)
                    overwritableList.append(
                        OverwritableAppCandidate(
                            name: appName.isEmpty ? cleanBase : appName,
                            fullBundleIdentifier: effectiveIDSource,
                            baseBundleIdentifier: cleanBase,
                            version: app.version,
                            expirationDate: app.expirationDate
                        )
                    )
                }
            }

            overwritableList.sort {
                $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }

            return InstalledAppSnapshot(
                protectedHostIDsLowercased: protectedHostIDs,
                activeAndProtectedIDsLowercased: activeAndProtectedIDs,
                overwritableCandidates: overwritableList,
                objectIDByActiveBundleID: mapByActiveBundleID
            )
        }
    }

    /// Lấy danh sách App ID rảnh trên Apple Portal để tái sử dụng (đã trừ sạch ID app chủ & ID app đang sống cùng các extension)
    private func fetchReusableAppIDCandidates(
        authTeam: ALTTeam,
        teamID: String,
        hostBundleIDs: Set<String>,
        excludedBaseOrFullIDsLowercased: Set<String>
    ) async -> [ReusableAppIDCandidate] {
        var portalSnapshots: [(name: String, bundleID: String, expirationDate: Date?)] = []

        if let remoteAppIDs = try? await DeveloperPortalProxy.shared.fetchAppIDs(for: authTeam) {
            self.context.sharedContext.appIDs = remoteAppIDs
            portalSnapshots = remoteAppIDs.map {
                (name: $0.name, bundleID: $0.bundleIdentifier, expirationDate: $0.expirationDate)
            }
        }

        if portalSnapshots.isEmpty {
            portalSnapshots = context.dbBackgroundContext.performAndWait {
                let request = AppID.fetchRequest()
                let localIDs = (try? context.dbBackgroundContext.fetch(request)) ?? []
                return localIDs.map {
                    (name: $0.name, bundleID: $0.bundleIdentifier, expirationDate: $0.expirationDate)
                }
            }
        }

        let now = Date()
        var seenBaseIDs = Set<String>()
        var candidates: [ReusableAppIDCandidate] = []

        for item in portalSnapshots {
            let fullID = item.bundleID.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !fullID.isEmpty, !fullID.contains("*") else { continue }

            if let exp = item.expirationDate, exp <= now {
                continue
            }

            let lowerFull = fullID.lowercased()
            let shortDisplayID = Self.stripTrailingTeamID(from: fullID, teamID: teamID)
            let lowerBase = shortDisplayID.lowercased()

            // 1. Trừ sạch ID chính và mọi ID mở rộng (.appex) của SideStore, AltStore và LC+SS
            if fullID.isAltStoreAppID || shortDisplayID.isAltStoreAppID ||
               Self.isProtectedHostOrCoreBundleID(lowerFull, hostBundleIDs: hostBundleIDs, teamID: teamID) ||
               Self.isProtectedHostOrCoreBundleID(lowerBase, hostBundleIDs: hostBundleIDs, teamID: teamID) {
                continue
            }

            // 2. Trừ sạch ID chính LẪN mọi ID mở rộng (.appex) của các App còn sống trên máy
            let isUsedByActiveAppOrItsExtensions = excludedBaseOrFullIDsLowercased.contains { activeID in
                lowerFull == activeID ||
                lowerFull.hasPrefix(activeID + ".") ||
                lowerBase == activeID ||
                lowerBase.hasPrefix(activeID + ".")
            }
            if isUsedByActiveAppOrItsExtensions {
                continue
            }

            guard !seenBaseIDs.contains(lowerBase) else { continue }
            seenBaseIDs.insert(lowerBase)

            candidates.append(
                ReusableAppIDCandidate(
                    name: item.name.isEmpty ? shortDisplayID : item.name,
                    fullBundleIdentifier: fullID,
                    baseBundleIdentifier: shortDisplayID,
                    requiresAppendingTeamID: false,
                    expirationDate: item.expirationDate
                )
            )
        }

        candidates.sort { lhs, rhs in
            switch (lhs.expirationDate, rhs.expirationDate) {
            case let (l?, r?):
                if l != r { return l > r }
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            case (_?, nil):
                return true
            case (nil, _?):
                return false
            case (nil, nil):
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            }
        }

        if candidates.count > 10 {
            return Array(candidates.prefix(10))
        }
        return candidates
    }

    /// Nhận diện chuẩn xác SideStore, AltStore và LC+SS (LiveContainer + SideStore) cùng toàn bộ extension của chúng — chỉ dựa vào Bundle ID
    private static func isProtectedHostOrCoreBundleID(
        _ rawBundleID: String,
        hostBundleIDs: Set<String>,
        teamID: String
    ) -> Bool {
        let lowerFull = rawBundleID.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !lowerFull.isEmpty else { return false }

        let lowerTeam = teamID.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let lowerBase = Self.stripTrailingTeamID(from: lowerFull, teamID: teamID).lowercased()

        if lowerFull.isAltStoreAppID || lowerBase.isAltStoreAppID {
            return true
        }

        // 1. Bảo vệ chính ứng dụng chủ đang chạy (SideStore hoặc LC+SS) và mọi extension của nó
        for hostID in hostBundleIDs where !hostID.isEmpty {
            let hostBase = Self.stripTrailingTeamID(from: hostID, teamID: teamID).lowercased()
            if lowerFull == hostID || lowerFull.hasPrefix(hostID + ".") ||
               lowerBase == hostBase || lowerBase.hasPrefix(hostBase + ".") {
                return true
            }
        }

        // 2. Danh sách gốc Bundle ID của SideStore, AltStore và LiveContainer / LC+SS
        let protectedMainBases = [
            StoreApp.altstoreAppID.lowercased(),
            "com.sidestore.sidestore",
            "com.rileytestut.altstore",
            "com.kdt.livecontainer"
        ]

        for mainBase in protectedMainBases where !mainBase.isEmpty {
            if lowerFull == mainBase || lowerFull.hasPrefix(mainBase + ".") ||
               lowerBase == mainBase || lowerBase.hasPrefix(mainBase + ".") {
                return true
            }
            if !lowerTeam.isEmpty {
                let withTeam = "\(mainBase).\(lowerTeam)"
                if lowerFull == withTeam || lowerFull.hasPrefix(withTeam + ".") {
                    return true
                }
            }
        }

        return false
    }

    static func stripTrailingTeamID(from bundleID: String, teamID: String) -> String {
        let trimmed = bundleID.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanTeamID = teamID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTeamID.isEmpty else { return trimmed }

        let suffix = ".\(cleanTeamID)"
        if trimmed.lowercased().hasSuffix(suffix.lowercased()), trimmed.count > suffix.count {
            return String(trimmed.dropLast(suffix.count))
        }
        return trimmed
    }
}
