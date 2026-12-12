using System;
using System.Collections.Generic;
using System.Net;
using System.Net.Http;
using System.Net.NetworkInformation;
using System.Threading.Tasks;
using XWire.Models;

namespace XWire.Services
{
    public static class DnsManager
    {
        public static List<NetworkAdapterInfo> GetActiveAdapters()
        {
            List<NetworkAdapterInfo> list = new List<NetworkAdapterInfo>();
            try
            {
                NetworkInterface[] nics = NetworkInterface.GetAllNetworkInterfaces();
                foreach (NetworkInterface nic in nics)
                {
                    if (nic.OperationalStatus != OperationalStatus.Up) continue;
                    if (nic.NetworkInterfaceType == NetworkInterfaceType.Loopback ||
                        nic.NetworkInterfaceType == NetworkInterfaceType.Tunnel) continue;
                    string descLower = (nic.Description ?? "").ToLowerInvariant();
                    if (descLower.Contains("virtual") || descLower.Contains("vmware") || descLower.Contains("loopback")) continue;

                    IPInterfaceProperties props = nic.GetIPProperties();
                    List<string> dnsAddrs = new List<string>();
                    foreach (IPAddress addr in props.DnsAddresses)
                    {
                        if (addr.AddressFamily == System.Net.Sockets.AddressFamily.InterNetwork)
                            dnsAddrs.Add(addr.ToString());
                    }

                    list.Add(new NetworkAdapterInfo
                    {
                        Name = nic.Name,
                        Description = nic.Description,
                        Status = nic.OperationalStatus.ToString(),
                        CurrentDns = dnsAddrs.Count > 0 ? string.Join(", ", dnsAddrs.ToArray()) : "DHCP / Otomatik"
                    });
                }
            }
            catch (Exception ex)
            {
                Logger.Error("Ağ adaptörleri okunamadı: " + ex.Message);
            }
            return list;
        }

        public static async Task<bool> ApplyDnsAsync(string adapterName, string primaryV4, string secondaryV4, string dohTemplate, bool enableDoH)
        {
            Logger.Info(string.Format("DNS uygulanıyor [{0}] -> {1} / {2} (DoH: {3})", adapterName, primaryV4, secondaryV4, enableDoH));

            CommandResult r1 = await ProcessHelper.RunCommandAsync("netsh.exe",
                string.Format("interface ipv4 set dnsservers name=\"{0}\" source=static address={1} validate=no", adapterName, primaryV4));

            if (!string.IsNullOrWhiteSpace(secondaryV4))
            {
                await ProcessHelper.RunCommandAsync("netsh.exe",
                    string.Format("interface ipv4 add dnsservers name=\"{0}\" address={1} index=2 validate=no", adapterName, secondaryV4));
            }

            if (enableDoH && !string.IsNullOrWhiteSpace(dohTemplate))
            {
                // Windows 11 native DoH configuration via netsh dns
                await ProcessHelper.RunCommandAsync("netsh.exe",
                    string.Format("dns add encryption server={0} dohtemplate={1} autoupgrade=yes udpfallback=no", primaryV4, dohTemplate));
                if (!string.IsNullOrWhiteSpace(secondaryV4))
                {
                    await ProcessHelper.RunCommandAsync("netsh.exe",
                        string.Format("dns add encryption server={0} dohtemplate={1} autoupgrade=yes udpfallback=no", secondaryV4, dohTemplate));
                }
                Logger.Info("Windows DoH (DNS-over-HTTPS) şablonu yapılandırıldı.");
            }

            await FlushDnsAsync();

            if (r1.Success)
            {
                Logger.Success(string.Format("{0} adaptörü için DNS başarıyla güncellendi.", adapterName));
                return true;
            }
            else
            {
                Logger.Error("DNS uygulanırken hata oluştu (Yönetici yetkisi gerekebilir): " + r1.StdOut + " " + r1.StdErr);
                return false;
            }
        }

        public static async Task ApplyDnsToAllActiveAdaptersAsync(DnsProfile profile, bool enableDoH)
        {
            List<NetworkAdapterInfo> adapters = GetActiveAdapters();
            if (adapters.Count == 0)
            {
                Logger.Warn("Aktif ağ adaptörü bulunamadı.");
                return;
            }
            foreach (NetworkAdapterInfo a in adapters)
            {
                await ApplyDnsAsync(a.Name, profile.PrimaryV4, profile.SecondaryV4, profile.DoHTemplate, enableDoH);
            }
        }

        public static async Task ResetAdapterToDhcpAsync(string adapterName)
        {
            Logger.Info("DNS otomatik (DHCP) moduna sıfırlanıyor: " + adapterName);
            await ProcessHelper.RunCommandAsync("netsh.exe",
                string.Format("interface ipv4 set dnsservers name=\"{0}\" source=dhcp", adapterName));
            await ProcessHelper.RunCommandAsync("netsh.exe",
                string.Format("interface ipv6 set dnsservers name=\"{0}\" source=dhcp", adapterName));
            await FlushDnsAsync();
            Logger.Success(adapterName + " DNS ayarları sıfırlandı.");
        }

        public static async Task ResetAllAdaptersToDhcpAsync()
        {
            List<NetworkAdapterInfo> adapters = GetActiveAdapters();
            foreach (NetworkAdapterInfo a in adapters)
            {
                await ResetAdapterToDhcpAsync(a.Name);
            }
        }

        public static async Task FlushDnsAsync()
        {
            CommandResult r = await ProcessHelper.RunCommandAsync("ipconfig.exe", "/flushdns");
            if (r.Success) Logger.Info("Windows DNS önbelleği temizlendi.");
        }

        public static async Task<string> RunConnectivityCheckAsync()
        {
            List<string> lines = new List<string>();
            string[][] targets = new string[][]
            {
                new string[] { "Cloudflare 1.1.1.1", "https://1.1.1.1/cdn-cgi/trace" },
                new string[] { "Discord Gateway", "https://discord.com/api/v10/gateway" },
                new string[] { "Roblox Web", "https://www.roblox.com/" },
                new string[] { "GitHub API", "https://api.github.com/" }
            };

            using (HttpClient client = new HttpClient())
            {
                client.Timeout = TimeSpan.FromSeconds(6);
                client.DefaultRequestHeaders.Add("User-Agent", "XWire-Test/1.0");

                foreach (string[] t in targets)
                {
                    System.Diagnostics.Stopwatch sw = System.Diagnostics.Stopwatch.StartNew();
                    try
                    {
                        using (HttpResponseMessage resp = await client.GetAsync(t[1]))
                        {
                            sw.Stop();
                            lines.Add(string.Format("[OK] {0,-18} -> HTTP {1} ({2} ms)", t[0], (int)resp.StatusCode, sw.ElapsedMilliseconds));
                        }
                    }
                    catch (Exception ex)
                    {
                        sw.Stop();
                        string msg = ex.InnerException != null ? ex.InnerException.Message : ex.Message;
                        lines.Add(string.Format("[X ] {0,-18} -> Erişilemedi ({1})", t[0], msg));
                    }
                }
            }
            string report = string.Join(Environment.NewLine, lines.ToArray());
            Logger.Info("Bağlantı testi tamamlandı:\n" + report);
            return report;
        }
    }
}
