import Foundation

struct MobileIspPreset: Identifiable, Hashable {
    let id: String
    let name: String
    let note: String
    let splitPos: Int
    let splitTlsRecord: Bool
    let dnsServer: String
    let dohUrl: String
    let altSplitPos: Int
    let altSplitTlsRecord: Bool
}

struct DnsProviderPreset: Identifiable, Hashable {
    let id: String
    let name: String
    let dohUrl: String
    let serverAddresses: [String]
}

enum IspProfiles {
    static let all: [MobileIspPreset] = [
        MobileIspPreset(
            id: "turktelekom",
            name: "Türk Telekom / TT Mobil",
            note: "Fiber, VDSL ve Mobil",
            splitPos: 1,
            splitTlsRecord: true,
            dnsServer: "1.1.1.1",
            dohUrl: "https://cloudflare-dns.com/dns-query",
            altSplitPos: 2,
            altSplitTlsRecord: true
        ),
        MobileIspPreset(
            id: "superonline",
            name: "Turkcell / Superonline",
            note: "Superonline Fiber & Turkcell Mobil",
            splitPos: 2,
            splitTlsRecord: true,
            dnsServer: "1.1.1.1",
            dohUrl: "https://cloudflare-dns.com/dns-query",
            altSplitPos: 5,
            altSplitTlsRecord: false
        ),
        MobileIspPreset(
            id: "vodafone",
            name: "Vodafone / Vodafone Net",
            note: "Vodafone Mobil & Ev İnterneti",
            splitPos: 1,
            splitTlsRecord: true,
            dnsServer: "1.1.1.1",
            dohUrl: "https://cloudflare-dns.com/dns-query",
            altSplitPos: 3,
            altSplitTlsRecord: true
        ),
        MobileIspPreset(
            id: "turknet",
            name: "TurkNet",
            note: "GigaFiber & VDSL",
            splitPos: 1,
            splitTlsRecord: false,
            dnsServer: "1.1.1.1",
            dohUrl: "https://cloudflare-dns.com/dns-query",
            altSplitPos: 2,
            altSplitTlsRecord: true
        ),
        MobileIspPreset(
            id: "kablonet",
            name: "Kablonet (Türksat)",
            note: "Türksat Kablonet",
            splitPos: 2,
            splitTlsRecord: true,
            dnsServer: "1.1.1.1",
            dohUrl: "https://cloudflare-dns.com/dns-query",
            altSplitPos: 1,
            altSplitTlsRecord: false
        ),
        MobileIspPreset(
            id: "other",
            name: "Diğer ISS",
            note: "Millenicom, Netspeed, Comnet vb.",
            splitPos: 1,
            splitTlsRecord: true,
            dnsServer: "1.1.1.1",
            dohUrl: "https://cloudflare-dns.com/dns-query",
            altSplitPos: 2,
            altSplitTlsRecord: true
        )
    ]

    static let dnsProviders: [DnsProviderPreset] = [
        DnsProviderPreset(
            id: "cloudflare",
            name: "Cloudflare (1.1.1.1)",
            dohUrl: "https://cloudflare-dns.com/dns-query",
            serverAddresses: ["1.1.1.1", "1.0.0.1"]
        ),
        DnsProviderPreset(
            id: "adguard",
            name: "AdGuard DNS",
            dohUrl: "https://dns.adguard-dns.com/dns-query",
            serverAddresses: ["94.140.14.14", "94.140.15.15"]
        ),
        DnsProviderPreset(
            id: "quad9",
            name: "Quad9 (9.9.9.9)",
            dohUrl: "https://dns.quad9.net/dns-query",
            serverAddresses: ["9.9.9.9", "149.112.112.112"]
        ),
        DnsProviderPreset(
            id: "google",
            name: "Google DNS (8.8.8.8)",
            dohUrl: "https://dns.google/dns-query",
            serverAddresses: ["8.8.8.8", "8.8.4.4"]
        )
    ]

    static let defaultSplitDomains: [String] = [
        "discord.com",
        "discordapp.com",
        "discord.gg",
        "discord.media",
        "discordapp.net",
        "discord.new",
        "discord.gift",
        "dis.gd",
        "discordstatus.com",
        "discord.co",
        "discordcdn.com",
        "discordactivities.com",
        "discordapp.io",
        "roblox.com",
        "rbxcdn.com",
        "robloxlabs.com",
        "rbx.com",
        "simulprod.com",
        "rbxinfra.net"
    ]

    static func byId(_ id: String?) -> MobileIspPreset {
        all.first { $0.id == id } ?? all[0]
    }

    static func dnsById(_ id: String?) -> DnsProviderPreset {
        dnsProviders.first { $0.id == id } ?? dnsProviders[0]
    }
}
