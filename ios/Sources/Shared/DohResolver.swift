import Foundation

/// Resolves hostnames directly via Cloudflare DoH over literal IPv4 (`1.1.1.1` / `1.0.0.1`)
/// with system proxies disabled and single-flight request coalescing.
final class DohResolver {
    static let shared = DohResolver()

    private struct CacheEntry {
        let ip: String
        let expiry: Date
    }

    private let lock = NSLock()
    private var cache: [String: CacheEntry] = [:]
    private var inflight: [String: [CheckedContinuation<String?, Never>]] = [:]
    private let session: URLSession

    private static let prewarmHosts: [String] = [
        "discord.com", "gateway.discord.gg", "cdn.discordapp.com", "media.discordapp.net",
        "images-ext-1.discordapp.net", "status.discord.com",
        "www.roblox.com", "apis.roblox.com", "auth.roblox.com", "games.roblox.com",
        "gamejoin.roblox.com", "clientsettings.roblox.com", "catalog.roblox.com",
        "thumbnails.roblox.com", "assetdelivery.roblox.com", "users.roblox.com",
        "friends.roblox.com", "presence.roblox.com", "economy.roblox.com",
        "inventory.roblox.com", "avatar.roblox.com", "locale.roblox.com",
        "groups.roblox.com", "badges.roblox.com", "ecsv2.roblox.com",
        "tr.rbxcdn.com", "c0.rbxcdn.com"
    ]

    private init() {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 2.0
        cfg.timeoutIntervalForResource = 2.5
        cfg.httpMaximumConnectionsPerHost = 8
        cfg.connectionProxyDictionary = [:]
        if #available(iOS 17.0, *) {
            cfg.proxyConfigurations = []
        }
        self.session = URLSession(configuration: cfg)
    }

    func cachedIPv4(_ host: String) -> String? {
        let normalized = host.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !normalized.isEmpty else { return nil }
        lock.lock()
        defer { lock.unlock() }
        if let hit = cache[normalized], hit.expiry > Date() {
            return hit.ip
        }
        return nil
    }

    func prewarmCommonHosts() {
        let hosts = Self.prewarmHosts
        Task.detached(priority: .utility) {
            let chunkSize = 6
            var idx = 0
            while idx < hosts.count {
                let end = min(idx + chunkSize, hosts.count)
                let slice = Array(hosts[idx..<end])
                await withTaskGroup(of: Void.self) { group in
                    for h in slice {
                        group.addTask {
                            _ = await self.resolveIPv4(h)
                        }
                    }
                }
                idx = end
            }
        }
    }

    func resolveIPv4(_ host: String) async -> String? {
        let normalized = host.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !normalized.isEmpty else { return nil }

        if let hit = cachedIPv4(normalized) {
            return hit
        }

        var isLeader = false
        let waiterResult: String? = await withCheckedContinuation { continuation in
            lock.lock()
            if let hit = cache[normalized], hit.expiry > Date() {
                lock.unlock()
                continuation.resume(returning: hit.ip)
                return
            }
            if inflight[normalized] != nil {
                inflight[normalized]?.append(continuation)
                lock.unlock()
            } else {
                inflight[normalized] = []
                isLeader = true
                lock.unlock()
                continuation.resume(returning: nil)
            }
        }

        if !isLeader {
            return waiterResult
        }

        var resolved: String? = nil
        for base in ["https://1.1.1.1/dns-query", "https://1.0.0.1/dns-query"] {
            if let ip = await queryDoh(baseUrl: base, host: normalized) {
                resolved = ip
                break
            }
        }

        lock.lock()
        if let ip = resolved {
            cache[normalized] = CacheEntry(ip: ip, expiry: Date().addingTimeInterval(1800))
        }
        let waiters = inflight.removeValue(forKey: normalized) ?? []
        lock.unlock()

        for waiter in waiters {
            waiter.resume(returning: resolved)
        }
        return resolved
    }

    func resolveIPv4Sync(_ host: String, timeout: TimeInterval = 1.5) -> String? {
        let normalized = host.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !normalized.isEmpty else { return nil }

        if let hit = cachedIPv4(normalized) {
            return hit
        }

        let sem = DispatchSemaphore(value: 0)
        var resolved: String?

        Task.detached(priority: .userInitiated) {
            resolved = await self.resolveIPv4(normalized)
            sem.signal()
        }

        _ = sem.wait(timeout: .now() + timeout)
        return resolved
    }

    private func queryDoh(baseUrl: String, host: String) async -> String? {
        guard var components = URLComponents(string: baseUrl) else { return nil }
        components.queryItems = [
            URLQueryItem(name: "name", value: host),
            URLQueryItem(name: "type", value: "A")
        ]
        guard let url = components.url else { return nil }

        var req = URLRequest(url: url)
        req.setValue("application/dns-json", forHTTPHeaderField: "Accept")

        do {
            let (data, response) = try await session.data(for: req)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return nil }
            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let answers = json["Answer"] as? [[String: Any]] else {
                return nil
            }
            for ans in answers {
                if let type = ans["type"] as? Int, type == 1,
                   let dataStr = ans["data"] as? String,
                   !dataStr.isEmpty {
                    return dataStr
                }
            }
        } catch {
            return nil
        }
        return nil
    }
}
