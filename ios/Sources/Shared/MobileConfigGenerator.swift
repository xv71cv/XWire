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
        let serverAddrXml = provider.serverAddresses
            .map { "\t\t\t\t\t<string>\(escapeXml($0))</string>" }
            .joined(separator: "\n")

        let matchDomainsXml: String
        if splitOnly {
            let domainItems = domains
                .map { "\t\t\t\t\t<string>\(escapeXml($0))</string>" }
                .joined(separator: "\n")
            matchDomainsXml = """
            \t\t\t<key>OnDemandRules</key>
            \t\t\t<array>
            \t\t\t\t<dict>
            \t\t\t\t\t<key>Action</key>
            \t\t\t\t\t<string>Connect</string>
            \t\t\t\t</dict>
            \t\t\t</array>
            \t\t\t<key>DNSSettings</key>
            \t\t\t<dict>
            \t\t\t\t<key>DNSProtocol</key>
            \t\t\t\t<string>HTTPS</string>
            \t\t\t\t<key>ServerURL</key>
            \t\t\t\t<string>\(escapeXml(provider.dohUrl))</string>
            \t\t\t\t<key>ServerAddresses</key>
            \t\t\t\t<array>
            \(serverAddrXml)
            \t\t\t\t</array>
            \t\t\t\t<key>SupplementalMatchDomains</key>
            \t\t\t\t<array>
            \(domainItems)
            \t\t\t\t</array>
            \t\t\t</dict>
            """
        } else {
            matchDomainsXml = """
            \t\t\t<key>OnDemandRules</key>
            \t\t\t<array>
            \t\t\t\t<dict>
            \t\t\t\t\t<key>Action</key>
            \t\t\t\t\t<string>Connect</string>
            \t\t\t\t</dict>
            \t\t\t</array>
            \t\t\t<key>DNSSettings</key>
            \t\t\t<dict>
            \t\t\t\t<key>DNSProtocol</key>
            \t\t\t\t<string>HTTPS</string>
            \t\t\t\t<key>ServerURL</key>
            \t\t\t\t<string>\(escapeXml(provider.dohUrl))</string>
            \t\t\t\t<key>ServerAddresses</key>
            \t\t\t\t<array>
            \(serverAddrXml)
            \t\t\t\t</array>
            \t\t\t</dict>
            """
        }

        let scopeLabel = splitOnly ? "GearUP Split (Roblox & Discord)" : "1.1.1.1 Turbo (Tüm Cihaz)"
        let profileSuffix = splitOnly ? "split" : "all"

        let dnsPayload = """
        \t\t<dict>
        \(matchDomainsXml)
        \t\t\t<key>PayloadDescription</key>
        \t\t\t<string>XWire Şifreli DNS (DoH) - \(escapeXml(provider.name)) [\(scopeLabel)]</string>
        \t\t\t<key>PayloadDisplayName</key>
        \t\t\t<string>XWire DNS (\(escapeXml(provider.name)))</string>
        \t\t\t<key>PayloadIdentifier</key>
        \t\t\t<string>com.xv71cv.xwire.dns.\(provider.id).\(profileSuffix)</string>
        \t\t\t<key>PayloadType</key>
        \t\t\t<string>com.apple.dnsSettings.managed</string>
        \t\t\t<key>PayloadUUID</key>
        \t\t\t<string>8C41B2D0-7F1A-4D7E-9A55-7101C0000001</string>
        \t\t\t<key>PayloadVersion</key>
        \t\t\t<integer>1</integer>
        \t\t</dict>
        """

        let trimmedSsid = wifiSsid.trimmingCharacters(in: .whitespacesAndNewlines)
        var payloads = [dnsPayload]

        if !trimmedSsid.isEmpty && !pacUrl.isEmpty {
            let passwordBlock: String
            let encryptionType: String
            if !wifiPassword.isEmpty {
                encryptionType = "Any"
                passwordBlock = """
                \t\t\t<key>Password</key>
                \t\t\t<string>\(escapeXml(wifiPassword))</string>
                """
            } else {
                encryptionType = "None"
                passwordBlock = ""
            }

            let wifiPayload = """
            \t\t<dict>
            \t\t\t<key>AutoJoin</key>
            \t\t\t<true/>
            \t\t\t<key>CaptiveBypass</key>
            \t\t\t<false/>
            \t\t\t<key>EncryptionType</key>
            \t\t\t<string>\(encryptionType)</string>
            \t\t\t<key>HIDDEN_NETWORK</key>
            \t\t\t<false/>
            \(passwordBlock)
            \t\t\t<key>PayloadDescription</key>
            \t\t\t<string>XWire Otomatik DPI/SNI Proxy Tüneli (\(escapeXml(trimmedSsid)))</string>
            \t\t\t<key>PayloadDisplayName</key>
            \t\t\t<string>XWire Wi-Fi Tüneli (\(escapeXml(trimmedSsid)))</string>
            \t\t\t<key>PayloadIdentifier</key>
            \t\t\t<string>com.xv71cv.xwire.wifi.tunnel</string>
            \t\t\t<key>PayloadType</key>
            \t\t\t<string>com.apple.wifi.managed</string>
            \t\t\t<key>PayloadUUID</key>
            \t\t\t<string>8C41B2D0-7F1A-4D7E-9A55-7101C0000003</string>
            \t\t\t<key>PayloadVersion</key>
            \t\t\t<integer>1</integer>
            \t\t\t<key>ProxyPACFallbackAllowed</key>
            \t\t\t<true/>
            \t\t\t<key>ProxyPACURL</key>
            \t\t\t<string>\(escapeXml(pacUrl))</string>
            \t\t\t<key>ProxyType</key>
            \t\t\t<string>Auto</string>
            \t\t\t<key>SSID_STR</key>
            \t\t\t<string>\(escapeXml(trimmedSsid))</string>
            \t\t</dict>
            """
            payloads.append(wifiPayload)
        }

        let joinedPayloads = payloads.joined(separator: "\n")

        return """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
        \t<key>PayloadContent</key>
        \t<array>
        \(joinedPayloads)
        \t</array>
        \t<key>PayloadDescription</key>
        \t<string>XWire Kendi Ağ &amp; Şifreli DNS Profili (\(scopeLabel)). Ayarlar &gt; Genel &gt; VPN ve Aygıt Yönetimi üzerinden tek tıkla kaldırılabilir.</string>
        \t<key>PayloadDisplayName</key>
        \t<string>XWire Kendi Ağ &amp; VPN/DPI Profili</string>
        \t<key>PayloadIdentifier</key>
        \t<string>com.xv71cv.xwire.profile.\(provider.id).\(profileSuffix)</string>
        \t<key>PayloadOrganization</key>
        \t<string>xv71cv / XWire</string>
        \t<key>PayloadRemovalDisallowed</key>
        \t<false/>
        \t<key>PayloadType</key>
        \t<string>Configuration</string>
        \t<key>PayloadUUID</key>
        \t<string>8C41B2D0-7F1A-4D7E-9A55-7101C0000002</string>
        \t<key>PayloadVersion</key>
        \t<integer>1</integer>
        </dict>
        </plist>
        """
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

    private static func escapeXml(_ input: String) -> String {
        input
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&apos;")
    }
}
