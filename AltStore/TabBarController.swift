
//  AltStore/TabBarController.swift
//  TabBarController.swift
//  AltStore
//

@preconcurrency import UIKit
import CoreData
import Darwin
import Minimuxer
import SideSign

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

/// Xử lý tin cậy chứng chỉ Apple Root CA riêng trên `gsa.apple.com` / `developerservices2.apple.com` giống hệt `SideSign`
private final class AppleGSATrustSessionDelegate: NSObject, URLSessionDelegate, Sendable {
    static let shared = AppleGSATrustSessionDelegate()

    nonisolated func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        guard challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
              let serverTrust = challenge.protectionSpace.serverTrust else {
            completionHandler(.performDefaultHandling, nil)
            return
        }

        let host = challenge.protectionSpace.host.lowercased()
        if host == "gsa.apple.com" || host.hasSuffix(".apple.com") {
            completionHandler(.useCredential, URLCredential(trust: serverTrust))
        } else {
            completionHandler(.performDefaultHandling, nil)
        }
    }
}

private struct AnisetteRawPayload: Sendable {
    let md: String
    let mdm: String
    let machineID: String
    let localUserID: String
    let deviceUniqueIdentifier: String
    let routingInfo: UInt64
    let clientTime: String
    let timeZone: String
    let locale: String
    let deviceDescription: String

    static let fallbackClientInfo = "<MacBookPro18,3> <macOS;13.1;22C65> <com.apple.AuthKit/1 (com.apple.dt.Xcode/3594.4.19)>"
    static let fallbackUserAgent = "akd/1.0 CFNetwork/1402.0.8 Darwin/22.2.0"

    init(
        md: String,
        mdm: String,
        machineID: String,
        localUserID: String,
        deviceUniqueIdentifier: String,
        routingInfo: UInt64,
        clientTime: String,
        timeZone: String,
        locale: String,
        deviceDescription: String
    ) {
        self.md = md
        self.mdm = mdm
        self.machineID = machineID
        self.localUserID = localUserID
        self.deviceUniqueIdentifier = deviceUniqueIdentifier
        self.routingInfo = routingInfo
        self.clientTime = clientTime
        self.timeZone = timeZone
        self.locale = locale
        self.deviceDescription = deviceDescription
    }

    static func utcNowISOString() -> String {
        let isoBasic = ISO8601DateFormatter()
        isoBasic.formatOptions = [.withInternetDateTime]
        isoBasic.timeZone = TimeZone(secondsFromGMT: 0)
        return isoBasic.string(from: Date())
    }

    static func parseISODate(_ raw: String) -> Date? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let isoFrac = ISO8601DateFormatter()
        isoFrac.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        isoFrac.timeZone = TimeZone(secondsFromGMT: 0)
        if let d = isoFrac.date(from: trimmed) { return d }

        let isoBasic = ISO8601DateFormatter()
        isoBasic.formatOptions = [.withInternetDateTime]
        isoBasic.timeZone = TimeZone(secondsFromGMT: 0)
        return isoBasic.date(from: trimmed)
    }

    static func extractClientTimeAndDate(from anisetteData: ALTAnisetteData) -> (clientTime: String, date: Date?) {
        let isoBasic = ISO8601DateFormatter()
        isoBasic.formatOptions = [.withInternetDateTime]
        isoBasic.timeZone = TimeZone(secondsFromGMT: 0)

        for child in Mirror(reflecting: anisetteData).children {
            let label = (child.label ?? "").lowercased()
            if label.contains("zone") { continue }
            if label.contains("date") || label.contains("time") {
                if let d = child.value as? Date {
                    return (isoBasic.string(from: d), d)
                }
                if let s = child.value as? String {
                    let trimmed = s.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty {
                        return (trimmed, parseISODate(trimmed))
                    }
                }
            }
        }

        return (isoBasic.string(from: Date()), nil)
    }

    init(from anisetteData: ALTAnisetteData) {
        let resolvedTZ = anisetteData.timeZone.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedLocale = anisetteData.locale.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedRouting = UInt64(anisetteData.routingInfo.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 17106176
        let extractedTime = Self.extractClientTimeAndDate(from: anisetteData)
        let cleanDevID = anisetteData.deviceUniqueIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanDesc = anisetteData.deviceDescription.trimmingCharacters(in: .whitespacesAndNewlines)

        self.md = anisetteData.oneTimePassword
        self.mdm = anisetteData.machineID
        self.machineID = anisetteData.machineID
        self.localUserID = anisetteData.localUserID
        self.deviceUniqueIdentifier = cleanDevID.isEmpty ? UUID().uuidString.uppercased() : cleanDevID
        self.routingInfo = resolvedRouting
        self.clientTime = extractedTime.clientTime
        self.timeZone = resolvedTZ.isEmpty ? "GMT" : resolvedTZ
        self.locale = resolvedLocale.isEmpty ? "en_US" : resolvedLocale
        self.deviceDescription = cleanDesc.isEmpty ? Self.fallbackClientInfo : cleanDesc
    }
}

private struct AnisetteProbeCandidate: Sendable {
    let name: String
    let address: String
    let latencyMs: Int
    let hasMachineID: Bool
    let isPureV1: Bool
    let isRealMacAKD: Bool
    let appleVerified: Bool
    let verifiedViaInstalledAccount: Bool
    let v3ClientInfo: String?
    let v3UserAgent: String?
    fileprivate let rawPayload: AnisetteRawPayload?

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

    func withVerification(
        totalLatencyMs: Int? = nil,
        verified: Bool,
        viaInstalledAccount: Bool,
        payload: AnisetteRawPayload? = nil
    ) -> AnisetteProbeCandidate {
        AnisetteProbeCandidate(
            name: name,
            address: address,
            latencyMs: totalLatencyMs ?? latencyMs,
            hasMachineID: hasMachineID,
            isPureV1: isPureV1,
            isRealMacAKD: isRealMacAKD,
            appleVerified: verified,
            verifiedViaInstalledAccount: viaInstalledAccount,
            v3ClientInfo: v3ClientInfo,
            v3UserAgent: v3UserAgent,
            rawPayload: payload ?? rawPayload
        )
    }
}

/// Bộ dò Anisette V3 độc lập hoàn toàn (không sửa tạm UserDefaults, không làm bẩn adi.pb trong Keychain, không vướng lỗi startIndex)
private actor AnisetteV3DirectProber {
    static let shared = AnisetteV3DirectProber()

    enum V3FetchOutcome: Sendable {
        case success(payload: AnisetteRawPayload, elapsedMs: Int)
        case provisioningFailed(code: Int?, reason: String)
        case offline
        case failed(reason: String)
    }

    private struct TimeoutError: Error {}

    private var cachedStartProvisioningURL: URL?
    private var cachedEndProvisioningURL: URL?
    private var cachedBagDate: Date?

    private func resolveAppleProvisioningURLs(
        session: URLSession,
        clientInfo: String,
        userAgent: String,
        deviceUUID: String,
        timeout: TimeInterval
    ) async throws -> (startURL: URL, endURL: URL) {
        if let startURL = cachedStartProvisioningURL,
           let endURL = cachedEndProvisioningURL,
           let cachedDate = cachedBagDate,
           Date().timeIntervalSince(cachedDate) < 900 {
            return (startURL, endURL)
        }

        let defaultStart = URL(string: "https://gsa.apple.com/grandslam/GsService2/startprovisioning")!
        let defaultEnd = URL(string: "https://gsa.apple.com/grandslam/GsService2/endprovisioning")!

        guard let lookupURL = URL(string: "https://gsa.apple.com/grandslam/GsService2/lookup") else {
            return (defaultStart, defaultEnd)
        }

        var req = URLRequest(url: lookupURL)
        req.httpMethod = "GET"
        req.timeoutInterval = min(4.5, timeout)
        req.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        req.setValue(clientInfo, forHTTPHeaderField: "X-MMe-Client-Info")
        req.setValue(deviceUUID, forHTTPHeaderField: "X-Mme-Device-Id")
        req.setValue("*/*", forHTTPHeaderField: "Accept")

        let (data, _) = try await session.data(for: req)
        if let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
           let urls = plist["urls"] as? [String: Any] {
            let startStr = (urls["midStartProvisioning"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            let endStr = (urls["midFinishProvisioning"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            let resolvedStart = startStr.flatMap(URL.init(string:)) ?? defaultStart
            let resolvedEnd = endStr.flatMap(URL.init(string:)) ?? defaultEnd

            cachedStartProvisioningURL = resolvedStart
            cachedEndProvisioningURL = resolvedEnd
            cachedBagDate = Date()
            return (resolvedStart, resolvedEnd)
        }

        return (defaultStart, defaultEnd)
    }

    func fetchLiveV3Payload(
        serverURLString: String,
        clientInfoHint: String? = nil,
        userAgentHint: String? = nil,
        timeout: TimeInterval = 8.0
    ) async -> V3FetchOutcome {
        var base = serverURLString.trimmingCharacters(in: .whitespacesAndNewlines)
        while base.hasSuffix("/") { base.removeLast() }
        guard !base.isEmpty, URL(string: base) != nil else {
            return .failed(reason: "URL không hợp lệ")
        }

        let v3Base = base.hasSuffix("/v3") ? base : "\(base)/v3"
        guard let clientInfoURL = URL(string: "\(v3Base)/client_info"),
              let getHeadersURL = URL(string: "\(v3Base)/get_headers"),
              var wsComponents = URLComponents(string: "\(v3Base)/provisioning_session") else {
            return .failed(reason: "Cấu trúc URL V3 không hợp lệ")
        }

        if wsComponents.scheme?.lowercased() == "https" {
            wsComponents.scheme = "wss"
        } else if wsComponents.scheme?.lowercased() == "http" {
            wsComponents.scheme = "ws"
        }
        guard let wsURL = wsComponents.url else {
            return .failed(reason: "Không thể tạo kết nối WebSocket V3")
        }

        let timeoutNs = UInt64(max(4.5, timeout) * 1_000_000_000)
        let startTime = Date()

        do {
            return try await withThrowingTaskGroup(of: V3FetchOutcome.self) { group in
                group.addTask {
                    try await self.performIsolatedV3Session(
                        clientInfoURL: clientInfoURL,
                        wsURL: wsURL,
                        getHeadersURL: getHeadersURL,
                        clientInfoHint: clientInfoHint,
                        userAgentHint: userAgentHint,
                        startTime: startTime,
                        timeout: timeout
                    )
                }
                group.addTask {
                    try await Task.sleep(nanoseconds: timeoutNs)
                    throw TimeoutError()
                }
                guard let first = try await group.next() else {
                    throw TimeoutError()
                }
                group.cancelAll()
                return first
            }
        } catch is TimeoutError {
            return .failed(reason: "Máy chủ V3 phản hồi quá thời gian chờ")
        } catch let urlError as URLError {
            if urlError.code == .notConnectedToInternet || urlError.code == .dataNotAllowed {
                return .offline
            }
            return .failed(reason: urlError.localizedDescription)
        } catch {
            return .failed(reason: error.localizedDescription)
        }
    }

    private func performIsolatedV3Session(
        clientInfoURL: URL,
        wsURL: URL,
        getHeadersURL: URL,
        clientInfoHint: String?,
        userAgentHint: String?,
        startTime: Date,
        timeout: TimeInterval
    ) async throws -> V3FetchOutcome {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = timeout
        config.timeoutIntervalForResource = timeout + 2.0
        config.httpShouldSetCookies = false

        let session = URLSession(
            configuration: config,
            delegate: AppleGSATrustSessionDelegate.shared,
            delegateQueue: nil
        )
        defer { session.invalidateAndCancel() }

        var resolvedClientInfo = clientInfoHint?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        var resolvedUserAgent = userAgentHint?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        if resolvedClientInfo.isEmpty || resolvedUserAgent.isEmpty {
            var infoReq = URLRequest(url: clientInfoURL)
            infoReq.httpMethod = "GET"
            infoReq.timeoutInterval = min(4.0, timeout)
            infoReq.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
            infoReq.setValue("SideStore/1.0", forHTTPHeaderField: "User-Agent")

            let (infoData, infoResp) = try await session.data(for: infoReq)
            guard let httpInfo = infoResp as? HTTPURLResponse,
                  (200...299).contains(httpInfo.statusCode),
                  let infoJSON = try? JSONSerialization.jsonObject(with: infoData) as? [String: Any] else {
                return .failed(reason: "Máy chủ không mở cổng /v3/client_info")
            }

            resolvedClientInfo = (infoJSON["client_info"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            resolvedUserAgent = (infoJSON["user_agent"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        }

        if resolvedClientInfo.isEmpty {
            resolvedClientInfo = AnisetteRawPayload.fallbackClientInfo
        }
        if resolvedUserAgent.isEmpty {
            resolvedUserAgent = AnisetteRawPayload.fallbackUserAgent
        }

        let deviceUUID = UUID().uuidString.uppercased()
        let (startProvURL, endProvURL) = try await resolveAppleProvisioningURLs(
            session: session,
            clientInfo: resolvedClientInfo,
            userAgent: resolvedUserAgent,
            deviceUUID: deviceUUID,
            timeout: timeout
        )

        var keyBytes = [UInt8](repeating: 0, count: 16)
        for idx in 0..<keyBytes.count {
            keyBytes[idx] = UInt8.random(in: 0...255)
        }
        let identifierBase64 = Data(keyBytes).base64EncodedString()

        var wsReq = URLRequest(url: wsURL)
        wsReq.timeoutInterval = timeout
        wsReq.setValue("SideStore/1.0", forHTTPHeaderField: "User-Agent")

        let wsTask = session.webSocketTask(with: wsReq)
        wsTask.resume()
        defer { wsTask.cancel(with: .normalClosure, reason: nil) }

        func sendWSJSON(_ dict: [String: Any]) async throws {
            let data = try JSONSerialization.data(withJSONObject: dict)
            let str = String(data: data, encoding: .utf8) ?? "{}"
            try await wsTask.send(.string(str))
        }

        func receiveWSJSON() async throws -> [String: Any] {
            let msg = try await wsTask.receive()
            let rawData: Data
            switch msg {
            case .string(let text):
                rawData = Data(text.utf8)
            case .data(let data):
                rawData = data
            @unknown default:
                rawData = Data()
            }
            guard let dict = try? JSONSerialization.jsonObject(with: rawData) as? [String: Any] else {
                throw URLError(.cannotParseResponse)
            }
            return dict
        }

        func postAppleProvisioningPlist(url: URL, requestBodyDict: [String: Any]) async throws -> [String: Any] {
            let fullBody: [String: Any] = [
                "Header": [String: Any](),
                "Request": requestBodyDict
            ]
            let xmlData = try PropertyListSerialization.data(fromPropertyList: fullBody, format: .xml, options: 0)

            var req = URLRequest(url: url)
            req.httpMethod = "POST"
            req.timeoutInterval = min(5.5, timeout)
            req.httpBody = xmlData
            req.setValue("text/x-xml-plist", forHTTPHeaderField: "Content-Type")
            req.setValue("*/*", forHTTPHeaderField: "Accept")
            req.setValue(resolvedUserAgent, forHTTPHeaderField: "User-Agent")
            req.setValue(resolvedClientInfo, forHTTPHeaderField: "X-MMe-Client-Info")
            req.setValue(deviceUUID, forHTTPHeaderField: "X-Mme-Device-Id")
            req.setValue(AnisetteRawPayload.utcNowISOString(), forHTTPHeaderField: "X-Apple-I-Client-Time")
            req.setValue("GMT", forHTTPHeaderField: "X-Apple-I-TimeZone")
            req.setValue("en_US", forHTTPHeaderField: "X-Apple-Locale")

            let (respData, resp) = try await session.data(for: req)
            guard let httpResp = resp as? HTTPURLResponse,
                  (200...299).contains(httpResp.statusCode),
                  let plist = try? PropertyListSerialization.propertyList(from: respData, options: [], format: nil) as? [String: Any],
                  let responseDict = plist["Response"] as? [String: Any] else {
                throw URLError(.badServerResponse)
            }
            return responseDict
        }

        var provisionedAdiPb: String? = nil
        var didProvisionSuccess = false
        var fallbackRoutingInfo: UInt64 = 17106176

        for _ in 0..<8 {
            let stepJSON = try await receiveWSJSON()
            let resultTag = (stepJSON["result"] as? String) ?? ""

            switch resultTag {
            case "GiveIdentifier":
                try await sendWSJSON(["identifier": identifierBase64])

            case "GiveStartProvisioningData":
                let startResp = try await postAppleProvisioningPlist(url: startProvURL, requestBodyDict: [:])
                if let status = startResp["Status"] as? [String: Any] {
                    let ec = (status["ec"] as? NSNumber)?.intValue ?? (status["ec"] as? Int) ?? 0
                    let em = (status["em"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                    if ec != 0 {
                        return .provisioningFailed(code: ec, reason: em ?? "Apple từ chối khởi tạo ADI (\(ec))")
                    }
                }
                guard let spim = startResp["spim"] as? String, !spim.isEmpty else {
                    return .provisioningFailed(code: nil, reason: "Apple không cấp mã spim khởi tạo ADI")
                }
                try await sendWSJSON(["spim": spim])

            case "GiveEndProvisioningData":
                guard let cpim = stepJSON["cpim"] as? String, !cpim.isEmpty else {
                    return .provisioningFailed(code: nil, reason: "Máy chủ V3 không trả mã cpim")
                }
                let endResp = try await postAppleProvisioningPlist(url: endProvURL, requestBodyDict: ["cpim": cpim])
                if let status = endResp["Status"] as? [String: Any] {
                    let ec = (status["ec"] as? NSNumber)?.intValue ?? (status["ec"] as? Int) ?? 0
                    let em = (status["em"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                    if ec != 0 {
                        return .provisioningFailed(code: ec, reason: em ?? "Apple từ chối hoàn tất ADI (\(ec))")
                    }
                }
                if let rinfoStr = endResp["X-Apple-I-MD-RINFO"] as? String,
                   let parsedRinfo = UInt64(rinfoStr.trimmingCharacters(in: .whitespacesAndNewlines)) {
                    fallbackRoutingInfo = parsedRinfo
                } else if let rinfoNum = endResp["rinfo"] as? NSNumber {
                    fallbackRoutingInfo = rinfoNum.uint64Value
                }
                guard let ptm = endResp["ptm"] as? String, !ptm.isEmpty,
                      let tk = endResp["tk"] as? String, !tk.isEmpty else {
                    return .provisioningFailed(code: nil, reason: "Apple không cấp ptm/tk cho máy chủ này")
                }
                try await sendWSJSON(["ptm": ptm, "tk": tk])

            case "ProvisioningSuccess":
                provisionedAdiPb = stepJSON["adi_pb"] as? String
                didProvisionSuccess = true

            default:
                let errMsg = (stepJSON["message"] as? String) ?? resultTag
                if errMsg.contains("-45061") || errMsg.localizedCaseInsensitiveContains("ADIException") {
                    return .provisioningFailed(code: -45061, reason: "Lỗi máy chủ chưa cấp phép ADI (-45061)")
                }
                if errMsg.contains("-36607") {
                    return .provisioningFailed(code: -36607, reason: "Máy chủ bị Apple chặn (-36607)")
                }
                return .provisioningFailed(code: nil, reason: "Lỗi phiên V3 (\(errMsg))")
            }

            if didProvisionSuccess {
                break
            }
        }

        wsTask.cancel(with: .normalClosure, reason: nil)

        guard didProvisionSuccess else {
            return .failed(reason: "Phiên cấp phép V3 chưa hoàn tất")
        }

        var getHeadersBody: [String: String] = ["identifier": identifierBase64]
        if let adiPb = provisionedAdiPb, !adiPb.isEmpty {
            getHeadersBody["adi_pb"] = adiPb
        }

        var headersReq = URLRequest(url: getHeadersURL)
        headersReq.httpMethod = "POST"
        headersReq.timeoutInterval = min(5.0, timeout)
        headersReq.setValue("application/json", forHTTPHeaderField: "Content-Type")
        headersReq.setValue("application/json", forHTTPHeaderField: "Accept")
        headersReq.setValue("SideStore/1.0", forHTTPHeaderField: "User-Agent")
        headersReq.httpBody = try JSONSerialization.data(withJSONObject: getHeadersBody)

        let (hdrData, hdrResp) = try await session.data(for: headersReq)
        let hdrText = String(data: hdrData, encoding: .utf8) ?? ""

        if hdrText.contains("-45061") || hdrText.localizedCaseInsensitiveContains("ADIException") {
            return .provisioningFailed(code: -45061, reason: "Lỗi máy chủ chưa cấp phép ADI (-45061)")
        }
        if hdrText.localizedCaseInsensitiveContains("GetHeadersError") {
            return .provisioningFailed(code: nil, reason: "Máy chủ hỏng tệp định danh V3 (GetHeadersError)")
        }

        guard let httpHdr = hdrResp as? HTTPURLResponse,
              (200...299).contains(httpHdr.statusCode),
              let hdrJSON = try? JSONSerialization.jsonObject(with: hdrData) as? [String: Any] else {
            return .failed(reason: "Máy chủ V3 không trả dữ liệu get_headers")
        }

        func pickHdr(_ keys: [String]) -> String {
            for k in keys {
                if let s = hdrJSON[k] as? String {
                    let trimmed = s.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty { return trimmed }
                }
            }
            return ""
        }

        let md = pickHdr(["X-Apple-I-MD", "oneTimePassword"])
        let mdm = pickHdr(["X-Apple-I-MD-M", "machineID"])
        let lu = pickHdr(["X-Apple-I-MD-LU", "localUserID"])

        guard let mdBytes = Data(base64Encoded: md), mdBytes.count >= 20,
              let mdmBytes = Data(base64Encoded: mdm), mdmBytes.count >= 32 else {
            return .failed(reason: "Mã MD/MD-M từ máy chủ V3 không hợp lệ")
        }

        let routingInfo: UInt64 = {
            for key in ["X-Apple-I-MD-RINFO", "routingInfo"] {
                if let num = hdrJSON[key] as? NSNumber { return num.uint64Value }
                if let str = hdrJSON[key] as? String,
                   let parsed = UInt64(str.trimmingCharacters(in: .whitespacesAndNewlines)) {
                    return parsed
                }
            }
            return fallbackRoutingInfo
        }()

        let payload = AnisetteRawPayload(
            md: md,
            mdm: mdm,
            machineID: mdm,
            localUserID: lu,
            deviceUniqueIdentifier: deviceUUID,
            routingInfo: routingInfo,
            clientTime: AnisetteRawPayload.utcNowISOString(),
            timeZone: "GMT",
            locale: "en_US",
            deviceDescription: resolvedClientInfo
        )

        let elapsedMs = max(1, Int(Date().timeIntervalSince(startTime) * 1000))
        return .success(payload: payload, elapsedMs: elapsedMs)
    }
}

private enum AnisetteSmartScanner {
    enum ProbeOutcome: Sendable {
        case healthy(AnisetteProbeCandidate)
        case offline
        case blockedByApple(errorCode: Int?, detail: String?)
        case unhealthy(reason: String?)
    }

    private enum AppleVerificationVerdict: Sendable {
        case acceptedByDeveloperPortal(appleLatencyMs: Int)
        case acceptedByGSA(appleLatencyMs: Int, usedInstalledEmail: Bool)
        case blocked(errorCode: Int?, detail: String?)
        case offline
        case inconclusive
    }

    /// Các mã lỗi xác nhận rõ ràng Apple chặn thiết bị / bộ mã Anisette
    private nonisolated static let explicitAppleAnisetteBlockCodes: Set<Int> = [
        -36607, -45061, -45054, -22421, -29004
    ]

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

    /// Đảm bảo không bị kẹt cờ `disableAnisetteRotation = true` gây lỗi vượt biên `startIndex` trong `AnisetteProvider`
    @MainActor
    static func sanitizeAnisetteRotationFlagIfNeeded() {
        let defaults = UserDefaults.standard
        if defaults.bool(forKey: "disableAnisetteRotation") {
            defaults.set(false, forKey: "disableAnisetteRotation")
        }
    }

    /// Đọc URL máy chủ Anisette hiện tại khớp 100% với `SettingsAnisetteDefaultsHelper` trong `SettingsViewController.swift`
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

    /// Lưu URL máy chủ Anisette mới tương thích hoàn toàn với cả `SettingsViewController` và `AnisetteProvider`
    @MainActor
    static func applyServerURL(_ urlString: String) {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isValidServerURL(trimmed) else { return }

        let defaults = UserDefaults.standard
        defaults.useOnDeviceAnisette = false
        defaults.textServer = false
        defaults.menuAnisetteURL = trimmed
        defaults.textInputAnisetteURL = trimmed
        defaults.set(trimmed, forKey: "customAnisetteURL")
        defaults.set(false, forKey: "disableAnisetteRotation")
        AnisetteDataManager.shared.clearCache()
    }

    /// Tra cứu tên hiển thị của máy chủ từ `AnisetteServersManager.shared` (tự động nạp danh sách nếu lần đầu mở app chưa có tệp local)
    @MainActor
    static func resolveServerDisplayInfo(for urlString: String) async -> (name: String, host: String, displayLabel: String) {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        let host = URL(string: trimmed)?.host ?? trimmed
        let targetKey = normalizeURLKey(trimmed)

        var localItems = await AnisetteServersManager.shared.loadLocalServers()
        if localItems.isEmpty {
            if let synced = try? await AnisetteServersManager.shared.syncWithRemote() {
                localItems = synced
            }
        }

        if let matched = localItems.first(where: { normalizeURLKey($0.address) == targetKey }) {
            let cleanName = matched.name.trimmingCharacters(in: .whitespacesAndNewlines)
            if !cleanName.isEmpty && cleanName.caseInsensitiveCompare(host) != .orderedSame {
                return (cleanName, host, "\(cleanName) (\(host))")
            }
        }
        return (host, host, host)
    }

    nonisolated static func quickPreflightCheck(
        name: String,
        address: String,
        timeout: TimeInterval = 4.0
    ) async -> ProbeOutcome {
        var trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
        while trimmed.hasSuffix("/") { trimmed.removeLast() }
        guard !trimmed.isEmpty, let rootURL = URL(string: trimmed) else {
            return .unhealthy(reason: "URL không hợp lệ")
        }

        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = timeout
        config.timeoutIntervalForResource = timeout
        let session = URLSession(configuration: config)
        defer { session.finishTasksAndInvalidate() }

        let v3Base = trimmed.hasSuffix("/v3") ? trimmed : "\(trimmed)/v3"
        let v3InfoURL = URL(string: "\(v3Base)/client_info")

        async let rootFetch: (Data?, URLResponse?, Error?) = {
            var req = URLRequest(url: rootURL)
            req.httpMethod = "GET"
            req.timeoutInterval = timeout
            req.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
            req.setValue("SideStore/1.0", forHTTPHeaderField: "User-Agent")
            do {
                let (d, r) = try await session.data(for: req)
                return (d, r, nil)
            } catch {
                return (nil, nil, error)
            }
        }()

        async let v3Fetch: (Data?, URLResponse?, Error?) = {
            guard let v3InfoURL else { return (nil, nil, nil) }
            var req = URLRequest(url: v3InfoURL)
            req.httpMethod = "GET"
            req.timeoutInterval = min(3.2, timeout)
            req.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
            req.setValue("SideStore/1.0", forHTTPHeaderField: "User-Agent")
            do {
                let (d, r) = try await session.data(for: req)
                return (d, r, nil)
            } catch {
                return (nil, nil, error)
            }
        }()

        let start = Date()
        let (rootData, rootResp, rootErr) = await rootFetch
        let (v3Data, v3Resp, v3Err) = await v3Fetch
        let elapsedMs = max(1, Int(Date().timeIntervalSince(start) * 1000))

        let rootOffline = (rootErr as? URLError).map {
            $0.code == .notConnectedToInternet || $0.code == .dataNotAllowed
        } ?? false
        let v3Offline = (v3Err as? URLError).map {
            $0.code == .notConnectedToInternet || $0.code == .dataNotAllowed
        } ?? false

        if rootOffline && (v3InfoURL == nil || v3Offline) {
            return .offline
        }

        var isV3Open = false
        var detectedV3ClientInfo: String? = nil
        var detectedV3UserAgent: String? = nil
        var isRealMacAKD = false

        if let v3Http = v3Resp as? HTTPURLResponse,
           (200...299).contains(v3Http.statusCode),
           let v3Data,
           let v3Text = String(data: v3Data, encoding: .utf8) {
            if v3Text.contains("-45061") || v3Text.localizedCaseInsensitiveContains("ADIException") {
                return .blockedByApple(errorCode: -45061, detail: "Lỗi ADIException (-45061)")
            }
            if let v3JSON = try? JSONSerialization.jsonObject(with: v3Data) as? [String: Any],
               let cInfo = (v3JSON["client_info"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
               !cInfo.isEmpty {
                isV3Open = true
                detectedV3ClientInfo = cInfo
                detectedV3UserAgent = (v3JSON["user_agent"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                if cInfo.contains("com.apple.akd") || cInfo.contains("Mac OS X") || cInfo.contains("macOS") {
                    isRealMacAKD = true
                }
            }
        }

        let rootHttp = rootResp as? HTTPURLResponse
        let rootStatusOK = rootHttp.map { (200...299).contains($0.statusCode) } ?? false

        if !isV3Open, let rootData, let rawRootText = String(data: rootData, encoding: .utf8) {
            if rawRootText.contains("-45061")
                || rawRootText.localizedCaseInsensitiveContains("ADIException")
                || rawRootText.localizedCaseInsensitiveContains("not provisioned") {
                return .blockedByApple(errorCode: -45061, detail: "Lỗi máy chủ chưa cấp phép ADI (-45061)")
            }
        }

        guard rootStatusOK || isV3Open else {
            return .unhealthy(reason: "Máy chủ không phản hồi")
        }

        var parsedPayload: AnisetteRawPayload? = nil

        if rootStatusOK,
           let rootData,
           let json = try? JSONSerialization.jsonObject(with: rootData) as? [String: Any] {
            func pickString(_ keys: [String]) -> String {
                for k in keys {
                    if let val = json[k] as? String {
                        let clean = val.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !clean.isEmpty { return clean }
                    }
                }
                return ""
            }

            let md = pickString(["X-Apple-I-MD", "oneTimePassword"])
            let mdm = pickString(["X-Apple-I-MD-M", "machineID"])
            let clientInfo = pickString(["X-MMe-Client-Info", "deviceDescription"])

            if !isV3Open {
                guard let mdB = Data(base64Encoded: md), mdB.count >= 20,
                      let mdmB = Data(base64Encoded: mdm), mdmB.count >= 32 else {
                    return .unhealthy(reason: "Dữ liệu V1 thiếu hoặc sai chuẩn MD/MD-M")
                }
            }

            if clientInfo.contains("com.apple.akd") || clientInfo.contains("Mac OS X") || clientInfo.contains("macOS") {
                isRealMacAKD = true
            }

            if let mdB = Data(base64Encoded: md), mdB.count >= 20,
               let mdmB = Data(base64Encoded: mdm), mdmB.count >= 32 {
                let routingVal: UInt64 = {
                    for key in ["X-Apple-I-MD-RINFO", "routingInfo"] {
                        if let num = json[key] as? NSNumber { return num.uint64Value }
                        if let str = json[key] as? String,
                           let parsed = UInt64(str.trimmingCharacters(in: .whitespacesAndNewlines)) {
                            return parsed
                        }
                    }
                    return 17106176
                }()

                let rawClientTime = pickString(["X-Apple-I-Client-Time", "date"])
                let timeZone = pickString(["X-Apple-I-TimeZone", "timeZone"])
                let locale = pickString(["X-Apple-Locale", "locale"])
                let localUserID = pickString(["X-Apple-I-MD-LU", "localUserID"])
                let deviceUniqueID = pickString(["X-Mme-Device-Id", "deviceUniqueIdentifier"])

                if !isV3Open,
                   let serverDate = AnisetteRawPayload.parseISODate(rawClientTime),
                   abs(serverDate.timeIntervalSinceNow) > 300 {
                    return .blockedByApple(errorCode: nil, detail: "Đồng hồ máy chủ V1 bị lệch quá 5 phút")
                }

                parsedPayload = AnisetteRawPayload(
                    md: md,
                    mdm: mdm,
                    machineID: mdm,
                    localUserID: localUserID,
                    deviceUniqueIdentifier: deviceUniqueID.isEmpty ? UUID().uuidString.uppercased() : deviceUniqueID,
                    routingInfo: routingVal,
                    clientTime: rawClientTime.isEmpty ? AnisetteRawPayload.utcNowISOString() : rawClientTime,
                    timeZone: timeZone.isEmpty ? "GMT" : timeZone,
                    locale: locale.isEmpty ? "en_US" : locale,
                    deviceDescription: clientInfo.isEmpty ? AnisetteRawPayload.fallbackClientInfo : clientInfo
                )
            }
        }

        if !isV3Open && parsedPayload == nil {
            return .unhealthy(reason: "Máy chủ không trả gói dữ liệu Anisette hợp lệ")
        }

        return .healthy(
            AnisetteProbeCandidate(
                name: name,
                address: address.trimmingCharacters(in: .whitespacesAndNewlines),
                latencyMs: elapsedMs,
                hasMachineID: parsedPayload != nil || isV3Open,
                isPureV1: !isV3Open,
                isRealMacAKD: isRealMacAKD,
                appleVerified: false,
                verifiedViaInstalledAccount: false,
                v3ClientInfo: detectedV3ClientInfo,
                v3UserAgent: detectedV3UserAgent,
                rawPayload: parsedPayload
            )
        )
    }

    private nonisolated static func verifyWithAppleDeveloperPortalSession(
        payload: AnisetteRawPayload,
        adsid: String,
        xcodeToken: String,
        xcodeVersion: String,
        timeout: TimeInterval = 6.5
    ) async -> AppleVerificationVerdict? {
        guard let portalURL = URL(string: "https://developerservices2.apple.com/services/QH65B2/listTeams.action?clientId=XABBG36SBA") else {
            return nil
        }

        let bodyDict: [String: Any] = [
            "clientId": "XABBG36SBA",
            "protocolVersion": "QH65B2",
            "requestId": UUID().uuidString.uppercased()
        ]

        guard let bodyData = try? PropertyListSerialization.data(
            fromPropertyList: bodyDict,
            format: .xml,
            options: 0
        ) else {
            return nil
        }

        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = timeout
        config.timeoutIntervalForResource = timeout
        config.httpShouldSetCookies = false
        let session = URLSession(
            configuration: config,
            delegate: AppleGSATrustSessionDelegate.shared,
            delegateQueue: nil
        )
        defer { session.finishTasksAndInvalidate() }

        var request = URLRequest(url: portalURL)
        request.httpMethod = "POST"
        request.timeoutInterval = timeout
        request.httpBody = bodyData
        request.setValue("text/x-xml-plist", forHTTPHeaderField: "Content-Type")
        request.setValue("text/x-xml-plist", forHTTPHeaderField: "Accept")
        request.setValue("Xcode", forHTTPHeaderField: "User-Agent")
        request.setValue(xcodeVersion, forHTTPHeaderField: "X-Xcode-Version")
        request.setValue("com.apple.gs.xcode.auth", forHTTPHeaderField: "X-Apple-App-Info")
        request.setValue(adsid, forHTTPHeaderField: "X-Apple-I-Identity-Id")
        request.setValue(xcodeToken, forHTTPHeaderField: "X-Apple-GS-Token")
        request.setValue(payload.deviceDescription, forHTTPHeaderField: "X-MMe-Client-Info")
        request.setValue(payload.deviceUniqueIdentifier, forHTTPHeaderField: "X-Mme-Device-Id")
        request.setValue(payload.md, forHTTPHeaderField: "X-Apple-I-MD")
        request.setValue(payload.mdm, forHTTPHeaderField: "X-Apple-I-MD-M")
        request.setValue("\(payload.routingInfo)", forHTTPHeaderField: "X-Apple-I-MD-RINFO")
        request.setValue(payload.clientTime, forHTTPHeaderField: "X-Apple-I-Client-Time")
        request.setValue(payload.timeZone, forHTTPHeaderField: "X-Apple-I-TimeZone")
        request.setValue(payload.locale, forHTTPHeaderField: "X-Apple-Locale")
        if !payload.localUserID.isEmpty {
            request.setValue(payload.localUserID, forHTTPHeaderField: "X-Apple-I-MD-LU")
        }

        let start = Date()
        do {
            let (respData, response) = try await session.data(for: request)
            let portalMs = max(1, Int(Date().timeIntervalSince(start) * 1000))

            guard let httpResponse = response as? HTTPURLResponse else {
                return nil
            }

            // Nếu xcodeToken hết hạn (HTTP 401/403), chuyển sang kiểm tra cổng GSA thay vì kết tội oan máy chủ Anisette
            if httpResponse.statusCode == 401 || httpResponse.statusCode == 403 {
                return nil
            }

            guard (200...299).contains(httpResponse.statusCode),
                  let plist = try? PropertyListSerialization.propertyList(from: respData, options: [], format: nil) as? [String: Any] else {
                return nil
            }

            let resultCode: Int = {
                if let num = plist["resultCode"] as? NSNumber { return num.intValue }
                if let val = plist["resultCode"] as? Int { return val }
                return -1
            }()

            if resultCode == 0 {
                return .acceptedByDeveloperPortal(appleLatencyMs: portalMs)
            }

            // Phiên xcodeToken hết hạn (1100, 1101, 1102, -22411) -> kiểm tra tiếp qua cổng GSA
            if [1100, 1101, 1102, -22411].contains(resultCode) {
                return nil
            }

            let errStr = (plist["userString"] as? String) ?? (plist["resultString"] as? String)
            if explicitAppleAnisetteBlockCodes.contains(resultCode) {
                return .blocked(errorCode: resultCode, detail: errStr)
            }

            return nil
        } catch let urlError as URLError {
            if urlError.code == .notConnectedToInternet || urlError.code == .dataNotAllowed {
                return .offline
            }
            return nil
        } catch {
            return nil
        }
    }

    private nonisolated static func verifyPayloadWithAppleGSA(
        _ payload: AnisetteRawPayload,
        installedAppleID: String?,
        xcodeVersion: String,
        timeout: TimeInterval = 6.5
    ) async -> AppleVerificationVerdict {
        guard let gsaURL = URL(string: "https://gsa.apple.com/grandslam/GsService2") else {
            return .inconclusive
        }

        // Đảm bảo byte cao nhất <= 0x7F để A2k luôn nhỏ hơn số nguyên tố SRP 2048-bit N của Apple
        var randomBytes = [UInt8](repeating: 0, count: 256)
        randomBytes[0] = UInt8.random(in: 1...0x7F)
        for i in 1..<randomBytes.count {
            randomBytes[i] = UInt8.random(in: 1...254)
        }
        let ephemeralA = Data(randomBytes)

        var cpd: [String: Any] = [
            "bootstrap": true,
            "icscrec": true,
            "loc": payload.locale,
            "pbe": false,
            "prkgen": true,
            "svct": "xcode",
            "X-Apple-I-Client-Time": payload.clientTime,
            "X-Apple-Locale": payload.locale,
            "X-Apple-I-TimeZone": payload.timeZone,
            "X-Apple-I-MD": payload.md,
            "X-Apple-I-MD-M": payload.mdm,
            "X-Apple-I-MD-RINFO": payload.routingInfo,
            "X-Mme-Device-Id": payload.deviceUniqueIdentifier
        ]

        if !payload.localUserID.isEmpty {
            cpd["X-Apple-I-MD-LU"] = payload.localUserID
        }

        let cleanInstalledEmail = installedAppleID?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let hasRealInstalledEmail = !cleanInstalledEmail.isEmpty
        let targetUsername = hasRealInstalledEmail
            ? cleanInstalledEmail
            : "healthcheck-\(UUID().uuidString.prefix(8).lowercased())@icloud.com"

        let requestDict: [String: Any] = [
            "Header": ["Version": "1.0.1"],
            "Request": [
                "A2k": ephemeralA,
                "cpd": cpd,
                "o": "init",
                "ps": ["s2k", "s2k_fo"],
                "u": targetUsername
            ]
        ]

        guard let bodyData = try? PropertyListSerialization.data(
            fromPropertyList: requestDict,
            format: .xml,
            options: 0
        ) else {
            return .inconclusive
        }

        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = timeout
        config.timeoutIntervalForResource = timeout
        config.httpShouldSetCookies = false
        let session = URLSession(
            configuration: config,
            delegate: AppleGSATrustSessionDelegate.shared,
            delegateQueue: nil
        )
        defer { session.finishTasksAndInvalidate() }

        var request = URLRequest(url: gsaURL)
        request.httpMethod = "POST"
        request.timeoutInterval = timeout
        request.httpBody = bodyData
        request.setValue("text/x-xml-plist", forHTTPHeaderField: "Content-Type")
        request.setValue("*/*", forHTTPHeaderField: "Accept")
        request.setValue("Xcode", forHTTPHeaderField: "User-Agent")
        request.setValue(xcodeVersion, forHTTPHeaderField: "X-Xcode-Version")
        request.setValue("com.apple.gs.xcode.auth", forHTTPHeaderField: "X-Apple-App-Info")
        request.setValue(payload.deviceDescription, forHTTPHeaderField: "X-MMe-Client-Info")
        request.setValue(payload.deviceUniqueIdentifier, forHTTPHeaderField: "X-Mme-Device-Id")
        request.setValue(payload.md, forHTTPHeaderField: "X-Apple-I-MD")
        request.setValue(payload.mdm, forHTTPHeaderField: "X-Apple-I-MD-M")
        request.setValue("\(payload.routingInfo)", forHTTPHeaderField: "X-Apple-I-MD-RINFO")
        request.setValue(payload.clientTime, forHTTPHeaderField: "X-Apple-I-Client-Time")
        request.setValue(payload.timeZone, forHTTPHeaderField: "X-Apple-I-TimeZone")
        request.setValue(payload.locale, forHTTPHeaderField: "X-Apple-Locale")
        if !payload.localUserID.isEmpty {
            request.setValue(payload.localUserID, forHTTPHeaderField: "X-Apple-I-MD-LU")
        }

        let start = Date()
        do {
            let (respData, response) = try await session.data(for: request)
            let appleMs = max(1, Int(Date().timeIntervalSince(start) * 1000))

            guard let httpResponse = response as? HTTPURLResponse else {
                return .inconclusive
            }

            if httpResponse.statusCode == 401 || httpResponse.statusCode == 403 {
                return .blocked(errorCode: httpResponse.statusCode, detail: "Cổng GSA từ chối HTTP \(httpResponse.statusCode)")
            }
            guard (200...299).contains(httpResponse.statusCode) else {
                return .inconclusive
            }

            guard let plist = try? PropertyListSerialization.propertyList(
                from: respData,
                options: [],
                format: nil
            ) as? [String: Any],
            let respDict = plist["Response"] as? [String: Any] else {
                return .inconclusive
            }

            let statusDict = respDict["Status"] as? [String: Any]
            let ec: Int = {
                if let num = statusDict?["ec"] as? NSNumber { return num.intValue }
                if let intVal = statusDict?["ec"] as? Int { return intVal }
                return 0
            }()
            let em = (statusDict?["em"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)

            if ec == 0 {
                if hasRealInstalledEmail {
                    guard let sData = respDict["s"] as? Data, !sData.isEmpty,
                          let bData = respDict["B"] as? Data, !bData.isEmpty else {
                        return .blocked(errorCode: -1, detail: "Apple không cấp phiên SRP cho bộ mã Anisette này")
                    }
                }
                return .acceptedByGSA(appleLatencyMs: appleMs, usedInstalledEmail: hasRealInstalledEmail)
            }

            if explicitAppleAnisetteBlockCodes.contains(ec) {
                return .blocked(errorCode: ec, detail: em)
            }

            if ec == -20101 || ec == -22406 {
                return .acceptedByGSA(appleLatencyMs: appleMs, usedInstalledEmail: false)
            }

            if hasRealInstalledEmail {
                // Thử kiểm tra lại không gắn email để phân biệt lỗi tài khoản hay lỗi máy chủ Anisette
                let neutralCheck = await verifyPayloadWithAppleGSA(
                    payload,
                    installedAppleID: nil,
                    xcodeVersion: xcodeVersion,
                    timeout: timeout
                )
                return neutralCheck
            }

            return .blocked(errorCode: ec, detail: em)
        } catch let urlError as URLError {
            if urlError.code == .notConnectedToInternet || urlError.code == .dataNotAllowed {
                return .offline
            }
            return .inconclusive
        } catch {
            return .inconclusive
        }
    }

    private nonisolated static func verifyPayloadWithInstalledAccountAndApple(
        _ payload: AnisetteRawPayload,
        wasLiveV3ProvisionedWithApple: Bool,
        timeout: TimeInterval = 6.5
    ) async -> AppleVerificationVerdict {
        let installedEmail = AuthManager.shared.currentAppleID
        let adsid = AuthManager.shared.adsid?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let xcodeToken = AuthManager.shared.xcodeToken?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let xcodeVersion = await AnisetteConfigManager.shared.resolvedXcodeVersion()

        if !adsid.isEmpty && !xcodeToken.isEmpty {
            if let portalVerdict = await verifyWithAppleDeveloperPortalSession(
                payload: payload,
                adsid: adsid,
                xcodeToken: xcodeToken,
                xcodeVersion: xcodeVersion,
                timeout: timeout
            ) {
                switch portalVerdict {
                case .acceptedByDeveloperPortal:
                    // DeveloperPortal đã cấp phép cho chính phiên Làm mới hiện tại -> Xác nhận thành công ngay!
                    return portalVerdict

                case .blocked, .offline:
                    return portalVerdict

                case .acceptedByGSA, .inconclusive:
                    break
                }
            }
        }

        let gsaVerdict = await verifyPayloadWithAppleGSA(
            payload,
            installedAppleID: installedEmail,
            xcodeVersion: xcodeVersion,
            timeout: timeout
        )

        if case .inconclusive = gsaVerdict, wasLiveV3ProvisionedWithApple {
            // Máy chủ V3 vừa vượt qua cấp phép ADI trực tiếp với gsa.apple.com thành công
            return .acceptedByGSA(appleLatencyMs: 1, usedInstalledEmail: false)
        }

        return gsaVerdict
    }

    nonisolated static func probeServer(
        name: String,
        address: String,
        timeout: TimeInterval = 7.5,
        verifyWithApple: Bool = true
    ) async -> ProbeOutcome {
        let preflight = await quickPreflightCheck(name: name, address: address, timeout: min(4.2, timeout))
        guard case .healthy(let candidate) = preflight else {
            return preflight
        }

        let activePayload: AnisetteRawPayload
        let fetchLatencyMs: Int
        let wasLiveV3Provisioned: Bool

        if !candidate.isPureV1 {
            let v3Outcome = await AnisetteV3DirectProber.shared.fetchLiveV3Payload(
                serverURLString: address,
                clientInfoHint: candidate.v3ClientInfo,
                userAgentHint: candidate.v3UserAgent,
                timeout: max(6.5, timeout)
            )
            switch v3Outcome {
            case .success(let v3Payload, let elapsedMs):
                activePayload = v3Payload
                fetchLatencyMs = candidate.latencyMs > 0 ? min(candidate.latencyMs, elapsedMs) : elapsedMs
                wasLiveV3Provisioned = true

            case .provisioningFailed(let code, let reason):
                return .blockedByApple(errorCode: code, detail: reason)

            case .offline:
                return .offline

            case .failed(let reason):
                return .unhealthy(reason: reason)
            }
        } else if let v1Payload = candidate.rawPayload {
            activePayload = v1Payload
            fetchLatencyMs = candidate.latencyMs
            wasLiveV3Provisioned = false
        } else {
            return .unhealthy(reason: "Không thể lấy gói dữ liệu Anisette để đối chiếu")
        }

        guard verifyWithApple else {
            return .healthy(
                candidate.withVerification(
                    totalLatencyMs: fetchLatencyMs,
                    verified: wasLiveV3Provisioned,
                    viaInstalledAccount: false,
                    payload: activePayload
                )
            )
        }

        let verdict = await verifyPayloadWithInstalledAccountAndApple(
            activePayload,
            wasLiveV3ProvisionedWithApple: wasLiveV3Provisioned,
            timeout: max(5.5, timeout)
        )

        switch verdict {
        case .acceptedByDeveloperPortal:
            return .healthy(
                candidate.withVerification(
                    totalLatencyMs: fetchLatencyMs,
                    verified: true,
                    viaInstalledAccount: true,
                    payload: activePayload
                )
            )

        case .acceptedByGSA(_, let usedInstalledEmail):
            return .healthy(
                candidate.withVerification(
                    totalLatencyMs: fetchLatencyMs,
                    verified: true,
                    viaInstalledAccount: usedInstalledEmail,
                    payload: activePayload
                )
            )

        case .blocked(let code, let detail):
            return .blockedByApple(errorCode: code, detail: detail)

        case .offline:
            return .offline

        case .inconclusive:
            return .unhealthy(reason: "Cổng xác thực Apple không xác nhận máy chủ này")
        }
    }

    /// Lấy danh sách máy chủ dự phòng đồng bộ 100% từ `AnisetteServersManager.shared` giống hệt `SettingsViewController.swift`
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

        // Tôn trọng các máy chủ người dùng đã ẩn trong Cài đặt (isHidden == true)
        for item in initialLocalItems where item.isHidden {
            let key = normalizeURLKey(item.address)
            if !key.isEmpty { seen.insert(key) }
        }
        if let remoteItems {
            for item in remoteItems where item.isHidden {
                let key = normalizeURLKey(item.address)
                if !key.isEmpty { seen.insert(key) }
            }
        }
        for item in latestLocalItems where item.isHidden {
            let key = normalizeURLKey(item.address)
            if !key.isEmpty { seen.insert(key) }
        }

        func appendCandidate(name: String, address: String) {
            let trimmedAddr = address.trimmingCharacters(in: .whitespacesAndNewlines)
            guard isValidServerURL(trimmedAddr) else { return }
            let key = normalizeURLKey(trimmedAddr)
            guard !key.isEmpty, !seen.contains(key) else { return }
            seen.insert(key)
            let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
            let finalName = trimmedName.isEmpty
                ? (URL(string: trimmedAddr)?.host ?? trimmedAddr)
                : trimmedName
            collected.append((name: finalName, address: trimmedAddr))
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

        let preflightPassed = await withTaskGroup(of: AnisetteProbeCandidate?.self, returning: [AnisetteProbeCandidate].self) { group in
            for item in candidates {
                let serverName = item.name
                let serverAddress = item.address
                group.addTask {
                    let result = await AnisetteSmartScanner.quickPreflightCheck(
                        name: serverName,
                        address: serverAddress,
                        timeout: 4.0
                    )
                    if case .healthy(let reachable) = result {
                        return reachable
                    }
                    return nil
                }
            }

            var found: [AnisetteProbeCandidate] = []
            for await res in group {
                if let valid = res {
                    found.append(valid)
                }
            }
            return found
        }

        guard !preflightPassed.isEmpty else { return [] }

        // Ưu tiên máy chủ chuẩn V3 (!isPureV1) lên đầu để AnisetteProvider luôn Làm mới mượt không bị cảnh báo outdatedV1Server
        let sortedCandidates = preflightPassed.sorted { lhs, rhs in
            if lhs.isPureV1 != rhs.isPureV1 {
                return !lhs.isPureV1
            }
            if lhs.isRealMacAKD != rhs.isRealMacAKD {
                return lhs.isRealMacAKD
            }
            return lhs.latencyMs < rhs.latencyMs
        }

        var verifiedWorkingServers: [AnisetteProbeCandidate] = []
        let targetCount = max(1, maxVerifiedToFind)

        for candidate in sortedCandidates {
            onProgress?("Đang đem ID SideStore xin Apple qua máy chủ \(candidate.hostDisplay)...")

            let fullCheck = await probeServer(
                name: candidate.name,
                address: candidate.address,
                timeout: 7.5,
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
                let authTag = best.verifiedViaInstalledAccount ? "ID Apple OK" : "Apple OK"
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
                        ? "Máy chủ Anisette hiện tại bị lỗi cấp phép hoặc đã bị Apple từ chối (gây lỗi khi Đăng nhập / Làm mới)."
                        : "Máy chủ Anisette hiện tại của bạn đang gặp sự cố kết nối hoặc không phản hồi mã bảo mật."
                }()

                let verifyIntro = best.verifiedViaInstalledAccount
                    ? "Hệ thống đã lấy chính tài khoản SideStore đang cài xin xác thực trực tiếp với Apple và tìm thấy máy chủ hoạt động hoàn hảo:"
                    : "Hệ thống đã kiểm tra thực tế với máy chủ Apple và tìm thấy máy chủ hoạt động tốt:"

                var lines: [AlertLineSpec] = [
                    AlertLineSpec(text: reasonText, isBullet: false, isBoldHighlight: false),
                    AlertLineSpec(text: verifyIntro, isBullet: false, isBoldHighlight: false)
                ]

                for srv in workingServers.prefix(3) {
                    let badge = srv.verifiedViaInstalledAccount
                        ? "ID Apple OK • \(srv.latencyMs)ms"
                        : (srv.appleVerified ? "Apple OK • \(srv.latencyMs)ms" : "\(srv.latencyMs)ms")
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
                    text: "Hệ thống đã tự động kiểm tra toàn bộ danh sách máy chủ Anisette với Apple nhưng tất cả đều đang sập hoặc bị lỗi cấp phép.",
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

        AnisetteSmartScanner.sanitizeAnisetteRotationFlagIfNeeded()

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
            ? "Apple đã cấp phép trực tiếp cho tài khoản SideStore"
            : "Đã xác thực hoạt động tốt với máy chủ Apple"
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

            AnisetteSmartScanner.sanitizeAnisetteRotationFlagIfNeeded()

            let defaults = UserDefaults.standard
            if defaults.useOnDeviceAnisette || AppManager.shared.isActivelyManagingAnyApp {
                return
            }

            let currentURLString = AnisetteSmartScanner.currentConfiguredURL
            let currentInfo = await AnisetteSmartScanner.resolveServerDisplayInfo(for: currentURLString)

            let initialProbe = await AnisetteSmartScanner.probeServer(
                name: currentInfo.name,
                address: currentURLString,
                timeout: 7.5,
                verifyWithApple: true
            )

            let currentWasBlockedByApple: Bool
            let failureDetail: String?

            switch initialProbe
            {
            case .healthy(let ok) where ok.appleVerified:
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

            // Đảm bảo người dùng chưa tự đổi sang máy chủ khác hoặc bật On-Device trong lúc quét ngầm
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
                    AnisetteSmartScanner.applyServerURL(bestServer.address)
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
            statusBox.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -13),

            statusIconView.leadingAnchor.constraint(equalTo: statusBox.leadingAnchor, constant: 10),
            statusIconView.topAnchor.constraint(equalTo: statusBox.topAnchor, constant: 10),
            statusIconView.widthAnchor.constraint(equalToConstant: 16),
            statusIconView.heightAnchor.constraint(equalToConstant: 16),

            statusLabel.leadingAnchor.constraint(equalTo: statusIconView.trailingAnchor, constant: 8),
            statusLabel.trailingAnchor.constraint(equalTo: statusBox.trailingAnchor, constant: -10),
            statusLabel.topAnchor.constraint(equalTo: statusBox.topAnchor, constant: 9),
            statusLabel.bottomAnchor.constraint(equalTo: statusBox.bottomAnchor, constant: -9)
        ])

        pillView.setContentCompressionResistancePriority(.required, for: .horizontal)
        pillLabel.setContentCompressionResistancePriority(.required, for: .horizontal)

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

        let sectionStack = UIStackView()
        sectionStack.translatesAutoresizingMaskIntoConstraints = false
        sectionStack.axis = .vertical
        sectionStack.spacing = 10

        let header = makeSectionHeader(
            title: "PHÁC ĐỒ XỬ LÝ TỪ BÁC SĨ HỆ THỐNG",
            icon: "cross.vial.fill",
            accentColor: DiagnosticCSSTheme.magenta
        )

        remediationContainer.translatesAutoresizingMaskIntoConstraints = false
        remediationContainer.backgroundColor = DiagnosticCSSTheme.white
        remediationContainer.layer.cornerRadius = DiagnosticCSSTheme.cornerRadius
        remediationContainer.layer.borderWidth = 1.2
        remediationContainer.layer.borderColor = DiagnosticCSSTheme.magenta.withAlphaComponent(0.32).cgColor
        remediationContainer.layer.shadowColor = DiagnosticCSSTheme.magenta.cgColor
        remediationContainer.layer.shadowOffset = CGSize(width: 0, height: 5)
        remediationContainer.layer.shadowRadius = 12
        remediationContainer.layer.shadowOpacity = 0.12

        remediationTextLabel.translatesAutoresizingMaskIntoConstraints = false
        remediationTextLabel.numberOfLines = 0
        remediationTextLabel.font = UIFont.systemFont(ofSize: 13.5, weight: .medium)
        remediationTextLabel.textColor = DiagnosticCSSTheme.slateText
        remediationContainer.addSubview(remediationTextLabel)

        sectionStack.addArrangedSubview(header)
        sectionStack.addArrangedSubview(remediationContainer)
        remediationSectionWrapper.addSubview(sectionStack)

        NSLayoutConstraint.activate([
            remediationTextLabel.topAnchor.constraint(equalTo: remediationContainer.topAnchor, constant: 14),
            remediationTextLabel.leadingAnchor.constraint(equalTo: remediationContainer.leadingAnchor, constant: 14),
            remediationTextLabel.trailingAnchor.constraint(equalTo: remediationContainer.trailingAnchor, constant: -14),
            remediationTextLabel.bottomAnchor.constraint(equalTo: remediationContainer.bottomAnchor, constant: -14),

            sectionStack.topAnchor.constraint(equalTo: remediationSectionWrapper.topAnchor),
            sectionStack.leadingAnchor.constraint(equalTo: remediationSectionWrapper.leadingAnchor),
            sectionStack.trailingAnchor.constraint(equalTo: remediationSectionWrapper.trailingAnchor),
            sectionStack.bottomAnchor.constraint(equalTo: remediationSectionWrapper.bottomAnchor)
        ])

        contentStack.addArrangedSubview(remediationSectionWrapper)
    }

    private func updateStep(_ index: Int, state: CheckState)
    {
        guard index >= 0 && index < stepCards.count else { return }
        let card = stepCards[index]
        let stCfg = UIImage.SymbolConfiguration(pointSize: 14, weight: .bold)

        switch state
        {
        case .idle:
            card.spinner.stopAnimating()
            card.symbolImageView.isHidden = false
            card.container.layer.borderColor = DiagnosticCSSTheme.border.cgColor

            card.pillView.backgroundColor = DiagnosticCSSTheme.light
            card.pillView.layer.borderColor = DiagnosticCSSTheme.innerBorder.cgColor
            card.pillLabel.text = "Chờ khám"
            card.pillLabel.textColor = DiagnosticCSSTheme.blue

            card.statusBox.backgroundColor = DiagnosticCSSTheme.light
            card.statusBox.layer.borderColor = DiagnosticCSSTheme.innerBorder.cgColor
            card.statusIconView.image = UIImage(systemName: "circle.dashed", withConfiguration: stCfg)
            card.statusIconView.tintColor = DiagnosticCSSTheme.blue.withAlphaComponent(0.6)
            card.statusLabel.text = "Nhấn nút Khám bệnh ở trên để bắt đầu kiểm tra."
            card.statusLabel.textColor = DiagnosticCSSTheme.slateText

        case .running(let msg):
            card.symbolImageView.isHidden = true
            card.spinner.startAnimating()
            card.container.layer.borderColor = card.accentColor.withAlphaComponent(0.55).cgColor

            card.pillView.backgroundColor = card.accentColor.withAlphaComponent(0.12)
            card.pillView.layer.borderColor = card.accentColor.withAlphaComponent(0.35).cgColor
            card.pillLabel.text = "Đang khám..."
            card.pillLabel.textColor = card.accentColor

            card.statusBox.backgroundColor = card.accentColor.withAlphaComponent(0.06)
            card.statusBox.layer.borderColor = card.accentColor.withAlphaComponent(0.25).cgColor
            card.statusIconView.image = UIImage(systemName: "hourglass", withConfiguration: stCfg)
            card.statusIconView.tintColor = card.accentColor
            card.statusLabel.text = msg
            card.statusLabel.textColor = DiagnosticCSSTheme.slateText

        case .success(let msg):
            card.spinner.stopAnimating()
            card.symbolImageView.isHidden = false
            card.container.layer.borderColor = DiagnosticCSSTheme.green.withAlphaComponent(0.45).cgColor

            card.pillView.backgroundColor = DiagnosticCSSTheme.green.withAlphaComponent(0.12)
            card.pillView.layer.borderColor = DiagnosticCSSTheme.green.withAlphaComponent(0.35).cgColor
            card.pillLabel.text = "Tốt"
            card.pillLabel.textColor = DiagnosticCSSTheme.green

            card.statusBox.backgroundColor = DiagnosticCSSTheme.green.withAlphaComponent(0.07)
            card.statusBox.layer.borderColor = DiagnosticCSSTheme.green.withAlphaComponent(0.28).cgColor
            card.statusIconView.image = UIImage(systemName: "checkmark.circle.fill", withConfiguration: stCfg)
            card.statusIconView.tintColor = DiagnosticCSSTheme.green
            card.statusLabel.text = msg
            card.statusLabel.textColor = DiagnosticCSSTheme.slateText

        case .warning(let msg):
            card.spinner.stopAnimating()
            card.symbolImageView.isHidden = false
            card.container.layer.borderColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.50).cgColor

            card.pillView.backgroundColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.14)
            card.pillView.layer.borderColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.38).cgColor
            card.pillLabel.text = "Lưu ý"
            card.pillLabel.textColor = DiagnosticCSSTheme.orange

            card.statusBox.backgroundColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.08)
            card.statusBox.layer.borderColor = DiagnosticCSSTheme.orange.withAlphaComponent(0.30).cgColor
            card.statusIconView.image = UIImage(systemName: "exclamationmark.triangle.fill", withConfiguration: stCfg)
            card.statusIconView.tintColor = DiagnosticCSSTheme.orange
            card.statusLabel.text = msg
            card.statusLabel.textColor = DiagnosticCSSTheme.slateText

        case .failure(let msg):
            card.spinner.stopAnimating()
            card.symbolImageView.isHidden = false
            card.container.layer.borderColor = DiagnosticCSSTheme.red.withAlphaComponent(0.55).cgColor

            card.pillView.backgroundColor = DiagnosticCSSTheme.red.withAlphaComponent(0.13)
            card.pillView.layer.borderColor = DiagnosticCSSTheme.red.withAlphaComponent(0.38).cgColor
            card.pillLabel.text = "Lỗi"
            card.pillLabel.textColor = DiagnosticCSSTheme.red

            card.statusBox.backgroundColor = DiagnosticCSSTheme.red.withAlphaComponent(0.08)
            card.statusBox.layer.borderColor = DiagnosticCSSTheme.red.withAlphaComponent(0.30).cgColor
            card.statusIconView.image = UIImage(systemName: "xmark.octagon.fill", withConfiguration: stCfg)
            card.statusIconView.tintColor = DiagnosticCSSTheme.red
            card.statusLabel.text = msg
            card.statusLabel.textColor = DiagnosticCSSTheme.slateText
        }
    }

    private func resetAllStepsToIdle()
    {
        for i in 0..<stepCards.count {
            updateStep(i, state: .idle)
        }
        remediationSectionWrapper.isHidden = true
    }

    private func detectVPNTunnelAndNetwork() -> (hasVPNTunnel: Bool, tunnelInterface: String?, localIP: String?)
    {
        var addressList: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&addressList) == 0, let firstAddr = addressList else {
            return (false, nil, nil)
        }
        defer { freeifaddrs(addressList) }

        var hasVPN = false
        var vpnName: String? = nil
        var wifiIP: String? = nil

        var ptr: UnsafeMutablePointer<ifaddrs>? = firstAddr
        while let current = ptr {
            let interface = current.pointee
            let flags = Int32(interface.ifa_flags)
            let isUp = (flags & IFF_UP) != 0 && (flags & IFF_RUNNING) != 0
            let name = String(cString: interface.ifa_name)

            if isUp, let addr = interface.ifa_addr {
                let family = addr.pointee.sa_family
                if family == UInt8(AF_INET) || family == UInt8(AF_INET6) {
                    var hostBuffer = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                    let sockLen = (family == UInt8(AF_INET))
                        ? socklen_t(MemoryLayout<sockaddr_in>.size)
                        : socklen_t(MemoryLayout<sockaddr_in6>.size)

                    if getnameinfo(addr, sockLen, &hostBuffer, socklen_t(hostBuffer.count), nil, 0, NI_NUMERICHOST) == 0 {
                        let ipString = String(cString: hostBuffer)

                        if name.hasPrefix("utun") || name.hasPrefix("ppp") || name.hasPrefix("ipsec") || name.hasPrefix("tun") || name.hasPrefix("tap") {
                            if ipString.hasPrefix("10.7.") || ipString.hasPrefix("fd00:") || family == UInt8(AF_INET) {
                                hasVPN = true
                                vpnName = "\(name) (\(ipString))"
                            } else if !hasVPN {
                                hasVPN = true
                                vpnName = name
                            }
                        } else if name == "en0" && family == UInt8(AF_INET) {
                            wifiIP = ipString
                        }
                    }
                }
            }
            ptr = interface.ifa_next
        }

        return (hasVPN, vpnName, wifiIP)
    }

    private func updateNetworkBadge()
    {
        let netInfo = detectVPNTunnelAndNetwork()
        if netInfo.hasVPNTunnel, let tun = netInfo.tunnelInterface {
            networkBadgeLabel.text = "🟢 VPN: Đang bật (\(tun))"
        } else if let ip = netInfo.localIP {
            networkBadgeLabel.text = "🟡 Wi-Fi (\(ip)) • LocalDevVPN: Đang tắt"
        } else {
            networkBadgeLabel.text = "⚪ Sẵn sàng chẩn đoán hệ thống"
        }
    }

    @objc private func handleStartButtonTouchDown()
    {
        UIView.animate(withDuration: 0.12) {
            self.startButton.transform = CGAffineTransform(scaleX: 0.97, y: 0.97)
        }
    }

    @objc private func handleStartButtonTouchUp()
    {
        UIView.animate(withDuration: 0.15) {
            self.startButton.transform = .identity
        }
    }

    @objc private func handleStartButtonTapped()
    {
        UIView.animate(withDuration: 0.15) {
            self.startButton.transform = .identity
        }
        guard !isRunningDiagnostic else { return }
        runFullSystemDiagnostic()
    }

    private func runFullSystemDiagnostic()
    {
        isRunningDiagnostic = true
        startButton.isEnabled = false
        startButton.alpha = 0.72
        startButton.setTitle("  ⏳ ĐANG KHÁM BỆNH HỆ THỐNG...  ", for: .normal)
        remediationSectionWrapper.isHidden = true

        Task { @MainActor [weak self] in
            guard let self else { return }
            AnisetteSmartScanner.sanitizeAnisetteRotationFlagIfNeeded()
            updateNetworkBadge()

            var advices: [String] = []

            // BƯỚC 1: Kiểm tra LocalDevVPN
            updateStep(0, state: .running("Đang kiểm tra kết nối LocalDevVPN / StosVPN..."))
            try? await Task.sleep(nanoseconds: 250_000_000)

            let netInfo = detectVPNTunnelAndNetwork()
            if netInfo.hasVPNTunnel {
                let tunLabel = netInfo.tunnelInterface ?? "utun"
                updateStep(0, state: .success("LocalDevVPN / StosVPN đang hoạt động tốt (\(tunLabel))."))
            } else {
                updateStep(0, state: .failure("Chưa bật LocalDevVPN / StosVPN! Thiết bị cần bật VPN nội bộ để Làm mới hoặc Cài đặt ứng dụng."))
                advices.append("• [Mục 1 - LocalDevVPN]: Mở ứng dụng StosVPN hoặc LocalDevVPN lên và gạt nút Bật (Connect) trước khi nhấn Làm mới ứng dụng.")
            }

            // BƯỚC 2: Kiểm tra File Pairing & Minimuxer
            updateStep(1, state: .running("Đang kiểm tra tệp ghép đôi (Pairing File) & đường truyền Minimuxer..."))
            try? await Task.sleep(nanoseconds: 250_000_000)

            let step2Advice = await evaluateMinimuxerAndPairingStep()
            if let step2Advice {
                advices.append(step2Advice)
            }

            // BƯỚC 3: Kiểm tra Máy chủ Anisette (kèm tự động dò máy chủ dự phòng nếu lỗi)
            updateStep(2, state: .running("Đang kiểm tra máy chủ Anisette trực tiếp với cổng xác thực Apple..."))
            let step3Advice = await evaluateAnisetteStep()
            if let step3Advice {
                advices.append(step3Advice)
            }

            // BƯỚC 4, 5, 6: Kiểm tra dữ liệu CoreData (Chứng chỉ, Đồng bộ App, Chuẩn Gộp ID Mở rộng)
            updateStep(3, state: .running("Đang kiểm tra Chứng chỉ phát triển (Certificate)..."))
            updateStep(4, state: .running("Đang đối chiếu đồng bộ Chứng chỉ các ứng dụng đang cài..."))
            updateStep(5, state: .running("Đang kiểm tra chuẩn Gộp ID Mở rộng (App Extensions)..."))
            try? await Task.sleep(nanoseconds: 250_000_000)

            let coreDataAdvices = evaluateCoreDataAppsAndCertificatesSteps()
            advices.append(contentsOf: coreDataAdvices)

            presentRemediationSummary(advices: advices)

            isRunningDiagnostic = false
            startButton.isEnabled = true
            startButton.alpha = 1.0
            startButton.setTitle("  🔄 KHÁM LẠI HỆ THỐNG  ", for: .normal)
            updateNetworkBadge()
        }
    }

    private func evaluateMinimuxerAndPairingStep() async -> String?
    {
        let fm = FileManager.default
        let docDir = fm.urls(for: .documentDirectory, in: .userDomainMask).first
        let candidateFileNames = [
            "ALTPairingFile.mobiledevicepairing",
            "SideStore.mobiledevicepairing",
            "pairingFile.plist"
        ]

        var foundPairingOnDisk = false
        if let docDir {
            for fileName in candidateFileNames {
                let path = docDir.appendingPathComponent(fileName).path
                if fm.fileExists(atPath: path) {
                    foundPairingOnDisk = true
                    break
                }
            }
            if !foundPairingOnDisk, let items = try? fm.contentsOfDirectory(atPath: docDir.path) {
                foundPairingOnDisk = items.contains {
                    let lower = $0.lowercased()
                    return lower.hasSuffix(".mobiledevicepairing") || (lower.contains("pairing") && lower.hasSuffix(".plist"))
                }
            }
        }

        let muxReady = Minimuxer.ready()
        if muxReady {
            do {
                _ = try fetchUDID()
                updateStep(1, state: .success("Đường truyền ngầm Minimuxer & File Pairing hợp lệ, giao tiếp thiết bị thông suốt."))
                return nil
            } catch {
                let netInfo = detectVPNTunnelAndNetwork()
                if !netInfo.hasVPNTunnel {
                    updateStep(1, state: .warning("Đã nạp File Pairing nhưng chưa thể kết nối thiết bị do LocalDevVPN đang tắt."))
                    return nil
                } else {
                    updateStep(1, state: .failure("Không thể giao tiếp với thiết bị qua File Pairing (\(error.localizedDescription))."))
                    return "• [Mục 2 - File Pairing]: Tệp ghép đôi có thể đã hết hiệu lực (do cập nhật iOS hoặc đặt lại cài đặt mạng). Hãy tạo lại tệp idevice_pair trên máy tính và nạp lại vào Cài đặt SideStore."
                }
            }
        } else if foundPairingOnDisk {
            updateStep(1, state: .warning("Đã tìm thấy File Pairing trong bộ nhớ nhưng phiên Minimuxer chưa sẵn sàng (hãy bật VPN và mở lại ứng dụng nếu cần)."))
            return "• [Mục 2 - Đường truyền ngầm]: Hãy bật StosVPN / LocalDevVPN rồi đóng hẳn SideStore mở lại để khởi tạo đường truyền Minimuxer."
        } else {
            updateStep(1, state: .failure("Chưa tìm thấy tệp ghép đôi (Pairing File)! Không thể cài đặt hoặc làm mới ứng dụng nếu thiếu tệp này."))
            return "• [Mục 2 - Thiếu File Pairing]: Kết nối iPhone/iPad với máy tính, dùng công cụ idevice_pair xuất tệp ghép đôi và nạp vào mục Cài đặt của SideStore."
        }
    }

    private func evaluateAnisetteStep() async -> String?
    {
        if UserDefaults.standard.useOnDeviceAnisette {
            updateStep(2, state: .success("Đang bật chế độ Anisette trực tiếp trên thiết bị (On-Device Anisette)."))
            return nil
        }

        let currentURL = AnisetteSmartScanner.currentConfiguredURL
        let serverInfo = await AnisetteSmartScanner.resolveServerDisplayInfo(for: currentURL)

        let probe = await AnisetteSmartScanner.probeServer(
            name: serverInfo.name,
            address: currentURL,
            timeout: 7.5,
            verifyWithApple: true
        )

        switch probe
        {
        case .healthy(let ok) where ok.appleVerified:
            let modeBadge = ok.isPureV1 ? "V1" : "V3"
            let authBadge = ok.verifiedViaInstalledAccount ? "Đã xác thực cùng ID SideStore" : "Apple xác nhận OK"
            updateStep(2, state: .success("Máy chủ \(serverInfo.displayLabel) [\(modeBadge)] hoạt động hoàn hảo (\(authBadge) • \(ok.latencyMs)ms)."))
            return nil

        case .offline:
            updateStep(2, state: .failure("Thiết bị đang mất kết nối mạng Internet nên không thể kết nối máy chủ Anisette & Apple."))
            return "• [Mục 3 - Mạng Internet]: Kiểm tra lại kết nối Wi-Fi / 4G của thiết bị (lưu ý một số cấu hình VPN sai có thể làm mất mạng Internet)."

        case .blockedByApple(_, let detail), .unhealthy(reason: let detail):
            updateStep(2, state: .running("Máy chủ \(serverInfo.host) gặp lỗi, đang tự động dò máy chủ thay thế tốt nhất với Apple..."))

            let alternatives = await AnisetteSmartScanner.scanHealthyAlternatives(
                excluding: currentURL,
                maxVerifiedToFind: 2
            ) { [weak self] progressText in
                self?.updateStep(2, state: .running(progressText))
            }

            let reasonSuffix = (detail?.isEmpty == false) ? " (\(detail!))" : ""

            if let best = alternatives.first {
                AnisetteSmartScanner.applyServerURL(best.address)
                (self.tabBarController as? TabBarController)?.refreshVisibleSettingsTabIfNeeded()

                let modeBadge = best.isPureV1 ? "V1" : "V3"
                updateStep(
                    2,
                    state: .success("Máy chủ cũ (\(serverInfo.host)) bị lỗi\(reasonSuffix) → Bác Sĩ Hệ Thống đã tự động chuyển sang máy chủ tốt nhất: \(best.displayLabel) [\(modeBadge) • \(best.latencyMs)ms]!")
                )
                return nil
            } else {
                updateStep(
                    2,
                    state: .failure("Máy chủ \(serverInfo.displayLabel) gặp lỗi\(reasonSuffix) và chưa tìm được máy chủ dự phòng khả dụng.")
                )
                return "• [Mục 3 - Máy chủ Anisette]: Vào tab Cài đặt → Máy chủ Anisette để cập nhật danh sách máy chủ mới hoặc thử bật chế độ On-Device Anisette."
            }

        case .healthy(let unverified):
            updateStep(
                2,
                state: .warning("Máy chủ \(serverInfo.displayLabel) có phản hồi (\(unverified.latencyMs)ms) nhưng cổng xác thực Apple chưa xác nhận hoàn toàn.")
            )
            return "• [Mục 3 - Máy chủ Anisette]: Nếu gặp lỗi khi Làm mới ứng dụng, hãy đổi sang một máy chủ chuẩn V3 khác trong phần Cài đặt."
        }
    }

    private func evaluateCoreDataAppsAndCertificatesSteps() -> [String]
    {
        var advices: [String] = []

        guard DatabaseManager.shared.isStarted else {
            updateStep(3, state: .warning("Cơ sở dữ liệu đang khởi tạo, vui lòng thử khám lại sau giây lát."))
            updateStep(4, state: .warning("Chưa thể đọc danh sách ứng dụng đang cài."))
            updateStep(5, state: .warning("Chưa thể kiểm tra chuẩn ID Mở rộng."))
            return advices
        }

        let context = DatabaseManager.shared.viewContext
        var step4Advice: String? = nil
        var step5Advice: String? = nil
        var step6Advice: String? = nil

        context.performAndWait {
            let activeTeam = DatabaseManager.shared.activeTeam(in: context)
            let activeAccount = DatabaseManager.shared.activeAccount(in: context)

            let appFetch = InstalledApp.fetchRequest() as! NSFetchRequest<InstalledApp>
            appFetch.predicate = NSPredicate(format: "isActive == YES")
            let installedApps = (try? context.fetch(appFetch)) ?? []

            // --- BƯỚC 4: Chứng chỉ gốc ---
            if let team = activeTeam {
                if let cert = team.activeCertificate {
                    let serial = cert.serialNumber
                    updateStep(
                        3,
                        state: .success("Tài khoản \"\(team.name)\" đã có Chứng chỉ phát triển hợp lệ (Serial: \(serial.isEmpty ? "OK" : serial)).")
                    )
                } else {
                    updateStep(
                        3,
                        state: .warning("Đã đăng nhập Team \"\(team.name)\" nhưng chưa lưu Chứng chỉ cục bộ (hệ thống sẽ tự cấp khi Làm mới ứng dụng).")
                    )
                }
            } else if let account = activeAccount {
                updateStep(
                    3,
                    state: .warning("Đã đăng nhập Apple ID (\(account.appleID)) nhưng chưa kích hoạt Team phát triển.")
                )
                step4Advice = "• [Mục 4 - Tài khoản Apple]: Vào tab Cài đặt → Tài khoản Apple và đăng nhập lại hoặc nhấn Làm mới ứng dụng để kích hoạt Team."
            } else {
                updateStep(
                    3,
                    state: .failure("Chưa đăng nhập tài khoản Apple ID trong Cài đặt SideStore!")
                )
                step4Advice = "• [Mục 4 - Đăng nhập Apple ID]: Mở tab Cài đặt → Đăng nhập tài khoản Apple ID để có thể cài đặt và gia hạn ứng dụng."
            }

            // --- BƯỚC 5: Đồng bộ Chứng chỉ các App đang cài ---
            if installedApps.isEmpty {
                updateStep(4, state: .warning("Chưa tìm thấy ứng dụng nào đang cài đặt trong danh sách quản lý."))
            } else {
                let now = Date()
                var expiredNames: [String] = []
                var mismatchedSerialNames: [String] = []
                let teamSerial = activeTeam?.activeCertificate?.serialNumber

                for app in installedApps {
                    if app.expirationDate <= now {
                        expiredNames.append(app.name)
                    }
                    if let teamSerial, !teamSerial.isEmpty,
                       let appSerial = app.certificateSerialNumber, !appSerial.isEmpty,
                       appSerial != teamSerial {
                        mismatchedSerialNames.append(app.name)
                    }
                }

                if !expiredNames.isEmpty {
                    let listText = expiredNames.joined(separator: ", ")
                    updateStep(
                        4,
                        state: .failure("Có \(expiredNames.count) ứng dụng đã hết hạn chứng chỉ 7 ngày: \(listText).")
                    )
                    step5Advice = "• [Mục 5 - Ứng dụng hết hạn]: Mở tab Ứng dụng và nhấn \"Làm mới tất cả\" (Refresh All) khi đang bật LocalDevVPN."
                } else if !mismatchedSerialNames.isEmpty {
                    let listText = mismatchedSerialNames.joined(separator: ", ")
                    updateStep(
                        4,
                        state: .warning("Có \(mismatchedSerialNames.count) ứng dụng khác Serial chứng chỉ hiện tại (\(listText)). Nên Làm mới đồng bộ.")
                    )
                    step5Advice = "• [Mục 5 - Đồng bộ Chứng chỉ]: Nhấn Làm mới cho (\(listText)) trong tab Ứng dụng để đồng bộ về cùng 1 Chứng chỉ phát triển."
                } else {
                    updateStep(
                        4,
                        state: .success("Tất cả \(installedApps.count) ứng dụng đang cài đều còn hạn sử dụng và đồng bộ tốt với Chứng chỉ hiện tại.")
                    )
                }
            }

            // --- BƯỚC 6: Kiểm tra App ID & Chuẩn Gộp Mở rộng (App Extensions) ---
            var totalExtensionCount = 0
            for app in installedApps {
                totalExtensionCount += app.appExtensions.count
            }

            let totalActiveAppIDSlots = installedApps.count + totalExtensionCount
            if let team = activeTeam, team.type == .free {
                if totalActiveAppIDSlots > 10 {
                    updateStep(
                        5,
                        state: .warning("Đang dùng \(totalActiveAppIDSlots)/10 suất App ID miễn phí (\(installedApps.count) App chính + \(totalExtensionCount) Tiện ích mở rộng).")
                    )
                    step6Advice = "• [Mục 6 - Tối ưu App ID]: Tài khoản Apple miễn phí giới hạn tối đa 10 App ID mỗi 7 ngày. Khi cài IPA mới có nhiều tiện ích con, hãy chọn \"Remove App Extensions\" (Gỡ bỏ tiện ích mở rộng) để tiết kiệm suất App ID."
                } else {
                    updateStep(
                        5,
                        state: .success("Đang sử dụng \(totalActiveAppIDSlots)/10 suất App ID miễn phí (\(installedApps.count) App chính, \(totalExtensionCount) Tiện ích mở rộng). Tối ưu tốt để Làm mới!")
                    )
                }
            } else {
                updateStep(
                    5,
                    state: .success("Quản lý \(installedApps.count) ứng dụng & \(totalExtensionCount) tiện ích mở rộng ổn định, đạt chuẩn tối ưu Làm mới.")
                )
            }
        }

        if let step4Advice { advices.append(step4Advice) }
        if let step5Advice { advices.append(step5Advice) }
        if let step6Advice { advices.append(step6Advice) }

        return advices
    }

    private func presentRemediationSummary(advices: [String])
    {
        remediationSectionWrapper.isHidden = false

        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 4.5
        paragraph.paragraphSpacing = 8.0

        if advices.isEmpty {
            remediationContainer.layer.borderColor = DiagnosticCSSTheme.green.withAlphaComponent(0.45).cgColor
            remediationContainer.layer.shadowColor = DiagnosticCSSTheme.green.cgColor

            let summary = "✅ Tuyệt vời! Cả 6 hạng mục hệ thống (LocalDevVPN, File Pairing, Máy chủ Anisette đã xác thực cùng Apple, Chứng chỉ gốc, Đồng bộ ứng dụng và Chuẩn App ID) đều hoạt động hoàn hảo.\nBạn có thể yên tâm Cài đặt IPA hoặc nhấn Làm mới ứng dụng ngay bây giờ!"
            remediationTextLabel.attributedText = NSAttributedString(
                string: summary,
                attributes: [
                    .font: UIFont.systemFont(ofSize: 13.5, weight: .bold),
                    .foregroundColor: DiagnosticCSSTheme.green,
                    .paragraphStyle: paragraph
                ]
            )
        } else {
            remediationContainer.layer.borderColor = DiagnosticCSSTheme.magenta.withAlphaComponent(0.38).cgColor
            remediationContainer.layer.shadowColor = DiagnosticCSSTheme.magenta.cgColor

            let fullText = advices.joined(separator: "\n")
            remediationTextLabel.attributedText = NSAttributedString(
                string: fullText,
                attributes: [
                    .font: UIFont.systemFont(ofSize: 13.5, weight: .semibold),
                    .foregroundColor: DiagnosticCSSTheme.slateText,
                    .paragraphStyle: paragraph
                ]
            )
        }
    }
}
