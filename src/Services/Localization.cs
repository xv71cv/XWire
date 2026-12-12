using System;
using System.Collections.Generic;

namespace XWire.Services
{
    public static class Loc
    {
        private static string _lang = "TR";
        public static event Action OnLanguageChanged;

        public static string CurrentLanguage
        {
            get { return _lang; }
            set
            {
                if (value == "TR" || value == "EN")
                {
                    _lang = value;
                    Action handler = OnLanguageChanged;
                    if (handler != null) handler();
                }
            }
        }

        private static readonly Dictionary<string, string> _tr = new Dictionary<string, string>
        {
            { "NavDashboard", "Hızlı Kurulum" },
            { "NavDns", "DNS & Uygulamalar" },
            { "NavRepair", "Discord Onarım" },
            { "NavAdvanced", "Gelişmiş" },
            { "AdminBadgeOk", "Yönetici" },
            { "AdminBadgeNo", "Standart Mod" },
            { "ElevateBtn", "Yönetici Başlat" },
            { "StatusActive", "Çalışıyor" },
            { "StatusInactive", "Pasif" },
            { "Running", "Çalışıyor" },
            { "Stopped", "Durduruldu" },
            { "NotInstalled", "Kurulu Değil" },
            { "DashboardTitle", "Hızlı Kurulum" },
            { "DashboardSub", "İnternet sağlayıcını seç, Kur ve Başlat'a bas — ayarlar otomatik yapılır." },
            { "Step1Isp", "1. İnternet Sağlayıcını Seç" },
            { "Step2Action", "2. Kur ve Başlat" },
            { "InstallNowBtn", "Kur ve Başlat" },
            { "TryNextBtn", "Çalışmadıysa Sonraki Yöntemi Dene" },
            { "RemoveAllBtn", "Durdur ve Kaldır" },
            { "TestConnBtn", "Erişimi Test Et" },
            { "SplitAppsTitle", "Tünellenecek Uygulamalar (Split-Tunnel)" },
            { "IncludeBrowsers", "Tarayıcıları da dahil et (Chrome, Edge, Firefox, Opera, Brave)" },
            { "AutoApplyDns", "Cloudflare DNS & DoH (1.1.1.1) otomatik uygula" },
            { "AddAppBtn", "Ekle" },
            { "BrowseExeBtn", ".exe Seç" },
            { "RemoveSelectedBtn", "Sil" },
            { "InstallServiceBtn", "Servis Olarak Kur" },
            { "RunOnceBtn", "Anlık Çalıştır" },
            { "StopServiceBtn", "Durdur" },
            { "RemoveServiceBtn", "Servisi Sil" },
            { "DownloadOnlyBtn", "İndir / Güncelle" }
        };

        private static readonly Dictionary<string, string> _en = new Dictionary<string, string>
        {
            { "NavDashboard", "Quick Setup" },
            { "NavDns", "DNS & Apps" },
            { "NavRepair", "Discord Repair" },
            { "NavAdvanced", "Advanced" },
            { "AdminBadgeOk", "Admin" },
            { "AdminBadgeNo", "Standard" },
            { "ElevateBtn", "Run as Admin" },
            { "StatusActive", "Running" },
            { "StatusInactive", "Idle" },
            { "Running", "Running" },
            { "Stopped", "Stopped" },
            { "NotInstalled", "Not Installed" },
            { "DashboardTitle", "Quick Setup" },
            { "DashboardSub", "Pick your internet provider and click Install & Start — everything is configured automatically." },
            { "Step1Isp", "1. Select Your Internet Provider" },
            { "Step2Action", "2. Install & Start" },
            { "InstallNowBtn", "Install & Start" },
            { "TryNextBtn", "Didn't Work? Try Next Method" },
            { "RemoveAllBtn", "Stop & Remove" },
            { "TestConnBtn", "Test Connection" },
            { "SplitAppsTitle", "Split-Tunnel Applications" },
            { "IncludeBrowsers", "Include browsers (Chrome, Edge, Firefox, Opera, Brave)" },
            { "AutoApplyDns", "Automatically apply Cloudflare DNS & DoH (1.1.1.1)" },
            { "AddAppBtn", "Add" },
            { "BrowseExeBtn", "Browse .exe" },
            { "RemoveSelectedBtn", "Remove" },
            { "InstallServiceBtn", "Install Service" },
            { "RunOnceBtn", "Run Once" },
            { "StopServiceBtn", "Stop" },
            { "RemoveServiceBtn", "Remove Service" },
            { "DownloadOnlyBtn", "Download / Update" }
        };

        public static IEnumerable<string> AllKeys { get { return _tr.Keys; } }
        public static bool HasKey(string lang, string key) { return (lang == "EN" ? _en : _tr).ContainsKey(key); }

        public static string T(string key)
        {
            Dictionary<string, string> dict = (_lang == "EN") ? _en : _tr;
            string val;
            if (dict.TryGetValue(key, out val)) return val;
            if (_tr.TryGetValue(key, out val)) return val;
            return key;
        }

        public static bool IsTr { get { return _lang == "TR"; } }
    }
}
