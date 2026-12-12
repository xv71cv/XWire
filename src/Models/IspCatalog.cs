using System;
using System.Collections.Generic;

namespace XWire.Models
{
    public enum SetupEngineKind
    {
        GoodbyeDpi,
        ByeDpiSplit,
        WireSockWarp
    }

    public class IspMethod
    {
        public string LabelTr { get; set; }
        public string LabelEn { get; set; }
        public SetupEngineKind Engine { get; set; }
        public string Arguments { get; set; }
        public bool UseBlacklist { get; set; }

        public IspMethod(string labelTr, string labelEn, SetupEngineKind engine, string args, bool useBlacklist = false)
        {
            LabelTr = labelTr;
            LabelEn = labelEn;
            Engine = engine;
            Arguments = args;
            UseBlacklist = useBlacklist;
        }
    }

    public class IspProfile
    {
        public string Id { get; set; }
        public string Name { get; set; }
        public string ShortNoteTr { get; set; }
        public string ShortNoteEn { get; set; }
        public List<IspMethod> Methods { get; set; }

        public IspProfile(string id, string name, string noteTr, string noteEn, params IspMethod[] methods)
        {
            Id = id;
            Name = name;
            ShortNoteTr = noteTr;
            ShortNoteEn = noteEn;
            Methods = new List<IspMethod>(methods);
        }
    }

    public static class IspCatalog
    {
        public static readonly List<IspProfile> Providers = new List<IspProfile>
        {
            new IspProfile(
                "turktelekom",
                "Türk Telekom",
                "TT Fiber / VDSL / ADSL",
                "Turk Telekom Fiber / VDSL / ADSL",
                new IspMethod("GoodbyeDPI — Türkiye Standart (TTL 5 + DNS)", "GoodbyeDPI — Turkey Standard (TTL 5 + DNS)", SetupEngineKind.GoodbyeDpi,
                    "-5 --set-ttl 5 --dns-addr 77.88.8.8 --dns-port 1253 --dnsv6-addr 2a02:6b8::feed:0ff --dnsv6-port 1253"),
                new IspMethod("GoodbyeDPI — Alternatif (Sadece Paket Bölme)", "GoodbyeDPI — Alt (Packet Split Only)", SetupEngineKind.GoodbyeDpi,
                    "-5 --set-ttl 5"),
                new IspMethod("GoodbyeDPI — Reverse Frag", "GoodbyeDPI — Reverse Frag", SetupEngineKind.GoodbyeDpi,
                    "-e 2 --reverse-frag --max-payload --dns-addr 77.88.8.8 --dns-port 1253"),
                new IspMethod("WireSock + WARP (Sadece Discord/Oyun)", "WireSock + WARP (Split-Tunnel)", SetupEngineKind.WireSockWarp, "")
            ),

            new IspProfile(
                "superonline",
                "Superonline",
                "Turkcell Fiber / Superbox",
                "Turkcell Superonline / Superbox",
                new IspMethod("GoodbyeDPI — Superonline TTL 3", "GoodbyeDPI — Superonline TTL 3", SetupEngineKind.GoodbyeDpi,
                    "-5 --set-ttl 3 --dns-addr 77.88.8.8 --dns-port 1253"),
                new IspMethod("GoodbyeDPI — Superonline Wrong Seq", "GoodbyeDPI — Superonline Wrong Seq", SetupEngineKind.GoodbyeDpi,
                    "-9 --wrong-seq --dns-addr 77.88.8.8 --dns-port 1253"),
                new IspMethod("WireSock + WARP (Superonline Kesin Çözüm)", "WireSock + WARP (Reliable Split-Tunnel)", SetupEngineKind.WireSockWarp, ""),
                new IspMethod("ByeDPI Split-Tunnel (Disorder + TTL 3)", "ByeDPI Split-Tunnel (Disorder + TTL 3)", SetupEngineKind.ByeDpiSplit,
                    "-Kt,h -s0 -o1 -Ar -o1 -At -f-1 --ttl 3")
            ),

            new IspProfile(
                "turknet",
                "TurkNet",
                "GigaFiber / VDSL",
                "TurkNet GigaFiber / VDSL",
                new IspMethod("GoodbyeDPI — TurkNet Standart (TTL 5)", "GoodbyeDPI — TurkNet Standard (TTL 5)", SetupEngineKind.GoodbyeDpi,
                    "-5 --set-ttl 5 --dns-addr 77.88.8.8 --dns-port 1253 --dnsv6-addr 2a02:6b8::feed:0ff --dnsv6-port 1253"),
                new IspMethod("GoodbyeDPI — Temiz Bölme (-5 --set-ttl 5)", "GoodbyeDPI — Clean Split (-5 --set-ttl 5)", SetupEngineKind.GoodbyeDpi,
                    "-5 --set-ttl 5"),
                new IspMethod("ByeDPI Split-Tunnel (Yerel SOCKS5)", "ByeDPI Split-Tunnel (Local SOCKS5)", SetupEngineKind.ByeDpiSplit,
                    "-s1 -o1 -Ar -o1 -At -f-1 -r1+s -As"),
                new IspMethod("WireSock + WARP (Split-Tunnel)", "WireSock + WARP (Split-Tunnel)", SetupEngineKind.WireSockWarp, "")
            ),

            new IspProfile(
                "kablonet",
                "Kablonet (Türksat)",
                "Türksat Kablonet",
                "Turksat Kablonet",
                new IspMethod("GoodbyeDPI — Kablonet TTL 3 + DNS", "GoodbyeDPI — Kablonet TTL 3 + DNS", SetupEngineKind.GoodbyeDpi,
                    "-5 --set-ttl 3 --dns-addr 77.88.8.8 --dns-port 1253"),
                new IspMethod("GoodbyeDPI — Wrong Seq (Mod 9)", "GoodbyeDPI — Wrong Seq (Mode 9)", SetupEngineKind.GoodbyeDpi,
                    "-9 --wrong-seq --dns-addr 77.88.8.8 --dns-port 1253"),
                new IspMethod("WireSock + WARP (Split-Tunnel)", "WireSock + WARP (Split-Tunnel)", SetupEngineKind.WireSockWarp, ""),
                new IspMethod("ByeDPI Split-Tunnel", "ByeDPI Split-Tunnel", SetupEngineKind.ByeDpiSplit,
                    "-s1 -o1 -Ar -o1 -At -f-1 -r1+s -As")
            ),

            new IspProfile(
                "vodafone",
                "Vodafone Net",
                "Vodafone Fiber / Ev İnterneti",
                "Vodafone Home Fiber / DSL",
                new IspMethod("GoodbyeDPI — Vodafone Standart (TTL 5)", "GoodbyeDPI — Vodafone Standard (TTL 5)", SetupEngineKind.GoodbyeDpi,
                    "-5 --set-ttl 5 --dns-addr 77.88.8.8 --dns-port 1253"),
                new IspMethod("GoodbyeDPI — Reverse Frag", "GoodbyeDPI — Reverse Frag", SetupEngineKind.GoodbyeDpi,
                    "-e 2 --reverse-frag --max-payload --dns-addr 77.88.8.8 --dns-port 1253"),
                new IspMethod("GoodbyeDPI — Wrong Seq (Mod 9)", "GoodbyeDPI — Wrong Seq (Mode 9)", SetupEngineKind.GoodbyeDpi,
                    "-9 --wrong-seq --dns-addr 77.88.8.8 --dns-port 1253"),
                new IspMethod("WireSock + WARP (Split-Tunnel)", "WireSock + WARP (Split-Tunnel)", SetupEngineKind.WireSockWarp, "")
            ),

            new IspProfile(
                "alt_iss",
                "Millenicom / Netspeed / Diğer",
                "Comnet, GIBIRNet, Poyraznet vb.",
                "Millenicom, Netspeed, Comnet & Others",
                new IspMethod("GoodbyeDPI — Türkiye Genel (TTL 5)", "GoodbyeDPI — Turkey General (TTL 5)", SetupEngineKind.GoodbyeDpi,
                    "-5 --set-ttl 5 --dns-addr 77.88.8.8 --dns-port 1253 --dnsv6-addr 2a02:6b8::feed:0ff --dnsv6-port 1253"),
                new IspMethod("GoodbyeDPI — Alternatif TTL 4", "GoodbyeDPI — Alt TTL 4", SetupEngineKind.GoodbyeDpi,
                    "-5 --set-ttl 4 --dns-addr 77.88.8.8 --dns-port 1253"),
                new IspMethod("ByeDPI Split-Tunnel", "ByeDPI Split-Tunnel", SetupEngineKind.ByeDpiSplit,
                    "-s1 -o1 -Ar -o1 -At -f-1 -r1+s -As"),
                new IspMethod("WireSock + WARP (Split-Tunnel)", "WireSock + WARP (Split-Tunnel)", SetupEngineKind.WireSockWarp, "")
            ),

            new IspProfile(
                "mobil",
                "Mobil / Hotspot",
                "Telefon interneti (Turkcell, TT, VF)",
                "Mobile Hotspot / Cellular",
                new IspMethod("WireSock + WARP (Mobil En Kararlı)", "WireSock + WARP (Best for Cellular)", SetupEngineKind.WireSockWarp, ""),
                new IspMethod("ByeDPI Split-Tunnel (TLS Record Split)", "ByeDPI Split-Tunnel (TLS Record Split)", SetupEngineKind.ByeDpiSplit,
                    "--disorder 1 --auto=torst --tlsrec 1+s"),
                new IspMethod("GoodbyeDPI — Reverse Frag", "GoodbyeDPI — Reverse Frag", SetupEngineKind.GoodbyeDpi,
                    "-e 2 --reverse-frag --max-payload --dns-addr 77.88.8.8 --dns-port 1253")
            ),

            new IspProfile(
                "warp_only",
                "Sadece Discord / Uygulama",
                "Hız kayıpsız WARP Split-Tunnel (Tüm ISS)",
                "Zero-slowdown WARP Split-Tunnel (Any ISP)",
                new IspMethod("WireSock + Cloudflare WARP (Split-Tunnel)", "WireSock + Cloudflare WARP (Split-Tunnel)", SetupEngineKind.WireSockWarp, ""),
                new IspMethod("ByeDPI + ProxiFyre (VPN'siz Split-Tunnel)", "ByeDPI + ProxiFyre (No-VPN Split-Tunnel)", SetupEngineKind.ByeDpiSplit,
                    "-s1 -o1 -Ar -o1 -At -f-1 -r1+s -As")
            )
        };

        public static IspProfile FindById(string id)
        {
            if (!string.IsNullOrEmpty(id))
            {
                foreach (IspProfile p in Providers)
                {
                    if (string.Equals(p.Id, id, StringComparison.OrdinalIgnoreCase))
                        return p;
                }
            }
            return Providers[0];
        }
    }
}
