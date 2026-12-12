using System;
using System.Collections.Generic;
using System.IO;
using System.Text;
using System.Threading.Tasks;
using System.Web.Script.Serialization;
using XWire.Models;

namespace XWire.Services
{
    public static class DpiEngines
    {
        public static string GoodbyeDpiDir
        {
            get
            {
                string d = Path.Combine(AppConfig.ToolsDir, "goodbyedpi");
                if (!Directory.Exists(d)) Directory.CreateDirectory(d);
                return d;
            }
        }

        public static string ByeDpiDir
        {
            get
            {
                string d = Path.Combine(AppConfig.ToolsDir, "byedpi");
                if (!Directory.Exists(d)) Directory.CreateDirectory(d);
                return d;
            }
        }

        public static string ProxiFyreDir
        {
            get
            {
                string d = Path.Combine(AppConfig.ToolsDir, "proxifyre");
                if (!Directory.Exists(d)) Directory.CreateDirectory(d);
                return d;
            }
        }

        // ==================== GOODBYEDPI ====================

        public static async Task<string> EnsureGoodbyeDpiAsync(Action<int> onProgress = null)
        {
            string existing = GitHubDownloader.FindFileRecursive(GoodbyeDpiDir, "goodbyedpi.exe");
            if (!string.IsNullOrEmpty(existing)) return existing;

            GitHubAsset asset = await GitHubDownloader.FindLatestReleaseAssetAsync("ValdikSS/GoodbyeDPI",
                delegate(string n) { return n.EndsWith(".zip") && n.Contains("goodbyedpi"); });

            if (asset == null)
            {
                Logger.Error("GoodbyeDPI paketi GitHub üzerinde bulunamadı.");
                return null;
            }

            string zipPath = Path.Combine(GoodbyeDpiDir, asset.Name);
            await GitHubDownloader.DownloadFileAsync(asset.DownloadUrl, zipPath, onProgress);
            await GitHubDownloader.ExtractZipOverwriteAsync(zipPath, GoodbyeDpiDir);
            try { File.Delete(zipPath); } catch { }

            return GitHubDownloader.FindFileRecursive(GoodbyeDpiDir, "goodbyedpi.exe");
        }

        public static string WriteTurkeyBlacklist()
        {
            string blPath = Path.Combine(GoodbyeDpiDir, "turkey-blacklist.txt");
            File.WriteAllLines(blPath, Presets.TurkeyBlacklistDomains, Encoding.UTF8);
            return blPath;
        }

        public static async Task<bool> StartGoodbyeDpiAsync(string args, bool useBlacklist, bool asService, AppConfig cfg, Action<int> onProgress = null)
        {
            string exe = await EnsureGoodbyeDpiAsync(onProgress);
            if (string.IsNullOrEmpty(exe)) return false;

            string finalArgs = args.Trim();
            if (useBlacklist)
            {
                string bl = WriteTurkeyBlacklist();
                finalArgs = finalArgs + string.Format(" --blacklist \"{0}\"", bl);
            }

            if (cfg.AutoApplyDns)
            {
                await DnsManager.ApplyDnsToAllActiveAdaptersAsync(Presets.DnsProfiles[0], cfg.EnableDoH);
            }

            await ServiceManager.StopAndDeleteServiceAsync(ServiceManager.SvcGoodbyeDpi, true);

            if (asService)
            {
                string binPath = string.Format("\"{0}\" {1}", exe, finalArgs);
                return await ServiceManager.CreateAndStartServiceAsync(
                    ServiceManager.SvcGoodbyeDpi,
                    "XWire GoodbyeDPI Service",
                    binPath);
            }
            else
            {
                return ServiceManager.StartInteractiveProcess(
                    ServiceManager.SvcGoodbyeDpi,
                    exe,
                    finalArgs,
                    Path.GetDirectoryName(exe));
            }
        }

        // ==================== BYEDPI + PROXIFYRE SPLIT TUNNEL ====================

        public static async Task<string> EnsureByeDpiAsync(Action<int> onProgress = null)
        {
            string existing = GitHubDownloader.FindFileRecursive(ByeDpiDir, "ciadpi.exe");
            if (!string.IsNullOrEmpty(existing)) return existing;

            GitHubAsset asset = await GitHubDownloader.FindLatestReleaseAssetAsync("hufrea/byedpi",
                delegate(string n) { return n.EndsWith(".zip") && (n.Contains("x86_64") || n.Contains("w64") || n.Contains("win")); });

            if (asset == null)
            {
                Logger.Error("ByeDPI (ciadpi) Windows paketi bulunamadı.");
                return null;
            }

            string zipPath = Path.Combine(ByeDpiDir, asset.Name);
            await GitHubDownloader.DownloadFileAsync(asset.DownloadUrl, zipPath, onProgress);
            await GitHubDownloader.ExtractZipOverwriteAsync(zipPath, ByeDpiDir);
            try { File.Delete(zipPath); } catch { }

            return GitHubDownloader.FindFileRecursive(ByeDpiDir, "ciadpi.exe");
        }

        public static async Task<string> EnsureProxiFyreAsync(Action<int> onProgress = null)
        {
            string existing = GitHubDownloader.FindFileRecursive(ProxiFyreDir, "ProxiFyre.exe");
            if (!string.IsNullOrEmpty(existing)) return existing;

            GitHubAsset asset = await GitHubDownloader.FindLatestReleaseAssetAsync("wiresock/proxifyre",
                delegate(string n) { return n.EndsWith(".zip") && (n.Contains("x64") || !n.Contains("x86")); });

            if (asset == null)
            {
                Logger.Warn("ProxiFyre GitHub sürümü bulunamadı.");
                return null;
            }

            string zipPath = Path.Combine(ProxiFyreDir, asset.Name);
            await GitHubDownloader.DownloadFileAsync(asset.DownloadUrl, zipPath, onProgress);
            await GitHubDownloader.ExtractZipOverwriteAsync(zipPath, ProxiFyreDir);
            try { File.Delete(zipPath); } catch { }

            return GitHubDownloader.FindFileRecursive(ProxiFyreDir, "ProxiFyre.exe");
        }

        public static string BuildProxiFyreConfigJson(AppConfig cfg)
        {
            List<string> apps = new List<string>();
            if (cfg != null && cfg.SplitApps != null)
            {
                foreach (string a in cfg.SplitApps)
                {
                    string clean = (a ?? "").Trim();
                    if (string.IsNullOrEmpty(clean)) continue;
                    if (!clean.EndsWith(".exe", StringComparison.OrdinalIgnoreCase) && !clean.Contains("\\"))
                        clean = clean + ".exe";
                    if (!apps.Contains(clean)) apps.Add(clean);
                }
            }
            if (cfg != null && cfg.IncludeBrowsers)
            {
                foreach (string b in Presets.BrowserApps)
                {
                    string bn = b + ".exe";
                    if (!apps.Contains(bn)) apps.Add(bn);
                }
            }

            int port = (cfg != null && cfg.ByeDpiPort > 0 && cfg.ByeDpiPort <= 65535) ? cfg.ByeDpiPort : 1080;

            Dictionary<string, object> proxyEntry = new Dictionary<string, object>
            {
                { "appNames", apps.ToArray() },
                { "socks5ProxyEndpoint", "127.0.0.1:" + port },
                { "supportedProtocols", new string[] { "TCP", "UDP" } }
            };

            Dictionary<string, object> root = new Dictionary<string, object>
            {
                { "logLevel", "Error" },
                { "proxies", new object[] { proxyEntry } }
            };

            JavaScriptSerializer ser = new JavaScriptSerializer();
            return ser.Serialize(root);
        }

        public static string WriteProxiFyreConfig(AppConfig cfg, string proxiFyreWorkDir)
        {
            string json = BuildProxiFyreConfigJson(cfg);
            string cfgPath = Path.Combine(proxiFyreWorkDir, "app-config.json");
            File.WriteAllText(cfgPath, json, Encoding.UTF8);
            Logger.Info(string.Format("ProxiFyre yapılandırması yazıldı (127.0.0.1:{0}).", cfg.ByeDpiPort));
            return cfgPath;
        }

        public static async Task<bool> StartByeDpiSplitTunnelAsync(string byeDpiArgs, AppConfig cfg, bool enableSystemProxy, Action<int> onProgress = null)
        {
            Logger.Info("ByeDPI kurulumu başlatılıyor...");

            string ciaExe = await EnsureByeDpiAsync(delegate(int p) { if (onProgress != null) onProgress(p / 2); });
            if (string.IsNullOrEmpty(ciaExe)) return false;

            if (cfg.AutoApplyDns)
            {
                await DnsManager.ApplyDnsToAllActiveAdaptersAsync(Presets.DnsProfiles[0], cfg.EnableDoH);
            }

            string finalByeArgs = string.Format("-i 127.0.0.1 -p {0} {1}", cfg.ByeDpiPort, byeDpiArgs.Trim());
            bool byeOk = ServiceManager.StartInteractiveProcess(
                ServiceManager.SvcByeDpi,
                ciaExe,
                finalByeArgs,
                Path.GetDirectoryName(ciaExe));

            if (!byeOk) return false;

            if (enableSystemProxy)
            {
                Logger.Info("Windows Sistem SOCKS5 Proxy etkinleştiriliyor: 127.0.0.1:" + cfg.ByeDpiPort);
                await ProcessHelper.RunCommandAsync("reg.exe",
                    string.Format("add \"HKCU\\Software\\Microsoft\\Windows\\CurrentVersion\\Internet Settings\" /v ProxyServer /t REG_SZ /d \"socks=127.0.0.1:{0}\" /f", cfg.ByeDpiPort));
                await ProcessHelper.RunCommandAsync("reg.exe",
                    "add \"HKCU\\Software\\Microsoft\\Windows\\CurrentVersion\\Internet Settings\" /v ProxyEnable /t REG_DWORD /d 1 /f");
                if (onProgress != null) onProgress(100);
                Logger.Success("ByeDPI Sistem Proxy modunda başlatıldı.");
                return true;
            }

            string pfExe = await EnsureProxiFyreAsync(delegate(int p) { if (onProgress != null) onProgress(50 + (p / 2)); });
            if (string.IsNullOrEmpty(pfExe))
            {
                Logger.Warn("ProxiFyre indirilemedi; ByeDPI 127.0.0.1:" + cfg.ByeDpiPort + " üzerinde çalışıyor.");
                if (onProgress != null) onProgress(100);
                return true;
            }

            string pfDir = Path.GetDirectoryName(pfExe);
            WriteProxiFyreConfig(cfg, pfDir);

            bool pfOk = ServiceManager.StartInteractiveProcess(
                ServiceManager.SvcProxiFyre,
                pfExe,
                "",
                pfDir);

            if (onProgress != null) onProgress(100);
            if (pfOk) Logger.Success("ByeDPI + ProxiFyre Split-Tunnel başlatıldı.");
            return pfOk;
        }
    }
}
