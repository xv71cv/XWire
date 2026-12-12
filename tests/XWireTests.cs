using System;
using System.Collections.Generic;
using XWire.Models;
using XWire.Services;

namespace XWire.Tests
{
    public static class TestRunner
    {
        private static int _passed = 0;
        private static int _failed = 0;

        private static void Assert(bool condition, string name)
        {
            if (condition)
            {
                _passed++;
                Console.WriteLine("  [PASS] " + name);
            }
            else
            {
                _failed++;
                Console.WriteLine("  [FAIL] " + name);
            }
        }

        public static int Main(string[] args)
        {
            Console.WriteLine("Running XWire deterministic unit tests...");

            // 1. Config roundtrip & ISP persistence
            AppConfig cfg = new AppConfig();
            cfg.Language = "EN";
            cfg.SelectedIspId = "superonline";
            cfg.SelectedIspMethodIndex = 1;
            cfg.IncludeBrowsers = true;
            cfg.ByeDpiPort = 2080;
            cfg.SplitApps = new List<string> { "Discord", "RobloxPlayerBeta" };

            string json = cfg.Serialize();
            AppConfig loaded = AppConfig.Deserialize(json);
            Assert(loaded.Language == "EN", "AppConfig roundtrip preserves Language");
            Assert(loaded.SelectedIspId == "superonline", "AppConfig roundtrip preserves SelectedIspId");
            Assert(loaded.SelectedIspMethodIndex == 1, "AppConfig roundtrip preserves SelectedIspMethodIndex");
            Assert(loaded.IncludeBrowsers == true, "AppConfig roundtrip preserves IncludeBrowsers");
            Assert(loaded.ByeDpiPort == 2080, "AppConfig roundtrip preserves ByeDpiPort");

            AppConfig invalidPort = AppConfig.Deserialize("{\"ByeDpiPort\":99999,\"Language\":\"XX\"}");
            Assert(invalidPort.ByeDpiPort == 1080, "AppConfig clamps invalid port to 1080");
            Assert(invalidPort.Language == "TR", "AppConfig defaults invalid language to TR");

            // 2. ISP Catalog integrity
            Assert(IspCatalog.Providers.Count == 8, "IspCatalog covers all 8 Turkish ISP / mode profiles");
            bool allIspsHaveFallbacks = true;
            foreach (IspProfile p in IspCatalog.Providers)
            {
                if (p.Methods == null || p.Methods.Count < 2) allIspsHaveFallbacks = false;
            }
            Assert(allIspsHaveFallbacks, "Every ISP profile includes at least 2 ordered fallback methods");
            Assert(IspCatalog.FindById("superonline").Name == "Superonline", "IspCatalog.FindById resolves Superonline");
            Assert(IspCatalog.FindById("nonexistent").Id == "turktelekom", "IspCatalog.FindById falls back safely to Turk Telekom");

            // 3. WireSock split-tunnel config builder
            string sampleWgcf = "[Interface]\nPrivateKey = ABC\nAddress = 172.16.0.2/32\n\n[Peer]\nPublicKey = XYZ\nAllowedIPs = 0.0.0.0/0\nEndpoint = old.endpoint:2408\n";
            string built = WireSockEngine.BuildSplitTunnelConfig(sampleWgcf, cfg);
            Assert(built.Contains("AllowedApps = Discord, RobloxPlayerBeta, chrome"), "WireSock injects SplitApps + browsers");
            Assert(built.Contains("DisallowedIPs = 10.0.0.0/8"), "WireSock injects LAN DisallowedIPs");
            Assert(built.Contains("Endpoint = engage.cloudflareclient.com:2408"), "WireSock normalizes Cloudflare endpoint");

            cfg.IncludeBrowsers = false;
            string builtNoBrowsers = WireSockEngine.BuildSplitTunnelConfig(sampleWgcf, cfg);
            Assert(!builtNoBrowsers.Contains("chrome"), "WireSock omits browsers when IncludeBrowsers is false");

            // 4. ProxiFyre JSON builder
            string pfJson = DpiEngines.BuildProxiFyreConfigJson(cfg);
            Assert(pfJson.Contains("Discord.exe"), "ProxiFyre appends .exe suffix");
            Assert(pfJson.Contains("127.0.0.1:2080"), "ProxiFyre uses configured ByeDPI port");

            // 5. Hosts file inspection & filtering
            string[] mockHosts = new string[]
            {
                "# comment discord.com",
                "127.0.0.1 localhost",
                "162.159.135.232 discord.com",
                "128.116.1.1 roblox.com"
            };
            List<string> stale = DiscordRepairService.FindStaleHostsEntries(mockHosts);
            Assert(stale.Count == 2, "FindStaleHostsEntries detects 2 active entries and skips comments");

            int removed;
            string[] cleaned = DiscordRepairService.FilterHostsLines(mockHosts, out removed);
            Assert(removed == 2, "FilterHostsLines removes 2 stale entries");
            Assert(cleaned.Length == 2 && cleaned[0].StartsWith("#") && cleaned[1].Contains("localhost"),
                "FilterHostsLines preserves comments and localhost");

            // 6. Localization parity
            bool allLocalized = true;
            foreach (string key in Loc.AllKeys)
            {
                if (!Loc.HasKey("EN", key))
                {
                    allLocalized = false;
                    Console.WriteLine("  Missing EN key: " + key);
                }
            }
            Assert(allLocalized, "Localization has 100% TR/EN key parity");

            // 7. No Zapret services remain
            List<ManagedServiceItem> svcs = ServiceManager.GetAllTrackedServices();
            bool hasZapretSvc = false;
            foreach (ManagedServiceItem s in svcs)
            {
                if (s.ServiceName.IndexOf("zapret", StringComparison.OrdinalIgnoreCase) >= 0)
                    hasZapretSvc = true;
            }
            Assert(!hasZapretSvc, "No Zapret services remain in ServiceManager");

            Console.WriteLine(string.Format("Results: {0} passed, {1} failed.", _passed, _failed));
            return _failed == 0 ? 0 : 1;
        }
    }
}
