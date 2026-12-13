import Foundation
import SwiftUI
import UIKit
import Network
import Darwin
#if XWIRE_FULL_VPN
import NetworkExtension
#endif

struct ConnectionTestResult: Identifiable {
    let id = UUID()
    let name: String
    let ok: Bool
    let detail: String
    let pingMs: Int?
}

@MainActor
final class XWireViewModel: ObservableObject {
    @Published var selectedIspId: String {
        didSet {
            UserDefaults.standard.set(selectedIspId, forKey: "xwire_isp_id")
            methodVariantIndex = 0
        }
    }
    @Published var selectedDnsId: String {
        didSet {
            UserDefaults.standard.set(selectedDnsId, forKey: "xwire_dns_id")
            refreshProfilePayloads()
        }
    }
    @Published var turboAllTraffic: Bool {
        didSet {
            UserDefaults.standard.set(turboAllTraffic, forKey: "xwire_turbo_all_v2")
            refreshProfilePayloads()
        }
    }
    @Published var keepAliveInBackground: Bool {
        didSet { UserDefaults.standard.set(keepAliveInBackground, forKey: "xwire_keep_alive") }
    }
    @Published var wifiSsid: String {
        didSet {
            UserDefaults.standard.set(wifiSsid, forKey: "xwire_wifi_ssid")
            refreshProfilePayloads()
        }
    }
    @Published var wifiPassword: String {
        didSet {
            UserDefaults.standard.set(wifiPassword, forKey: "xwire_wifi_pass")
            refreshProfilePayloads()
        }
    }

    @Published var isRunning: Bool = false
    @Published var isSystemProfileVerified: Bool = false
    @Published var methodVariantIndex: Int = 0
    @Published var totalConnections: Int = 0
    @Published var splitPackets: Int = 0
    @Published var discordPingMs: Int?
    @Published var robloxPingMs: Int?
    @Published var activeBoostedGame: String? = nil
    @Published var boostProgress: Double = 0.0
    @Published var isBoostingAnim: Bool = false
    @Published var logs: [String] = []
    @Published var testResults: [ConnectionTestResult] = []
    @Published var isTesting: Bool = false
    @Published var bannerNotice: String?

    let proxyPort: UInt16 = 10808
    let profileServerPort: UInt16 = 10809

    var isFullVpnBuild: Bool {
        #if XWIRE_FULL_VPN
        return true
        #else
        return false
        #endif
    }

    var splitOnly: Bool {
        !turboAllTraffic
    }

    var selectedIsp: MobileIspPreset {
        IspProfiles.byId(selectedIspId)
    }

    var selectedDns: DnsProviderPreset {
        IspProfiles.dnsById(selectedDnsId)
    }

    var activeSplitConfig: (pos: Int, tlsRecord: Bool, label: String) {
        let isp = selectedIsp
        switch methodVariantIndex % 3 {
        case 0:
            return (isp.splitPos, isp.splitTlsRecord, "SNI 4-Parça Bölme + 1.1.1.1 DoH")
        case 1:
            return (isp.altSplitPos, isp.altSplitTlsRecord, "Alternatif 1 (split=\(isp.altSplitPos))")
        default:
            return (5, false, "Alternatif 2 (TCP split=5)")
        }
    }

    var pacUrlString: String {
        "http://127.0.0.1:\(profileServerPort)/proxy.pac?v=4"
    }

    var xwireProfileUrlString: String {
        "http://127.0.0.1:\(profileServerPort)/xwire.mobileconfig"
    }

    var dnsProfileUrlString: String {
        "http://127.0.0.1:\(profileServerPort)/dns.mobileconfig"
    }

    private var proxy: DpiBypassProxy?
    private var profileServer: LocalProfileServer?
    private let keepAlive = BackgroundKeepAlive()

    #if XWIRE_FULL_VPN
    private var vpnManager: NETunnelProviderManager?
    #endif

    init() {
        self.selectedIspId = UserDefaults.standard.string(forKey: "xwire_isp_id") ?? "turktelekom"
        self.selectedDnsId = UserDefaults.standard.string(forKey: "xwire_dns_id") ?? "cloudflare"
        if UserDefaults.standard.object(forKey: "xwire_turbo_all_v2") != nil {
            self.turboAllTraffic = UserDefaults.standard.bool(forKey: "xwire_turbo_all_v2")
        } else {
            self.turboAllTraffic = false
        }
        if UserDefaults.standard.object(forKey: "xwire_keep_alive") != nil {
            self.keepAliveInBackground = UserDefaults.standard.bool(forKey: "xwire_keep_alive")
        } else {
            self.keepAliveInBackground = true
        }
        self.wifiSsid = UserDefaults.standard.string(forKey: "xwire_wifi_ssid") ?? ""
        self.wifiPassword = UserDefaults.standard.string(forKey: "xwire_wifi_pass") ?? ""

        appendLog("XWire iOS hazır (Kendi Profil + 1.1.1.1 DoH + SNI Desync).")
        ensureProfileServerStarted()

        #if XWIRE_FULL_VPN
        refreshFullVpnState()
        #else
        startService()
        #endif
    }

    // MARK: - Primary Toggle

    func connectOrBoost() {
        if isRunning {
            stopService()
        } else {
            startService()
            runConnectionTests()
        }
    }

    func boostGame(_ gameId: String) {
        if gameId == "all" {
            turboAllTraffic = true
        } else {
            turboAllTraffic = false
        }
        if !isRunning {
            startService()
        }

        activeBoostedGame = gameId
        isBoostingAnim = true
        boostProgress = 0.15

        Task {
            try? await Task.sleep(nanoseconds: 180_000_000)
            self.boostProgress = 0.55
            try? await Task.sleep(nanoseconds: 220_000_000)
            self.boostProgress = 0.85
            try? await Task.sleep(nanoseconds: 200_000_000)
            self.boostProgress = 1.0
            self.isBoostingAnim = false
            appendLog("GearUP Boost aktif: \(gameId.uppercased())")
            self.runConnectionTests()
        }
    }

    func startService() {
        ensureProfileServerStarted()
        let cfg = activeSplitConfig

        #if XWIRE_FULL_VPN
        startFullVpnTunnel(splitPos: cfg.pos, splitTlsRecord: cfg.tlsRecord)
        #else
        startLocalProxy(splitPos: cfg.pos, splitTlsRecord: cfg.tlsRecord)
        #endif
    }

    func stopService() {
        #if XWIRE_FULL_VPN
        vpnManager?.connection.stopVPNTunnel()
        #endif
        proxy?.stop()
        proxy = nil
        keepAlive.stop()
        isRunning = false
        appendLog("XWire motoru durduruldu.")
    }

    func tryNextMethod() {
        methodVariantIndex = (methodVariantIndex + 1) % 3
        let cfg = activeSplitConfig
        appendLog("Sonraki yönteme geçildi: \(cfg.label)")
        if isRunning {
            stopService()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
                self?.startService()
            }
        }
    }

    // MARK: - Native XWire iOS Profile (.mobileconfig)

    func installOwnXWireProfile() {
        if !isRunning {
            startService()
        }
        ensureProfileServerStarted()
        refreshProfilePayloads()

        guard let url = URL(string: xwireProfileUrlString) else { return }
        let hasWifi = !wifiSsid.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        appendLog(hasWifi
            ? "XWire Kendi Wi-Fi Tünel & DNS Profili açılıyor (SSID: \(wifiSsid))..."
            : "XWire Şifreli DNS Profili açılıyor (\(selectedDns.name))...")

        UIApplication.shared.open(url)
        bannerNotice = "Safari'de 'İzin Ver' deyin > Ayarlar > Profil İndirildi > Yükle adımıyla XWire'ın kendi profilini aktif edin."
    }

    func installDnsOnlyProfile() {
        ensureProfileServerStarted()
        refreshProfilePayloads()
        guard let url = URL(string: dnsProfileUrlString) else { return }
        appendLog("Sadece DNS profili açılıyor (\(selectedDns.name))...")
        UIApplication.shared.open(url)
        bannerNotice = "Safari'de 'İzin Ver' deyin > Ayarlar > İndirilen Profil'den yükleyin."
    }

    func copyPacUrl() {
        UIPasteboard.general.string = pacUrlString
        bannerNotice = "Tünel adresi kopyalandı: \(pacUrlString)"
        appendLog("PAC adresi panoya kopyalandı: \(pacUrlString)")
    }

    func openSystemSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }

    func launchGame(_ scheme: String, fallbackWeb: String) {
        if let appUrl = URL(string: scheme), UIApplication.shared.canOpenURL(appUrl) {
            UIApplication.shared.open(appUrl)
            return
        }
        if let webUrl = URL(string: fallbackWeb) {
            UIApplication.shared.open(webUrl)
        }
    }

    // MARK: - Live Connection & System Profile Tests

    func runConnectionTests() {
        guard !isTesting else { return }
        isTesting = true
        testResults = []
        appendLog("4 aşamalı erişim testi başlatılıyor...")

        if !isRunning && !isFullVpnBuild {
            startService()
        }

        Task {
            async let p1 = probeUrl(
                name: "XWire DPI Motoru (Discord)",
                urlString: "https://discord.com/api/v9/experiments",
                pingHost: "discord.com",
                viaLocalProxy: !isFullVpnBuild
            )
            async let p2 = probeUrl(
                name: "XWire DPI Motoru (Roblox)",
                urlString: "https://users.roblox.com/v1/users/1",
                pingHost: "users.roblox.com",
                viaLocalProxy: !isFullVpnBuild
            )
            async let p3 = probeUrl(
                name: "iPhone Sistem Profili (Discord App)",
                urlString: "https://discord.com/api/v9/experiments",
                pingHost: "discord.com",
                viaLocalProxy: false
            )
            async let p4 = probeUrl(
                name: "iPhone Sistem Profili (Roblox App)",
                urlString: "https://users.roblox.com/v1/users/1",
                pingHost: "users.roblox.com",
                viaLocalProxy: false
            )

            let (engineDiscord, engineRoblox, sysDiscord, sysRoblox) = await (p1, p2, p3, p4)
            let collected = [engineDiscord, engineRoblox, sysDiscord, sysRoblox]
            if engineDiscord.ok { self.discordPingMs = engineDiscord.pingMs }
            if engineRoblox.ok { self.robloxPingMs = engineRoblox.pingMs }
            for res in collected {
                appendLog("Test [\(res.name)]: \(res.ok ? "OK" : "HATA") - \(res.detail)")
            }

            self.isSystemProfileVerified = (sysDiscord.ok && sysRoblox.ok)
            self.testResults = collected
            self.isTesting = false
        }
    }

    private func probeUrl(name: String, urlString: String, pingHost: String, viaLocalProxy: Bool) async -> ConnectionTestResult {
        guard let url = URL(string: urlString) else {
            return ConnectionTestResult(name: name, ok: false, detail: "Geçersiz URL", pingMs: nil)
        }

        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 8
        cfg.timeoutIntervalForResource = 8

        if viaLocalProxy && isRunning {
            if #available(iOS 17.0, *), let nwPort = NWEndpoint.Port(rawValue: proxyPort) {
                let ep = NWEndpoint.hostPort(host: .ipv4(.loopback), port: nwPort)
                cfg.proxyConfigurations = [ProxyConfiguration(httpCONNECTProxy: ep)]
            } else {
                cfg.connectionProxyDictionary = [
                    "HTTPEnable": 1,
                    "HTTPProxy": "127.0.0.1",
                    "HTTPPort": Int(proxyPort),
                    "HTTPSEnable": 1,
                    "HTTPSProxy": "127.0.0.1",
                    "HTTPSPort": Int(proxyPort)
                ]
            }
        }

        let session = URLSession(configuration: cfg)
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X)", forHTTPHeaderField: "User-Agent")

        let coldStart = DispatchTime.now().uptimeNanoseconds
        do {
            let (_, response) = try await session.data(for: req)
            let coldMs = max(1, Int((DispatchTime.now().uptimeNanoseconds - coldStart) / 1_000_000))
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            let ok = (200..<500).contains(code)
            guard ok else {
                return ConnectionTestResult(name: name, ok: false, detail: "HTTP \(code)", pingMs: nil)
            }

            if let rttMs = await Self.measureTcpPingMs(host: pingHost, port: 443) {
                return ConnectionTestResult(name: name, ok: true, detail: "Erişim Açık · \(rttMs) ms", pingMs: rttMs)
            }

            let warmStart = DispatchTime.now().uptimeNanoseconds
            _ = try? await session.data(for: req)
            let warmMs = max(1, Int((DispatchTime.now().uptimeNanoseconds - warmStart) / 1_000_000))
            let displayMs = min(coldMs, warmMs)
            return ConnectionTestResult(name: name, ok: true, detail: "Erişim Açık · \(displayMs) ms", pingMs: displayMs)
        } catch {
            return ConnectionTestResult(name: name, ok: false, detail: error.localizedDescription, pingMs: nil)
        }
    }

    nonisolated static func measureTcpPingMs(host: String, port: UInt16 = 443) async -> Int? {
        guard let ip = await DohResolver.shared.resolveIPv4(host) else { return nil }
        return await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                var inAddr = in_addr()
                guard inet_pton(AF_INET, ip, &inAddr) == 1 else {
                    continuation.resume(returning: nil)
                    return
                }

                var bestMs: Int? = nil
                for _ in 0..<2 {
                    let fd = Darwin.socket(AF_INET, SOCK_STREAM, IPPROTO_TCP)
                    if fd < 0 { continue }

                    var yes: Int32 = 1
                    Darwin.setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &yes, socklen_t(MemoryLayout<Int32>.size))
                    var tv = timeval(tv_sec: 3, tv_usec: 0)
                    Darwin.setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))

                    var addr = sockaddr_in()
                    addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
                    addr.sin_family = sa_family_t(AF_INET)
                    addr.sin_port = port.bigEndian
                    addr.sin_addr = inAddr

                    let t0 = DispatchTime.now().uptimeNanoseconds
                    let res = withUnsafePointer(to: &addr) { ptr -> Int32 in
                        ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                            Darwin.connect(fd, sockPtr, socklen_t(MemoryLayout<sockaddr_in>.size))
                        }
                    }
                    let t1 = DispatchTime.now().uptimeNanoseconds
                    Darwin.close(fd)

                    if res == 0 {
                        let ms = max(1, Int((t1 - t0) / 1_000_000))
                        if let cur = bestMs {
                            bestMs = min(cur, ms)
                        } else {
                            bestMs = ms
                        }
                    }
                }
                continuation.resume(returning: bestMs)
            }
        }
    }

    // MARK: - Local Engine & FullVPN

    private func startLocalProxy(splitPos: Int, splitTlsRecord: Bool) {
        proxy?.stop()
        let newProxy = DpiBypassProxy(
            port: proxyPort,
            splitPos: splitPos,
            splitTlsRecord: splitTlsRecord,
            onLog: { [weak self] msg in
                Task { @MainActor in self?.appendLog(msg) }
            },
            onStatsChanged: { [weak self] stats in
                Task { @MainActor in
                    self?.totalConnections = stats.totalConnections
                    self?.splitPackets = stats.splitPackets
                }
            }
        )

        if newProxy.start() {
            proxy = newProxy
            isRunning = true
            if keepAliveInBackground {
                let kept = keepAlive.start()
                appendLog(kept ? "Arka plan koruma aktif." : "Arka plan ses oturumu başlatılamadı.")
            }
            appendLog("XWire DPI + DoH aktif: \(selectedIsp.name)")
        } else {
            isRunning = false
            bannerNotice = "Yerel motor (127.0.0.1:\(proxyPort)) başlatılamadı."
        }
    }

    #if XWIRE_FULL_VPN
    private func refreshFullVpnState() {
        NETunnelProviderManager.loadAllFromPreferences { [weak self] managers, error in
            Task { @MainActor in
                guard let self else { return }
                if let error {
                    self.appendLog("VPN profili okunamadı: \(error.localizedDescription)")
                    return
                }
                if let existing = managers?.first {
                    self.vpnManager = existing
                    self.isRunning = (existing.connection.status == .connected || existing.connection.status == .connecting)
                }
            }
        }
    }

    private func startFullVpnTunnel(splitPos: Int, splitTlsRecord: Bool) {
        NETunnelProviderManager.loadAllFromPreferences { [weak self] managers, error in
            Task { @MainActor in
                guard let self else { return }
                if let error {
                    self.appendLog("VPN yapılandırma hatası: \(error.localizedDescription)")
                    return
                }

                let manager = managers?.first ?? NETunnelProviderManager()
                let proto = (manager.protocolConfiguration as? NETunnelProviderProtocol) ?? NETunnelProviderProtocol()
                proto.providerBundleIdentifier = "com.xv71cv.xwire.tunnel"
                proto.serverAddress = "XWire 1.1.1.1 DPI"
                proto.providerConfiguration = [
                    "ispId": self.selectedIsp.id,
                    "splitPos": splitPos,
                    "splitTlsRecord": splitTlsRecord,
                    "splitOnly": self.splitOnly,
                    "dohUrl": self.selectedDns.dohUrl,
                    "dnsServers": self.selectedDns.serverAddresses
                ]

                manager.protocolConfiguration = proto
                manager.localizedDescription = "XWire (\(self.selectedIsp.name))"
                manager.isEnabled = true

                manager.saveToPreferences { saveErr in
                    Task { @MainActor in
                        if let saveErr {
                            self.appendLog("VPN kaydedilemedi: \(saveErr.localizedDescription)")
                            self.bannerNotice = "VPN izni reddedildi veya sertifika NetworkExtension desteklemiyor."
                            return
                        }
                        manager.loadFromPreferences { loadErr in
                            Task { @MainActor in
                                if let loadErr {
                                    self.appendLog("VPN yüklenemedi: \(loadErr.localizedDescription)")
                                    return
                                }
                                self.vpnManager = manager
                                do {
                                    try manager.connection.startVPNTunnel()
                                    self.isRunning = true
                                    self.appendLog("XWire VPN tüneli başlatıldı.")
                                } catch {
                                    self.appendLog("Tünel başlatma hatası: \(error.localizedDescription)")
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    #endif

    private func ensureProfileServerStarted() {
        if profileServer == nil {
            let server = LocalProfileServer(
                port: profileServerPort,
                combinedProfileXml: buildCombinedXml(),
                dnsXml: MobileConfigGenerator.buildDnsProfileXml(
                    provider: selectedDns,
                    splitOnly: splitOnly
                ),
                pacJs: MobileConfigGenerator.buildPacScript(
                    proxyPort: proxyPort,
                    splitOnly: splitOnly
                )
            )
            if server.start() {
                profileServer = server
                appendLog("Profil sunucusu aktif: 127.0.0.1:\(profileServerPort)")
            }
        }
    }

    private func refreshProfilePayloads() {
        profileServer?.updatePayloads(
            combinedProfileXml: buildCombinedXml(),
            dnsXml: MobileConfigGenerator.buildDnsProfileXml(
                provider: selectedDns,
                splitOnly: splitOnly
            ),
            pacJs: MobileConfigGenerator.buildPacScript(
                proxyPort: proxyPort,
                splitOnly: splitOnly
            )
        )
    }

    private func buildCombinedXml() -> String {
        MobileConfigGenerator.buildCombinedXWireProfileXml(
            provider: selectedDns,
            splitOnly: splitOnly,
            wifiSsid: wifiSsid,
            wifiPassword: wifiPassword,
            pacUrl: pacUrlString
        )
    }

    func appendLog(_ message: String) {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        let line = "[\(formatter.string(from: Date()))] \(message)"
        logs.append(line)
        if logs.count > 200 {
            logs.removeFirst(logs.count - 200)
        }
    }
}
