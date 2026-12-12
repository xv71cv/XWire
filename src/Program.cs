using System;
using System.Net;
using System.Threading;
using System.Windows;
using XWire.Models;
using XWire.Services;
using XWire.UI;

namespace XWire
{
    public static class Program
    {
        private static Mutex _singleInstanceMutex;

        [STAThread]
        public static void Main(string[] args)
        {
            bool createdNew;
            _singleInstanceMutex = new Mutex(true, "Global\\XWire_xv71cv_SingleInstance_v2", out createdNew);
            if (!createdNew)
            {
                MessageBox.Show(
                    "XWire zaten çalışıyor. Sistem tepsisini kontrol edin.",
                    "XWire",
                    MessageBoxButton.OK,
                    MessageBoxImage.Information);
                return;
            }

            try
            {
                ServicePointManager.SecurityProtocol =
                    SecurityProtocolType.Tls12 | (SecurityProtocolType)3072 | SecurityProtocolType.Tls11;

                AppConfig cfg = AppConfig.Load();
                Application app = new Application();
                app.ShutdownMode = ShutdownMode.OnExplicitShutdown;

                bool smokeTest = false;
                if (args != null)
                {
                    foreach (string a in args)
                    {
                        if (string.Equals(a, "--smoke-test", StringComparison.OrdinalIgnoreCase))
                            smokeTest = true;
                    }
                }

                app.DispatcherUnhandledException += delegate(object s, System.Windows.Threading.DispatcherUnhandledExceptionEventArgs e)
                {
                    Logger.Error("Beklenmeyen arayüz hatası: " + e.Exception.ToString());
                    e.Handled = true;
                    if (smokeTest) app.Shutdown(2);
                };

                MainWindow win = new MainWindow(cfg);
                app.MainWindow = win;

                if (smokeTest)
                {
                    win.Loaded += delegate
                    {
                        string[] pages = new string[] { "dashboard", "dns", "repair", "advanced", "dashboard" };
                        foreach (string pk in pages)
                        {
                            win.Navigate(pk);
                            win.UpdateLayout();
                        }
                        Logger.Success("Smoke test OK: All 4 tabs loaded and laid out with zero errors.");
                        app.Shutdown(0);
                    };
                }

                app.Run(win);
            }
            catch (Exception ex)
            {
                MessageBox.Show("XWire başlatılamadı:\n" + ex.ToString(), "XWire", MessageBoxButton.OK, MessageBoxImage.Error);
            }
            finally
            {
                if (_singleInstanceMutex != null)
                {
                    try { _singleInstanceMutex.ReleaseMutex(); } catch { }
                    _singleInstanceMutex.Dispose();
                }
            }
        }
    }
}
