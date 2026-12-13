import Foundation

/// Resolves hostnames directly via Cloudflare DoH over literal IPv4 (`1.1.1.1` / `1.0.0.1`)
/// so Turkish ISP DNS sinkholes cannot poison Discord or Roblox lookups.
final class DohResolver {
    static let shared = DohResolver()

    private struct CacheEntry {
        let ip: String
        let expiry: Date
    }

    private let lock = NSLock()
    private var cache: [String: CacheEntry] = [:]
    private let session: URLSession

    private init() {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 3.5
        cfg.timeoutIntervalForResource = 4.0
        self.session = URLSession(configuration: cfg)
    }

    func resolveIPv4(_ host: String) async -> String? {
        let normalized = host.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !normalized.isEmpty else { return nil }

        lock.lock()
        if let hit = cache[normalized], hit.expiry > Date() {
            lock.unlock()
            return hit.ip
        }
        lock.unlock()

        for base in ["https://1.1.1.1/dns-query", "https://1.0.0.1/dns-query"] {
            if let ip = await queryDoh(baseUrl: base, host: normalized) {
                lock.lock()
                cache[normalized] = CacheEntry(ip: ip, expiry: Date().addingTimeInterval(180))
                lock.unlock()
                return ip
            }
        }
        return nil
    }

    func resolveIPv4Sync(_ host: String, timeout: TimeInterval = 3.0) -> String? {
        let normalized = host.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !normalized.isEmpty else { return nil }

        lock.lock()
        if let hit = cache[normalized], hit.expiry > Date() {
            lock.unlock()
            return hit.ip
        }
        lock.unlock()

        let sem = DispatchSemaphore(value: 0)
        var resolved: String?

        Task.detached {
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
