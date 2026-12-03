
//  AltStore/TabBarController.swift
//  TabBarController.swift
//  AltStore
//

@preconcurrency import UIKit
import CoreData
import Darwin
import Minimuxer
@preconcurrency import SideSign

private struct DiagnosticCSSTheme {
    static let white = UIColor.white
    static let pureBlack = UIColor.black
    static let slateText = UIColor(red: 33/255, green: 41/255, blue: 54/255, alpha: 1.0)
    static let light = UIColor(red: 245/255, green: 248/255, blue: 255/255, alpha: 1.0)
    static let border = UIColor(red: 220/255, green: 226/255, blue: 236/255, alpha: 1.0)
    static let innerBorder = UIColor(red: 222/255, green: 229/255, blue: 240/255, alpha: 1.0)
    static let blue = UIColor(red: 0/255, green: 123/255, blue: 255/255, alpha: 1.0)
    static let purple = UIColor(red: 111/255, green: 66/255, blue: 193/255, alpha: 1.0)
    static let indigo = UIColor(red: 88/255, green: 86/255, blue: 214/255, alpha: 1.0)
    static let teal = UIColor(red: 23/255, green: 162/255, blue: 184/255, alpha: 1.0)
    static let orange = UIColor(red: 253/255, green: 126/255, blue: 20/255, alpha: 1.0)
    static let green = UIColor(red: 34/255, green: 168/255, blue: 75/255, alpha: 1.0)
    static let red = UIColor(red: 220/255, green: 53/255, blue: 69/255, alpha: 1.0)
    static let magenta = UIColor(red: 232/255, green: 30/255, blue: 99/255, alpha: 1.0)

    static let bgGradientStart = UIColor(red: 243/255, green: 224/255, blue: 255/255, alpha: 1.0).cgColor
    static let bgGradientEnd = UIColor(red: 224/255, green: 247/255, blue: 255/255, alpha: 1.0).cgColor

    static let heroStart = UIColor(red: 0/255, green: 123/255, blue: 255/255, alpha: 0.96).cgColor
    static let heroEnd = UIColor(red: 111/255, green: 66/255, blue: 193/255, alpha: 0.94).cgColor

    static let redHeroStart = UIColor(red: 220/255, green: 53/255, blue: 69/255, alpha: 0.96).cgColor
    static let redHeroEnd = UIColor(red: 232/255, green: 30/255, blue: 99/255, alpha: 1.0).withAlphaComponent(0.94).cgColor

    static let cornerRadius: CGFloat = 18.0
}

private final class DiagnosticGradientBackgroundView: UIView {
    override class var layerClass: AnyClass {
        return CAGradientLayer.self
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupGradient()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupGradient()
    }

    private func setupGradient() {
        guard let gradientLayer = self.layer as? CAGradientLayer else { return }
        gradientLayer.colors = [DiagnosticCSSTheme.bgGradientStart, DiagnosticCSSTheme.bgGradientEnd]
        gradientLayer.startPoint = CGPoint(x: 0.0, y: 0.0)
        gradientLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
    }
}

private final class PopupGradientView: UIView {
    override class var layerClass: AnyClass {
        return CAGradientLayer.self
    }

    func applyGradient(colors: [CGColor], startPoint: CGPoint = CGPoint(x: 0, y: 0), endPoint: CGPoint = CGPoint(x: 1, y: 1)) {
        guard let gradient = self.layer as? CAGradientLayer else { return }
        gradient.colors = colors
        gradient.startPoint = startPoint
        gradient.endPoint = endPoint
    }
}

private final class PopupGradientButton: UIControl {
    override class var layerClass: AnyClass {
        return CAGradientLayer.self
    }

    private let iconImageView = UIImageView()
    private let titleLabel = UILabel()
    private let contentStack = UIStackView()

    init(title: String, symbolName: String, colors: [CGColor], shadowColor: UIColor) {
        super.init(frame: .zero)
        setupButton(title: title, symbolName: symbolName, colors: colors, shadowColor: shadowColor)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupButton(title: String, symbolName: String, colors: [CGColor], shadowColor: UIColor) {
        self.translatesAutoresizingMaskIntoConstraints = false
        self.layer.cornerRadius = 13
        self.layer.masksToBounds = false
        self.layer.borderWidth = 1.2
        self.layer.borderColor = UIColor.white.withAlphaComponent(0.45).cgColor
        self.layer.shadowColor = shadowColor.cgColor
        self.layer.shadowOffset = CGSize(width: 0, height: 4)
        self.layer.shadowRadius = 8
        self.layer.shadowOpacity = 0.32

        if let gradient = self.layer as? CAGradientLayer {
            gradient.colors = colors
            gradient.startPoint = CGPoint(x: 0, y: 0.5)
            gradient.endPoint = CGPoint(x: 1, y: 0.5)
            gradient.cornerRadius = 13
        }

        let symCfg = UIImage.SymbolConfiguration(pointSize: 13.5, weight: .bold)
        iconImageView.image = UIImage(systemName: symbolName, withConfiguration: symCfg)
        iconImageView.tintColor = DiagnosticCSSTheme.white
        iconImageView.contentMode = .scaleAspectFit
        iconImageView.isUserInteractionEnabled = false

        titleLabel.text = title
        titleLabel.font = UIFont.systemFont(ofSize: 14.5, weight: .heavy)
        titleLabel.textColor = DiagnosticCSSTheme.white
        titleLabel.numberOfLines = 1
        titleLabel.adjustsFontSizeToFitWidth = true
        titleLabel.minimumScaleFactor = 0.82
        titleLabel.isUserInteractionEnabled = false

        contentStack.addArrangedSubview(iconImageView)
        contentStack.addArrangedSubview(titleLabel)
        contentStack.axis = .horizontal
        contentStack.alignment = .center
        contentStack.spacing = 6
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        contentStack.isUserInteractionEnabled = false
        addSubview(contentStack)

        NSLayoutConstraint.activate([
            contentStack.centerXAnchor.constraint(equalTo: centerXAnchor),
            contentStack.centerYAnchor.constraint(equalTo: centerYAnchor),
            contentStack.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 10),
            contentStack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -10)
        ])
    }

    override var isHighlighted: Bool {
        didSet {
            UIView.animate(withDuration: 0.14) {
                self.transform = self.isHighlighted ? CGAffineTransform(scaleX: 0.96, y: 0.96) : .identity
                self.alpha = self.isHighlighted ? 0.88 : 1.0
            }
        }
    }
}

private struct AnisetteProbeCandidate: Sendable {
    let name: String
    let address: String
    let latencyMs: Int
    let isPureV1: Bool
    let isRealMacAKD: Bool
    let appleVerified: Bool
    let verifiedViaInstalledAccount: Bool
    let appleSessionNeedsRelogin: Bool
    let provisionedAdiBlobBase64: String?
    let healedStaleAdiBlob: Bool

    var hostDisplay: String {
        URL(string: address)?.host ?? address
    }

    var displayLabel: String {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedName.isEmpty || trimmedName.caseInsensitiveCompare(hostDisplay) == .orderedSame {
            return hostDisplay
        }
        return "\(trimmedName) (\(hostDisplay))"
    }
}

/// Điều phối kiểm tra máy chủ Anisette bằng chính `SideSign.AnisetteDataManager` + `ALTAppleAPISession` + `ALTAppleAPI`
/// giống 100% luồng Làm mới (Refresh) thật của SideStore, không ghi đè `UserDefaults` khi đang dò.
private actor AnisetteProbeCoordinator {
    static let shared = AnisetteProbeCoordinator()

    enum CoordinatorResult: Sendable {
        case healthy(AnisetteProbeCandidate)
        case offline
        case blockedByApple(errorCode: Int?, detail: String?)
        case unhealthy(reason: String?)
    }

    private struct ProbeTimeoutError: Error {}

    private final class V1FlagBox: @unchecked Sendable {
        var isV1 = false
    }

    private func runWithTimeout<T: Sendable>(
        seconds: TimeInterval,
        operation: @escaping @Sendable () async throws -> T
    ) async throws -> T {
        let ns = UInt64(max(2.0, seconds) * 1_000_000_000)
        return try await withThrowingTaskGroup(of: T.self) { group in
            group.addTask {
                try await operation()
            }
            group.addTask {
                try await Task.sleep(nanoseconds: ns)
                throw ProbeTimeoutError()
            }
            guard let first = try await group.next() else {
                throw ProbeTimeoutError()
            }
            group.cancelAll()
            return first
        }
    }

    private func fetchAnisetteOnce(
        serverURL: URL,
        identifier: UUID,
        existingBlob: Data?,
        headers: AnisetteRequestHeaders,
        timeout: TimeInterval
    ) async throws -> (data: ALTAnisetteData, newBlob: Data?, isV1: Bool) {
        let v1Flag = V1FlagBox()
        let pair: (ALTAnisetteData, Data?) = try await runWithTimeout(seconds: timeout) {
            try await SideSign.AnisetteDataManager.shared.fetchAnisetteDataWithFailover(
                servers: [serverURL],
                startIndex: 0,
                identifier: identifier,
                existingAdiBlob: existingBlob,
                headers: headers,
                onError: { error in
                    if let anisetteError = error as? SideSign.AnisetteError,
                       case .outdatedV1Server = anisetteError {
                        v1Flag.isV1 = true
                        return true
                    }
                    return false
                },
                onSuccess: { _ in }
            )
        }
        return (pair.0, pair.1, v1Flag.isV1)
    }

    private func isOfflineError(_ error: Error) -> Bool {
        if let urlErr = error as? URLError {
            return urlErr.code == .notConnectedToInternet || urlErr.code == .dataNotAllowed
        }
        let nsErr = error as NSError
        return nsErr.domain == NSURLErrorDomain &&
            (nsErr.code == NSURLErrorNotConnectedToInternet || nsErr.code == NSURLErrorDataNotAllowed)
    }

    private func isTransientNetworkError(_ error: Error) -> Bool {
        if error is ProbeTimeoutError { return true }
        if let urlErr = error as? URLError {
            switch urlErr.code {
            case .timedOut, .networkConnectionLost, .cannotConnectToHost, .cannotFindHost, .dnsLookupFailed:
                return true
            default:
                break
            }
        }
        let nsErr = error as NSError
        if nsErr.domain == NSURLErrorDomain {
            switch nsErr.code {
            case NSURLErrorTimedOut,
                 NSURLErrorNetworkConnectionLost,
                 NSURLErrorCannotConnectToHost,
                 NSURLErrorCannotFindHost,
                 NSURLErrorDNSLookupFailed:
                return true
            default:
                break
            }
        }
        return false
    }

    /// Phân biệt lỗi hết hạn phiên đăng nhập Apple ID (`xcodeToken` hết hạn - mã 1100) với lỗi máy chủ Anisette
    private func isExpiredAppleAuthTokenError(_ error: Error) -> Bool {
        let nsErr = error as NSError
        let fullText = [
            error.localizedDescription,
            nsErr.localizedFailureReason,
            nsErr.localizedRecoverySuggestion,
            "\(nsErr.userInfo)"
        ]
        .compactMap { $0 }
        .joined(separator: " ")
        .lowercased()

        if fullText.contains("1100")
            || fullText.contains("session has expired")
            || fullText.contains("please log in")
            || fullText.contains("sign in again")
            || fullText.contains("invalid auth")
            || fullText.contains("authentication token") {
            return true
        }

        if (nsErr.domain.lowercased().contains("altsign") || nsErr.domain.lowercased().contains("appleapi"))
            && nsErr.code == 2 {
            return true
        }

        return false
    }

    func probeSingleServer(
        name: String,
        address: String,
        preflightLatencyMs: Int?,
        verifyWithApple: Bool
    ) async -> CoordinatorResult {
        let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let serverURL = URL(string: trimmed) else {
            return .unhealthy(reason: "URL máy chủ không hợp lệ")
        }

        if AppManager.shared.isActivelyManagingAnyApp {
            return .unhealthy(reason: "SideStore đang bận xử lý ứng dụng")
        }

        SideSign.AnisetteDataManager.shared.clearCache()
        defer {
            if !AppManager.shared.isActivelyManagingAnyApp {
                SideSign.AnisetteDataManager.shared.clearCache()
            }
        }

        let storedBlob = AnisetteConfigManager.shared.anisetteAdiBlob.flatMap { Data(base64Encoded: $0) }
        let identifier = await AnisetteConfigManager.shared.resolveDeviceIdentifier()
        let headers = await AnisetteConfigManager.shared.makeRequestHeaders()

        let startTime = Date()
        var fetchedData: ALTAnisetteData?
        var freshBlobBase64: String?
        var detectedV1 = false
        var healedStaleBlob = false
        var lastFetchError: Error?

        // Lần 1: Thử lấy Anisette giống hệt AnisetteProvider.swift (kèm adi.pb hiện tại nếu có)
        do {
            let attempt1 = try await fetchAnisetteOnce(
                serverURL: serverURL,
                identifier: identifier,
                existingBlob: storedBlob,
                headers: headers,
                timeout: 12.0
            )
            fetchedData = attempt1.data
            freshBlobBase64 = attempt1.newBlob?.base64EncodedString()
            detectedV1 = attempt1.isV1
        } catch {
            if isOfflineError(error) {
                return .offline
            }
            lastFetchError = error

            // Lần 2: Nếu có adi.pb cũ bị lệch máy chủ / hết hạn (-45061), tự động thử cấp mới adi.pb sạch (existingBlob = nil)
            if storedBlob != nil && !AppManager.shared.isActivelyManagingAnyApp {
                SideSign.AnisetteDataManager.shared.clearCache()
                do {
                    let attempt2 = try await fetchAnisetteOnce(
                        serverURL: serverURL,
                        identifier: identifier,
                        existingBlob: nil,
                        headers: headers,
                        timeout: 13.0
                    )
                    fetchedData = attempt2.data
                    freshBlobBase64 = attempt2.newBlob?.base64EncodedString()
                    detectedV1 = attempt2.isV1
                    healedStaleBlob = true
                    lastFetchError = nil
                } catch {
                    if isOfflineError(error) {
                        return .offline
                    }
                    lastFetchError = error
                }
            }
        }

        guard let anisetteData = fetchedData else {
            guard let err = lastFetchError else {
                return .unhealthy(reason: "Không lấy được dữ liệu Anisette")
            }
            if err is ProbeTimeoutError {
                return .unhealthy(reason: "Máy chủ phản hồi quá thời gian chờ")
            }
            let nsErr = err as NSError
            let fullDesc = "\(err.localizedDescription) \(nsErr.localizedFailureReason ?? "") \(nsErr.userInfo)"
            let lower = fullDesc.lowercased()

            if fullDesc.contains("-45061") || lower.contains("adiexception") || lower.contains("not provisioned") {
                return .blockedByApple(errorCode: -45061, detail: "Lỗi cấp phép ADI (-45061)")
            } else if fullDesc.contains("-36607") {
                return .blockedByApple(errorCode: -36607, detail: "Máy chủ bị Apple chặn (-36607)")
            } else if fullDesc.contains("-45054") {
                return .blockedByApple(errorCode: -45054, detail: "Lỗi phiên đồng bộ ADI (-45054)")
            } else {
                return .unhealthy(reason: err.localizedDescription)
            }
        }

        let otp = anisetteData.oneTimePassword.trimmingCharacters(in: .whitespacesAndNewlines)
        let mid = anisetteData.machineID.trimmingCharacters(in: .whitespacesAndNewlines)
        let devID = anisetteData.deviceUniqueIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
        let desc = anisetteData.deviceDescription.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !otp.isEmpty, !mid.isEmpty, !devID.isEmpty else {
            return .unhealthy(reason: "Máy chủ trả thiếu trường OTP / MachineID")
        }

        let isMacAKD = desc.contains("com.apple.akd") || desc.contains("Mac OS X") || desc.contains("macOS")
        let fetchElapsedMs = preflightLatencyMs ?? max(1, Int(Date().timeIntervalSince(startTime) * 1000))

        guard verifyWithApple else {
            return .healthy(
                AnisetteProbeCandidate(
                    name: name,
                    address: trimmed,
                    latencyMs: fetchElapsedMs,
                    isPureV1: detectedV1,
                    isRealMacAKD: isMacAKD,
                    appleVerified: true,
                    verifiedViaInstalledAccount: false,
                    appleSessionNeedsRelogin: false,
                    provisionedAdiBlobBase64: freshBlobBase64,
                    healedStaleAdiBlob: healedStaleBlob
                )
            )
        }

        // Nếu người dùng đã đăng nhập SideStore: dùng chính ALTAppleAPISession + ALTAppleAPI.shared.fetchAccount(session:)
        // giống 100% cơ chế trong AuthManager.swift & DeveloperPortalProxy.swift khi bấm Làm mới (Refresh)!
        let adsid = AuthManager.shared.adsid?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let xcodeToken = AuthManager.shared.xcodeToken?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        guard !adsid.isEmpty, !xcodeToken.isEmpty else {
            // Chưa đăng nhập tài khoản Apple ID: SideSign.AnisetteDataManager đã lấy & kiểm tra hợp lệ gói Anisette thành công
            return .healthy(
                AnisetteProbeCandidate(
                    name: name,
                    address: trimmed,
                    latencyMs: fetchElapsedMs,
                    isPureV1: detectedV1,
                    isRealMacAKD: isMacAKD,
                    appleVerified: true,
                    verifiedViaInstalledAccount: false,
                    appleSessionNeedsRelogin: false,
                    provisionedAdiBlobBase64: freshBlobBase64,
                    healedStaleAdiBlob: healedStaleBlob
                )
            )
        }

        let xcodeVersion = await AnisetteConfigManager.shared.resolvedXcodeVersion()
        let apiSession = ALTAppleAPISession(
            dsid: adsid,
            authToken: xcodeToken,
            anisetteData: anisetteData,
            xcodeVersion: xcodeVersion
        )

        do {
            _ = try await runWithTimeout(seconds: 10.0) {
                try await ALTAppleAPI.shared.fetchAccount(session: apiSession)
            }
            return .healthy(
                AnisetteProbeCandidate(
                    name: name,
                    address: trimmed,
                    latencyMs: fetchElapsedMs,
                    isPureV1: detectedV1,
                    isRealMacAKD: isMacAKD,
                    appleVerified: true,
                    verifiedViaInstalledAccount: true,
                    appleSessionNeedsRelogin: false,
                    provisionedAdiBlobBase64: freshBlobBase64,
                    healedStaleAdiBlob: healedStaleBlob
                )
            )
        } catch {
            if isOfflineError(error) {
                return .offline
            }

            // Nếu cổng Apple trả mã 1100 (phiên đăng nhập Apple ID hết hạn), nghĩa là gói Anisette ĐÃ QUA cổng bảo mật
            // và chỉ cần người dùng đăng nhập lại Apple ID, tuyệt đối không báo sập máy chủ Anisette.
            if isExpiredAppleAuthTokenError(error) {
                return .healthy(
                    AnisetteProbeCandidate(
                        name: name,
                        address: trimmed,
                        latencyMs: fetchElapsedMs,
                        isPureV1: detectedV1,
                        isRealMacAKD: isMacAKD,
                        appleVerified: true,
                        verifiedViaInstalledAccount: false,
                        appleSessionNeedsRelogin: true,
                        provisionedAdiBlobBase64: freshBlobBase64,
                        healedStaleAdiBlob: healedStaleBlob
                    )
                )
            }

            // Nếu lỗi mạng chập chờn tạm thời tới developerservices2.apple.com, thử lại 1 lần nữa
            if isTransientNetworkError(error) {
                do {
                    _ = try await runWithTimeout(seconds: 10.0) {
                        try await ALTAppleAPI.shared.fetchAccount(session: apiSession)
                    }
                    return .healthy(
                        AnisetteProbeCandidate(
                            name: name,
                            address: trimmed,
                            latencyMs: fetchElapsedMs,
                            isPureV1: detectedV1,
                            isRealMacAKD: isMacAKD,
                            appleVerified: true,
                            verifiedViaInstalledAccount: true,
                            appleSessionNeedsRelogin: false,
                            provisionedAdiBlobBase64: freshBlobBase64,
                            healedStaleAdiBlob: healedStaleBlob
                        )
                    )
                } catch {
                    if isOfflineError(error) {
                        return .offline
                    }
                    if isExpiredAppleAuthTokenError(error) {
                        return .healthy(
                            AnisetteProbeCandidate(
                                name: name,
                                address: trimmed,
                                latencyMs: fetchElapsedMs,
                                isPureV1: detectedV1,
                                isRealMacAKD: isMacAKD,
                                appleVerified: true,
                                verifiedViaInstalledAccount: false,
                                appleSessionNeedsRelogin: true,
                                provisionedAdiBlobBase64: freshBlobBase64,
                                healedStaleAdiBlob: healedStaleBlob
                            )
                        )
                    }
                }
            }

            let nsErr = error as NSError
            return .blockedByApple(errorCode: nsErr.code, detail: error.localizedDescription)
        }
    }
}

private enum AnisetteSmartScanner {
    typealias ProbeOutcome = AnisetteProbeCoordinator.CoordinatorResult

    struct FastReachabilityItem: Sendable {
        let name: String
        let address: String
        let latencyMs: Int
        let isV3: Bool
        let isRealMacAKD: Bool
    }

    nonisolated static func normalizeURLKey(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        while s.hasSuffix("/") {
            s.removeLast()
        }
        return s
    }

    nonisolated static func isValidServerURL(_ raw: String?) -> Bool {
        guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty else {
            return false
        }
        let lower = trimmed.lowercased()
        guard !lower.hasSuffix(".json"),
              !lower.hasSuffix(".hash"),
              let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(),
              (scheme == "http" || scheme == "https"),
              let host = url.host,
              !host.isEmpty else {
            return false
        }
        return true
    }

    /// Đọc URL máy chủ Anisette hiện tại đồng bộ với `AnisetteProvider.swift` & `SettingsViewController.swift`
    @MainActor
    static var currentConfiguredURL: String {
        let defaults = UserDefaults.standard

        let menuRaw: String? = defaults.menuAnisetteURL
        let textInputRaw: String? = defaults.textInputAnisetteURL
        let customKeyRaw: String? = defaults.string(forKey: "customAnisetteURL")
        let computedCustomRaw: String? = defaults.customAnisetteURL

        let candidates: [String?]
        if defaults.textServer {
            candidates = [textInputRaw, customKeyRaw, computedCustomRaw, menuRaw]
        } else {
            candidates = [menuRaw, customKeyRaw, computedCustomRaw, textInputRaw]
        }

        for item in candidates {
            if let trimmed = item?.trimmingCharacters(in: .whitespacesAndNewlines),
               isValidServerURL(trimmed) {
                return trimmed
            }
        }

        return AppConstants.Anisette.Servers.defaultServerURL
    }

    /// Tự đồng bộ cờ tương thích cho máy chủ hiện tại nếu đã hoạt động tốt:
    /// - Xóa xung đột `disableAnisetteRotation` làm kẹt `startIndex > 0` trong `AnisetteProvider.swift`
    /// - Cấp sẵn `defaultServerURL` nếu là máy chủ V1 để `AnisetteProvider.fetch()` không chặn ngầm
    /// - Lưu `adi.pb` mới nếu vừa tự phục hồi lỗi kẹt `adi.pb` cũ
    @MainActor
    static func healActiveServerStateIfNeeded(candidate: AnisetteProbeCandidate) {
        let defaults = UserDefaults.standard
        if defaults.disableAnisetteRotation {
            defaults.disableAnisetteRotation = false
        }
        if candidate.isPureV1 && defaults.defaultServerURL != candidate.address {
            defaults.defaultServerURL = candidate.address
        }
        if candidate.healedStaleAdiBlob, let freshBlob = candidate.provisionedAdiBlobBase64, !freshBlob.isEmpty {
            AnisetteConfigManager.shared.anisetteAdiBlob = freshBlob
            SideSign.AnisetteDataManager.shared.clearCache()
        }
    }

    /// Áp dụng máy chủ Anisette mới đồng bộ 100% với `AnisetteProvider.swift`, `AnisetteManager.swift` & `SettingsViewController.swift`
    @MainActor
    static func applyCandidate(_ candidate: AnisetteProbeCandidate) {
        let trimmed = candidate.address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isValidServerURL(trimmed) else { return }

        let defaults = UserDefaults.standard
        defaults.useOnDeviceAnisette = false
        defaults.textServer = false
        defaults.disableAnisetteRotation = false
        defaults.menuAnisetteURL = trimmed
        defaults.textInputAnisetteURL = trimmed
        defaults.set(trimmed, forKey: "customAnisetteURL")

        // Rất quan trọng cho máy chủ V1: AnisetteProvider.fetch() kiểm tra defaultServerURL khi gọi ngầm không có handler
        if candidate.isPureV1 {
            defaults.defaultServerURL = trimmed
        }

        // Lưu luôn adi.pb hợp lệ vừa cấp cho máy chủ V3 mới để bấm Làm mới ăn ngay
        if let freshBlob = candidate.provisionedAdiBlobBase64, !freshBlob.isEmpty {
            AnisetteConfigManager.shared.anisetteAdiBlob = freshBlob
        }

        SideSign.AnisetteDataManager.shared.clearCache()
    }

    @MainActor
    static func resolveServerDisplayInfo(for urlString: String) async -> (name: String, host: String, displayLabel: String) {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        let host = URL(string: trimmed)?.host ?? trimmed
        let targetKey = normalizeURLKey(trimmed)

        let localItems = await AnisetteServersManager.shared.loadLocalServers()
        if let matched = localItems.first(where: { normalizeURLKey($0.address) == targetKey }) {
            let cleanName = matched.name.trimmingCharacters(in: .whitespacesAndNewlines)
            if !cleanName.isEmpty && cleanName.caseInsensitiveCompare(host) != .orderedSame {
                return (cleanName, host, "\(cleanName) (\(host))")
            }
        }
        return (host, host, host)
    }

    /// Quét nhanh độ trễ HTTP song song cho cả chuẩn V3 (`/v3/client_info`) và V1 (`/`)
    private nonisolated static func fastReachabilityCheck(
        name: String,
        address: String,
        timeout: TimeInterval = 5.5
    ) async -> FastReachabilityItem? {
        let originalTrimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
        var cleanBase = originalTrimmed
        while cleanBase.hasSuffix("/") { cleanBase.removeLast() }
        guard !cleanBase.isEmpty, let rootURL = URL(string: cleanBase) else {
            return nil
        }

        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = timeout
        config.timeoutIntervalForResource = timeout
        let session = URLSession(configuration: config)
        defer { session.finishTasksAndInvalidate() }

        let v3Base = cleanBase.hasSuffix("/v3") ? cleanBase : "\(cleanBase)/v3"
        let v3ClientInfoURL = URL(string: "\(v3Base)/client_info")

        let start = Date()

        async let v3Check: Bool = {
            guard let v3ClientInfoURL else { return false }
            var req = URLRequest(url: v3ClientInfoURL)
            req.httpMethod = "GET"
            req.timeoutInterval = timeout
            req.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
            if let (data, resp) = try? await session.data(for: req),
               let http = resp as? HTTPURLResponse,
               (200...299).contains(http.statusCode),
               let text = String(data: data, encoding: .utf8),
               text.contains("client_info") {
                return true
            }
            return false
        }()

        async let v1Check: (ok: Bool, isMacAKD: Bool) = {
            var req = URLRequest(url: rootURL)
            req.httpMethod = "GET"
            req.timeoutInterval = timeout
            req.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
            if let (data, resp) = try? await session.data(for: req),
               let http = resp as? HTTPURLResponse,
               (200...299).contains(http.statusCode),
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                let md = (json["X-Apple-I-MD"] as? String) ?? (json["oneTimePassword"] as? String) ?? ""
                let mdm = (json["X-Apple-I-MD-M"] as? String) ?? (json["machineID"] as? String) ?? ""
                let info = (json["X-MMe-Client-Info"] as? String) ?? (json["deviceDescription"] as? String) ?? ""
                if !md.isEmpty && !mdm.isEmpty {
                    let mac = info.contains("com.apple.akd") || info.contains("Mac OS X") || info.contains("macOS")
                    return (true, mac)
                }
            }
            return (false, false)
        }()

        let isV3 = await v3Check
        let v1 = await v1Check
        let elapsedMs = max(1, Int(Date().timeIntervalSince(start) * 1000))

        guard isV3 || v1.ok else {
            return nil
        }

        return FastReachabilityItem(
            name: name,
            address: originalTrimmed,
            latencyMs: elapsedMs,
            isV3: isV3,
            isRealMacAKD: v1.isMacAKD
        )
    }

    nonisolated static func probeServer(
        name: String,
        address: String,
        preflightLatencyMs: Int? = nil,
        verifyWithApple: Bool = true
    ) async -> ProbeOutcome {
        await AnisetteProbeCoordinator.shared.probeSingleServer(
            name: name,
            address: address,
            preflightLatencyMs: preflightLatencyMs,
            verifyWithApple: verifyWithApple
        )
    }

    /// Lấy danh sách máy chủ dự phòng khớp chính xác `AnisetteServersManager.shared` (ưu tiên `getActiveServerURLs()`)
    @MainActor
    static func collectAllAlternativeServers(excluding currentURL: String) async -> [(name: String, address: String)] {
        var collected: [(name: String, address: String)] = []
        var seen = Set<String>()

        let normalizedCurrent = normalizeURLKey(currentURL)
        if !normalizedCurrent.isEmpty {
            seen.insert(normalizedCurrent)
        }

        let initialLocalItems = await AnisetteServersManager.shared.loadLocalServers()
        let remoteItems = try? await AnisetteServersManager.shared.syncWithRemote()
        let latestLocalItems = await AnisetteServersManager.shared.loadLocalServers()
        let activeURLStrings = await AnisetteServersManager.shared.getActiveServerURLs()

        // Tạo bảng tra tên hiển thị theo URL chuẩn hóa
        var nameByKey: [String: String] = [:]
        for item in initialLocalItems + (remoteItems ?? []) + latestLocalItems {
            let key = normalizeURLKey(item.address)
            let cleanName = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
            if !key.isEmpty && !cleanName.isEmpty {
                nameByKey[key] = cleanName
            }
            if item.isHidden && !key.isEmpty {
                seen.insert(key)
            }
        }

        func appendCandidate(name: String?, address: String) {
            let trimmedAddr = address.trimmingCharacters(in: .whitespacesAndNewlines)
            guard isValidServerURL(trimmedAddr) else { return }
            let key = normalizeURLKey(trimmedAddr)
            guard !key.isEmpty, !seen.contains(key) else { return }
            seen.insert(key)

            let resolvedName = (name?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 }
                ?? nameByKey[key]
                ?? (URL(string: trimmedAddr)?.host ?? trimmedAddr)
            collected.append((name: resolvedName, address: trimmedAddr))
        }

        // Ưu tiên số 1: Các URL trong getActiveServerURLs() để khớp 100% mảng servers của AnisetteProvider.fetchRemote()
        for activeAddr in activeURLStrings {
            appendCandidate(name: nil, address: activeAddr)
        }

        if let remoteItems {
            for item in remoteItems where !item.isHidden {
                appendCandidate(name: item.name, address: item.address)
            }
        }

        for item in latestLocalItems where !item.isHidden {
            appendCandidate(name: item.name, address: item.address)
        }

        for item in initialLocalItems where !item.isHidden {
            appendCandidate(name: item.name, address: item.address)
        }

        appendCandidate(name: "SideStore (Mặc định)", address: AppConstants.Anisette.Servers.defaultServerURL)

        return collected
    }

    @MainActor
    static func scanHealthyAlternatives(
        excluding currentURL: String,
        maxVerifiedToFind: Int = 2,
        onProgress: (@MainActor (String) -> Void)? = nil
    ) async -> [AnisetteProbeCandidate] {
        let candidates = await collectAllAlternativeServers(excluding: currentURL)
        guard !candidates.isEmpty else { return [] }

        // Bước 1: Quét nhanh song song để lọc các máy chủ đang mở cổng V3 hoặc V1 và xếp theo tốc độ phản hồi
        let reachableList = await withTaskGroup(of: FastReachabilityItem?.self, returning: [FastReachabilityItem].self) { group in
            for item in candidates {
                let sName = item.name
                let sAddr = item.address
                group.addTask {
                    await AnisetteSmartScanner.fastReachabilityCheck(
                        name: sName,
                        address: sAddr,
                        timeout: 5.5
                    )
                }
            }

            var found: [FastReachabilityItem] = []
            for await res in group {
                if let valid = res {
                    found.append(valid)
                }
            }
            return found
        }

        // Kể cả khi quét nhanh bị nghẽn, vẫn giữ vài ứng viên đầu để kiểm tra trực tiếp bằng SideSign
        let orderedToVerify: [(name: String, address: String, latencyMs: Int?)] = {
            if !reachableList.isEmpty {
                let sorted = reachableList.sorted { lhs, rhs in
                    if lhs.isV3 != rhs.isV3 { return lhs.isV3 }
                    if lhs.isRealMacAKD != rhs.isRealMacAKD { return lhs.isRealMacAKD }
                    return lhs.latencyMs < rhs.latencyMs
                }
                return sorted.map { ($0.name, $0.address, $0.latencyMs) }
            } else {
                return candidates.prefix(4).map { ($0.name, $0.address, nil) }
            }
        }()

        var verifiedWorkingServers: [AnisetteProbeCandidate] = []
        let targetCount = max(1, maxVerifiedToFind)

        // Bước 2: Dùng chính SideSign.AnisetteDataManager + ALTAppleAPI.shared.fetchAccount thử thật với Apple
        for item in orderedToVerify {
            let host = URL(string: item.address)?.host ?? item.address
            onProgress?("Đang thử phiên Làm mới thật qua máy chủ \(host)...")

            let fullCheck = await probeServer(
                name: item.name,
                address: item.address,
                preflightLatencyMs: item.latencyMs,
                verifyWithApple: true
            )

            switch fullCheck {
            case .healthy(let approvedServer) where approvedServer.appleVerified:
                verifiedWorkingServers.append(approvedServer)
                if verifiedWorkingServers.count >= targetCount {
                    return verifiedWorkingServers
                }

            case .offline:
                return verifiedWorkingServers

            case .healthy, .blockedByApple, .unhealthy:
                continue
            }
        }

        return verifiedWorkingServers
    }
}

@MainActor
private final class AnisetteStartupAlertViewController: UIViewController
{
    enum AlertMode
    {
        case foundWorkingServers(
            failedHost: String,
            isBlockedByApple: Bool,
            failureDetail: String?,
            workingServers: [AnisetteProbeCandidate]
        )
        case allServersBlocked(failedHost: String)
    }

    private let mode: AlertMode
    private let onPrimaryAction: () -> Void

    private let dimView = UIView()
    private let cardView = UIView()

    init(mode: AlertMode, onPrimaryAction: @escaping () -> Void)
    {
        self.mode = mode
        self.onPrimaryAction = onPrimaryAction
        super.init(nibName: nil, bundle: nil)
        self.modalPresentationStyle = .overFullScreen
        self.modalTransitionStyle = .crossDissolve
    }

    required init?(coder: NSCoder)
    {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad()
    {
        super.viewDidLoad()
        self.overrideUserInterfaceStyle = .light
        setupPopupUI()
    }

    override func viewWillAppear(_ animated: Bool)
    {
        super.viewWillAppear(animated)
        cardView.alpha = 0
        cardView.transform = CGAffineTransform(scaleX: 0.90, y: 0.90).translatedBy(x: 0, y: 12)
        dimView.alpha = 0

        UIView.animate(withDuration: 0.34, delay: 0, usingSpringWithDamping: 0.82, initialSpringVelocity: 0.55, options: .curveEaseOut) {
            self.dimView.alpha = 1
            self.cardView.alpha = 1
            self.cardView.transform = .identity
        }
    }

    private func setupPopupUI()
    {
        view.backgroundColor = .clear

        dimView.translatesAutoresizingMaskIntoConstraints = false
        dimView.backgroundColor = UIColor.black.withAlphaComponent(0.48)
        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(handleCancelTapped))
        dimView.addGestureRecognizer(tapGesture)
        view.addSubview(dimView)

        cardView.translatesAutoresizingMaskIntoConstraints = false
        cardView.backgroundColor = DiagnosticCSSTheme.white
        cardView.layer.cornerRadius = 22
        cardView.layer.masksToBounds = false
        cardView.layer.borderWidth = 1.4
        cardView.layer.borderColor = DiagnosticCSSTheme.border.cgColor
        cardView.layer.shadowColor = UIColor.black.cgColor
        cardView.layer.shadowOffset = CGSize(width: 0, height: 12)
        cardView.layer.shadowRadius = 28
        cardView.layer.shadowOpacity = 0.28
        view.addSubview(cardView)

        let cardClipView = UIView()
        cardClipView.translatesAutoresizingMaskIntoConstraints = false
        cardClipView.backgroundColor = DiagnosticCSSTheme.white
        cardClipView.layer.cornerRadius = 22
        cardClipView.clipsToBounds = true
        cardView.addSubview(cardClipView)

        let isAllBlocked: Bool = {
            if case .allServersBlocked = mode { return true }
            return false
        }()

        let headerView = PopupGradientView()
        headerView.translatesAutoresizingMaskIntoConstraints = false
        headerView.applyGradient(
            colors: isAllBlocked
                ? [DiagnosticCSSTheme.redHeroStart, DiagnosticCSSTheme.redHeroEnd]
                : [DiagnosticCSSTheme.heroStart, DiagnosticCSSTheme.heroEnd],
            startPoint: CGPoint(x: 0, y: 0),
            endPoint: CGPoint(x: 1, y: 1)
        )
        cardClipView.addSubview(headerView)

        let headerBottomDivider = UIView()
        headerBottomDivider.translatesAutoresizingMaskIntoConstraints = false
        headerBottomDivider.backgroundColor = UIColor.white.withAlphaComponent(0.25)
        headerView.addSubview(headerBottomDivider)

        let iconCircleView = UIView()
        iconCircleView.translatesAutoresizingMaskIntoConstraints = false
        iconCircleView.backgroundColor = DiagnosticCSSTheme.white
        iconCircleView.layer.cornerRadius = 17
        iconCircleView.layer.borderWidth = 1.5
        iconCircleView.layer.borderColor = DiagnosticCSSTheme.green.withAlphaComponent(0.35).cgColor
        iconCircleView.layer.shadowColor = UIColor.black.cgColor
        iconCircleView.layer.shadowOffset = CGSize(width: 0, height: 2)
        iconCircleView.layer.shadowRadius = 4
        iconCircleView.layer.shadowOpacity = 0.16

        let headerCheckIcon = UIImageView()
        headerCheckIcon.translatesAutoresizingMaskIntoConstraints = false
        let iconCfg = UIImage.SymbolConfiguration(pointSize: 18, weight: .bold)
        headerCheckIcon.image = UIImage(systemName: "checkmark.shield.fill", withConfiguration: iconCfg)
        headerCheckIcon.tintColor = DiagnosticCSSTheme.green
        headerCheckIcon.contentMode = .scaleAspectFit
        iconCircleView.addSubview(headerCheckIcon)

        let headerTitleLabel = UILabel()
        headerTitleLabel.translatesAutoresizingMaskIntoConstraints = false
        headerTitleLabel.text = "Lỗi Máy Chủ"
        headerTitleLabel.font = UIFont.systemFont(ofSize: 20, weight: .heavy)
        headerTitleLabel.textColor = DiagnosticCSSTheme.white
        headerTitleLabel.numberOfLines = 1
        headerTitleLabel.layer.shadowColor = UIColor.black.cgColor
        headerTitleLabel.layer.shadowOffset = CGSize(width: 0, height: 1.5)
        headerTitleLabel.layer.shadowRadius = 3
        headerTitleLabel.layer.shadowOpacity = 0.25

        let headerTitleStack = UIStackView(arrangedSubviews: [iconCircleView, headerTitleLabel])
        headerTitleStack.translatesAutoresizingMaskIntoConstraints = false
        headerTitleStack.axis = .horizontal
        headerTitleStack.alignment = .center
        headerTitleStack.spacing = 10
        headerView.addSubview(headerTitleStack)

        let failedHost: String = {
            switch mode {
            case .foundWorkingServers(let host, _, _, _): return host
            case .allServersBlocked(let host): return host
            }
        }()

        let failedBadgeTitle: String = {
            if case .foundWorkingServers(_, let isBlockedByApple, _, _) = mode, isBlockedByApple {
                return "Lỗi cấp phép:"
            }
            return "Đang lỗi:"
        }()

        let failedBox = makeStatusRowBox(
            iconName: "xmark.octagon.fill",
            badgeTitle: failedBadgeTitle,
            valueText: failedHost,
            accentColor: DiagnosticCSSTheme.red
        )

        var bodyArrangedViews: [UIView] = [failedBox]

        let contentCardBox = UIView()
        contentCardBox.translatesAutoresizingMaskIntoConstraints = false
        contentCardBox.backgroundColor = DiagnosticCSSTheme.light
        contentCardBox.layer.cornerRadius = 14
        contentCardBox.layer.borderWidth = 1.1
        contentCardBox.layer.borderColor = DiagnosticCSSTheme.innerBorder.cgColor

        let messageLabel = UILabel()
        messageLabel.translatesAutoresizingMaskIntoConstraints = false
        messageLabel.numberOfLines = 0
        contentCardBox.addSubview(messageLabel)

        let cancelTitle: String
        let primaryTitle: String
        let primaryIcon: String

        switch mode
        {
        case .foundWorkingServers(_, let isBlockedByApple, let failureDetail, let workingServers):
            if let best = workingServers.first {
                let extraCount = workingServers.count - 1
                let authTag = best.verifiedViaInstalledAccount ? "ID Apple OK" : "SideSign OK"
                let okText = extraCount > 0
                    ? "\(best.displayLabel) (+\(extraCount) máy chủ khác)"
                    : "\(best.displayLabel) • \(authTag) (\(best.latencyMs)ms)"

                let okBox = makeStatusRowBox(
                    iconName: "checkmark.circle.fill",
                    badgeTitle: "Tốt nhất:",
                    valueText: okText,
                    accentColor: DiagnosticCSSTheme.green
                )
                bodyArrangedViews.append(okBox)

                let reasonText: String = {
                    if let detail = failureDetail, !detail.isEmpty {
                        return "Máy chủ Anisette hiện tại không thể dùng để Làm mới (\(detail))."
                    }
                    return isBlockedByApple
                        ? "Máy chủ Anisette hiện tại bị lỗi cấp phép hoặc bị Apple từ chối (gây lỗi khi Đăng nhập / Làm mới)."
                        : "Máy chủ Anisette hiện tại của bạn đang gặp sự cố kết nối hoặc không phản hồi mã bảo mật."
                }()

                let verifyIntro = best.verifiedViaInstalledAccount
                    ? "Hệ thống đã thử phiên Developer Portal thực tế của SideStore với Apple và tìm thấy máy chủ hoạt động hoàn hảo:"
                    : "Hệ thống đã kiểm tra qua bộ lõi SideSign và tìm thấy máy chủ hoạt động tốt:"

                var lines: [AlertLineSpec] = [
                    AlertLineSpec(text: reasonText, isBullet: false, isBoldHighlight: false),
                    AlertLineSpec(text: verifyIntro, isBullet: false, isBoldHighlight: false)
                ]

                for srv in workingServers.prefix(3) {
                    let badge = srv.verifiedViaInstalledAccount
                        ? "ID Apple OK • \(srv.latencyMs)ms"
                        : "SideSign OK • \(srv.latencyMs)ms"
                    lines.append(
                        AlertLineSpec(
                            text: "• \(srv.displayLabel) (\(badge))",
                            isBullet: true,
                            isBoldHighlight: true
                        )
                    )
                }

                lines.append(
                    AlertLineSpec(
                        text: "Nhấn nút \"Đổi Ngay\" bên dưới để tự động chuyển sang máy chủ tốt nhất ngay lập tức!",
                        isBullet: false,
                        isBoldHighlight: true
                    )
                )

                messageLabel.attributedText = buildIndentedLeftAlignedText(lines: lines)
            }

            cancelTitle = "Để Sau"
            primaryTitle = "Đổi Ngay"
            primaryIcon = "bolt.horizontal.circle.fill"

        case .allServersBlocked:
            let noticeBox = makeStatusRowBox(
                iconName: "wrench.and.screwdriver.fill",
                badgeTitle: "Giải pháp:",
                valueText: "Theo dõi cập nhật tại Tab Sửa lỗi",
                accentColor: DiagnosticCSSTheme.orange
            )
            bodyArrangedViews.append(noticeBox)

            let lines: [AlertLineSpec] = [
                AlertLineSpec(
                    text: "Hệ thống đã tự động kiểm tra toàn bộ danh sách máy chủ Anisette qua SideSign nhưng tất cả đều đang sập hoặc gặp lỗi cấp phép.",
                    isBullet: false,
                    isBoldHighlight: false
                ),
                AlertLineSpec(
                    text: "Hiện tại thiết bị tạm thời chưa thể Đăng nhập tài khoản hoặc Làm mới ứng dụng.",
                    isBullet: false,
                    isBoldHighlight: false
                ),
                AlertLineSpec(
                    text: "Bạn vui lòng theo dõi tại Tab \"Sửa lỗi\", hệ thống sẽ thông báo ngay khi có máy chủ hoặc giải pháp mới!",
                    isBullet: false,
                    isBoldHighlight: true
                )
            ]
            messageLabel.attributedText = buildIndentedLeftAlignedText(lines: lines)

            cancelTitle = "Đóng"
            primaryTitle = "Mở Sửa Lỗi"
            primaryIcon = "wrench.and.screwdriver.fill"
        }

        bodyArrangedViews.append(contentCardBox)

        let cancelButton = UIButton(type: .system)
        cancelButton.translatesAutoresizingMaskIntoConstraints = false
        cancelButton.setTitle(cancelTitle, for: .normal)
        cancelButton.titleLabel?.font = UIFont.systemFont(ofSize: 14.5, weight: .bold)
        cancelButton.setTitleColor(DiagnosticCSSTheme.slateText, for: .normal)
        cancelButton.backgroundColor = UIColor(red: 238/255, green: 243/255, blue: 252/255, alpha: 1.0)
        cancelButton.layer.cornerRadius = 13
        cancelButton.layer.borderWidth = 1.3
        cancelButton.layer.borderColor = UIColor(red: 202/255, green: 212/255, blue: 228/255, alpha: 1.0).cgColor
        cancelButton.addTarget(self, action: #selector(handleCancelTapped), for: .touchUpInside)

        let primaryColors: [CGColor] = isAllBlocked
            ? [DiagnosticCSSTheme.redHeroStart, DiagnosticCSSTheme.redHeroEnd]
            : [
                UIColor(red: 0/255, green: 122/255, blue: 255/255, alpha: 1.0).cgColor,
                UIColor(red: 94/255, green: 62/255, blue: 208/255, alpha: 1.0).cgColor
            ]

        let primaryButton = PopupGradientButton(
            title: primaryTitle,
            symbolName: primaryIcon,
            colors: primaryColors,
            shadowColor: isAllBlocked ? DiagnosticCSSTheme.red : DiagnosticCSSTheme.blue
        )
        primaryButton.addTarget(self, action: #selector(handleConfirmTapped), for: .touchUpInside)

        let buttonStack = UIStackView(arrangedSubviews: [cancelButton, primaryButton])
        buttonStack.translatesAutoresizingMaskIntoConstraints = false
        buttonStack.axis = .horizontal
        buttonStack.distribution = .fillEqually
        buttonStack.spacing = 11
        bodyArrangedViews.append(buttonStack)

        let bodyStack = UIStackView(arrangedSubviews: bodyArrangedViews)
        bodyStack.translatesAutoresizingMaskIntoConstraints = false
        bodyStack.axis = .vertical
        bodyStack.spacing = 11
        cardClipView.addSubview(bodyStack)

        let preferredWidth = cardView.widthAnchor.constraint(equalToConstant: 352)
        preferredWidth.priority = .defaultHigh

        NSLayoutConstraint.activate([
            dimView.topAnchor.constraint(equalTo: view.topAnchor),
            dimView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            dimView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            dimView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            cardView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            cardView.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            cardView.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 18),
            cardView.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -18),
            preferredWidth,

            cardClipView.topAnchor.constraint(equalTo: cardView.topAnchor),
            cardClipView.leadingAnchor.constraint(equalTo: cardView.leadingAnchor),
            cardClipView.trailingAnchor.constraint(equalTo: cardView.trailingAnchor),
            cardClipView.bottomAnchor.constraint(equalTo: cardView.bottomAnchor),

            headerView.topAnchor.constraint(equalTo: cardClipView.topAnchor),
            headerView.leadingAnchor.constraint(equalTo: cardClipView.leadingAnchor),
            headerView.trailingAnchor.constraint(equalTo: cardClipView.trailingAnchor),

            headerBottomDivider.leadingAnchor.constraint(equalTo: headerView.leadingAnchor),
            headerBottomDivider.trailingAnchor.constraint(equalTo: headerView.trailingAnchor),
            headerBottomDivider.bottomAnchor.constraint(equalTo: headerView.bottomAnchor),
            headerBottomDivider.heightAnchor.constraint(equalToConstant: 1),

            iconCircleView.widthAnchor.constraint(equalToConstant: 34),
            iconCircleView.heightAnchor.constraint(equalToConstant: 34),

            headerCheckIcon.centerXAnchor.constraint(equalTo: iconCircleView.centerXAnchor),
            headerCheckIcon.centerYAnchor.constraint(equalTo: iconCircleView.centerYAnchor),

            headerTitleStack.topAnchor.constraint(equalTo: headerView.topAnchor, constant: 15),
            headerTitleStack.bottomAnchor.constraint(equalTo: headerView.bottomAnchor, constant: -15),
            headerTitleStack.centerXAnchor.constraint(equalTo: headerView.centerXAnchor),
            headerTitleStack.leadingAnchor.constraint(greaterThanOrEqualTo: headerView.leadingAnchor, constant: 16),
            headerTitleStack.trailingAnchor.constraint(lessThanOrEqualTo: headerView.trailingAnchor, constant: -16),

            messageLabel.topAnchor.constraint(equalTo: contentCardBox.topAnchor, constant: 12),
            messageLabel.bottomAnchor.constraint(equalTo: contentCardBox.bottomAnchor, constant: -12),
            messageLabel.leadingAnchor.constraint(equalTo: contentCardBox.leadingAnchor, constant: 13),
            messageLabel.trailingAnchor.constraint(equalTo: contentCardBox.trailingAnchor, constant: -13),

            bodyStack.topAnchor.constraint(equalTo: headerView.bottomAnchor, constant: 14),
            bodyStack.leadingAnchor.constraint(equalTo: cardClipView.leadingAnchor, constant: 16),
            bodyStack.trailingAnchor.constraint(equalTo: cardClipView.trailingAnchor, constant: -16),
            bodyStack.bottomAnchor.constraint(equalTo: cardClipView.bottomAnchor, constant: -16),

            buttonStack.heightAnchor.constraint(equalToConstant: 46)
        ])
    }

    private struct AlertLineSpec {
        let text: String
        let isBullet: Bool
        let isBoldHighlight: Bool
    }

    private func buildIndentedLeftAlignedText(lines: [AlertLineSpec]) -> NSAttributedString
    {
        let result = NSMutableAttributedString()

        for (index, item) in lines.enumerated() {
            let style = NSMutableParagraphStyle()
            style.alignment = .left
            style.lineSpacing = 3.5

            if item.isBullet {
                style.firstLineHeadIndent = 16.0
                style.headIndent = 26.0
                style.paragraphSpacing = 4.0
            } else {
                style.firstLineHeadIndent = 12.0
                style.headIndent = 0.0
                style.paragraphSpacing = 7.0
            }

            let font: UIFont = item.isBoldHighlight
                ? UIFont.systemFont(ofSize: 13.5, weight: .bold)
                : UIFont.systemFont(ofSize: 13.5, weight: .medium)

            let textColor: UIColor = item.isBullet
                ? DiagnosticCSSTheme.blue
                : DiagnosticCSSTheme.slateText

            let suffix = (index < lines.count - 1) ? "\n" : ""
            let chunk = NSAttributedString(
                string: item.text + suffix,
                attributes: [
                    .font: font,
                    .foregroundColor: textColor,
                    .paragraphStyle: style
                ]
            )
            result.append(chunk)
        }

        return result
    }

    private func makeStatusRowBox(iconName: String, badgeTitle: String, valueText: String, accentColor: UIColor) -> UIView
    {
        let box = UIView()
        box.translatesAutoresizingMaskIntoConstraints = false
        box.backgroundColor = accentColor.withAlphaComponent(0.09)
        box.layer.cornerRadius = 12
        box.layer.borderWidth = 1.1
        box.layer.borderColor = accentColor.withAlphaComponent(0.32).cgColor

        let icon = UIImageView()
        icon.translatesAutoresizingMaskIntoConstraints = false
        let cfg = UIImage.SymbolConfiguration(pointSize: 14.5, weight: .bold)
        icon.image = UIImage(systemName: iconName, withConfiguration: cfg)
        icon.tintColor = accentColor
        icon.contentMode = .scaleAspectFit

        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.numberOfLines = 2
        label.lineBreakMode = .byTruncatingMiddle

        let attr = NSMutableAttributedString(
            string: "\(badgeTitle) ",
            attributes: [
                .font: UIFont.systemFont(ofSize: 12.5, weight: .heavy),
                .foregroundColor: accentColor
            ]
        )
        attr.append(NSAttributedString(
            string: valueText,
            attributes: [
                .font: UIFont.systemFont(ofSize: 12.5, weight: .bold),
                .foregroundColor: DiagnosticCSSTheme.slateText
            ]
        ))
        label.attributedText = attr

        box.addSubview(icon)
        box.addSubview(label)

        NSLayoutConstraint.activate([
            box.heightAnchor.constraint(greaterThanOrEqualToConstant: 38),

            icon.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 11),
            icon.centerYAnchor.constraint(equalTo: box.centerYAnchor),
            icon.widthAnchor.constraint(equalToConstant: 18),
            icon.heightAnchor.constraint(equalToConstant: 18),

            label.topAnchor.constraint(equalTo: box.topAnchor, constant: 8),
            label.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -8),
            label.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 8),
            label.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -11)
        ])

        return box
    }

    @objc private func handleCancelTapped()
    {
        dismissPopup(completion: nil)
    }

    @objc private func handleConfirmTapped()
    {
        let action = self.onPrimaryAction
        dismissPopup {
            action()
        }
    }

    private func dismissPopup(completion: (() -> Void)?)
    {
        UIView.animate(withDuration: 0.2, animations: {
            self.dimView.alpha = 0
            self.cardView.alpha = 0
            self.cardView.transform = CGAffineTransform(scaleX: 0.92, y: 0.92)
        }, completion: { _ in
            self.dismiss(animated: false, completion: completion)
        })
    }
}

extension TabBarController
{
    private enum Tab: Int, CaseIterable
    {
        case news
        case sources
        case browse
        case myApps
        case settings

        var vietnameseTitle: String {
            switch self {
            case .news:     return "Tổng quan"
            case .sources:  return "Sửa lỗi"
            case .browse:   return "Kho App"
            case .myApps:   return "Ứng dụng"
            case .settings: return "Cài đặt"
            }
        }

        var normalSymbolName: String {
            switch self {
            case .news:     return "checkmark.shield"
            case .sources:  return "wrench.and.screwdriver"
            case .browse:   return "square.grid.2x2"
            case .myApps:   return "square.stack.3d.up"
            case .settings: return "gearshape"
            }
        }

        var selectedSymbolName: String {
            switch self {
            case .news:     return "checkmark.shield.fill"
            case .sources:  return "wrench.and.screwdriver.fill"
            case .browse:   return "square.grid.2x2.fill"
            case .myApps:   return "square.stack.3d.up.fill"
            case .settings: return "gearshape.fill"
            }
        }
    }
}

final class TabBarController: UITabBarController, UITabBarControllerDelegate
{
    private var initialSegue: (identifier: String, sender: Any?)?
    private var _viewDidAppear = false
    private var _didCheckAnisetteOnLaunch = false
    private var sourcesViewController: SourcesViewController!

    required init?(coder aDecoder: NSCoder)
    {
        super.init(coder: aDecoder)

        NotificationCenter.default.addObserver(self, selector: #selector(TabBarController.importApp(_:)), name: AppDelegate.importAppDeepLinkNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(TabBarController.presentSources(_:)), name: AppDelegate.addSourceDeepLinkNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(TabBarController.openErrorLog(_:)), name: ToastView.openErrorLogNotification, object: nil)
    }

    override func viewDidLoad()
    {
        super.viewDidLoad()
        debugLog("[TabBarController] viewDidLoad()")

        self.overrideUserInterfaceStyle = .light
        self.tabBar.overrideUserInterfaceStyle = .light
        self.delegate = self

        if let sourcesNav = self.viewControllers?[Tab.sources.rawValue] as? UINavigationController
        {
            self.sourcesViewController = sourcesNav.viewControllers.first as? SourcesViewController
        }

        self.applyVietnameseTabBarItems()
        self.selectedIndex = Tab.myApps.rawValue
    }

    override func viewWillAppear(_ animated: Bool)
    {
        super.viewWillAppear(animated)
        self.applyVietnameseTabBarItems()
    }

    override func viewDidAppear(_ animated: Bool)
    {
        super.viewDidAppear(animated)
        debugLog("[TabBarController] viewDidAppear() — TabBarController is now visible")

        self.view.window?.overrideUserInterfaceStyle = .light
        self.applyVietnameseTabBarItems()

        _viewDidAppear = true

        if let (identifier, sender) = self.initialSegue
        {
            self.initialSegue = nil
            self.performSegue(withIdentifier: identifier, sender: sender)
        }

        if !_didCheckAnisetteOnLaunch
        {
            _didCheckAnisetteOnLaunch = true
            self.checkAnisetteSilentlyOnLaunch()
        }
    }

    override func performSegue(withIdentifier identifier: String, sender: Any?)
    {
        guard _viewDidAppear else {
            self.initialSegue = (identifier, sender)
            return
        }

        super.performSegue(withIdentifier: identifier, sender: sender)
    }

    fileprivate func applyVietnameseTabBarItems()
    {
        guard let viewControllers = self.viewControllers else { return }

        let normalConfig = UIImage.SymbolConfiguration(pointSize: 18, weight: .medium)
        let selectedConfig = UIImage.SymbolConfiguration(pointSize: 18, weight: .bold)

        for tab in Tab.allCases
        {
            guard tab.rawValue < viewControllers.count else { continue }
            let vc = viewControllers[tab.rawValue]

            let title = tab.vietnameseTitle
            let normalImage = UIImage(systemName: tab.normalSymbolName, withConfiguration: normalConfig)
            let selectedImage = UIImage(systemName: tab.selectedSymbolName, withConfiguration: selectedConfig)

            vc.tabBarItem.title = title
            vc.tabBarItem.image = normalImage
            vc.tabBarItem.selectedImage = selectedImage

            if let nav = vc as? UINavigationController, let rootVC = nav.viewControllers.first
            {
                if tab == .browse
                {
                    rootVC.title = title
                    rootVC.navigationItem.title = title
                }
                else if let currentTitle = rootVC.title,
                        ["News", "Sources", "Browse", "My Apps", "Settings"].contains(currentTitle)
                {
                    rootVC.title = title
                }

                rootVC.tabBarItem.title = title
                rootVC.tabBarItem.image = normalImage
                rootVC.tabBarItem.selectedImage = selectedImage
            }

            vc.tabBarItem.title = title
            vc.tabBarItem.image = normalImage
            vc.tabBarItem.selectedImage = selectedImage
        }
    }

    func tabBarController(_ tabBarController: UITabBarController, didSelect viewController: UIViewController)
    {
        self.applyVietnameseTabBarItems()

        DispatchQueue.main.async { [weak self] in
            self?.applyVietnameseTabBarItems()
        }
    }
}

extension TabBarController
{
    @objc func presentSources(_ sender: Any)
    {
        if let presentedViewController = self.presentedViewController
        {
            presentedViewController.dismiss(animated: true) {
                self.presentSources(sender)
            }
            return
        }

        if let notification = (sender as? Notification), let sourceURL = notification.userInfo?[AppDelegate.addSourceDeepLinkURLKey] as? URL
        {
            self.sourcesViewController?.deepLinkSourceURL = sourceURL
        }

        self.selectedIndex = Tab.sources.rawValue
        self.applyVietnameseTabBarItems()
    }
}

private extension TabBarController
{
    @objc func importApp(_ notification: Notification)
    {
        self.selectedIndex = Tab.myApps.rawValue
        self.applyVietnameseTabBarItems()
    }

    @objc func openErrorLog(_ notification: Notification)
    {
        self.selectedIndex = Tab.settings.rawValue
        self.applyVietnameseTabBarItems()
    }

    func refreshVisibleSettingsTabIfNeeded()
    {
        guard let vcs = self.viewControllers,
              Tab.settings.rawValue < vcs.count else { return }

        if let settingsNav = vcs[Tab.settings.rawValue] as? UINavigationController {
            for vc in settingsNav.viewControllers where vc.isViewLoaded {
                if let tableVC = vc as? UITableViewController {
                    tableVC.tableView.reloadData()
                }
                if self.selectedIndex == Tab.settings.rawValue, settingsNav.topViewController === vc {
                    vc.beginAppearanceTransition(true, animated: false)
                    vc.endAppearanceTransition()
                }
            }
        }
    }

    func showSwitchSuccessBanner(serverLabel: String, verifiedViaAccount: Bool)
    {
        let banner = UIView()
        banner.translatesAutoresizingMaskIntoConstraints = false
        banner.backgroundColor = DiagnosticCSSTheme.white
        banner.layer.cornerRadius = 16
        banner.layer.borderWidth = 1.3
        banner.layer.borderColor = DiagnosticCSSTheme.green.withAlphaComponent(0.48).cgColor
        banner.layer.shadowColor = UIColor.black.cgColor
        banner.layer.shadowOffset = CGSize(width: 0, height: 6)
        banner.layer.shadowRadius = 14
        banner.layer.shadowOpacity = 0.18

        let iconView = UIImageView()
        iconView.translatesAutoresizingMaskIntoConstraints = false
        let cfg = UIImage.SymbolConfiguration(pointSize: 20, weight: .bold)
        iconView.image = UIImage(systemName: "checkmark.circle.fill", withConfiguration: cfg)
        iconView.tintColor = DiagnosticCSSTheme.green

        let titleLabel = UILabel()
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = "Đã đổi sang \(serverLabel)"
        titleLabel.font = UIFont.systemFont(ofSize: 13.5, weight: .heavy)
        titleLabel.textColor = DiagnosticCSSTheme.pureBlack
        titleLabel.numberOfLines = 1
        titleLabel.lineBreakMode = .byTruncatingTail

        let subLabel = UILabel()
        subLabel.translatesAutoresizingMaskIntoConstraints = false
        subLabel.text = verifiedViaAccount
            ? "Đã xác thực phiên Làm mới với tài khoản SideStore"
            : "Đã xác thực hoạt động tốt qua bộ lõi SideSign"
        subLabel.font = UIFont.systemFont(ofSize: 12, weight: .semibold)
        subLabel.textColor = DiagnosticCSSTheme.green
        subLabel.numberOfLines = 1

        let textStack = UIStackView(arrangedSubviews: [titleLabel, subLabel])
        textStack.translatesAutoresizingMaskIntoConstraints = false
        textStack.axis = .vertical
        textStack.spacing = 2

        let hStack = UIStackView(arrangedSubviews: [iconView, textStack])
        hStack.translatesAutoresizingMaskIntoConstraints = false
        hStack.axis = .horizontal
        hStack.alignment = .center
        hStack.spacing = 10
        banner.addSubview(hStack)

        self.view.addSubview(banner)

        NSLayoutConstraint.activate([
            iconView.widthAnchor.constraint(equalToConstant: 24),
            iconView.heightAnchor.constraint(equalToConstant: 24),

            hStack.topAnchor.constraint(equalTo: banner.topAnchor, constant: 11),
            hStack.bottomAnchor.constraint(equalTo: banner.bottomAnchor, constant: -11),
            hStack.leadingAnchor.constraint(equalTo: banner.leadingAnchor, constant: 14),
            hStack.trailingAnchor.constraint(equalTo: banner.trailingAnchor, constant: -14),

            banner.topAnchor.constraint(equalTo: self.view.safeAreaLayoutGuide.topAnchor, constant: 8),
            banner.centerXAnchor.constraint(equalTo: self.view.centerXAnchor),
            banner.leadingAnchor.constraint(greaterThanOrEqualTo: self.view.leadingAnchor, constant: 16),
            banner.trailingAnchor.constraint(lessThanOrEqualTo: self.view.trailingAnchor, constant: -16)
        ])

        banner.alpha = 0
        banner.transform = CGAffineTransform(translationX: 0, y: -20)

        UIView.animate(withDuration: 0.32, delay: 0, usingSpringWithDamping: 0.78, initialSpringVelocity: 0.6, options: .curveEaseOut) {
            banner.alpha = 1
            banner.transform = .identity
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 3.2) {
            UIView.animate(withDuration: 0.25, animations: {
                banner.alpha = 0
                banner.transform = CGAffineTransform(translationX: 0, y: -20)
            }, completion: { _ in
                banner.removeFromSuperview()
            })
        }
    }

    func checkAnisetteSilentlyOnLaunch()
    {
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 600_000_000)
            guard let self else { return }

            let defaults = UserDefaults.standard
            if defaults.useOnDeviceAnisette || AppManager.shared.isActivelyManagingAnyApp {
                return
            }

            // Tự động gỡ xung đột disableAnisetteRotation nếu từng bị bật kẹt từ bản cũ
            if defaults.disableAnisetteRotation {
                defaults.disableAnisetteRotation = false
            }

            let currentURLString = AnisetteSmartScanner.currentConfiguredURL
            let currentInfo = await AnisetteSmartScanner.resolveServerDisplayInfo(for: currentURLString)

            let initialProbe = await AnisetteSmartScanner.probeServer(
                name: currentInfo.name,
                address: currentURLString,
                verifyWithApple: true
            )

            let currentWasBlockedByApple: Bool
            let failureDetail: String?

            switch initialProbe
            {
            case .healthy(let ok) where ok.appleVerified:
                AnisetteSmartScanner.healActiveServerStateIfNeeded(candidate: ok)
                return

            case .offline:
                return

            case .blockedByApple(let code, let detail):
                currentWasBlockedByApple = true
                if let detail, !detail.isEmpty {
                    failureDetail = detail
                } else if let code {
                    failureDetail = "Mã lỗi \(code)"
                } else {
                    failureDetail = nil
                }

            case .healthy:
                currentWasBlockedByApple = false
                failureDetail = nil

            case .unhealthy(let failureReason):
                currentWasBlockedByApple = false
                failureDetail = failureReason
            }

            let healthyAlternatives = await AnisetteSmartScanner.scanHealthyAlternatives(
                excluding: currentURLString,
                maxVerifiedToFind: 2
            )

            guard self.view.window != nil,
                  self.presentedViewController == nil,
                  !UserDefaults.standard.useOnDeviceAnisette,
                  !AppManager.shared.isActivelyManagingAnyApp,
                  AnisetteSmartScanner.normalizeURLKey(AnisetteSmartScanner.currentConfiguredURL) == AnisetteSmartScanner.normalizeURLKey(currentURLString) else {
                return
            }

            if let bestServer = healthyAlternatives.first
            {
                let popup = AnisetteStartupAlertViewController(
                    mode: .foundWorkingServers(
                        failedHost: currentInfo.displayLabel,
                        isBlockedByApple: currentWasBlockedByApple,
                        failureDetail: failureDetail,
                        workingServers: healthyAlternatives
                    )
                ) { [weak self] in
                    guard let self else { return }
                    AnisetteSmartScanner.applyCandidate(bestServer)
                    self.refreshVisibleSettingsTabIfNeeded()
                    self.showSwitchSuccessBanner(
                        serverLabel: bestServer.displayLabel,
                        verifiedViaAccount: bestServer.verifiedViaInstalledAccount
                    )
                }
                self.present(popup, animated: false)
            }
            else
            {
                let popup = AnisetteStartupAlertViewController(
                    mode: .allServersBlocked(failedHost: currentInfo.displayLabel)
                ) { [weak self] in
                    guard let self else { return }
                    self.selectedIndex = Tab.sources.rawValue
                    self.applyVietnameseTabBarItems()
                }
                self.present(popup, animated: false)
            }
        }
    }
}

@MainActor
final class SystemDiagnosticViewController: UIViewController
{
    private enum CheckState
    {
        case idle
        case running(String)
        case success(String)
        case warning(String)
        case failure(String)
    }

    private struct StepSpec
    {
        let title: String
        let symbol: String
        let accentColor: UIColor
    }

    private struct StepCardViews
    {
        let container: UIView
        let badgeBox: UIView
        let symbolImageView: UIImageView
        let spinner: UIActivityIndicatorView
        let titleLabel: UILabel
        let pillView: UIView
        let pillLabel: UILabel
        let statusBox: UIView
        let statusIconView: UIImageView
        let statusLabel: UILabel
        let accentColor: UIColor
    }

    private let backgroundView = DiagnosticGradientBackgroundView(frame: .zero)
    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()

    private let heroCard = UIView()
    private let heroGradientLayer = CAGradientLayer()
    private let closeButton = UIButton(type: .system)
    private let networkPillView = UIView()
    private let networkBadgeLabel = UILabel()

    private let startButton = UIButton(type: .system)
    private let startButtonGradientLayer = CAGradientLayer()

    private var stepCards: [StepCardViews] = []

    private let remediationSectionWrapper = UIView()
    private let remediationContainer = UIView()
    private let remediationTextLabel = UILabel()

    private var isRunningDiagnostic = false

    private let stepSpecs: [StepSpec] = [
        StepSpec(title: "1. Kết nối LocalDevVPN", symbol: "network.badge.shield.half.filled", accentColor: DiagnosticCSSTheme.blue),
        StepSpec(title: "2. Đường truyền ngầm & File Pairing", symbol: "cable.connector.horizontal", accentColor: DiagnosticCSSTheme.purple),
        StepSpec(title: "3. Máy chủ Anisette (Đăng nhập / Làm mới)", symbol: "server.rack", accentColor: DiagnosticCSSTheme.teal),
        StepSpec(title: "4. Chứng chỉ gốc (Certificate)", symbol: "checkmark.seal.fill", accentColor: DiagnosticCSSTheme.purple),
        StepSpec(title: "5. Đồng bộ Chứng chỉ các App đang cài", symbol: "square.stack.3d.up.badge.a.fill", accentColor: DiagnosticCSSTheme.indigo),
        StepSpec(title: "6. Chuẩn Gộp ID Mở rộng (Tối ưu Làm mới)", symbol: "puzzlepiece.extension.fill", accentColor: DiagnosticCSSTheme.orange)
    ]

    #if !os(tvOS)
    override var preferredStatusBarStyle: UIStatusBarStyle {
        return .darkContent
    }
    #endif

    override func viewDidLoad()
    {
        super.viewDidLoad()
        self.overrideUserInterfaceStyle = .light
        self.navigationItem.title = nil
        self.navigationController?.setNavigationBarHidden(true, animated: false)

        setupUI()
        resetAllStepsToIdle()

        (self.tabBarController as? TabBarController)?.applyVietnameseTabBarItems()
    }

    override func viewWillAppear(_ animated: Bool)
    {
        super.viewWillAppear(animated)
        self.navigationController?.setNavigationBarHidden(true, animated: animated)
        updateCloseButtonVisibility()
        updateNetworkBadge()
        (self.tabBarController as? TabBarController)?.applyVietnameseTabBarItems()
    }

    override func viewDidLayoutSubviews()
    {
        super.viewDidLayoutSubviews()
        heroGradientLayer.frame = heroCard.bounds
        startButtonGradientLayer.frame = startButton.bounds
    }

    private func updateCloseButtonVisibility()
    {
        let isModal = (self.presentingViewController != nil) || (self.navigationController?.presentingViewController != nil)
        let isPushed = (self.navigationController?.viewControllers.count ?? 0) > 1
        closeButton.isHidden = !(isModal || isPushed)
    }

    @objc private func handleCloseButtonTapped()
    {
        if let nav = self.navigationController, nav.viewControllers.count > 1 {
            nav.popViewController(animated: true)
        } else {
            self.dismiss(animated: true)
        }
    }

    private func loadSideStoreAppIcon() -> UIImage?
    {
        if let icons = Bundle.main.infoDictionary?["CFBundleIcons"] as? [String: Any],
           let primary = icons["CFBundlePrimaryIcon"] as? [String: Any],
           let files = primary["CFBundleIconFiles"] as? [String],
           let lastIcon = files.last,
           let image = UIImage(named: lastIcon) {
            return image
        }
        if let image = UIImage(named: "AppIcon60x60") ?? UIImage(named: "AppIcon") {
            return image
        }
        return nil
    }

    private func setupUI()
    {
        backgroundView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(backgroundView)

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.alwaysBounceVertical = true
        scrollView.showsVerticalScrollIndicator = false
        scrollView.backgroundColor = .clear
        scrollView.contentInset = UIEdgeInsets(top: 4, left: 0, bottom: 36, right: 0)
        view.addSubview(scrollView)

        contentStack.axis = .vertical
        contentStack.spacing = 14
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentStack)

        NSLayoutConstraint.activate([
            backgroundView.topAnchor.constraint(equalTo: view.topAnchor),
            backgroundView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            backgroundView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            backgroundView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            contentStack.topAnchor.constraint(equalTo: scrollView.topAnchor, constant: 4),
            contentStack.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor, constant: 16),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor, constant: -16),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor, constant: -24),
            contentStack.widthAnchor.constraint(equalTo: scrollView.widthAnchor, constant: -32)
        ])

        setupHeroBanner()
        setupStartActionCard()

        let checklistHeader = makeSectionHeader(
            title: "KẾT QUẢ CHẨN ĐOÁN 6 HẠNG MỤC",
            icon: "stethoscope",
            accentColor: DiagnosticCSSTheme.blue
        )
        contentStack.addArrangedSubview(checklistHeader)

        let cardsStack = UIStackView()
        cardsStack.axis = .vertical
        cardsStack.spacing = 10
        cardsStack.translatesAutoresizingMaskIntoConstraints = false

        for spec in stepSpecs
        {
            let card = makeStepCard(spec: spec)
            stepCards.append(card)
            cardsStack.addArrangedSubview(card.container)
        }
        contentStack.addArrangedSubview(cardsStack)

        setupRemediationSection()
    }

    private func setupHeroBanner()
    {
        heroCard.translatesAutoresizingMaskIntoConstraints = false
        heroCard.layer.cornerRadius = DiagnosticCSSTheme.cornerRadius
        heroCard.layer.masksToBounds = false
        heroCard.layer.shadowColor = DiagnosticCSSTheme.blue.cgColor
        heroCard.layer.shadowOffset = CGSize(width: 0, height: 7)
        heroCard.layer.shadowRadius = 16
        heroCard.layer.shadowOpacity = 0.28

        heroGradientLayer.colors = [DiagnosticCSSTheme.heroStart, DiagnosticCSSTheme.heroEnd]
        heroGradientLayer.startPoint = CGPoint(x: 0, y: 0)
        heroGradientLayer.endPoint = CGPoint(x: 1, y: 1)
        heroGradientLayer.cornerRadius = DiagnosticCSSTheme.cornerRadius
        heroGradientLayer.borderWidth = 1.2
        heroGradientLayer.borderColor = UIColor.white.withAlphaComponent(0.32).cgColor
        heroCard.layer.insertSublayer(heroGradientLayer, at: 0)

        let iconBadge = UIView()
        iconBadge.translatesAutoresizingMaskIntoConstraints = false
        iconBadge.backgroundColor = UIColor.white.withAlphaComponent(0.20)
        iconBadge.layer.cornerRadius = 11
        iconBadge.layer.borderWidth = 1.0
        iconBadge.layer.borderColor = UIColor.white.withAlphaComponent(0.45).cgColor

        let iconImageView = UIImageView()
        iconImageView.translatesAutoresizingMaskIntoConstraints = false
        iconImageView.contentMode = .scaleAspectFit
        if let appIcon = loadSideStoreAppIcon() {
            iconImageView.image = appIcon
            iconImageView.layer.cornerRadius = 8
            iconImageView.clipsToBounds = true
        } else {
            let symConfig = UIImage.SymbolConfiguration(pointSize: 18, weight: .bold)
            iconImageView.image = UIImage(systemName: "stethoscope", withConfiguration: symConfig)
            iconImageView.tintColor = .white
        }
        iconBadge.addSubview(iconImageView)

        let titleLabel = UILabel()
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = "Bác Sĩ Hệ Thống"
        titleLabel.font = UIFont.systemFont(ofSize: 22, weight: .heavy)
        titleLabel.textColor = DiagnosticCSSTheme.white
        titleLabel.layer.shadowColor = UIColor.black.cgColor
        titleLabel.layer.shadowOffset = CGSize(width: 0, height: 2)
        titleLabel.layer.shadowRadius = 4
        titleLabel.layer.shadowOpacity = 0.28

        let verifiedIcon = UIImageView()
        verifiedIcon.translatesAutoresizingMaskIntoConstraints = false
        let verifiedConfig = UIImage.SymbolConfiguration(pointSize: 15, weight: .bold)
        verifiedIcon.image = UIImage(systemName: "cross.case.fill", withConfiguration: verifiedConfig)
        verifiedIcon.tintColor = UIColor(red: 140/255, green: 255/255, blue: 195/255, alpha: 1.0)

        let titleStack = UIStackView(arrangedSubviews: [iconBadge, titleLabel, verifiedIcon])
        titleStack.translatesAutoresizingMaskIntoConstraints = false
        titleStack.axis = .horizontal
        titleStack.alignment = .center
        titleStack.spacing = 8

        let subLabel = UILabel()
        subLabel.translatesAutoresizingMaskIntoConstraints = false
        subLabel.text = "✨ Khám bệnh toàn diện VPN, đường truyền 127.0.0.1, File Pairing, Anisette, Chứng chỉ & Chuẩn ID"
        subLabel.font = UIFont.systemFont(ofSize: 12.5, weight: .semibold)
        subLabel.textColor = DiagnosticCSSTheme.white.withAlphaComponent(0.96)
        subLabel.textAlignment = .center
        subLabel.numberOfLines = 2

        networkPillView.translatesAutoresizingMaskIntoConstraints = false
        networkPillView.backgroundColor = UIColor.white.withAlphaComponent(0.18)
        networkPillView.layer.cornerRadius = 12
        networkPillView.layer.borderWidth = 1.0
        networkPillView.layer.borderColor = UIColor.white.withAlphaComponent(0.38).cgColor

        networkBadgeLabel.translatesAutoresizingMaskIntoConstraints = false
        networkBadgeLabel.font = UIFont.systemFont(ofSize: 11.5, weight: .bold)
        networkBadgeLabel.textColor = DiagnosticCSSTheme.white
        networkBadgeLabel.textAlignment = .center
        networkBadgeLabel.numberOfLines = 1
        networkBadgeLabel.adjustsFontSizeToFitWidth = true
        networkBadgeLabel.minimumScaleFactor = 0.8
        networkPillView.addSubview(networkBadgeLabel)

        let heroStack = UIStackView(arrangedSubviews: [titleStack, subLabel, networkPillView])
        heroStack.translatesAutoresizingMaskIntoConstraints = false
        heroStack.axis = .vertical
        heroStack.alignment = .center
        heroStack.spacing = 7
        heroCard.addSubview(heroStack)

        closeButton.translatesAutoresizingMaskIntoConstraints = false
        let closeSymCfg = UIImage.SymbolConfiguration(pointSize: 13, weight: .heavy)
        closeButton.setImage(UIImage(systemName: "xmark", withConfiguration: closeSymCfg), for: .normal)
        closeButton.tintColor = DiagnosticCSSTheme.white
        closeButton.backgroundColor = UIColor.white.withAlphaComponent(0.20)
        closeButton.layer.cornerRadius = 15
        closeButton.layer.borderWidth = 1.0
        closeButton.layer.borderColor = UIColor.white.withAlphaComponent(0.42).cgColor
        closeButton.addTarget(self, action: #selector(handleCloseButtonTapped), for: .touchUpInside)
        heroCard.addSubview(closeButton)

        NSLayoutConstraint.activate([
            iconBadge.widthAnchor.constraint(equalToConstant: 32),
            iconBadge.heightAnchor.constraint(equalToConstant: 32),

            iconImageView.centerXAnchor.constraint(equalTo: iconBadge.centerXAnchor),
            iconImageView.centerYAnchor.constraint(equalTo: iconBadge.centerYAnchor),
            iconImageView.widthAnchor.constraint(equalToConstant: 24),
            iconImageView.heightAnchor.constraint(equalToConstant: 24),

            closeButton.topAnchor.constraint(equalTo: heroCard.topAnchor, constant: 12),
            closeButton.trailingAnchor.constraint(equalTo: heroCard.trailingAnchor, constant: -12),
            closeButton.widthAnchor.constraint(equalToConstant: 30),
            closeButton.heightAnchor.constraint(equalToConstant: 30),

            heroStack.topAnchor.constraint(equalTo: heroCard.topAnchor, constant: 14),
            heroStack.leadingAnchor.constraint(equalTo: heroCard.leadingAnchor, constant: 14),
            heroStack.trailingAnchor.constraint(equalTo: heroCard.trailingAnchor, constant: -14),
            heroStack.bottomAnchor.constraint(equalTo: heroCard.bottomAnchor, constant: -12),

            subLabel.widthAnchor.constraint(equalTo: heroStack.widthAnchor),

            networkPillView.heightAnchor.constraint(equalToConstant: 24),
            networkPillView.widthAnchor.constraint(lessThanOrEqualTo: heroStack.widthAnchor),

            networkBadgeLabel.leadingAnchor.constraint(equalTo: networkPillView.leadingAnchor, constant: 10),
            networkBadgeLabel.trailingAnchor.constraint(equalTo: networkPillView.trailingAnchor, constant: -10),
            networkBadgeLabel.centerYAnchor.constraint(equalTo: networkPillView.centerYAnchor)
        ])

        heroCard.alpha = 0
        heroCard.transform = CGAffineTransform(translationX: 0, y: -10)
        UIView.animate(withDuration: 0.5, delay: 0.05, usingSpringWithDamping: 0.85, initialSpringVelocity: 0.5, options: .curveEaseOut) {
            self.heroCard.alpha = 1
            self.heroCard.transform = .identity
        }

        contentStack.addArrangedSubview(heroCard)
    }

    private func setupStartActionCard()
    {
        startButton.translatesAutoresizingMaskIntoConstraints = false
        startButton.setTitle("  🩺 NHẤP VÀO ĐÂY ĐỂ KHÁM BỆNH  ", for: .normal)
        startButton.titleLabel?.font = UIFont.systemFont(ofSize: 16, weight: .heavy)
        startButton.setTitleColor(DiagnosticCSSTheme.white, for: .normal)
        startButton.layer.cornerRadius = 15
        startButton.layer.masksToBounds = false
        startButton.layer.shadowColor = DiagnosticCSSTheme.blue.cgColor
        startButton.layer.shadowOffset = CGSize(width: 0, height: 5)
        startButton.layer.shadowRadius = 12
        startButton.layer.shadowOpacity = 0.32

        startButtonGradientLayer.colors = [DiagnosticCSSTheme.heroStart, DiagnosticCSSTheme.heroEnd]
        startButtonGradientLayer.startPoint = CGPoint(x: 0, y: 0.5)
        startButtonGradientLayer.endPoint = CGPoint(x: 1, y: 0.5)
        startButtonGradientLayer.cornerRadius = 15
        startButtonGradientLayer.borderWidth = 1.1
        startButtonGradientLayer.borderColor = UIColor.white.withAlphaComponent(0.35).cgColor
        startButton.layer.insertSublayer(startButtonGradientLayer, at: 0)

        startButton.heightAnchor.constraint(equalToConstant: 50).isActive = true
        startButton.addTarget(self, action: #selector(handleStartButtonTouchDown), for: .touchDown)
        startButton.addTarget(self, action: #selector(handleStartButtonTouchUp), for: [.touchUpOutside, .touchCancel])
        startButton.addTarget(self, action: #selector(handleStartButtonTapped), for: .touchUpInside)

        contentStack.addArrangedSubview(startButton)
    }

    private func makeSectionHeader(title: String, icon: String, accentColor: UIColor) -> UIView
    {
        let wrapper = UIView()
        wrapper.translatesAutoresizingMaskIntoConstraints = false
        wrapper.backgroundColor = .clear

        let iconBox = UIView()
        iconBox.translatesAutoresizingMaskIntoConstraints = false
        iconBox.backgroundColor = accentColor.withAlphaComponent(0.14)
        iconBox.layer.cornerRadius = 6.5

        let iconView = UIImageView()
        iconView.translatesAutoresizingMaskIntoConstraints = false
        let cfg = UIImage.SymbolConfiguration(pointSize: 11.5, weight: .heavy)
        iconView.image = UIImage(systemName: icon, withConfiguration: cfg)
        iconView.tintColor = accentColor
        iconBox.addSubview(iconView)

        let titleLabel = UILabel()
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = title
        titleLabel.font = UIFont.systemFont(ofSize: 14, weight: .heavy)
        titleLabel.textColor = accentColor

        let underline = UIView()
        underline.translatesAutoresizingMaskIntoConstraints = false
        underline.backgroundColor = accentColor
        underline.layer.cornerRadius = 1.75

        wrapper.addSubview(iconBox)
        wrapper.addSubview(titleLabel)
        wrapper.addSubview(underline)

        NSLayoutConstraint.activate([
            iconBox.leadingAnchor.constraint(equalTo: wrapper.leadingAnchor, constant: 4),
            iconBox.topAnchor.constraint(equalTo: wrapper.topAnchor, constant: 2),
            iconBox.widthAnchor.constraint(equalToConstant: 22),
            iconBox.heightAnchor.constraint(equalToConstant: 22),

            iconView.centerXAnchor.constraint(equalTo: iconBox.centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: iconBox.centerYAnchor),

            titleLabel.leadingAnchor.constraint(equalTo: iconBox.trailingAnchor, constant: 8),
            titleLabel.centerYAnchor.constraint(equalTo: iconBox.centerYAnchor),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: wrapper.trailingAnchor, constant: -4),

            underline.leadingAnchor.constraint(equalTo: iconBox.leadingAnchor),
            underline.topAnchor.constraint(equalTo: iconBox.bottomAnchor, constant: 4),
            underline.widthAnchor.constraint(equalToConstant: 38),
            underline.heightAnchor.constraint(equalToConstant: 3.5),
            underline.bottomAnchor.constraint(equalTo: wrapper.bottomAnchor, constant: -2)
        ])

        return wrapper
    }

    private func makeStepCard(spec: StepSpec) -> StepCardViews
    {
        let container = UIView()
        container.translatesAutoresizingMaskIntoConstraints = false
        container.backgroundColor = DiagnosticCSSTheme.white
        container.layer.cornerRadius = DiagnosticCSSTheme.cornerRadius
        container.layer.borderWidth = 1.1
        container.layer.borderColor = DiagnosticCSSTheme.border.cgColor
        container.layer.shadowColor = DiagnosticCSSTheme.blue.cgColor
        container.layer.shadowOffset = CGSize(width: 0, height: 5)
        container.layer.shadowRadius = 11
        container.layer.shadowOpacity = 0.08

        let badgeBox = UIView()
        badgeBox.translatesAutoresizingMaskIntoConstraints = false
        badgeBox.backgroundColor = spec.accentColor.withAlphaComponent(0.14)
        badgeBox.layer.cornerRadius = 8.5
        badgeBox.layer.borderWidth = 1.0
        badgeBox.layer.borderColor = spec.accentColor.withAlphaComponent(0.28).cgColor

        let symbolImageView = UIImageView()
        symbolImageView.translatesAutoresizingMaskIntoConstraints = false
        let symCfg = UIImage.SymbolConfiguration(pointSize: 14, weight: .bold)
        symbolImageView.image = UIImage(systemName: spec.symbol, withConfiguration: symCfg)
        symbolImageView.tintColor = spec.accentColor
        symbolImageView.contentMode = .scaleAspectFit
        badgeBox.addSubview(symbolImageView)

        let spinner = UIActivityIndicatorView(style: .medium)
        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.color = spec.accentColor
        spinner.hidesWhenStopped = true
        badgeBox.addSubview(spinner)

        let titleLabel = UILabel()
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = spec.title
        titleLabel.font = UIFont.systemFont(ofSize: 15, weight: .bold)
        titleLabel.textColor = DiagnosticCSSTheme.pureBlack
        titleLabel.numberOfLines = 2

        let pillView = UIView()
        pillView.translatesAutoresizingMaskIntoConstraints = false
        pillView.backgroundColor = DiagnosticCSSTheme.light
        pillView.layer.cornerRadius = 10
        pillView.layer.borderWidth = 1.0
        pillView.layer.borderColor = DiagnosticCSSTheme.innerBorder.cgColor

        let pillLabel = UILabel()
        pillLabel.translatesAutoresizingMaskIntoConstraints = false
        pillLabel.text = "Chờ khám"
        pillLabel.font = UIFont.systemFont(ofSize: 11, weight: .bold)
        pillLabel.textColor = DiagnosticCSSTheme.blue
        pillView.addSubview(pillLabel)

        let statusBox = UIView()
        statusBox.translatesAutoresizingMaskIntoConstraints = false
        statusBox.backgroundColor = DiagnosticCSSTheme.light
        statusBox.layer.cornerRadius = 12
        statusBox.layer.borderWidth = 1.0
        statusBox.layer.borderColor = DiagnosticCSSTheme.innerBorder.cgColor

        let statusIconView = UIImageView()
        statusIconView.translatesAutoresizingMaskIntoConstraints = false
        let stCfg = UIImage.SymbolConfiguration(pointSize: 14, weight: .bold)
        statusIconView.image = UIImage(systemName: "circle.dashed", withConfiguration: stCfg)
        statusIconView.tintColor = DiagnosticCSSTheme.blue.withAlphaComponent(0.6)
        statusIconView.contentMode = .scaleAspectFit

        let statusLabel = UILabel()
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        statusLabel.text = "Chưa kiểm tra"
        statusLabel.font = UIFont.systemFont(ofSize: 13, weight: .semibold)
        statusLabel.textColor = DiagnosticCSSTheme.pureBlack
        statusLabel.numberOfLines = 0

        statusBox.addSubview(statusIconView)
        statusBox.addSubview(statusLabel)

        container.addSubview(badgeBox)
        container.addSubview(titleLabel)
        container.addSubview(pillView)
        container.addSubview(statusBox)

        NSLayoutConstraint.activate([
            badgeBox.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 13),
            badgeBox.topAnchor.constraint(equalTo: container.topAnchor, constant: 13),
            badgeBox.widthAnchor.constraint(equalToConstant: 30),
            badgeBox.heightAnchor.constraint(equalToConstant: 30),

            symbolImageView.centerXAnchor.constraint(equalTo: badgeBox.centerXAnchor),
            symbolImageView.centerYAnchor.constraint(equalTo: badgeBox.centerYAnchor),

            spinner.centerXAnchor.constraint(equalTo: badgeBox.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: badgeBox.centerYAnchor),

            pillView.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -13),
            pillView.centerYAnchor.constraint(equalTo: badgeBox.centerYAnchor),
            pillView.heightAnchor.constraint(equalToConstant: 22),

            pillLabel.leadingAnchor.constraint(equalTo: pillView.leadingAnchor, constant: 8),
            pillLabel.trailingAnchor.constraint(equalTo: pillView.trailingAnchor, constant: -8),
            pillLabel.centerYAnchor.constraint(equalTo: pillView.centerYAnchor),

            titleLabel.leadingAnchor.constraint(equalTo: badgeBox.trailingAnchor, constant: 10),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: pillView.leadingAnchor, constant: -8),
            titleLabel.centerYAnchor.constraint(equalTo: badgeBox.centerYAnchor),

            statusBox.topAnchor.constraint(equalTo: badgeBox.bottomAnchor, constant: 10),
            statusBox.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 13),
            statusBox.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -13),
            statusBox.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -12),

            statusIconView.leadingAnchor.constraint(equalTo: statusBox.leadingAnchor, constant: 10),
            statusIconView.centerYAnchor.constraint(equalTo: statusBox.centerYAnchor),
            statusIconView.widthAnchor.constraint(equalToConstant: 18),
            statusIconView.heightAnchor.constraint(equalToConstant: 18),

            statusLabel.topAnchor.constraint(equalTo: statusBox.topAnchor, constant: 9),
            statusLabel.leadingAnchor.constraint(equalTo: statusIconView.trailingAnchor, constant: 8),
            statusLabel.trailingAnchor.constraint(equalTo: statusBox.trailingAnchor, constant: -10),
            statusLabel.bottomAnchor.constraint(equalTo: statusBox.bottomAnchor, constant: -9)
        ])

        return StepCardViews(
            container: container,
            badgeBox: badgeBox,
            symbolImageView: symbolImageView,
            spinner: spinner,
            titleLabel: titleLabel,
            pillView: pillView,
            pillLabel: pillLabel,
            statusBox: statusBox,
            statusIconView: statusIconView,
            statusLabel: statusLabel,
            accentColor: spec.accentColor
        )
    }

    private func setupRemediationSection()
    {
        remediationSectionWrapper.translatesAutoresizingMaskIntoConstraints = false
        remediationSectionWrapper.backgroundColor = .clear
        remediationSectionWrapper.isHidden = true

        let header = makeSectionHeader(
            title: "PHÁC ĐỒ KHẮC PHỤC LỖI PHÁT HIỆN",
            icon: "cross.vial.fill",
            accentColor: DiagnosticCSSTheme.magenta
        )

        remediationContainer.translatesAutoresizingMaskIntoConstraints = false
        remediationContainer.backgroundColor = DiagnosticCSSTheme.white
        remediationContainer.layer.cornerRadius = DiagnosticCSSTheme.cornerRadius
        remediationContainer.layer.borderWidth = 1.3
        remediationContainer.layer.borderColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.55).cgColor
        remediationContainer.layer.shadowColor = DiagnosticCSSTheme.orange.cgColor
        remediationContainer.layer.shadowOffset = CGSize(width: 0, height: 5)
        remediationContainer.layer.shadowRadius = 12
        remediationContainer.layer.shadowOpacity = 0.12

        let innerBox = UIView()
        innerBox.translatesAutoresizingMaskIntoConstraints = false
        innerBox.backgroundColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.08)
        innerBox.layer.cornerRadius = 13
        innerBox.layer.borderWidth = 1.0
        innerBox.layer.borderColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.28).cgColor

        remediationTextLabel.translatesAutoresizingMaskIntoConstraints = false
        remediationTextLabel.font = UIFont.systemFont(ofSize: 13.5, weight: .semibold)
        remediationTextLabel.textColor = DiagnosticCSSTheme.pureBlack
        remediationTextLabel.numberOfLines = 0

        innerBox.addSubview(remediationTextLabel)
        remediationContainer.addSubview(innerBox)

        let vStack = UIStackView(arrangedSubviews: [header, remediationContainer])
        vStack.translatesAutoresizingMaskIntoConstraints = false
        vStack.axis = .vertical
        vStack.spacing = 8
        remediationSectionWrapper.addSubview(vStack)

        NSLayoutConstraint.activate([
            vStack.topAnchor.constraint(equalTo: remediationSectionWrapper.topAnchor),
            vStack.leadingAnchor.constraint(equalTo: remediationSectionWrapper.leadingAnchor),
            vStack.trailingAnchor.constraint(equalTo: remediationSectionWrapper.trailingAnchor),
            vStack.bottomAnchor.constraint(equalTo: remediationSectionWrapper.bottomAnchor),

            innerBox.topAnchor.constraint(equalTo: remediationContainer.topAnchor, constant: 12),
            innerBox.leadingAnchor.constraint(equalTo: remediationContainer.leadingAnchor, constant: 12),
            innerBox.trailingAnchor.constraint(equalTo: remediationContainer.trailingAnchor, constant: -12),
            innerBox.bottomAnchor.constraint(equalTo: remediationContainer.bottomAnchor, constant: -12),

            remediationTextLabel.topAnchor.constraint(equalTo: innerBox.topAnchor, constant: 12),
            remediationTextLabel.leadingAnchor.constraint(equalTo: innerBox.leadingAnchor, constant: 12),
            remediationTextLabel.trailingAnchor.constraint(equalTo: innerBox.trailingAnchor, constant: -12),
            remediationTextLabel.bottomAnchor.constraint(equalTo: innerBox.bottomAnchor, constant: -12)
        ])

        contentStack.addArrangedSubview(remediationSectionWrapper)
    }

    private func updateNetworkBadge()
    {
        let hasWifi = minimuxer.network.isWifiSatisfied
        if hasWifi {
            networkPillView.isHidden = false
            networkBadgeLabel.text = "🛜 Mạng hiện tại: Wi-Fi (Kiểm tra trực tiếp không cần tắt 4G)"
            networkPillView.backgroundColor = DiagnosticCSSTheme.green.withAlphaComponent(0.28)
        } else {
            networkBadgeLabel.text = nil
            networkPillView.isHidden = true
        }
    }

    private func cleanStatusMessage(_ raw: String) -> String
    {
        return raw
            .replacingOccurrences(of: "✅ ", with: "")
            .replacingOccurrences(of: "❌ ", with: "")
            .replacingOccurrences(of: "⚠️ ", with: "")
    }

    private func updateStep(_ index: Int, state: CheckState)
    {
        guard index >= 0 && index < stepCards.count else { return }
        let card = stepCards[index]
        let stCfg = UIImage.SymbolConfiguration(pointSize: 14.5, weight: .bold)

        switch state
        {
        case .idle:
            card.spinner.stopAnimating()
            card.symbolImageView.isHidden = false
            card.pillLabel.text = "Chờ khám"
            card.pillLabel.textColor = card.accentColor
            card.pillView.backgroundColor = card.accentColor.withAlphaComponent(0.12)
            card.pillView.layer.borderColor = card.accentColor.withAlphaComponent(0.25).cgColor

            card.statusBox.backgroundColor = DiagnosticCSSTheme.light
            card.statusBox.layer.borderColor = DiagnosticCSSTheme.innerBorder.cgColor
            card.statusIconView.image = UIImage(systemName: "clock.badge.questionmark", withConfiguration: stCfg)
            card.statusIconView.tintColor = card.accentColor
            card.statusLabel.text = "Bấm nút Khám bệnh phía trên để bắt đầu kiểm tra..."
            card.statusLabel.textColor = DiagnosticCSSTheme.pureBlack

        case .running(let msg):
            card.symbolImageView.isHidden = true
            card.spinner.startAnimating()
            card.pillLabel.text = "Đang khám..."
            card.pillLabel.textColor = DiagnosticCSSTheme.blue
            card.pillView.backgroundColor = DiagnosticCSSTheme.blue.withAlphaComponent(0.14)
            card.pillView.layer.borderColor = DiagnosticCSSTheme.blue.withAlphaComponent(0.35).cgColor

            card.statusBox.backgroundColor = DiagnosticCSSTheme.blue.withAlphaComponent(0.08)
            card.statusBox.layer.borderColor = DiagnosticCSSTheme.blue.withAlphaComponent(0.28).cgColor
            card.statusIconView.image = UIImage(systemName: "waveform.path.ecg", withConfiguration: stCfg)
            card.statusIconView.tintColor = DiagnosticCSSTheme.blue
            card.statusLabel.text = cleanStatusMessage(msg)
            card.statusLabel.textColor = DiagnosticCSSTheme.blue

        case .success(let msg):
            card.spinner.stopAnimating()
            card.symbolImageView.isHidden = false
            card.pillLabel.text = "Tốt • Ổn định"
            card.pillLabel.textColor = DiagnosticCSSTheme.green
            card.pillView.backgroundColor = DiagnosticCSSTheme.green.withAlphaComponent(0.15)
            card.pillView.layer.borderColor = DiagnosticCSSTheme.green.withAlphaComponent(0.35).cgColor

            card.statusBox.backgroundColor = DiagnosticCSSTheme.green.withAlphaComponent(0.09)
            card.statusBox.layer.borderColor = DiagnosticCSSTheme.green.withAlphaComponent(0.30).cgColor
            card.statusIconView.image = UIImage(systemName: "checkmark.circle.fill", withConfiguration: stCfg)
            card.statusIconView.tintColor = DiagnosticCSSTheme.green
            card.statusLabel.text = cleanStatusMessage(msg)
            card.statusLabel.textColor = DiagnosticCSSTheme.pureBlack

        case .warning(let msg):
            card.spinner.stopAnimating()
            card.symbolImageView.isHidden = false
            card.pillLabel.text = "Cần chú ý"
            card.pillLabel.textColor = DiagnosticCSSTheme.orange
            card.pillView.backgroundColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.16)
            card.pillView.layer.borderColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.38).cgColor

            card.statusBox.backgroundColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.10)
            card.statusBox.layer.borderColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.35).cgColor
            card.statusIconView.image = UIImage(systemName: "exclamationmark.triangle.fill", withConfiguration: stCfg)
            card.statusIconView.tintColor = DiagnosticCSSTheme.orange
            card.statusLabel.text = cleanStatusMessage(msg)
            card.statusLabel.textColor = DiagnosticCSSTheme.pureBlack

        case .failure(let msg):
            card.spinner.stopAnimating()
            card.symbolImageView.isHidden = false
            card.pillLabel.text = "Phát hiện lỗi"
            card.pillLabel.textColor = DiagnosticCSSTheme.red
            card.pillView.backgroundColor = DiagnosticCSSTheme.red.withAlphaComponent(0.15)
            card.pillView.layer.borderColor = DiagnosticCSSTheme.red.withAlphaComponent(0.38).cgColor

            card.statusBox.backgroundColor = DiagnosticCSSTheme.red.withAlphaComponent(0.09)
            card.statusBox.layer.borderColor = DiagnosticCSSTheme.red.withAlphaComponent(0.32).cgColor
            card.statusIconView.image = UIImage(systemName: "xmark.octagon.fill", withConfiguration: stCfg)
            card.statusIconView.tintColor = DiagnosticCSSTheme.red
            card.statusLabel.text = cleanStatusMessage(msg)
            card.statusLabel.textColor = DiagnosticCSSTheme.pureBlack
        }
    }

    private func resetAllStepsToIdle()
    {
        for i in 0..<stepCards.count
        {
            stepCards[i].titleLabel.text = stepSpecs[i].title
            updateStep(i, state: .idle)
        }
        remediationSectionWrapper.isHidden = true
        remediationTextLabel.text = nil
    }

    private func showRemediation(_ tips: [String])
    {
        guard !tips.isEmpty else {
            remediationSectionWrapper.isHidden = true
            return
        }

        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 4.5
        let formatted = tips.map { "💊 \($0)" }.joined(separator: "\n\n")
        remediationTextLabel.attributedText = NSAttributedString(
            string: formatted,
            attributes: [
                .font: UIFont.systemFont(ofSize: 13.5, weight: .bold),
                .foregroundColor: DiagnosticCSSTheme.pureBlack,
                .paragraphStyle: paragraph
            ]
        )
        remediationSectionWrapper.isHidden = false
    }

    @objc private func handleStartButtonTouchDown()
    {
        UIView.animate(withDuration: 0.12) {
            self.startButton.transform = CGAffineTransform(translationX: 3, y: -1).scaledBy(x: 0.97, y: 0.97)
        }
    }

    @objc private func handleStartButtonTouchUp()
    {
        UIView.animate(withDuration: 0.28, delay: 0, usingSpringWithDamping: 0.62, initialSpringVelocity: 0.5, options: .curveEaseOut) {
            self.startButton.transform = .identity
        }
    }

    @objc private func handleStartButtonTapped()
    {
        handleStartButtonTouchUp()
        guard !isRunningDiagnostic else { return }
        isRunningDiagnostic = true
        startButton.isEnabled = false
        startButton.alpha = 0.75
        startButton.setTitle("  ⏳ BÁC SĨ ĐANG KHÁM HỆ THỐNG...  ", for: .normal)

        resetAllStepsToIdle()
        updateNetworkBadge()

        Task { @MainActor in
            await runFullDiagnosticFlow()
            self.isRunningDiagnostic = false
            self.startButton.isEnabled = true
            self.startButton.alpha = 1.0
            self.startButton.setTitle("  🩺 NHẤP VÀO ĐÂY ĐỂ KHÁM BỆNH  ", for: .normal)
            self.updateNetworkBadge()
        }
    }

    private func runFullDiagnosticFlow() async
    {
        var remediationTips: [String] = []
        var didToggleOffCellularInStep2 = false

        defer {
            if didToggleOffCellularInStep2 {
                Task {
                    _ = await CellularRefreshManager.shared.turnOnDataIfNeeded()
                }
            }
        }

        updateStep(0, state: .running("Đang quét giao diện mạng tun/utun của LocalDevVPN..."))
        try? await Task.sleep(nanoseconds: 250_000_000)

        let vpnActive = await checkLocalDevVPNActive()
        guard vpnActive else {
            updateStep(0, state: .failure("❌ Chưa bật LocalDevVPN! Đã dừng kiểm tra."))
            remediationTips.append("Chưa bật LocalDevVPN: Bạn hãy mở ứng dụng LocalDevVPN (hoặc StosVPN) lên và gạt nút Bật kết nối VPN, sau đó quay lại đây bấm Khám bệnh lại nhé!")
            showRemediation(remediationTips)
            return
        }

        let isWifi = minimuxer.network.isWifiSatisfied
        updateStep(0, state: .success(isWifi ? "✅ Đã bật LocalDevVPN (Đang dùng Wi-Fi)" : "✅ Đã bật LocalDevVPN (Đang dùng 4G)"))

        updateStep(1, state: .running("Tầng 1: Đang kiểm tra cấu trúc File Pairing..."))
        try? await Task.sleep(nanoseconds: 200_000_000)

        guard let pairingString = PairingFileManager.shared.fetchPairingFile(),
              let pairingData = pairingString.data(using: .utf8),
              let plist = try? PropertyListSerialization.propertyList(from: pairingData, options: [], format: nil) as? [String: Any],
              !plist.isEmpty else
        {
            updateStep(1, state: .failure("❌ Thiếu File Pairing hoặc cấu trúc file bị hỏng (Cần cắm máy tính tạo lại)!"))
            remediationTips.append("Thiếu File Pairing: Hãy cắm iPhone/iPad vào máy tính, dùng idevicepair (hoặc jitterbugpair) để tạo lại file ghép nối rồi nạp lại vào ứng dụng.")
            showRemediation(remediationTips)
            return
        }

        if !minimuxer.network.isWifiSatisfied
        {
            updateStep(1, state: .running("Không có Wi-Fi: Đang gọi Phím tắt TẮT 4G để kiểm tra đường truyền 127.0.0.1..."))
            didToggleOffCellularInStep2 = await CellularRefreshManager.shared.turnOffDataIfNeeded()
        }

        updateStep(1, state: .running("Tầng 2: Đang ping đường truyền ngầm lockdownd (Minimuxer)..."))

        let lockdownOK = await testMinimuxerLiveLockdownConnection()
        if lockdownOK
        {
            updateStep(1, state: .success("✅ Ghép nối & Đường truyền ngầm: Hoạt động hoàn hảo!"))
        }
        else
        {
            let errMsg = "❌ Lỗi File Pairing hoặc Thiết bị đã ghép nối trên iPhone có vấn đề hoặc Kẹt đường truyền ngầm của iOS!"
            updateStep(1, state: .failure(errMsg))
            remediationTips.append("Kẹt đường truyền ngầm / Lỗi ghép nối: Hãy Khởi động lại (Restart) iPhone/iPad rồi thử lại. Nếu vẫn báo lỗi này, hãy cắm máy tính để thiết lập lại Thiết bị đã ghép nối (Trust) và tạo lại Pairing File mới!")
        }

        if didToggleOffCellularInStep2
        {
            updateStep(2, state: .running("Đang gọi Phím tắt BẬT LẠI 4G để kiểm tra Máy chủ Anisette..."))
            _ = await CellularRefreshManager.shared.turnOnDataIfNeeded(addOnDelay: 1.5)
            didToggleOffCellularInStep2 = false
            try? await Task.sleep(nanoseconds: 1_500_000_000)
        }

        updateStep(2, state: .running("Đang chạy thử phiên Làm mới thật (SideSign + Apple Developer Portal)..."))
        let anisetteOutcome = await checkAnisetteServerHealthWithAutoScan()
        switch anisetteOutcome.state
        {
        case .success(let info):
            updateStep(2, state: .success(info))
        case .warning(let warn):
            updateStep(2, state: .warning(warn))
            if let tip = anisetteOutcome.remediationTip {
                remediationTips.append(tip)
            } else {
                remediationTips.append("Cảnh báo Anisette: \(warn)")
            }
        case .failure(let err):
            updateStep(2, state: .failure(err))
            if let tip = anisetteOutcome.remediationTip {
                remediationTips.append(tip)
            } else {
                remediationTips.append("Lỗi Máy chủ Anisette: Vui lòng vào tab Cài đặt -> Máy chủ Anisette để kiểm tra hoặc theo dõi Tab Sửa lỗi!")
            }
        default:
            break
        }

        updateStep(3, state: .running("Đang kiểm tra Chứng chỉ phát triển và Tài khoản Apple ID..."))
        try? await Task.sleep(nanoseconds: 150_000_000)

        let certCheck = checkActiveRootCertificate()
        if let rootSerial = certCheck.serialNumber
        {
            updateStep(3, state: .success(certCheck.message))

            updateStep(4, state: .running("Đang quét và đối chiếu chứng chỉ của toàn bộ ứng dụng đã cài..."))
            try? await Task.sleep(nanoseconds: 150_000_000)

            let appSync = checkInstalledAppsCertificateSync(activeRootSerial: rootSerial)
            stepCards[4].titleLabel.text = "5. App đang cài (\(appSync.totalCount) ứng dụng)"

            if appSync.mismatchedAppNames.isEmpty
            {
                updateStep(4, state: .success("✅ Đồng bộ ứng dụng: Tất cả \(appSync.totalCount) app đều dùng đúng chứng chỉ hiện tại."))
            }
            else
            {
                let listText = appSync.mismatchedAppNames.joined(separator: ", ")
                updateStep(4, state: .warning("⚠️ Phát hiện lệch chứng chỉ ở ứng dụng: [\(listText)]"))
                remediationTips.append("Ứng dụng [\(listText)] đang dùng chứng chỉ cũ (khác với chứng chỉ gốc hiện tại): Bạn hãy quay lại màn hình Ứng dụng, nhấn giữ lâu vào ứng dụng [\(listText)] và chọn Ký lại / Làm mới để nạp lại chứng chỉ mới nhé!")
            }
        }
        else
        {
            updateStep(3, state: .failure(certCheck.message))
            remediationTips.append("Lỗi Chứng chỉ gốc: Chưa có chứng chỉ hợp lệ hoặc bạn chưa đăng nhập Apple ID. Hãy vào tab Cài đặt -> Tài khoản để đăng nhập lại và làm mới ứng dụng.")
            updateStep(4, state: .warning("⚠️ Không thể đối chiếu do chưa có Chứng chỉ gốc ở Bước 4."))
        }

        updateStep(5, state: .running("Đang kiểm tra cấu trúc ID và Phần mở rộng (App Extensions) của các ứng dụng..."))
        try? await Task.sleep(nanoseconds: 150_000_000)

        let idProfileCheck = checkInstalledAppsMainProfileStandard()
        if idProfileCheck.legacyMultiIDAppNames.isEmpty
        {
            if idProfileCheck.checkedCount == 0 {
                updateStep(5, state: .success("✅ Hệ thống đang dùng chuẩn gộp 1 ID chính mới nhất (Tối ưu làm mới & Tiết kiệm App ID)."))
            } else {
                updateStep(5, state: .success("✅ Chuẩn ID mới: Tất cả ứng dụng đều dùng 1 ID chính duy nhất (Giữ mở rộng ăn theo, làm mới siêu ổn định)."))
            }
        }
        else
        {
            let legacyListText = idProfileCheck.legacyMultiIDAppNames.joined(separator: ", ")
            updateStep(5, state: .warning("⚠️ Phát hiện ứng dụng cài theo cấu trúc tách nhiều ID cũ: [\(legacyListText)]"))
            remediationTips.append("Chuẩn hóa cấu trúc ID cho ứng dụng [\(legacyListText)]: Các ứng dụng này có chứa phần mở rộng nhưng được cài từ bản cũ (đăng ký tách nhiều ID riêng), dễ gây lỗi hoặc kẹt hạn mức 10 ID khi Làm mới trên phiên bản mới. Bạn hãy quay lại màn hình Ứng dụng, nhấn giữ lâu vào ứng dụng [\(legacyListText)] và chọn Ký lại (hoặc tải file .ipa cài đè lên) để chuyển sang chuẩn 1 ID chính mới nhất mà không mất dữ liệu nhé!")
        }

        showRemediation(remediationTips)
    }

    private func checkLocalDevVPNActive() async -> Bool
    {
        #if targetEnvironment(simulator)
        return true
        #else
        if minimuxer.network.isUTunAvailable {
            return true
        }
        if let tunnelIp = ConnectionConfig.shared.tunnelIfaceIp,
           !tunnelIp.isEmpty && tunnelIp != "0.0.0.0" {
            if Self.hasActiveLocalDevVPNUtunInterface() {
                return true
            }
        }
        if Self.hasActiveLocalDevVPNUtunInterface() {
            return true
        }
        let readyResult = await minimuxer.core.isReady(withNetworkCheck: true)
        if case .success(true) = readyResult {
            return true
        }
        if case .failure(let err) = readyResult {
            if case .noVPN = err { return false }
            if case .invalidVPN = err { return false }
        }
        return false
        #endif
    }

    private nonisolated static func hasActiveLocalDevVPNUtunInterface() -> Bool
    {
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let firstAddr = ifaddr else { return false }
        defer { freeifaddrs(ifaddr) }

        var ptr: UnsafeMutablePointer<ifaddrs>? = firstAddr
        while let current = ptr
        {
            let flags = Int32(current.pointee.ifa_flags)
            let isUp = (flags & IFF_UP) != 0 && (flags & IFF_RUNNING) != 0
            let isPointToPoint = (flags & IFF_POINTOPOINT) != 0

            if isUp && isPointToPoint,
               let namePtr = current.pointee.ifa_name,
               let addr = current.pointee.ifa_addr
            {
                let name = String(cString: namePtr)
                if name.hasPrefix("utun") || name.hasPrefix("tun") || name.hasPrefix("ppp")
                {
                    let family = Int32(addr.pointee.sa_family)
                    if family == AF_INET
                    {
                        let sin = addr.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { $0.pointee }
                        var buffer = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
                        var addrCopy = sin.sin_addr
                        inet_ntop(AF_INET, &addrCopy, &buffer, socklen_t(INET_ADDRSTRLEN))
                        let ipString = String(cString: buffer)
                        if ipString.hasPrefix("10.7.") {
                            return true
                        }
                    }
                    else if family == AF_INET6
                    {
                        let sin6 = addr.withMemoryRebound(to: sockaddr_in6.self, capacity: 1) { $0.pointee }
                        let bytes = withUnsafeBytes(of: sin6.sin6_addr) { Array($0) }
                        if bytes.count >= 2 && (bytes[0] == 0xfd || bytes[0] == 0xfc) {
                            return true
                        }
                    }
                }
            }
            ptr = current.pointee.ifa_next
        }
        return false
    }

    private func testMinimuxerLiveLockdownConnection() async -> Bool
    {
        #if targetEnvironment(simulator)
        return true
        #else
        await minimuxer.network.refreshEndpoint()
        if let udid = try? await fetchUDID(forceLive: true), !udid.isEmpty {
            return true
        }
        return await CellularRefreshManager.shared.resetAndPrepareMinimuxer(timeout: 6.5)
        #endif
    }

    private func checkAnisetteServerHealthWithAutoScan() async -> (state: CheckState, remediationTip: String?)
    {
        let defaults = UserDefaults.standard
        if defaults.disableAnisetteRotation {
            defaults.disableAnisetteRotation = false
        }

        let currentURLString = AnisetteSmartScanner.currentConfiguredURL
        let currentInfo = await AnisetteSmartScanner.resolveServerDisplayInfo(for: currentURLString)
        let currentLabel = currentInfo.displayLabel

        let primaryProbe = await AnisetteSmartScanner.probeServer(
            name: currentInfo.name,
            address: currentURLString,
            verifyWithApple: true
        )

        switch primaryProbe
        {
        case .healthy(let okServer) where okServer.appleVerified:
            AnisetteSmartScanner.healActiveServerStateIfNeeded(candidate: okServer)

            if okServer.appleSessionNeedsRelogin {
                return (
                    .warning("⚠️ Máy chủ Anisette [\(okServer.displayLabel)] hoạt động tốt, nhưng phiên đăng nhập Apple ID đã hết hạn!"),
                    "Đăng nhập lại Apple ID: Máy chủ Anisette vẫn hoạt động bình thường, nhưng phiên đăng nhập Apple ID cũ trên máy đã hết hạn (mã 1100). Bạn hãy vào Tab Cài đặt -> Tài khoản để đăng nhập lại nhé!"
                )
            }

            let modeNote = defaults.useOnDeviceAnisette ? " [Anisette Nội bộ + \(okServer.displayLabel)]" : " [\(okServer.displayLabel)]"
            let verifyNote = okServer.verifiedViaInstalledAccount
                ? "Apple Developer Portal OK • "
                : "SideSign OK • "
            let healedNote = okServer.healedStaleAdiBlob ? " (Đã tự làm mới adi.pb)" : ""
            return (.success("✅ Rất tốt (\(verifyNote)\(okServer.latencyMs)ms)\(modeNote)\(healedNote)"), nil)

        case .offline:
            if defaults.useOnDeviceAnisette {
                return (.warning("⚠️ Máy đang ngoại tuyến, nhưng đang bật chế độ Anisette Nội bộ (On-Device)."), nil)
            }
            return (
                .failure("❌ Không có kết nối mạng Internet để kiểm tra Máy chủ Anisette (\(currentLabel))."),
                "Không có mạng Internet: Hãy bật Wi-Fi hoặc Dữ liệu di động (4G/5G) trước khi kiểm tra Máy chủ Anisette."
            )

        case .blockedByApple(let errorCode, let detail):
            let reasonBadge: String = {
                if let detail, !detail.isEmpty { return " (\(detail))" }
                if let errorCode { return " (Mã \(errorCode))" }
                return ""
            }()
            updateStep(2, state: .running("Máy chủ \(currentLabel) lỗi cấp phép\(reasonBadge) -> Đang thử phiên Làm mới thật trên máy chủ khác..."))

            let workingServers = await AnisetteSmartScanner.scanHealthyAlternatives(
                excluding: currentURLString,
                maxVerifiedToFind: 2
            ) { [weak self] stepMsg in
                self?.updateStep(2, state: .running(stepMsg))
            }

            if let best = workingServers.first {
                let goodNames = workingServers.prefix(3).map { $0.displayLabel }.joined(separator: ", ")
                let errText = "❌ Máy chủ hiện tại (\(currentLabel)) KHÔNG THỂ LÀM MỚI\(reasonBadge)! Máy chủ hoạt động tốt: \(goodNames)."
                let tipText = "Đổi Máy chủ Anisette ngay: Máy chủ \(currentLabel) gặp lỗi cấp phép\(reasonBadge). Hệ thống đã chạy thử phiên Developer Portal thực tế và xác nhận máy chủ [\(best.displayLabel)] hoạt động hoàn hảo (\(best.latencyMs)ms). Bạn hãy vào Tab Cài đặt -> Máy chủ Anisette và chọn [\(best.name)] nhé!"
                return (.failure(errText), tipText)
            } else {
                if defaults.useOnDeviceAnisette {
                    return (.warning("⚠️ Các máy chủ công cộng hiện đang lỗi cấp phép, nhưng máy đang bật Anisette Nội bộ."), nil)
                }
                let errText = "❌ Máy chủ \(currentLabel) và toàn bộ máy chủ dự phòng hiện đều bị lỗi cấp phép với Apple! Hãy theo dõi Tab Sửa lỗi."
                let tipText = "Tất cả máy chủ Anisette đều bị từ chối: Hệ thống đã tự động kiểm tra từng máy chủ qua bộ lõi SideSign nhưng chưa có máy chủ nào được cấp phép. Bạn vui lòng để ý Tab \"Sửa lỗi\" nhé, sẽ có cập nhật ngay khi có giải pháp mới!"
                return (.failure(errText), tipText)
            }

        case .healthy, .unhealthy:
            let failNote: String = {
                if case .unhealthy(let reason) = primaryProbe, let reason, !reason.isEmpty {
                    return " (\(reason))"
                }
                return ""
            }()
            updateStep(2, state: .running("Máy chủ \(currentLabel) lỗi phản hồi\(failNote) -> Đang thử phiên Làm mới thật trên máy chủ khác..."))

            let workingServers = await AnisetteSmartScanner.scanHealthyAlternatives(
                excluding: currentURLString,
                maxVerifiedToFind: 2
            ) { [weak self] stepMsg in
                self?.updateStep(2, state: .running(stepMsg))
            }

            if let best = workingServers.first {
                let goodNames = workingServers.prefix(3).map { $0.displayLabel }.joined(separator: ", ")
                let errText = "❌ Máy chủ hiện tại (\(currentLabel)) đang lỗi\(failNote)! Máy chủ hoạt động tốt: \(goodNames)."
                let tipText = "Đổi Máy chủ Anisette: Máy chủ \(currentLabel) không phản hồi hợp lệ\(failNote), nhưng máy chủ [\(best.displayLabel)] đã vượt qua bài kiểm tra phiên Làm mới thực tế (\(best.latencyMs)ms). Bạn hãy vào Tab Cài đặt -> Máy chủ Anisette và chọn [\(best.name)] nhé!"
                return (.failure(errText), tipText)
            } else {
                if defaults.useOnDeviceAnisette {
                    return (.warning("⚠️ Các máy chủ công cộng hiện không phản hồi, nhưng máy đang bật Anisette Nội bộ."), nil)
                }
                let errText = "❌ Tất cả máy chủ Anisette hiện tại đều đang sập hoặc bị Apple từ chối! Hãy theo dõi Tab Sửa lỗi."
                let tipText = "Tất cả máy chủ Anisette đều đang lỗi / bị Apple chặn: Hệ thống đã tự động quét toàn bộ danh sách qua SideSign nhưng chưa có máy chủ nào vượt qua. Bạn vui lòng để ý Tab \"Sửa lỗi\" nhé, sẽ có cập nhật ngay khi có giải pháp mới!"
                return (.failure(errText), tipText)
            }
        }
    }

    private static func normalizeSerial(_ raw: String?) -> String
    {
        guard let raw else { return "" }
        var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .replacingOccurrences(of: ":", with: "")
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "-", with: "")
        if cleaned.hasPrefix("0x") {
            cleaned = String(cleaned.dropFirst(2))
        }
        while cleaned.count > 1 && cleaned.first == "0" {
            cleaned.removeFirst()
        }
        return cleaned
    }

    private func checkActiveRootCertificate() -> (serialNumber: String?, message: String)
    {
        let context = DatabaseManager.shared.viewContext
        var hasActiveAccount = false

        context.performAndWait {
            hasActiveAccount = (DatabaseManager.shared.activeAccount(in: context) != nil)
        }

        let activeCertSerial = CertificateManager.shared.activeCertificate?.serialNumber
            ?? CertificateManager.shared.getSigningCertificate(at: Bundle.Info.activeBundleURL)?.serialNumber

        guard let serial = activeCertSerial?.trimmingCharacters(in: .whitespacesAndNewlines),
              !serial.isEmpty else {
            return (nil, "❌ Chứng chỉ lỗi hoặc chưa đăng nhập tài khoản Apple ID!")
        }

        let shortSerial = serial.count > 10 ? "\(serial.prefix(10))..." : serial
        let accountNote = hasActiveAccount ? "Đã đăng nhập Apple ID" : "Chứng chỉ lưu sẵn"
        return (serial, "✅ Hợp lệ (\(accountNote) • Serial: \(shortSerial))")
    }

    private func checkInstalledAppsCertificateSync(activeRootSerial: String) -> (totalCount: Int, mismatchedAppNames: [String])
    {
        let context = DatabaseManager.shared.viewContext
        var total = 0
        var mismatched: [String] = []

        let normalizedRoot = Self.normalizeSerial(activeRootSerial)
        let activeTeamID: String? = {
            var teamID: String?
            context.performAndWait {
                teamID = DatabaseManager.shared.activeTeam(in: context)?.identifier
            }
            return teamID
        }()

        context.performAndWait {
            let allApps = InstalledApp.all(in: context)
            total = allApps.count
            var didRepairDatabase = false

            for app in allApps
            {
                var resolvedSerial = app.certificateSerialNumber?.trimmingCharacters(in: .whitespacesAndNewlines)

                if resolvedSerial == nil || resolvedSerial!.isEmpty {
                    if let signedCert = CertificateManager.shared.getSigningCertificate(for: app) {
                        resolvedSerial = signedCert.serialNumber
                    }
                }

                let resignedProfile = app.customProvisioningProfile
                if resolvedSerial == nil || resolvedSerial!.isEmpty,
                   let profileCerts = resignedProfile?.certificates,
                   !profileCerts.isEmpty
                {
                    if let matched = profileCerts.first(where: { Self.normalizeSerial($0.serialNumber) == normalizedRoot }) {
                        resolvedSerial = matched.serialNumber
                    } else {
                        resolvedSerial = profileCerts.first?.serialNumber
                    }
                }

                let normalizedAppSerial = Self.normalizeSerial(resolvedSerial)
                var isMatchedWithRoot = false

                if !normalizedAppSerial.isEmpty && !normalizedRoot.isEmpty {
                    if normalizedAppSerial == normalizedRoot {
                        isMatchedWithRoot = true
                    } else if let profileCerts = resignedProfile?.certificates,
                              profileCerts.contains(where: { Self.normalizeSerial($0.serialNumber) == normalizedRoot }) {
                        resolvedSerial = activeRootSerial
                        isMatchedWithRoot = true
                    }
                } else {
                    let effectiveExpiration = resignedProfile?.expirationDate ?? app.expirationDate
                    let sameTeam = (activeTeamID == nil) || (app.team?.identifier == activeTeamID) || (resignedProfile?.teamIdentifier == activeTeamID)
                    if effectiveExpiration > Date() && (app.useMainProfile || sameTeam) {
                        resolvedSerial = activeRootSerial
                        isMatchedWithRoot = true
                    }
                }

                if isMatchedWithRoot {
                    let finalSerial = (resolvedSerial?.isEmpty == false) ? resolvedSerial! : activeRootSerial
                    if app.certificateSerialNumber != finalSerial {
                        app.certificateSerialNumber = finalSerial
                        didRepairDatabase = true
                    }
                    if app.certificateStatus != .valid(isCrossSigned: false) {
                        app.certificateStatus = .valid(isCrossSigned: false)
                        didRepairDatabase = true
                    }
                } else {
                    mismatched.append(app.name)
                }
            }

            if didRepairDatabase && context.hasChanges {
                try? context.save()
            }
        }

        mismatched.sort()
        return (total, mismatched)
    }

    private func checkInstalledAppsMainProfileStandard() -> (checkedCount: Int, legacyMultiIDAppNames: [String])
    {
        let context = DatabaseManager.shared.viewContext
        var checkedCount = 0
        var legacyApps: [String] = []

        if UserDefaults.standard.customizeAppExtensions == .keepAll {
            UserDefaults.standard.customizeAppExtensions = .useMainProfile
        }

        context.performAndWait {
            let allApps = InstalledApp.all(in: context)
            var didSyncSafeApps = false

            for app in allApps
            {
                if app.bundleIdentifier == StoreApp.altstoreAppID || app.bundleIdentifier.isAltStoreAppID
                {
                    continue
                }

                checkedCount += 1

                let hasExtensionsInBundle: Bool = {
                    if let cachedBundle = ALTApplication(fileURL: app.fileURL) {
                        if cachedBundle.isAltStoreApp {
                            return false
                        }
                        return !cachedBundle.appExtensions.isEmpty
                    }
                    let plugInsURL = app.fileURL.appendingPathComponent("PlugIns")
                    if let items = try? FileManager.default.contentsOfDirectory(at: plugInsURL, includingPropertiesForKeys: nil) {
                        return items.contains { $0.pathExtension.lowercased() == "appex" }
                    }
                    return false
                }()

                if !app.useMainProfile
                {
                    if hasExtensionsInBundle {
                        legacyApps.append(app.name)
                    } else {
                        app.useMainProfile = true
                        didSyncSafeApps = true
                    }
                }
            }

            if didSyncSafeApps && context.hasChanges {
                try? context.save()
            }
        }

        legacyApps.sort()
        return (checkedCount, legacyApps)
    }
}
