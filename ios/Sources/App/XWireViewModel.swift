import Foundation
import SwiftUI
import UIKit
#if XWIRE_FULL_VPN
import NetworkExtension
#endif

struct ConnectionTestResult: Identifiable {
    let id = UUID()
    let name: String
    let ok: Bool
    let detail: String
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
            return (isp.splitPos, isp.splitTlsRecord, "Önerilen (split=\(isp.splitPos), tls=\(isp.splitTlsRecord ? "evet" : "hayır"))")
        case 1:
            return (isp.altSplitPos, isp.altSplitTlsRecord, "Alternatif 1 (split=\(isp.altSplitPos), tls=\(isp.altSplitTlsRecord ? "evet" : "hayır"))")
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

        appendLog("XWire iOS hazır (\(isFullVpnBuild ? "FullVPN + PacketTunnel" : "Sideload Proxy + DoH") modu).")
        ensureProfileServerStarted()

        #if XWIRE_FULL_VPN
        refreshFullVpnState()
        #endif
    }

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
        appendLog("Bağlantı durduruldu.")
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

    func runConnectionTests() {
        guard !isTesting else { return }
        isTesting = true
        testResults = []
        appendLog("Bağlantı testi başlatılıyor...")

        let targets: [(String, String)] = [
            ("Cloudflare (1.1.1.1)", "https://1.1.1.1/cdn-cgi/trace"),
            ("Discord API", "https://discord.com/api/v9/experiments"),
            ("Roblox", "https://www.roblox.com/")
        ]

        Task {
            var collected: [ConnectionTestResult] = []
            for (label, urlStr) in targets {
                let res = await probeUrl(name: label, urlString: urlStr)
                collected.append(res)
                appendLog("Test [\(label)]: \(res.ok ? "OK" : "HATA") - \(res.detail)")
            }
            self.testResults = collected
            self.isTesting = false
        }
    }

    private func probeUrl(name: String, urlString: String) async -> ConnectionTestResult {
        guard let url = URL(string: urlString) else {
            return ConnectionTestResult(name: name, ok: false, detail: "Geçersiz URL")
        }

        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 6
        cfg.timeoutIntervalForResource = 6
        if isRunning && !isFullVpnBuild {
            cfg.connectionProxyDictionary = [
                "HTTPEnable": 1,
                "HTTPProxy": "127.0.0.1",
                "HTTPPort": Int(proxyPort),
                "HTTPSEnable": 1,
                "HTTPSProxy": "127.0.0.1",
                "HTTPSPort": Int(proxyPort)
            ]
        }

        let session = URLSession(configuration: cfg)
        var req = URLRequest(url: url)
        req.httpMethod = "HEAD"

        let start = Date()
        do {
            let (_, response) = try await session.data(for: req)
            let ms = Int(Date().timeIntervalSince(start) * 1000)
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            let ok = (200..<500).contains(code)
            return ConnectionTestResult(name: name, ok: ok, detail: "HTTP \(code) (\(ms) ms)")
        } catch {
            return ConnectionTestResult(name: name, ok: false, detail: error.localizedDescription)
        }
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
                let kept = keepAlive.start()
                appendLog(kept ? "Arka plan koruma aktif." : "Arka plan ses oturumu başlatılamadı.")
            }
            appendLog("XWire aktif: \(selectedIsp.name) — \(activeSplitConfig.label)")
        } else {
            isRunning = false
            bannerNotice = "Yerel proxy (127.0.0.1:\(proxyPort)) başlatılamadı."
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
                proto.serverAddress = "XWire Local DPI"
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
                                    self.appendLog("XWire VPN tüneli başlatıldı: \(self.selectedIsp.name)")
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
                appendLog("Yerel profil sunucusu aktif: 127.0.0.1:\(profileServerPort)")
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
