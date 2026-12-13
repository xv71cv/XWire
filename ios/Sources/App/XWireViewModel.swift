import Foundation
import SwiftUI
import UIKit
import Network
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
    @Published var splitOnly: Bool {
        didSet {
            UserDefaults.standard.set(splitOnly, forKey: "xwire_split_only")
            refreshProfilePayloads()
        }
    }
    @Published var keepAliveInBackground: Bool {
        didSet { UserDefaults.standard.set(keepAliveInBackground, forKey: "xwire_keep_alive") }
    }
    @Published var tunnelMode: WarpTunnelMode {
        didSet { UserDefaults.standard.set(tunnelMode.rawValue, forKey: "xwire_tunnel_mode") }
    }

    @Published var selectedEndpoint: String = "162.159.192.1:500"
    @Published var endpointPingMs: Int?
    @Published var isSystemVpnActive: Bool = false
    @Published var activeVpnInterface: String = ""
    @Published var activeVpnIp: String = ""
    @Published var isPreparingWarp: Bool = false
    @Published var shareFileItem: ShareFileItem?

    @Published var warpTraceActive: Bool = false
    @Published var warpColo: String = ""
    @Published var discordPingMs: Int?
    @Published var robloxPingMs: Int?

    @Published var isRunning: Bool = false
    @Published var methodVariantIndex: Int = 0
    @Published var totalConnections: Int = 0
    @Published var splitPackets: Int = 0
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
            return (isp.splitPos, isp.splitTlsRecord, "SNI Split + DoH 1.1.1.1")
        case 1:
            return (isp.altSplitPos, isp.altSplitTlsRecord, "Alternatif 1 (split=\(isp.altSplitPos))")
        default:
            return (5, false, "Alternatif 2 (TCP split=5)")
        }
    }

    var pacUrlString: String {
        "http://127.0.0.1:\(profileServerPort)/proxy.pac"
    }

    var dnsProfileUrlString: String {
        "http://127.0.0.1:\(profileServerPort)/dns.mobileconfig"
    }

    private var proxy: DpiBypassProxy?
    private var profileServer: LocalProfileServer?
    private let keepAlive = BackgroundKeepAlive()
    private var vpnPollTimer: Timer?
    private var autoTestedOnceForVpn = false

    #if XWIRE_FULL_VPN
    private var vpnManager: NETunnelProviderManager?
    #endif

    init() {
        self.selectedIspId = UserDefaults.standard.string(forKey: "xwire_isp_id") ?? "turktelekom"
        self.selectedDnsId = UserDefaults.standard.string(forKey: "xwire_dns_id") ?? "cloudflare"
        if UserDefaults.standard.object(forKey: "xwire_split_only") != nil {
            self.splitOnly = UserDefaults.standard.bool(forKey: "xwire_split_only")
        } else {
            self.splitOnly = true
        }
        if UserDefaults.standard.object(forKey: "xwire_keep_alive") != nil {
            self.keepAliveInBackground = UserDefaults.standard.bool(forKey: "xwire_keep_alive")
        } else {
            self.keepAliveInBackground = true
        }
        if let rawMode = UserDefaults.standard.string(forKey: "xwire_tunnel_mode"),
           let parsed = WarpTunnelMode(rawValue: rawMode) {
            self.tunnelMode = parsed
        } else {
            self.tunnelMode = .turboWarp
        }

        appendLog("XWire iOS hazır (1.1.1.1 WARP + GearUP Engine).")
        ensureProfileServerStarted()
        startLocalEngineQuietly()
        startVpnInterfaceMonitor()

        #if XWIRE_FULL_VPN
        refreshFullVpnState()
        #endif
    }

    deinit {
        vpnPollTimer?.invalidate()
    }

    // MARK: - 1.1.1.1 WARP + GearUP Primary Action

    func connectOrBoost() {
        if !isRunning {
            startService()
        }

        #if XWIRE_FULL_VPN
        if isRunning {
            stopService()
        } else {
            startService()
        }
        return
        #else
        if isSystemVpnActive {
            bannerNotice = "Sistem VPN aktif (\(activeVpnInterface)). Roblox ve Discord şu an 1.1.1.1 WARP üzerinden korunuyor."
            runConnectionTests()
            return
        }

        exportAndOpenWarpTunnel()
        #endif
    }

    func exportAndOpenWarpTunnel() {
        guard !isPreparingWarp else { return }
        isPreparingWarp = true
        bannerNotice = nil
        appendLog("1.1.1.1 WARP oyun tüneli hazırlanıyor (\(tunnelMode.title))...")

        Task {
            let best = await WarpVpnEngine.findFastestEndpoint()
            self.selectedEndpoint = best.endpoint
            self.endpointPingMs = best.pingMs
            appendLog("En hızlı Cloudflare PoP seçildi: \(best.endpoint) (\(best.pingMs) ms)")

            do {
                let account = try await WarpVpnEngine.getOrRegisterAccount()
                let built = WarpVpnEngine.buildWireGuardConf(
                    account: account,
                    endpoint: best.endpoint,
                    mode: tunnelMode
                )
                let outUrl = FileManager.default.temporaryDirectory.appendingPathComponent(built.fileName)
                try built.content.write(to: outUrl, atomically: true, encoding: .utf8)

                self.isPreparingWarp = false
                self.shareFileItem = ShareFileItem(url: outUrl)
                self.bannerNotice = "Paylaşım menüsünden 'WireGuard' uygulamasını seçin ve anahtarı AÇIK yapın."
                appendLog("Tünel hazır: \(built.fileName) -> WireGuard ile içe aktarın.")
            } catch {
                self.isPreparingWarp = false
                self.bannerNotice = "WARP profili oluşturulamadı: \(error.localizedDescription)"
                appendLog("WARP kayıt hatası: \(error.localizedDescription)")
            }
        }
    }

    func regenerateWarpAccount() {
        WarpVpnEngine.clearSavedAccount()
        appendLog("Kayıtlı WARP anahtarı sıfırlandı. Yeni anahtar üretiliyor...")
        exportAndOpenWarpTunnel()
    }

    func openWireGuardAppOrStore() {
        if let wgUrl = URL(string: "wireguard://"), UIApplication.shared.canOpenURL(wgUrl) {
            UIApplication.shared.open(wgUrl)
            return
        }
        if let storeUrl = URL(string: "https://apps.apple.com/tr/app/wireguard/id1441195209") {
            UIApplication.shared.open(storeUrl)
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

    // MARK: - Local Engine & FullVPN

    func toggleConnection() {
        if isRunning {
            stopService()
        } else {
            startService()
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
        appendLog("Yerel DPI motoru durduruldu.")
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

    func installDnsProfile() {
        ensureProfileServerStarted()
        guard let url = URL(string: dnsProfileUrlString) else { return }
        appendLog("Şifreli DNS profili Safari'de açılıyor (\(selectedDns.name))...")
        UIApplication.shared.open(url)
        bannerNotice = "Safari açıldı. 'İzin Ver' deyin, ardından Ayarlar > İndirilen Profil'den yükleyin."
    }

    func copyPacUrl() {
        UIPasteboard.general.string = pacUrlString
        bannerNotice = "Otomatik Proxy URL kopyalandı: \(pacUrlString)"
        appendLog("PAC adresi panoya kopyalandı: \(pacUrlString)")
    }

    func openSystemSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }

    // MARK: - Live Ping & Connection Test

    func runConnectionTests() {
        guard !isTesting else { return }
        isTesting = true
        testResults = []
        appendLog("Bağlantı ve ping testi başlatılıyor...")

        if !isSystemVpnActive && !isRunning {
            startLocalEngineQuietly()
        }

        let targets: [(String, String)] = [
            ("1.1.1.1 WARP Trace", "https://1.1.1.1/cdn-cgi/trace"),
            ("Discord API", "https://discord.com/api/v9/experiments"),
            ("Roblox", "https://www.roblox.com/")
        ]

        Task {
            var collected: [ConnectionTestResult] = []
            for (label, urlStr) in targets {
                let res = await probeUrl(name: label, urlString: urlStr)
                collected.append(res)
                if label.contains("Discord") && res.ok {
                    self.discordPingMs = res.pingMs
                } else if label.contains("Roblox") && res.ok {
                    self.robloxPingMs = res.pingMs
                }
                appendLog("Test [\(label)]: \(res.ok ? "OK" : "HATA") - \(res.detail)")
            }
            self.testResults = collected
            self.isTesting = false
        }
    }

    private func probeUrl(name: String, urlString: String) async -> ConnectionTestResult {
        guard let url = URL(string: urlString) else {
            return ConnectionTestResult(name: name, ok: false, detail: "Geçersiz URL", pingMs: nil)
        }

        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 8
        cfg.timeoutIntervalForResource = 8

        // When system VPN (utun) is NOT active yet, route the in-app probe through
        // our local DoH + 3-way SNI-splitting proxy using iOS 17+ ProxyConfiguration.
        if !isSystemVpnActive && isRunning && !isFullVpnBuild {
            if #available(iOS 17.0, *), let nwPort = NWEndpoint.Port(rawValue: proxyPort) {
                let ep = NWEndpoint.hostPort(host: .ipv4(.loopback), port: nwPort)
                let proxyCfg = ProxyConfiguration(httpCONNECTProxy: ep)
                cfg.proxyConfigurations = [proxyCfg]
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

        let start = Date()
        do {
            let (data, response) = try await session.data(for: req)
            let ms = max(1, Int(Date().timeIntervalSince(start) * 1000))
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            let ok = (200..<500).contains(code)

            if urlString.contains("/cdn-cgi/trace"), let text = String(data: data, encoding: .utf8) {
                var warpStatus = "warp=off"
                var coloCode = ""
                for line in text.components(separatedBy: "\n") {
                    if line.hasPrefix("warp=") { warpStatus = line }
                    if line.hasPrefix("colo=") { coloCode = String(line.dropFirst(5)) }
                }
                self.warpTraceActive = (warpStatus == "warp=on" || warpStatus == "warp=plus")
                self.warpColo = coloCode
                let tag = self.warpTraceActive ? "WARP AKTİF (\(coloCode))" : "Standart (\(coloCode))"
                return ConnectionTestResult(name: name, ok: ok, detail: "\(tag) · \(ms) ms", pingMs: ms)
            }

            return ConnectionTestResult(name: name, ok: ok, detail: "Erişim Açık · \(ms) ms", pingMs: ms)
        } catch {
            return ConnectionTestResult(name: name, ok: false, detail: error.localizedDescription, pingMs: nil)
        }
    }

    // MARK: - Private Helpers

    private func startVpnInterfaceMonitor() {
        updateVpnInterfaceState()
        vpnPollTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.updateVpnInterfaceState()
            }
        }
    }

    private func updateVpnInterfaceState() {
        let state = WarpVpnEngine.detectActiveSystemVpn()
        let changed = (state.active != isSystemVpnActive)
        isSystemVpnActive = state.active
        activeVpnInterface = state.interfaceName
        activeVpnIp = state.ip

        if state.active && changed {
            appendLog("Sistem VPN algılandı: \(state.interfaceName) (\(state.ip))")
            if !autoTestedOnceForVpn {
                autoTestedOnceForVpn = true
                runConnectionTests()
            }
        } else if !state.active {
            autoTestedOnceForVpn = false
        }
    }

    private func startLocalEngineQuietly() {
        let cfg = activeSplitConfig
        #if !XWIRE_FULL_VPN
        startLocalProxy(splitPos: cfg.pos, splitTlsRecord: cfg.tlsRecord)
        #endif
    }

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
                _ = keepAlive.start()
            }
        } else {
            isRunning = false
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
                refreshProfilePayloads()
            }
        }
    }

    private func refreshProfilePayloads() {
        profileServer?.updatePayloads(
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
