import Foundation

enum MobileConfigGenerator {
    static func buildDnsProfileXml(
        provider: DnsProviderPreset,
        splitOnly: Bool,
        domains: [String] = IspProfiles.defaultSplitDomains
    ) -> String {
        buildCombinedXWireProfileXml(
            provider: provider,
            splitOnly: splitOnly,
            wifiSsid: "",
            wifiPassword: "",
            pacUrl: "",
            domains: domains
        )
    }

    static func buildCombinedXWireProfileXml(
        provider: DnsProviderPreset,
        splitOnly: Bool,
        wifiSsid: String,
        wifiPassword: String,
        pacUrl: String,
        domains: [String] = IspProfiles.defaultSplitDomains
    ) -> String {
        let scopeLabel = splitOnly ? "GearUP Split (Roblox & Discord)" : "1.1.1.1 Turbo (Tüm Cihaz)"
        let profileSuffix = splitOnly ? "split" : "all"

        var dnsSettings: [String: Any] = [
            "DNSProtocol": "HTTPS",
            "ServerURL": provider.dohUrl,
            "ServerAddresses": provider.serverAddresses
        ]
        if splitOnly {
            dnsSettings["SupplementalMatchDomains"] = domains
        }

        let dnsPayload: [String: Any] = [
            "OnDemandRules": [
                ["Action": "Connect"]
            ],
            "DNSSettings": dnsSettings,
            "PayloadDescription": "XWire Şifreli DNS (DoH) - \(provider.name) [\(scopeLabel)]",
            "PayloadDisplayName": "XWire DNS (\(provider.name))",
            "PayloadIdentifier": "com.xv71cv.xwire.dns.\(provider.id).\(profileSuffix)",
            "PayloadType": "com.apple.dnsSettings.managed",
            "PayloadUUID": UUID().uuidString,
            "PayloadVersion": 1
        ]

        var payloads: [[String: Any]] = [dnsPayload]

        let trimmedSsid = wifiSsid.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedSsid.isEmpty && !pacUrl.isEmpty {
            var wifiPayload: [String: Any] = [
                "AutoJoin": true,
                "EncryptionType": wifiPassword.isEmpty ? "None" : "Any",
                "HIDDEN_NETWORK": false,
                "PayloadDescription": "XWire Otomatik DPI/SNI Proxy Tüneli (\(trimmedSsid))",
                "PayloadDisplayName": "XWire Wi-Fi Tüneli (\(trimmedSsid))",
                "PayloadIdentifier": "com.xv71cv.xwire.wifi.tunnel",
                "PayloadType": "com.apple.wifi.managed",
                "PayloadUUID": UUID().uuidString,
                "PayloadVersion": 1,
                "ProxyPACFallbackAllowed": true,
                "ProxyPACURL": pacUrl,
                "ProxyType": "Auto",
                "SSID_STR": trimmedSsid
            ]
            if !wifiPassword.isEmpty {
                wifiPayload["Password"] = wifiPassword
            }
            payloads.append(wifiPayload)
        }

        let rootProfile: [String: Any] = [
            "PayloadContent": payloads,
            "PayloadDescription": "XWire Kendi Ağ & Şifreli DNS Profili (\(scopeLabel)). Ayarlar > Genel > VPN ve Aygıt Yönetimi üzerinden tek tıkla kaldırılabilir.",
            "PayloadDisplayName": "XWire Kendi Ağ & VPN/DPI Profili",
            "PayloadIdentifier": "com.xv71cv.xwire.profile.\(provider.id).\(profileSuffix)",
            "PayloadOrganization": "xv71cv / XWire",
            "PayloadRemovalDisallowed": false,
            "PayloadType": "Configuration",
            "PayloadUUID": UUID().uuidString,
            "PayloadVersion": 1
        ]

        if let xmlData = try? PropertyListSerialization.data(
            fromPropertyList: rootProfile,
            format: .xml,
            options: 0
        ), let xmlString = String(data: xmlData, encoding: .utf8) {
            return xmlString
        }
        return ""
    }

    static func buildPacScript(
        proxyPort: UInt16 = 10808,
        splitOnly: Bool,
        domains: [String] = IspProfiles.defaultSplitDomains
    ) -> String {
        let localBypass = """
            if (isPlainHostName(host) ||
                shExpMatch(host, "*.local") ||
                host == "localhost" ||
                host == "127.0.0.1" ||
                shExpMatch(host, "192.168.*") ||
                shExpMatch(host, "10.*") ||
                shExpMatch(host, "172.16.*")) {
                return "DIRECT";
            }
        """

        if !splitOnly {
            return """
            function FindProxyForURL(url, host) {
            \(localBypass)
                return "PROXY 127.0.0.1:\(proxyPort); DIRECT";
            }
            """
        }

        let checks = domains.map { domain in
            "        dnsDomainIs(host, \".\(domain)\") || host == \"\(domain)\""
        }.joined(separator: " ||\n")

        return """
        function FindProxyForURL(url, host) {
        \(localBypass)
            if (
        \(checks)
            ) {
                return "PROXY 127.0.0.1:\(proxyPort); DIRECT";
            }
            return "DIRECT";
        }
        """
    }
}
