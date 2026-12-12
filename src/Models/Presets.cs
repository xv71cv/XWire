using System;
using System.Collections.Generic;

namespace XWire.Models
{
    public class EnginePreset
    {
        public string Id { get; set; }
        public string NameTr { get; set; }
        public string NameEn { get; set; }
        public string DescriptionTr { get; set; }
        public string DescriptionEn { get; set; }
        public string Arguments { get; set; }

        public EnginePreset(string id, string nameTr, string nameEn, string descTr, string descEn, string args)
        {
            Id = id;
            NameTr = nameTr;
            NameEn = nameEn;
            DescriptionTr = descTr;
            DescriptionEn = descEn;
            Arguments = args;
        }
    }

    public class DnsProfile
    {
        public string Id { get; set; }
        public string Name { get; set; }
        public string PrimaryV4 { get; set; }
        public string SecondaryV4 { get; set; }
        public string PrimaryV6 { get; set; }
        public string SecondaryV6 { get; set; }
        public string DoHTemplate { get; set; }
        public string DescriptionTr { get; set; }
        public string DescriptionEn { get; set; }

        public DnsProfile(string id, string name, string p4, string s4, string p6, string s6, string doh, string dTr, string dEn)
        {
            Id = id;
            Name = name;
            PrimaryV4 = p4;
            SecondaryV4 = s4;
            PrimaryV6 = p6;
            SecondaryV6 = s6;
            DoHTemplate = doh;
            DescriptionTr = dTr;
            DescriptionEn = dEn;
        }
    }

    public static class Presets
    {
        public static readonly string[] DefaultSplitApps = new string[]
        {
            "Discord",
            "DiscordPTB",
            "DiscordCanary",
            "Update",
            "RobloxPlayerBeta",
            "RobloxStudioBeta"
        };

        public static readonly string[] BrowserApps = new string[]
        {
            "chrome",
            "msedge",
            "firefox",
            "opera",
            "brave",
            "vivaldi"
        };

        public static readonly string[] TurkeyBlacklistDomains = new string[]
        {
            "discord.com",
            "discord.gg",
            "discordapp.com",
            "discordapp.net",
            "discord.media",
            "discordstatus.com",
            "discordcdn.com",
            "roblox.com",
            "rbxcdn.com",
            "wattpad.com",
            "instagram.com",
            "cdninstagram.com"
        };

        public static readonly List<EnginePreset> GoodbyeDpiPresets = new List<EnginePreset>
        {
            new EnginePreset(
                "TR_GENEL",
                "Türkiye Genel (TTL 5 + DNS)",
                "Turkey General (TTL 5 + DNS)",
                "Türk Telekom, TurkNet ve çoğu ISS için varsayılan ayar.",
                "Default setting for Turk Telekom, TurkNet and most ISPs.",
                "-5 --set-ttl 5 --dns-addr 77.88.8.8 --dns-port 1253 --dnsv6-addr 2a02:6b8::feed:0ff --dnsv6-port 1253"),

            new EnginePreset(
                "TR_SUPERONLINE_1",
                "Superonline / Kablonet — Alternatif 1 (TTL 3)",
                "Superonline / Kablonet — Alt 1 (TTL 3)",
                "Superonline ve Kablonet bağlantıları için düşük TTL profili.",
                "Low TTL profile for Superonline and Kablonet lines.",
                "-5 --set-ttl 3 --dns-addr 77.88.8.8 --dns-port 1253"),

            new EnginePreset(
                "TR_SUPERONLINE_2",
                "Superonline — Alternatif 2 (Wrong Seq)",
                "Superonline — Alt 2 (Wrong Seq)",
                "TTL çalışmadığında sıra numarası manipülasyonu dener.",
                "Tries sequence number manipulation when TTL fails.",
                "-9 --wrong-seq --dns-addr 77.88.8.8 --dns-port 1253"),

            new EnginePreset(
                "TR_TT_CLEAN",
                "Sadece Paket Bölme (DNS Değiştirmeden)",
                "Packet Split Only (Keep System DNS)",
                "DNS yönlendirmesi yapmadan yalnızca -5 --set-ttl 5 uygular.",
                "Applies -5 --set-ttl 5 without altering DNS traffic.",
                "-5 --set-ttl 5"),

            new EnginePreset(
                "TR_REVERSE_FRAG",
                "Reverse Frag + Max Payload",
                "Reverse Frag + Max Payload",
                "SNI paketlerini ters parçalamayla gönderir.",
                "Sends reverse-fragmented SNI packets.",
                "-e 2 --reverse-frag --max-payload --dns-addr 77.88.8.8 --dns-port 1253"),

            new EnginePreset(
                "CUSTOM",
                "Özel Parametreler",
                "Custom Parameters",
                "Manuel goodbyedpi.exe argümanları.",
                "Manual goodbyedpi.exe arguments.",
                "")
        };

        public static readonly List<EnginePreset> ByeDpiPresets = new List<EnginePreset>
        {
            new EnginePreset(
                "BYEDPI_TR_1",
                "Türkiye Standart (Split + OOB + TLS)",
                "Turkey Standard (Split + OOB + TLS)",
                "Genel kullanım için kararlı ByeDPI parametreleri.",
                "Stable ByeDPI parameters for general use.",
                "-s1 -o1 -Ar -o1 -At -f-1 -r1+s -As"),

            new EnginePreset(
                "BYEDPI_TR_2",
                "Superonline Alternatif (Disorder + TTL 3)",
                "Superonline Alt (Disorder + TTL 3)",
                "Katı DPI filtreleri için disorder ve TTL 3.",
                "Disorder + TTL 3 for stricter DPI filtering.",
                "-Kt,h -s0 -o1 -Ar -o1 -At -f-1 --ttl 3"),

            new EnginePreset(
                "BYEDPI_TR_3",
                "TLS Record Split + Auto Torst",
                "TLS Record Split + Auto Torst",
                "TLS kayıtlarını bölerek SNI kontrolünü atlatır.",
                "Splits TLS records to bypass SNI checks.",
                "--disorder 1 --auto=torst --tlsrec 1+s"),

            new EnginePreset(
                "CUSTOM",
                "Özel Parametreler",
                "Custom Parameters",
                "Manuel ciadpi.exe argümanları.",
                "Manual ciadpi.exe arguments.",
                "")
        };

        public static readonly List<DnsProfile> DnsProfiles = new List<DnsProfile>
        {
            new DnsProfile("Cloudflare", "Cloudflare (1.1.1.1)", "1.1.1.1", "1.0.0.1", "2606:4700:4700::1111", "2606:4700:4700::1001", "https://cloudflare-dns.com/dns-query", "Düşük gecikmeli DNS + DoH.", "Low-latency DNS + DoH."),
            new DnsProfile("Google", "Google (8.8.8.8)", "8.8.8.8", "8.8.4.4", "2001:4860:4860::8888", "2001:4860:4860::8844", "https://dns.google/dns-query", "Google Public DNS + DoH.", "Google Public DNS + DoH."),
            new DnsProfile("Quad9", "Quad9 (9.9.9.9)", "9.9.9.9", "149.112.112.112", "2620:fe::fe", "2620:fe::9", "https://dns.quad9.net/dns-query", "Zararlı alan adı korumalı DNS.", "Malware-blocking DNS."),
            new DnsProfile("AdGuard", "AdGuard (94.140.14.14)", "94.140.14.14", "94.140.15.15", "2a10:50c0::ad1:ff", "2a10:50c0::ad2:ff", "https://dns.adguard-dns.com/dns-query", "Reklam ve izleyici filtreli.", "Ad & tracker filtering."),
            new DnsProfile("CloudflareFamily", "Cloudflare Aile (1.1.1.3)", "1.1.1.3", "1.0.0.3", "2606:4700:4700::1113", "2606:4700:4700::1003", "https://family.cloudflare-dns.com/dns-query", "Aile filtresi + zararlı koruması.", "Family filter + malware blocking."),
            new DnsProfile("Yandex", "Yandex (77.88.8.8)", "77.88.8.8", "77.88.8.1", "2a02:6b8::feed:0ff", "2a02:6b8:0:1::feed:0ff", "https://common.dot.dns.yandex.net/dns-query", "GoodbyeDPI profilleriyle uyumlu.", "Compatible with GoodbyeDPI presets.")
        };
    }
}
