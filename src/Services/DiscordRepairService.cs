using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Text;
using System.Threading.Tasks;
using XWire.Models;

namespace XWire.Services
{
    public static class DiscordRepairService
    {
        public static List<string> FindStaleHostsEntries(string[] lines)
        {
            List<string> matches = new List<string>();
            if (lines == null) return matches;
            foreach (string l in lines)
            {
                string t = (l ?? "").Trim();
                if (string.IsNullOrEmpty(t) || t.StartsWith("#")) continue;
                if (t.IndexOf("discord", StringComparison.OrdinalIgnoreCase) >= 0 ||
                    t.IndexOf("roblox", StringComparison.OrdinalIgnoreCase) >= 0)
                {
                    matches.Add(t);
                }
            }
            return matches;
        }

        public static string[] FilterHostsLines(string[] lines, out int removedCount)
        {
            List<string> kept = new List<string>();
            removedCount = 0;
            if (lines == null) return kept.ToArray();

            foreach (string l in lines)
            {
                string t = (l ?? "").Trim();
                if (!t.StartsWith("#") &&
                    (t.IndexOf("discord", StringComparison.OrdinalIgnoreCase) >= 0 ||
                     t.IndexOf("roblox", StringComparison.OrdinalIgnoreCase) >= 0))
                {
                    removedCount++;
                    continue;
                }
                kept.Add(l);
            }
            return kept.ToArray();
        }

        public static Task<string> CleanDiscordCachesAsync()
        {
            return Task.Run(delegate
            {
                Logger.Info("Discord süreçleri kapatılıyor ve önbellek temizleniyor...");
                ProcessHelper.KillProcessesByName("Discord");
                ProcessHelper.KillProcessesByName("DiscordPTB");
                ProcessHelper.KillProcessesByName("DiscordCanary");
                ProcessHelper.KillProcessesByName("Update");

                string appData = Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData);
                string[] flavors = new string[] { "discord", "discordptb", "discordcanary" };
                string[] cacheFolders = new string[] { "Cache", "Code Cache", "GPUCache", "DawnCache", "DawnGraphiteCache", "DawnWebGPUCache" };

                int deletedFolders = 0;
                foreach (string fl in flavors)
                {
                    string root = Path.Combine(appData, fl);
                    if (!Directory.Exists(root)) continue;

                    foreach (string cf in cacheFolders)
                    {
                        string target = Path.Combine(root, cf);
                        if (Directory.Exists(target))
                        {
                            try
                            {
                                Directory.Delete(target, true);
                                deletedFolders++;
                                Logger.Info("Temizlendi: " + target);
                            }
                            catch (Exception ex)
                            {
                                Logger.Warn("Silinemedi (" + target + "): " + ex.Message);
                            }
                        }
                    }
                }

                string msg = string.Format("Önbellek temizlendi ({0} klasör silindi, oturumlar korundu).", deletedFolders);
                Logger.Success(msg);
                return msg;
            });
        }

        public static async Task<string> FixUpdateLoopAsync()
        {
            Logger.Info("Discord güncelleme takılma onarımı başlatılıyor...");
            await CleanDiscordCachesAsync();
            await DnsManager.FlushDnsAsync();

            string localAppData = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
            string[] channels = new string[] { "Discord", "DiscordPTB", "DiscordCanary" };
            int relaunched = 0;

            foreach (string ch in channels)
            {
                string dir = Path.Combine(localAppData, ch);
                if (!Directory.Exists(dir)) continue;

                string pkgDir = Path.Combine(dir, "packages");
                if (Directory.Exists(pkgDir))
                {
                    try
                    {
                        foreach (string f in Directory.GetFiles(pkgDir, "*.nupkg"))
                        {
                            try { File.Delete(f); } catch { }
                        }
                    }
                    catch { }
                }

                string updateExe = Path.Combine(dir, "Update.exe");
                if (File.Exists(updateExe))
                {
                    try
                    {
                        Process.Start(new ProcessStartInfo
                        {
                            FileName = updateExe,
                            Arguments = string.Format("--processStart {0}.exe", ch),
                            UseShellExecute = true
                        });
                        relaunched++;
                        Logger.Success(ch + " yeniden başlatıldı.");
                    }
                    catch (Exception ex)
                    {
                        Logger.Warn(ch + " başlatılamadı: " + ex.Message);
                    }
                }
            }

            if (relaunched == 0)
            {
                return "Önbellek ve DNS temizlendi. Kurulu Discord bulunamadı; aşağıdan Discord veya Discord PTB indirebilirsiniz.";
            }
            return string.Format("Onarım tamamlandı, {0} Discord istemcisi yeniden başlatıldı.", relaunched);
        }

        public static async Task<bool> DownloadAndRunDiscordInstallerAsync(string channel, Action<int> onProgress = null)
        {
            string url = (channel == "ptb")
                ? "https://discord.com/api/downloads/distributions/app/installers/latest?channel=ptb&platform=win&arch=x64"
                : "https://discord.com/api/downloads/distributions/app/installers/latest?channel=stable&platform=win&arch=x64";

            string fileName = (channel == "ptb") ? "DiscordPTBSetup.exe" : "DiscordSetup.exe";
            string dst = Path.Combine(AppConfig.ToolsDir, fileName);

            try
            {
                await GitHubDownloader.DownloadFileAsync(url, dst, onProgress);
                Process.Start(new ProcessStartInfo
                {
                    FileName = dst,
                    UseShellExecute = true
                });
                Logger.Success(fileName + " başlatıldı.");
                return true;
            }
            catch (Exception ex)
            {
                Logger.Error(fileName + " indirilemedi (önce DPI/tünelleme açın): " + ex.Message);
                return false;
            }
        }

        public static string InspectHostsFile()
        {
            string hostsPath = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.System), @"drivers\etc\hosts");
            if (!File.Exists(hostsPath)) return "hosts dosyası bulunamadı.";
            try
            {
                List<string> matches = FindStaleHostsEntries(File.ReadAllLines(hostsPath));
                if (matches.Count == 0)
                    return "Hosts dosyası temiz — Discord/Roblox ile çakışan kayıt yok.";
                return "Bulunan kayıtlar:\n" + string.Join("\n", matches.ToArray());
            }
            catch (Exception ex)
            {
                return "Hosts dosyası okunamadı: " + ex.Message;
            }
        }

        public static Task<string> CleanHostsDiscordEntriesAsync()
        {
            return Task.Run(delegate
            {
                string hostsPath = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.System), @"drivers\etc\hosts");
                try
                {
                    string backupPath = Path.Combine(AppConfig.BaseDataDir, string.Format("hosts-backup-{0:yyyyMMddHHmmss}.txt", DateTime.Now));
                    File.Copy(hostsPath, backupPath, true);

                    int removed;
                    string[] kept = FilterHostsLines(File.ReadAllLines(hostsPath), out removed);

                    if (removed > 0)
                    {
                        File.WriteAllLines(hostsPath, kept, Encoding.UTF8);
                        Logger.Success(string.Format("Hosts dosyasından {0} kayıt silindi (Yedek: {1}).", removed, backupPath));
                        return string.Format("{0} kayıt silindi. Yedek kaydedildi.", removed);
                    }
                    Logger.Info("Hosts dosyasında silinecek kayıt yok.");
                    return "Hosts dosyası zaten temiz.";
                }
                catch (Exception ex)
                {
                    Logger.Error("Hosts dosyası yazılamadı (Yönetici yetkisi gerekir): " + ex.Message);
                    return "Hata: " + ex.Message;
                }
            });
        }
    }
}
