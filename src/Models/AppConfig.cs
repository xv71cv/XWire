using System;
using System.Collections.Generic;
using System.IO;
using System.Web.Script.Serialization;

namespace XWire.Models
{
    public class AppConfig
    {
        public string Language { get; set; }
        public string SelectedIspId { get; set; }
        public int SelectedIspMethodIndex { get; set; }
        public bool AutoApplyDns { get; set; }
        public bool EnableDoH { get; set; }
        public bool IncludeBrowsers { get; set; }
        public bool MinimizeToTray { get; set; }
        public string SelectedDnsProfile { get; set; }
        public string CustomDnsPrimary { get; set; }
        public string CustomDnsSecondary { get; set; }
        public string CustomDnsDoH { get; set; }
        public string SelectedGoodbyeDpiPreset { get; set; }
        public string CustomGoodbyeDpiArgs { get; set; }
        public bool UseGoodbyeDpiBlacklist { get; set; }
        public string SelectedByeDpiPreset { get; set; }
        public string CustomByeDpiArgs { get; set; }
        public int ByeDpiPort { get; set; }
        public List<string> SplitApps { get; set; }

        public AppConfig()
        {
            Language = "TR";
            SelectedIspId = "turktelekom";
            SelectedIspMethodIndex = 0;
            AutoApplyDns = true;
            EnableDoH = true;
            IncludeBrowsers = false;
            MinimizeToTray = true;
            SelectedDnsProfile = "Cloudflare";
            CustomDnsPrimary = "1.1.1.1";
            CustomDnsSecondary = "1.0.0.1";
            CustomDnsDoH = "https://cloudflare-dns.com/dns-query";
            SelectedGoodbyeDpiPreset = "TR_GENEL";
            CustomGoodbyeDpiArgs = "-5 --set-ttl 5 --dns-addr 77.88.8.8 --dns-port 1253";
            UseGoodbyeDpiBlacklist = false;
            SelectedByeDpiPreset = "BYEDPI_TR_1";
            CustomByeDpiArgs = "-s1 -o1 -Ar -o1 -At -f-1 -r1+s -As";
            ByeDpiPort = 1080;
            SplitApps = new List<string>(Presets.DefaultSplitApps);
        }

        private static string _cachedBaseDataDir;

        public static string BaseDataDir
        {
            get
            {
                if (!string.IsNullOrEmpty(_cachedBaseDataDir)) return _cachedBaseDataDir;

                try
                {
                    string exeDir = AppDomain.CurrentDomain.BaseDirectory;
                    string portableDir = Path.Combine(exeDir, "XWireData");
                    if (!Directory.Exists(portableDir)) Directory.CreateDirectory(portableDir);
                    string probe = Path.Combine(portableDir, ".write_test");
                    File.WriteAllText(probe, "ok");
                    File.Delete(probe);
                    _cachedBaseDataDir = portableDir;
                    return _cachedBaseDataDir;
                }
                catch { }

                string dir = Path.Combine(
                    Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                    "XWire");
                if (!Directory.Exists(dir)) Directory.CreateDirectory(dir);
                _cachedBaseDataDir = dir;
                return _cachedBaseDataDir;
            }
        }

        public static string ToolsDir
        {
            get
            {
                string dir = Path.Combine(BaseDataDir, "tools");
                if (!Directory.Exists(dir)) Directory.CreateDirectory(dir);
                return dir;
            }
        }

        public static string LogsDir
        {
            get
            {
                string dir = Path.Combine(BaseDataDir, "logs");
                if (!Directory.Exists(dir)) Directory.CreateDirectory(dir);
                return dir;
            }
        }

        public static string ConfigFilePath
        {
            get { return Path.Combine(BaseDataDir, "config.json"); }
        }

        public static AppConfig Deserialize(string json)
        {
            if (string.IsNullOrWhiteSpace(json)) return new AppConfig();
            JavaScriptSerializer ser = new JavaScriptSerializer();
            AppConfig cfg = ser.Deserialize<AppConfig>(json);
            if (cfg == null) return new AppConfig();
            if (cfg.SplitApps == null || cfg.SplitApps.Count == 0)
                cfg.SplitApps = new List<string>(Presets.DefaultSplitApps);
            if (cfg.ByeDpiPort <= 0 || cfg.ByeDpiPort > 65535)
                cfg.ByeDpiPort = 1080;
            if (cfg.Language != "TR" && cfg.Language != "EN")
                cfg.Language = "TR";
            return cfg;
        }

        public string Serialize()
        {
            JavaScriptSerializer ser = new JavaScriptSerializer();
            return ser.Serialize(this);
        }

        public static AppConfig Load()
        {
            try
            {
                if (File.Exists(ConfigFilePath))
                {
                    return Deserialize(File.ReadAllText(ConfigFilePath));
                }
            }
            catch { }
            return new AppConfig();
        }

        public void Save()
        {
            try
            {
                File.WriteAllText(ConfigFilePath, Serialize());
            }
            catch { }
        }
    }
}
