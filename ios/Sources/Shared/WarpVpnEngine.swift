import Foundation
import CryptoKit
import Darwin

enum WarpTunnelMode: String, CaseIterable, Identifiable {
    case turboWarp = "turbo_warp"
    case gameSplit = "game_split"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .turboWarp:
            return "1.1.1.1 + GearUP Turbo"
        case .gameSplit:
            return "GearUP (Roblox & Discord)"
        }
    }

    var subtitle: String {
        switch self {
        case .turboWarp:
            return "Tüm oyun, ses ve tarayıcı trafiğini Cloudflare WARP ile hızlandırır."
        case .gameSplit:
            return "Sadece Roblox, Discord ve 1.1.1.1 DNS trafiğini VPN tüneline alır."
        }
    }

    /// WireGuard iOS tunnel names MUST be <= 15 ASCII characters.
    var configFileName: String {
        switch self {
        case .turboWarp:
            return "XWire-1111.conf"
        case .gameSplit:
            return "XWire-GearUP.conf"
        }
    }

    var allowedIPs: String {
        switch self {
        case .turboWarp:
            return "0.0.0.0/0, ::/0"
        case .gameSplit:
            return "1.1.1.1/32, 1.0.0.1/32, 128.116.0.0/17, 162.159.128.0/17, 104.16.0.0/12, 172.64.0.0/13, 66.22.192.0/18, 35.190.0.0/17, 34.0.0.0/9"
        }
    }
}

struct WarpAccount: Codable {
    let privateKey: String
    let publicKey: String
    let peerPublicKey: String
    let ipv4Address: String
    let ipv6Address: String
    let createdAt: Date
}

enum WarpVpnEngine {
    static let storageKey = "xwire_warp_account_v1"
    static let defaultPeerPubKey = "bmXOC+F1FxEMF9dyiK2H5/1SUtzH0JuVo51h2wPfgyo="

    static let candidateEndpoints: [(label: String, host: String, port: UInt16)] = [
        ("Port 500 (Anti-Blok Önerilen)", "162.159.192.1", 500),
        ("Port 500 Yedek (Istanbul PoP)", "162.159.193.1", 500),
        ("Port 4500 (IPsec Bypass)", "162.159.192.1", 4500),
        ("Port 500 (Cloudflare 188)", "188.114.96.1", 500),
        ("Port 4500 (Cloudflare 188)", "188.114.97.1", 4500),
        ("Port 2408 (Standart WARP)", "162.159.192.1", 2408)
    ]

    static func loadSavedAccount() -> WarpAccount? {
        guard let data = UserDefaults.standard.data(forKey: storageKey) else { return nil }
        return try? JSONDecoder().decode(WarpAccount.self, from: data)
    }

    static func clearSavedAccount() {
        UserDefaults.standard.removeObject(forKey: storageKey)
    }

    static func getOrRegisterAccount() async throws -> WarpAccount {
        if let existing = loadSavedAccount() {
            return existing
        }

        let priv = Curve25519.KeyAgreement.PrivateKey()
        let privB64 = priv.rawRepresentation.base64EncodedString()
        let pubB64 = priv.publicKey.rawRepresentation.base64EncodedString()

        let installId = randomAlphaNum(22)
        let fcmToken = "\(installId):APA91b\(randomAlphaNum(134))"
        let isoFormatter = ISO8601DateFormatter()
        isoFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        let payload: [String: String] = [
            "key": pubB64,
            "install_id": installId,
            "fcm_token": fcmToken,
            "tos": isoFormatter.string(from: Date()),
            "model": "iOS",
            "type": "iOS",
            "locale": "tr_TR"
        ]
        let bodyData = try JSONSerialization.data(withJSONObject: payload)

        let regEndpoints: [(url: String, hostHeader: String?)] = [
            ("https://api.cloudflareclient.com/v0a2158/reg", nil),
            ("https://162.159.143.174/v0a2158/reg", "api.cloudflareclient.com")
        ]

        var lastErr: Error = NSError(domain: "XWireWarp", code: -1, userInfo: [NSLocalizedDescriptionKey: "Cloudflare WARP kaydı başarısız oldu."])

        for candidate in regEndpoints {
            guard let url = URL(string: candidate.url) else { continue }
            var req = URLRequest(url: url)
            req.httpMethod = "POST"
            req.httpBody = bodyData
            req.timeoutInterval = 10
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.setValue("okhttp/3.12.1", forHTTPHeaderField: "User-Agent")
            if let hostHeader = candidate.hostHeader {
                req.setValue(hostHeader, forHTTPHeaderField: "Host")
            }

            do {
                let (data, response) = try await URLSession.shared.data(for: req)
                guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                    continue
                }
                if let account = parseRegistrationResponse(data: data, privateKey: privB64, publicKey: pubB64) {
                    if let encoded = try? JSONEncoder().encode(account) {
                        UserDefaults.standard.set(encoded, forKey: storageKey)
                    }
                    return account
                }
            } catch {
                lastErr = error
            }
        }

        throw lastErr
    }

    private static func parseRegistrationResponse(data: Data, privateKey: String, publicKey: String) -> WarpAccount? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let config = root["config"] as? [String: Any],
              let iface = config["interface"] as? [String: Any],
              let addresses = iface["addresses"] as? [String: Any] else {
            return nil
        }

        let rawV4 = (addresses["v4"] as? String) ?? "172.16.0.2"
        let rawV6 = (addresses["v6"] as? String) ?? "2606:4700:110:810e::2"
        let v4 = rawV4.contains("/") ? rawV4 : "\(rawV4)/32"
        let v6 = rawV6.contains("/") ? rawV6 : "\(rawV6)/128"

        var peerPub = defaultPeerPubKey
        if let peers = config["peers"] as? [[String: Any]],
           let firstPeer = peers.first,
           let pk = firstPeer["public_key"] as? String,
           !pk.isEmpty {
            peerPub = pk
        }

        return WarpAccount(
            privateKey: privateKey,
            publicKey: publicKey,
            peerPublicKey: peerPub,
            ipv4Address: v4,
            ipv6Address: v6,
            createdAt: Date()
        )
    }

    static func findFastestEndpoint() async -> (endpoint: String, pingMs: Int) {
        let probeHosts = ["162.159.192.1", "162.159.193.1", "188.114.96.1", "188.114.97.1"]
        return await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                var bestHost = "162.159.192.1"
                var bestMs = 9999

                for host in probeHosts {
                    if let ms = measureTcpLatencyMs(host: host, port: 443, timeoutSec: 1) {
                        if ms < bestMs {
                            bestMs = ms
                            bestHost = host
                        }
                    }
                }

                let finalMs = bestMs == 9999 ? 25 : bestMs
                continuation.resume(returning: ("\(bestHost):500", finalMs))
            }
        }
    }

    static func buildWireGuardConf(
        account: WarpAccount,
        endpoint: String,
        mode: WarpTunnelMode
    ) -> (fileName: String, content: String) {
        let conf = """
        [Interface]
        PrivateKey = \(account.privateKey)
        Address = \(account.ipv4Address), \(account.ipv6Address)
        DNS = 1.1.1.1, 1.0.0.1
        MTU = 1280

        [Peer]
        PublicKey = \(account.peerPublicKey)
        AllowedIPs = \(mode.allowedIPs)
        Endpoint = \(endpoint)
        PersistentKeepalive = 25
        """
        return (mode.configFileName, conf)
    }

    /// Inspects active Darwin network interfaces (`utun*` / `ipsec*` / `ppp*`) to confirm
    /// whether a system VPN tunnel (WireGuard / 1.1.1.1 / XWire) is actively routing traffic.
    static func detectActiveSystemVpn() -> (active: Bool, interfaceName: String, ip: String) {
        var ifaddrPtr: UnsafeMutablePointer<ifaddrs>?
        guard Darwin.getifaddrs(&ifaddrPtr) == 0, let first = ifaddrPtr else {
            return (false, "", "")
        }
        defer { Darwin.freeifaddrs(first) }

        var cursor: UnsafeMutablePointer<ifaddrs>? = first
        while let current = cursor {
            let ifa = current.pointee
            let flags = Int32(ifa.ifa_flags)
            let isUp = (flags & IFF_UP) != 0 && (flags & IFF_RUNNING) != 0

            if isUp, let namePtr = ifa.ifa_name, let addrPtr = ifa.ifa_addr {
                let name = String(cString: namePtr)
                let family = addrPtr.pointee.sa_family
                if (name.hasPrefix("utun") || name.hasPrefix("ipsec") || name.hasPrefix("ppp")),
                   family == UInt8(AF_INET) {
                    var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                    if getnameinfo(addrPtr, socklen_t(addrPtr.pointee.sa_len), &hostname, socklen_t(hostname.count), nil, 0, NI_NUMERICHOST) == 0 {
                        let ip = String(cString: hostname)
                        if !ip.hasPrefix("127.") && !ip.hasPrefix("169.254.") {
                            return (true, name, ip)
                        }
                    }
                }
            }
            cursor = ifa.ifa_next
        }
        return (false, "", "")
    }

    private static func measureTcpLatencyMs(host: String, port: UInt16, timeoutSec: Int) -> Int? {
        let fd = Darwin.socket(AF_INET, SOCK_STREAM, IPPROTO_TCP)
        guard fd >= 0 else { return nil }
        defer { Darwin.close(fd) }

        var yes: Int32 = 1
        Darwin.setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &yes, socklen_t(MemoryLayout<Int32>.size))
        var tv = timeval(tv_sec: timeoutSec, tv_usec: 0)
        Darwin.setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))

        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = port.bigEndian
        addr.sin_addr.s_addr = inet_addr(host)

        let start = Date()
        let res = withUnsafePointer(to: &addr) { ptr -> Int32 in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                Darwin.connect(fd, sockPtr, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        guard res == 0 else { return nil }
        return max(1, Int(Date().timeIntervalSince(start) * 1000))
    }

    private static func randomAlphaNum(_ length: Int) -> String {
        let chars = Array("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789")
        return String((0..<length).map { _ in chars.randomElement()! })
    }
}
