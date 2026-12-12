using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.ServiceProcess;
using System.Threading.Tasks;
using XWire.Models;

namespace XWire.Services
{
    public static class ServiceManager
    {
        public const string SvcWireSock = "XWire-WireSock";
        public const string SvcGoodbyeDpi = "XWire-GoodbyeDPI";
        public const string SvcByeDpi = "XWire-ByeDPI";
        public const string SvcProxiFyre = "XWire-ProxiFyre";

        private static readonly Dictionary<string, Process> _interactiveProcs = new Dictionary<string, Process>();

        private static readonly string[][] TrackedServices = new string[][]
        {
            new string[] { SvcWireSock, "XWire WireSock WARP Tüneli", "WireSock" },
            new string[] { SvcGoodbyeDpi, "XWire GoodbyeDPI Servisi", "GoodbyeDPI" },
            new string[] { SvcByeDpi, "XWire ByeDPI Proxy Servisi", "ByeDPI" },
            new string[] { SvcProxiFyre, "XWire ProxiFyre Split-Tunnel", "ProxiFyre" },
            new string[] { "WinDivert", "WinDivert Sürücüsü", "Driver" },
            new string[] { "WinDivert14", "WinDivert 1.4 Sürücüsü", "Driver" },
            new string[] { "GoodbyeDPI", "Harici GoodbyeDPI Servisi", "Legacy" },
            new string[] { "wiresock-client-service", "WireSock Sistem Servisi", "WireSock" }
        };

        public static List<ManagedServiceItem> GetAllTrackedServices()
        {
            List<ManagedServiceItem> list = new List<ManagedServiceItem>();
            foreach (string[] def in TrackedServices)
            {
                string name = def[0];
                ManagedServiceItem item = new ManagedServiceItem
                {
                    ServiceName = name,
                    DisplayName = def[1],
                    EngineType = def[2],
                    IsInstalled = false,
                    IsRunning = false,
                    Status = Loc.T("NotInstalled")
                };

                try
                {
                    using (ServiceController sc = new ServiceController(name))
                    {
                        ServiceControllerStatus st = sc.Status;
                        item.IsInstalled = true;
                        item.IsRunning = (st == ServiceControllerStatus.Running);
                        if (st == ServiceControllerStatus.Running)
                            item.Status = Loc.T("Running");
                        else if (st == ServiceControllerStatus.Stopped)
                            item.Status = Loc.T("Stopped");
                        else
                            item.Status = st.ToString();
                    }
                }
                catch
                {
                    if (IsInteractiveRunning(name))
                    {
                        item.IsInstalled = true;
                        item.IsRunning = true;
                        item.Status = Loc.IsTr ? "Çalışıyor (Anlık)" : "Running (Interactive)";
                    }
                }

                list.Add(item);
            }
            return list;
        }

        public static string GetActiveEngineSummary()
        {
            List<ManagedServiceItem> svcs = GetAllTrackedServices();
            List<string> active = new List<string>();
            foreach (ManagedServiceItem s in svcs)
            {
                if (s.IsRunning && s.EngineType != "Driver")
                {
                    active.Add(s.EngineType);
                }
            }
            if (active.Count == 0) return Loc.IsTr ? "Aktif servis yok" : "No active service";
            return string.Join(" + ", active.ToArray());
        }

        public static bool IsInteractiveRunning(string key)
        {
            Process p;
            if (_interactiveProcs.TryGetValue(key, out p))
            {
                try
                {
                    if (p != null && !p.HasExited) return true;
                }
                catch { }
                _interactiveProcs.Remove(key);
            }
            return false;
        }

        public static bool StartInteractiveProcess(string key, string exePath, string arguments, string workDir)
        {
            StopInteractiveProcess(key);
            try
            {
                ProcessStartInfo psi = new ProcessStartInfo
                {
                    FileName = exePath,
                    Arguments = arguments,
                    WorkingDirectory = workDir,
                    UseShellExecute = false,
                    CreateNoWindow = true,
                    RedirectStandardOutput = true,
                    RedirectStandardError = true
                };
                Process p = new Process();
                p.StartInfo = psi;
                p.OutputDataReceived += delegate(object s, DataReceivedEventArgs e)
                {
                    if (!string.IsNullOrWhiteSpace(e.Data)) Logger.Info("[" + key + "] " + e.Data);
                };
                p.ErrorDataReceived += delegate(object s, DataReceivedEventArgs e)
                {
                    if (!string.IsNullOrWhiteSpace(e.Data)) Logger.Warn("[" + key + "] " + e.Data);
                };
                p.Start();
                p.BeginOutputReadLine();
                p.BeginErrorReadLine();
                _interactiveProcs[key] = p;
                Logger.Success(string.Format("{0} anlık modda başlatıldı (PID: {1}).", key, p.Id));
                return true;
            }
            catch (Exception ex)
            {
                Logger.Error(string.Format("{0} başlatılamadı: {1}", key, ex.Message));
                return false;
            }
        }

        public static void StopInteractiveProcess(string key)
        {
            Process p;
            if (_interactiveProcs.TryGetValue(key, out p))
            {
                try
                {
                    if (p != null && !p.HasExited)
                    {
                        p.Kill();
                        p.WaitForExit(3000);
                        Logger.Info(key + " anlık işlemi durduruldu.");
                    }
                }
                catch { }
                _interactiveProcs.Remove(key);
            }
        }

        public static async Task<bool> CreateAndStartServiceAsync(string serviceName, string displayName, string binPathWithArgs)
        {
            Logger.Info(string.Format("Windows servisi kuruluyor: {0}", serviceName));
            await StopAndDeleteServiceAsync(serviceName, true);

            string createArgs = string.Format("create \"{0}\" binPath= \"{1}\" start= auto DisplayName= \"{2}\"",
                serviceName, binPathWithArgs.Replace("\"", "\\\""), displayName);
            CommandResult cr = await ProcessHelper.RunCommandAsync("sc.exe", createArgs);
            if (!cr.Success)
            {
                Logger.Error(string.Format("Servis oluşturulamadı ({0}): {1} {2}", serviceName, cr.StdOut, cr.StdErr));
                return false;
            }

            await ProcessHelper.RunCommandAsync("sc.exe", string.Format("description \"{0}\" \"XWire Service (by xv71cv)\"", serviceName));
            CommandResult sr = await ProcessHelper.RunCommandAsync("sc.exe", string.Format("start \"{0}\"", serviceName));
            if (sr.Success || sr.StdOut.Contains("RUNNING") || sr.StdOut.Contains("START_PENDING"))
            {
                Logger.Success(string.Format("Servis kuruldu ve başlatıldı: {0}", serviceName));
                return true;
            }
            else
            {
                Logger.Warn(string.Format("Servis oluşturuldu ancak başlatılamadı ({0}): {1} {2}", serviceName, sr.StdOut, sr.StdErr));
                return false;
            }
        }

        public static async Task<bool> StartServiceAsync(string serviceName)
        {
            CommandResult r = await ProcessHelper.RunCommandAsync("sc.exe", string.Format("start \"{0}\"", serviceName));
            if (r.Success) Logger.Success("Servis başlatıldı: " + serviceName);
            else Logger.Warn("Servis başlatılamadı (" + serviceName + "): " + r.StdOut);
            return r.Success;
        }

        public static async Task<bool> StopServiceAsync(string serviceName)
        {
            StopInteractiveProcess(serviceName);
            CommandResult r = await ProcessHelper.RunCommandAsync("sc.exe", string.Format("stop \"{0}\"", serviceName));
            if (r.Success) Logger.Info("Servis durduruldu: " + serviceName);
            return r.Success;
        }

        public static async Task StopAndDeleteServiceAsync(string serviceName, bool silent = false)
        {
            StopInteractiveProcess(serviceName);
            await ProcessHelper.RunCommandAsync("sc.exe", string.Format("stop \"{0}\"", serviceName));
            await Task.Delay(350);
            CommandResult del = await ProcessHelper.RunCommandAsync("sc.exe", string.Format("delete \"{0}\"", serviceName));
            if (!silent && del.Success)
            {
                Logger.Success("Servis kaldırıldı: " + serviceName);
            }
        }

        public static async Task FullCleanupAsync(bool deleteToolsFolder, bool resetDns)
        {
            Logger.Warn("Tam temizlik başlatılıyor...");

            string[] services = new string[]
            {
                SvcWireSock, SvcGoodbyeDpi, SvcByeDpi, SvcProxiFyre,
                "GoodbyeDPI", "WinDivert", "WinDivert14"
            };

            foreach (string s in services)
            {
                await StopAndDeleteServiceAsync(s, true);
            }

            string[] procNames = new string[] { "goodbyedpi", "ciadpi", "proxifyre", "wiresock-client" };
            foreach (string pn in procNames)
            {
                ProcessHelper.KillProcessesByName(pn);
            }

            await DisableSystemProxyAsync();

            if (resetDns)
            {
                await DnsManager.ResetAllAdaptersToDhcpAsync();
            }

            if (deleteToolsFolder)
            {
                try
                {
                    if (Directory.Exists(AppConfig.ToolsDir))
                    {
                        Directory.Delete(AppConfig.ToolsDir, true);
                        Directory.CreateDirectory(AppConfig.ToolsDir);
                        Logger.Info("İndirilen araç klasörü temizlendi.");
                    }
                }
                catch (Exception ex)
                {
                    Logger.Warn("Bazı araç dosyaları silinemedi: " + ex.Message);
                }
            }

            Logger.Success("Tam temizlik tamamlandı.");
        }

        public static async Task DisableSystemProxyAsync()
        {
            await ProcessHelper.RunCommandAsync("reg.exe",
                "add \"HKCU\\Software\\Microsoft\\Windows\\CurrentVersion\\Internet Settings\" /v ProxyEnable /t REG_DWORD /d 0 /f");
        }
    }
}
