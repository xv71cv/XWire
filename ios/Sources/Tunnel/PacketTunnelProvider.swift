import Foundation
import NetworkExtension

final class PacketTunnelProvider: NEPacketTunnelProvider {
    private var proxy: DpiBypassProxy?
    private let localProxyPort: Int = 10808

    override func startTunnel(options: [String: NSObject]?, completionHandler: @escaping (Error?) -> Void) {
        let protoConfig = (protocolConfiguration as? NETunnelProviderProtocol)?.providerConfiguration ?? [:]
        let ispId = protoConfig["ispId"] as? String
        let isp = IspProfiles.byId(ispId)
        let splitPos = (protoConfig["splitPos"] as? Int) ?? isp.splitPos
        let splitTlsRecord = (protoConfig["splitTlsRecord"] as? Bool) ?? isp.splitTlsRecord
        let splitOnly = (protoConfig["splitOnly"] as? Bool) ?? true
        let dohUrlString = (protoConfig["dohUrl"] as? String) ?? isp.dohUrl
        let dnsServers = (protoConfig["dnsServers"] as? [String]) ?? [isp.dnsServer, "1.0.0.1"]

        let newProxy = DpiBypassProxy(
            port: UInt16(localProxyPort),
            splitPos: splitPos,
            splitTlsRecord: splitTlsRecord
        )
        guard newProxy.start() else {
            let err = NSError(
                domain: "com.xv71cv.xwire.tunnel",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Yerel DPI proxy başlatılamadı."]
            )
            completionHandler(err)
            return
        }
        self.proxy = newProxy

        let settings = NEPacketTunnelNetworkSettings(tunnelRemoteAddress: "127.0.0.1")
        settings.mtu = 1500

        let ipv4 = NEIPv4Settings(addresses: ["10.71.0.2"], subnetMasks: ["255.255.255.255"])
        // Keep includedRoutes empty so traffic flows via the HTTP/HTTPS proxy below without a TUN loop.
        ipv4.includedRoutes = []
        settings.ipv4Settings = ipv4

        if let dohUrl = URL(string: dohUrlString) {
            let doh = NEDNSOverHTTPSSettings(servers: dnsServers)
            doh.serverURL = dohUrl
            if splitOnly {
                doh.matchDomains = IspProfiles.defaultSplitDomains
            }
            settings.dnsSettings = doh
        } else {
            let dns = NEDNSSettings(servers: dnsServers)
            if splitOnly {
                dns.matchDomains = IspProfiles.defaultSplitDomains
            }
            settings.dnsSettings = dns
        }

        let proxySettings = NEProxySettings()
        let localServer = NEProxyServer(address: "127.0.0.1", port: localProxyPort)
        proxySettings.httpEnabled = true
        proxySettings.httpServer = localServer
        proxySettings.httpsEnabled = true
        proxySettings.httpsServer = localServer
        proxySettings.excludeSimpleHostnames = true
        if splitOnly {
            proxySettings.matchDomains = IspProfiles.defaultSplitDomains
        }
        settings.proxySettings = proxySettings

        setTunnelNetworkSettings(settings) { error in
            if let error {
                newProxy.stop()
                self.proxy = nil
                completionHandler(error)
            } else {
                completionHandler(nil)
            }
        }
    }

    override func stopTunnel(with reason: NEProviderStopReason, completionHandler: @escaping () -> Void) {
        proxy?.stop()
        proxy = nil
        completionHandler()
    }
}
