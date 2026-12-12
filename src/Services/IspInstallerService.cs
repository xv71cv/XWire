using System;
using System.Threading.Tasks;
using XWire.Models;

namespace XWire.Services
{
    public static class IspInstallerService
    {
        public static async Task<bool> InstallForIspAsync(IspProfile isp, int methodIndex, AppConfig cfg, Action<int> onProgress = null)
        {
            if (isp == null || isp.Methods == null || isp.Methods.Count == 0)
            {
                Logger.Error("Geçersiz ISS profili.");
                return false;
            }

            int idx = methodIndex;
            if (idx < 0 || idx >= isp.Methods.Count) idx = 0;
            IspMethod method = isp.Methods[idx];

            Logger.Info(string.Format("Kurulum başlatılıyor -> {0} | {1}", isp.Name, method.LabelTr));

            // Stop any previously running XWire engines cleanly so nothing conflicts
            await ServiceManager.StopAndDeleteServiceAsync(ServiceManager.SvcGoodbyeDpi, true);
            await ServiceManager.StopAndDeleteServiceAsync(ServiceManager.SvcWireSock, true);
            await ServiceManager.StopServiceAsync(ServiceManager.SvcByeDpi);
            await ServiceManager.StopServiceAsync(ServiceManager.SvcProxiFyre);
            ProcessHelper.KillProcessesByName("goodbyedpi");
            ProcessHelper.KillProcessesByName("ciadpi");
            ProcessHelper.KillProcessesByName("proxifyre");

            cfg.SelectedIspId = isp.Id;
            cfg.SelectedIspMethodIndex = idx;
            cfg.Save();

            if (method.Engine == SetupEngineKind.GoodbyeDpi)
            {
                bool ok = await DpiEngines.StartGoodbyeDpiAsync(method.Arguments, method.UseBlacklist, true, cfg, onProgress);
                if (!ok)
                {
                    Logger.Info("Servis başlatılamadı, anlık GoodbyeDPI moduna geçiliyor...");
                    ok = await DpiEngines.StartGoodbyeDpiAsync(method.Arguments, method.UseBlacklist, false, cfg, onProgress);
                }
                if (ok) Logger.Success(string.Format("{0} için GoodbyeDPI kuruldu ve aktif!", isp.Name));
                return ok;
            }
            else if (method.Engine == SetupEngineKind.WireSockWarp)
            {
                bool ok = await WireSockEngine.RunStandardSetupAsync(cfg, onProgress);
                if (ok) Logger.Success(string.Format("{0} için WireSock + WARP kuruldu ve aktif!", isp.Name));
                return ok;
            }
            else
            {
                bool ok = await DpiEngines.StartByeDpiSplitTunnelAsync(method.Arguments, cfg, false, onProgress);
                if (ok) Logger.Success(string.Format("{0} için ByeDPI Split-Tunnel aktif!", isp.Name));
                return ok;
            }
        }
    }
}
