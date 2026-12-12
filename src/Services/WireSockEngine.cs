using System;
using System.Collections.Generic;
using System.IO;
using System.Text;
using System.Threading.Tasks;
using XWire.Models;

namespace XWire.Services
{
    public static class WireSockEngine
    {
        public static string EngineDir
        {
            get
            {
                string d = Path.Combine(AppConfig.ToolsDir, "wiresock");
                if (!Directory.Exists(d)) Directory.CreateDirectory(d);
                return d;
            }
        }

        public static string WgcfExePath
        {
            get { return Path.Combine(EngineDir, "wgcf.exe"); }
        }

        public static string WireSockConfigPath
        {
            get { return Path.Combine(EngineDir, "xwire-warp.conf"); }
        }

        public static string FindInstalledWireSockCli()
        {
            string[] candidates = new string[]
            {
                Path.Combine(EngineDir, "wiresock-client.exe"),
                @"C:\Program Files\WireSock VPN Client\bin\wiresock-client.exe",
                @"C:\Program Files\WireSock Secure Connect\bin\wiresock-client.exe",
                @"C:\Program Files (x86)\WireSock VPN Client\bin\wiresock-client.exe",
                @"C:\Program Files\WireSock\bin\wiresock-client.exe"
            };
            foreach (string c in candidates)
            {
                if (File.Exists(c)) return c;
            }
            return GitHubDownloader.FindFileRecursive(EngineDir, "wiresock-client.exe");
        }

        public static string BuildSplitTunnelConfig(string rawWgcfProfile, AppConfig cfg)
        {
            List<string> apps = new List<string>();
            if (cfg != null && cfg.SplitApps != null)
            {
                foreach (string a in cfg.SplitApps)
                {
                    string clean = (a ?? "").Trim();
                    if (!string.IsNullOrEmpty(clean) && !apps.Contains(clean))
                        apps.Add(clean);
                }
            }
            if (cfg != null && cfg.IncludeBrowsers)
            {
                foreach (string b in Presets.BrowserApps)
                {
                    if (!apps.Contains(b)) apps.Add(b);
                }
            }

            string allowedAppsLine = "AllowedApps = " + string.Join(", ", apps.ToArray());
            string disallowedIpsLine = "DisallowedIPs = 10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16";

            StringBuilder sb = new StringBuilder();
            string[] lines = (rawWgcfProfile ?? "").Split(new string[] { "\r\n", "\n" }, StringSplitOptions.None);
            bool injectedPeer = false;

            foreach (string line in lines)
            {
                string trimmed = line.Trim();
                if (trimmed.StartsWith("AllowedApps", StringComparison.OrdinalIgnoreCase) ||
                    trimmed.StartsWith("DisallowedIPs", StringComparison.OrdinalIgnoreCase))
                {
                    continue;
                }
                if (trimmed.StartsWith("Endpoint", StringComparison.OrdinalIgnoreCase))
                {
                    sb.AppendLine("Endpoint = engage.cloudflareclient.com:2408");
                    continue;
                }
                sb.AppendLine(line);
                if (trimmed.Equals("[Peer]", StringComparison.OrdinalIgnoreCase) && !injectedPeer)
                {
                    sb.AppendLine(allowedAppsLine);
                    sb.AppendLine(disallowedIpsLine);
                    injectedPeer = true;
                }
            }

            return sb.ToString();
        }

        public static async Task<bool> EnsureWgcfAsync(Action<int> onProgress = null)
        {
            if (File.Exists(WgcfExePath)) return true;

            GitHubAsset asset = await GitHubDownloader.FindLatestReleaseAssetAsync("ViRb3/wgcf",
                delegate(string n) { return n.Contains("windows") && (n.Contains("amd64") || n.Contains("x64")) && n.EndsWith(".exe"); });

            if (asset == null)
            {
                Logger.Error("wgcf Windows sürümü GitHub üzerinde bulunamadı.");
                return false;
            }

            await GitHubDownloader.DownloadFileAsync(asset.DownloadUrl, WgcfExePath, onProgress);
            return File.Exists(WgcfExePath);
        }

        public static async Task<bool> EnsureWireSockInstalledAsync(Action<int> onProgress = null)
        {
            string existing = FindInstalledWireSockCli();
            if (!string.IsNullOrEmpty(existing))
            {
                Logger.Info("WireSock bulundu: " + existing);
                return true;
            }

            Logger.Info("WireSock kurulum paketi indiriliyor...");
            GitHubAsset asset = await GitHubDownloader.FindLatestReleaseAssetAsync("wiresock/WireSockUI",
                delegate(string n) { return n.EndsWith(".msi") && (n.Contains("x64") || !n.Contains("arm")); });

            if (asset == null)
            {
                asset = await GitHubDownloader.FindLatestReleaseAssetAsync("wiresock/wiresock-vpn-client",
                    delegate(string n) { return n.EndsWith(".msi") || n.EndsWith(".zip"); });
            }

            if (asset == null)
            {
                Logger.Warn("WireSock otomatik paketi bulunamadı. Lütfen wiresock.net üzerinden kurup tekrar deneyin.");
                return false;
            }

            string dlPath = Path.Combine(EngineDir, asset.Name);
            await GitHubDownloader.DownloadFileAsync(asset.DownloadUrl, dlPath, onProgress);

            if (dlPath.EndsWith(".msi", StringComparison.OrdinalIgnoreCase))
            {
                Logger.Info("WireSock MSI sessiz kurulumu çalışıyor...");
                CommandResult res = await ProcessHelper.RunCommandAsync("msiexec.exe",
                    string.Format("/i \"{0}\" /qn /norestart", dlPath), EngineDir, 120000);
                if (!res.Success)
                {
                    Logger.Warn("Sessiz MSI kurulumu tamamlanamadı (kod: " + res.ExitCode + "), kurulum penceresi açılıyor...");
                    await ProcessHelper.RunCommandAsync("msiexec.exe", string.Format("/i \"{0}\"", dlPath), EngineDir, 180000);
                }
            }
            else if (dlPath.EndsWith(".zip", StringComparison.OrdinalIgnoreCase))
            {
                await GitHubDownloader.ExtractZipOverwriteAsync(dlPath, EngineDir);
            }

            return !string.IsNullOrEmpty(FindInstalledWireSockCli());
        }

        public static async Task<bool> GenerateWarpSplitConfigAsync(AppConfig cfg)
        {
            if (!await EnsureWgcfAsync()) return false;

            string accountPath = Path.Combine(EngineDir, "wgcf-account.toml");
            string profilePath = Path.Combine(EngineDir, "wgcf-profile.conf");

            if (!File.Exists(accountPath))
            {
                Logger.Info("Cloudflare WARP hesabı (wgcf) oluşturuluyor...");
                CommandResult reg = await ProcessHelper.RunCommandAsync(WgcfExePath, "register --accept-tos", EngineDir, 45000);
                if (!reg.Success && !File.Exists(accountPath))
                {
                    Logger.Error("wgcf kayıt başarısız: " + reg.StdOut + " " + reg.StdErr);
                    return false;
                }
            }

            Logger.Info("WARP WireGuard profili üretiliyor...");
            CommandResult gen = await ProcessHelper.RunCommandAsync(WgcfExePath, "generate", EngineDir, 30000);
            if (!File.Exists(profilePath))
            {
                Logger.Error("wgcf-profile.conf oluşturulamadı: " + gen.StdOut + " " + gen.StdErr);
                return false;
            }

            string raw = File.ReadAllText(profilePath);
            string built = BuildSplitTunnelConfig(raw, cfg);
            File.WriteAllText(WireSockConfigPath, built, Encoding.UTF8);
            Logger.Success("XWire WARP profili hazırlandı.");
            return true;
        }

        public static async Task<bool> RunStandardSetupAsync(AppConfig cfg, Action<int> onProgress = null)
        {
            Logger.Info("Standart Kurulum (WireSock + WARP) başlatılıyor...");

            if (onProgress != null) onProgress(10);
            if (!await EnsureWgcfAsync(delegate(int p) { if (onProgress != null) onProgress(10 + (p / 4)); }))
                return false;

            if (onProgress != null) onProgress(35);
            if (!await GenerateWarpSplitConfigAsync(cfg))
                return false;

            if (onProgress != null) onProgress(55);
            if (!await EnsureWireSockInstalledAsync(delegate(int p) { if (onProgress != null) onProgress(55 + (p / 4)); }))
                return false;

            string wsCli = FindInstalledWireSockCli();
            if (string.IsNullOrEmpty(wsCli))
            {
                Logger.Error("wiresock-client.exe bulunamadı.");
                return false;
            }

            if (cfg.AutoApplyDns)
            {
                await DnsManager.ApplyDnsToAllActiveAdaptersAsync(Presets.DnsProfiles[0], cfg.EnableDoH);
            }

            if (onProgress != null) onProgress(85);
            await ServiceManager.StopAndDeleteServiceAsync(ServiceManager.SvcGoodbyeDpi, true);

            string binPath = string.Format("\"{0}\" run -config \"{1}\" -log-level none", wsCli, WireSockConfigPath);
            bool ok = await ServiceManager.CreateAndStartServiceAsync(
                ServiceManager.SvcWireSock,
                "XWire WireSock WARP Split-Tunnel",
                binPath);

            if (!ok)
            {
                Logger.Info("Servis kurulamadı, anlık arka plan WireSock başlatılıyor...");
                ok = ServiceManager.StartInteractiveProcess(
                    ServiceManager.SvcWireSock,
                    wsCli,
                    string.Format("run -config \"{0}\" -log-level info", WireSockConfigPath),
                    EngineDir);
            }

            if (onProgress != null) onProgress(100);
            if (ok) Logger.Success("Standart Kurulum tamamlandı.");
            return ok;
        }
    }
}
