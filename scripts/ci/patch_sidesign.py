
#!/usr/bin/env python3
"""Apply SideSign sign-in & refresh fixes inside Dependencies/SideSign."""

from pathlib import Path
import re
import sys

ROOT = Path("Dependencies/SideSign/Sources")

SIGN_IN_FAILOVER_SWIFT = r'''//
//  SignInFailover.swift
//  SideSign
//

import Foundation
import AnisetteKit

public struct SignInClient: Sendable, Equatable, Hashable {
    public let clientInfo: String
    public let userAgent: String

    public init(clientInfo: String, userAgent: String) {
        self.clientInfo = Self.normalize(clientInfo.trimmingCharacters(in: .whitespacesAndNewlines))
        self.userAgent = userAgent.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public static let currentMac = SignInClient(
        clientInfo: Constants.Anisette.defaultClientInfo,
        userAgent: Constants.Anisette.defaultUserAgent
    )

    public static func normalize(_ clientInfo: String) -> String {
        clientInfo.replacingOccurrences(of: "<macOS;", with: "<Mac OS X;")
    }

    public var namesMac: Bool { clientInfo.contains("<Mac OS X;") }

    public var usesAndroidADI: Bool {
        let stock = ["<MacBookPro13,2> <Mac OS X;13.1;22C65>", "<MacBookPro15,1> <Mac OS X;10.15.2;19C57>"]
        return clientInfo.contains("<Android;") || stock.contains { clientInfo.hasPrefix($0) }
    }

    public static func advertised(by server: URL) async throws -> SignInClient {
        let base = server.absoluteString.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let url = URL(string: "\(base)/v3/client_info") else { throw AnisetteError.invalidURL }

        var request = URLRequest(url: url)
        request.timeoutInterval = 8
        request.cachePolicy = .reloadIgnoringLocalCacheData

        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? -1
        guard status == 200 else {
            throw AnisetteError.badServerResponse(statusCode: status, payload: server.host ?? base)
        }
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let info = json["client_info"] as? String, !info.isEmpty else {
            throw AnisetteError.invalidAnisetteData
        }
        let agent = json["user_agent"] as? String ?? ""
        return SignInClient(
            clientInfo: info,
            userAgent: agent.isEmpty ? Constants.Anisette.defaultUserAgent : agent
        )
    }
}

public enum SignInFailure: Sendable, Equatable {
    case identityMismatch
    case identityRefused
    case serviceUnavailable
    case stop
    case other

    public static func classify(_ error: Error) -> SignInFailure {
        if error is CancellationError { return .stop }

        if let error = error as? ServerError {
            guard case .underlyingError(let code, _) = error else { return .other }
            switch code {
            case -29004:                                            return .identityMismatch
            case -80045, -80046, -23782, -22410:                    return .identityRefused
            case HTTPStatusCodes.serviceUnavailable:                return .serviceUnavailable
            case HTTPStatusCodes.tooManyRequests,
                 -20970,
                 GrandSlamAuthErrorCodes.rateLimited,
                 GrandSlamAuthErrorCodes.tooManyAttempts,
                 GrandSlamAuthErrorCodes.tooManyCodesRequested:     return .stop
            default:                                                return .other
            }
        }

        if let error = error as? DeveloperPortalError {
            if case .authenticationHandshakeFailed = error { return .other }
            return .stop
        }

        if let error = error as? AnisetteKit.AnisetteError,
           case .httpError(let status, _) = error, status == HTTPStatusCodes.tooManyRequests {
            return .stop
        }
        return .other
    }
}

public struct SignInAttempt: Sendable {
    public let server: URL
    public let client: SignInClient
    public let number: Int
    public let reusesSavedIdentity: Bool
    public let sendsSetUpSerial: Bool
}

public enum SignInFailover {
    public static let identitiesPerServer = 20
    public static let setUpSerial = "C02000000000"
    public static let refusalsWithSetUpSerial = 2

    public static let defaultClients: @Sendable (SignInClient) -> [SignInClient] = { advertised in
        guard advertised.namesMac, advertised != .currentMac else { return [advertised] }
        return [.currentMac, advertised]
    }

    public static func run<Value>(
        servers: [URL],
        saved: (server: URL, client: SignInClient)? = nil,
        advertisedClient: (URL) async throws -> SignInClient = SignInClient.advertised(by:),
        clients: @Sendable (SignInClient) -> [SignInClient] = defaultClients,
        log: @Sendable (String) -> Void = { _ in },
        attempt: (SignInAttempt) async throws -> Value
    ) async throws -> Value {
        var lastError: Error = AnisetteError.noServersConfigured
        var refusals: [SignInClient: Int] = [:]
        var number = 0
        var mismatches = 0
        var refusedWithSerial = 0

        var ordered = servers
        if let saved, let index = ordered.firstIndex(of: saved.server) {
            ordered.insert(ordered.remove(at: index), at: 0)
        }

        for server in ordered {
            guard mismatches < 2 * identitiesPerServer else { break }
            try Task.checkCancellation()

            let serverClient: SignInClient
            do {
                serverClient = try await advertisedClient(server)
                if serverClient.usesAndroidADI {
                    throw AnisetteError.providerNotReady("\(server.host ?? "server") uses Android ADI")
                }
            } catch {
                log("[SignInFailover] Skipping \(server.absoluteString): \(error.localizedDescription)")
                if number == 0 { lastError = error }
                continue
            }

            var candidates = clients(serverClient)
            let savedClient = saved.flatMap { $0.server == server ? $0.client : nil }
            if let savedClient, let index = candidates.firstIndex(of: savedClient) {
                candidates.insert(candidates.remove(at: index), at: 0)
            }

            let share = servers.count > 1 ? identitiesPerServer : 2 * identitiesPerServer
            let limit = min(2 * identitiesPerServer, mismatches + share)

            nextClient: for client in candidates {
                while refusals[client, default: 0] < 2 {
                    try Task.checkCancellation()
                    number += 1
                    let current = SignInAttempt(
                        server: server,
                        client: client,
                        number: number,
                        reusesSavedIdentity: number == 1 && client == savedClient,
                        sendsSetUpSerial: refusedWithSerial < refusalsWithSetUpSerial
                    )
                    log("[SignInFailover] Attempt \(number): \(server.absoluteString) as \(client.clientInfo)")

                    do {
                        return try await attempt(current)
                    } catch {
                        lastError = error
                        let failure = SignInFailure.classify(error)
                        log("[SignInFailover] Attempt \(number) failed (\(failure)): \(error.localizedDescription)")

                        switch failure {
                        case .stop:
                            throw error
                        case .identityMismatch:
                            mismatches += 1
                            if current.sendsSetUpSerial && !current.reusesSavedIdentity { refusedWithSerial += 1 }
                            if mismatches >= limit { break nextClient }
                            continue
                        case .serviceUnavailable:
                            refusals[client, default: 0] += 1
                            continue nextClient
                        case .identityRefused, .other:
                            if current.reusesSavedIdentity { continue }
                            if current.sendsSetUpSerial, refusedSetUp(error) {
                                refusedWithSerial = refusalsWithSetUpSerial
                                continue
                            }
                            continue nextClient
                        }
                    }
                }
            }
        }
        throw lastError
    }

    private static func refusedSetUp(_ error: Error) -> Bool {
        guard let error = error as? AnisetteKit.AnisetteError else { return false }
        switch error {
        case .httpError(let status, _): return (400..<500).contains(status)
        case .invalidResponse:          return true
        default:                        return false
        }
    }
}
'''


def patch_file(rel_path: str, transform) -> None:
    path = ROOT / rel_path
    if not path.is_file():
        sys.exit(f"[patch_sidesign] Missing file: {path}")
    original = path.read_text(encoding="utf-8")
    updated = transform(original)
    if updated != original:
        path.write_text(updated, encoding="utf-8")
        print(f"[patch_sidesign] Patched {path}")
    else:
        print(f"[patch_sidesign] Already patched: {path}")


def patch_constants(src: str) -> str:
    target = '"<MacBookPro18,3> <Mac OS X;26.6;25F84> <com.apple.AuthKit/1 (com.apple.akd/1.0)>"'
    if target not in src:
        src, n = re.subn(
            r"(public static let defaultClientInfo\s*=\s*)AnisetteConstants\.defaultClientInfo",
            rf"\1{target}",
            src,
            count=1,
        )
        if n != 1:
            sys.exit("[patch_sidesign] Could not locate defaultClientInfo in Constants.swift")

    if "clientBundleID" not in src:
        src, n = re.subn(
            r'([ \t]*public static let authApp\s*=\s*"com\.apple\.gs\.xcode\.auth"\n)',
            r'\1        public static let clientBundleID = "com.SideStore.SideStore"\n'
            r'        public static let clientAppName  = "SideStore"\n',
            src,
            count=1,
        )
        if n != 1:
            sys.exit("[patch_sidesign] Could not locate authApp in Constants.swift")
    return src


def patch_authentication(src: str) -> str:
    if 'X-Apple-I-Client-Bundle-Id' not in src:
        headers_pattern = re.compile(
            r'([ \t]*)"Content-Type": "text/x-xml-plist",\s*'
            r'"X-MMe-Client-Info": anisetteData\.clientInfo,\s*'
            r'"Accept": "\*/\*",\s*'
            r'"User-Agent": h\.grandSlam\.userAgent,\s*'
            r'"Connection": "close"\s*'
            r'\]\s*'
            r'headers\.forEach \{ request\.setValue\(\$1, forHTTPHeaderField: \$0\) \}',
            re.MULTILINE,
        )

        def repl_headers(m: re.Match) -> str:
            i = m.group(1)
            outer = i[:-4] if len(i) >= 4 else ""
            return (
                f'{i}"Content-Type": "text/x-xml-plist",\n'
                f'{i}"X-MMe-Client-Info": anisetteData.clientInfo.replacingOccurrences(of: "<macOS;", with: "<Mac OS X;"),\n'
                f'{i}"Accept": "*/*",\n'
                f'{i}"User-Agent": h.grandSlam.userAgent == Constants.GrandSlam.userAgent ? anisetteData.userAgent : h.grandSlam.userAgent,\n'
                f'{i}"Connection": "close"\n'
                f'{outer}]\n'
                f'{outer}headers.forEach {{ request.setValue($1, forHTTPHeaderField: $0) }}\n\n'
                f'{outer}if let operation = requestParameters["o"] as? String, operation == "init" || operation == "complete" {{\n'
                f'{i}request.setValue(Constants.GrandSlam.clientBundleID, forHTTPHeaderField: "X-Apple-I-Client-Bundle-Id")\n'
                f'{i}request.setValue(Constants.GrandSlam.clientAppName, forHTTPHeaderField: "X-Apple-Client-App-Name")\n'
                f'{outer}}}'
            )

        src, n = headers_pattern.subn(repl_headers, src, count=1)
        if n != 1:
            sys.exit("[patch_sidesign] Could not locate GrandSlam headers block in Authentication.swift")

    if "statusCode == HTTPStatusCodes.serviceUnavailable || statusCode == HTTPStatusCodes.tooManyRequests" not in src:
        empty_pattern = re.compile(
            r'([ \t]*)guard !data\.isEmpty else \{\s*'
            r'debugLog\("\[SideSign\] Auth endpoint returned 0 bytes \(HTTP \\\(statusCode\)\)"\)',
            re.MULTILINE,
        )

        def repl_empty(m: re.Match) -> str:
            i = m.group(1)
            return (
                f'{i}if statusCode == HTTPStatusCodes.serviceUnavailable || statusCode == HTTPStatusCodes.tooManyRequests {{\n'
                f'{i}    debugLog("[SideSign] Auth endpoint refused the request (HTTP \\(statusCode))")\n'
                f'{i}    throw ServerError.underlyingError(code: statusCode, message: HTTPStatusCodes.localizedDescription(for: statusCode))\n'
                f'{i}}}\n\n'
                f'{m.group(0)}'
            )

        src, n = empty_pattern.subn(repl_empty, src, count=1)
        if n != 1:
            sys.exit("[patch_sidesign] Could not locate empty-body guard in Authentication.swift")

    return src


def patch_remote_provider(src: str) -> str:
    if "let (data, response) = try await URLSession.shared.data(for: postReq)" in src:
        return src

    pattern = re.compile(
        r"([ \t]*)if let \(data, response\) = try\? await URLSession\.shared\.data\(for: postReq\),\s*"
        r"let httpResp = response as\? HTTPURLResponse, httpResp\.isSuccess,\s*"
        r"let json = try\? JSONSerialization\.jsonObject\(with: data\) as\? \[String: String\] \{\s*"
        r'if let result = json\["result"\], result == "GetHeadersError" \{\s*'
        r'let msg = json\["message"\] \?\? "GetHeadersError"\s*'
        r"throw AnisetteError\.badServerResponse\(statusCode: -1, payload: msg\)\s*"
        r"\}\s*"
        r"return try AnisetteDataResponse\(from: json\)\s*"
        r"\}",
        re.MULTILINE,
    )

    def repl(m: re.Match) -> str:
        i = m.group(1)
        return (
            f"{i}let (data, response) = try await URLSession.shared.data(for: postReq)\n"
            f"{i}guard let httpResp = response as? HTTPURLResponse, httpResp.isSuccess else {{\n"
            f"{i}    let status = (response as? HTTPURLResponse)?.statusCode ?? -1\n"
            f'{i}    throw AnisetteError.badServerResponse(statusCode: status, payload: String(data: data, encoding: .utf8) ?? "")\n'
            f"{i}}}\n"
            f"{i}guard let json = try JSONSerialization.jsonObject(with: data) as? [String: String] else {{\n"
            f"{i}    throw AnisetteError.invalidAnisetteData\n"
            f"{i}}}\n"
            f'{i}if let result = json["result"], result == "GetHeadersError" {{\n'
            f'{i}    let msg = json["message"] ?? "GetHeadersError"\n'
            f"{i}    throw AnisetteError.badServerResponse(statusCode: -1, payload: msg)\n"
            f"{i}}}\n"
            f"{i}return try AnisetteDataResponse(from: json)"
        )

    src, n = pattern.subn(repl, src, count=1)
    if n != 1:
        sys.exit("[patch_sidesign] Could not locate POST /v3 fallback block in RemoteAnisetteDataProvider.swift")
    return src


def write_sign_in_failover() -> None:
    target = ROOT / "Anisette/SignInFailover.swift"
    target.write_text(SIGN_IN_FAILOVER_SWIFT, encoding="utf-8")
    print(f"[patch_sidesign] Wrote {target}")


def main() -> None:
    patch_file("Constants.swift", patch_constants)
    patch_file("DeveloperPortal/Authentication.swift", patch_authentication)
    patch_file("Anisette/RemoteAnisetteDataProvider.swift", patch_remote_provider)
    write_sign_in_failover()


if __name__ == "__main__":
    main()
