using System;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using Microsoft.Win32;

namespace XWire.Setup
{
    public static class SetupProgram
    {
        [STAThread]
        public static void Main(string[] args)
        {
            bool uninstall = false;
            bool smokeTest = false;
            if (args != null)
            {
                foreach (string a in args)
                {
                    if (string.Equals(a, "--uninstall", StringComparison.OrdinalIgnoreCase)) uninstall = true;
                    if (string.Equals(a, "--smoke-test", StringComparison.OrdinalIgnoreCase)) smokeTest = true;
                }
            }

            if (uninstall)
            {
                RunUninstall();
                return;
            }

            Application app = new Application();
            SetupWindow win = new SetupWindow();
            if (smokeTest)
            {
                win.Loaded += delegate
                {
                    app.Shutdown(0);
                };
            }
            app.Run(win);
        }

        private static void RunUninstall()
        {
            MessageBoxResult res = MessageBox.Show(
                "XWire bilgisayarınızdan kaldırılsın mı?\n(Kısayollar ve uygulama dosyaları silinecektir.)",
                "XWire Kaldır",
                MessageBoxButton.YesNo,
                MessageBoxImage.Question);

            if (res != MessageBoxResult.Yes) return;

            try
            {
                foreach (Process p in Process.GetProcessesByName("XWire"))
                {
                    try { p.Kill(); p.WaitForExit(2000); } catch { }
                }

                string desktopLnk = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory), "XWire.lnk");
                if (File.Exists(desktopLnk)) File.Delete(desktopLnk);

                string startMenuDir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Programs), "XWire");
                if (Directory.Exists(startMenuDir)) Directory.Delete(startMenuDir, true);

                string installDir = "";
                using (RegistryKey key = Registry.CurrentUser.OpenSubKey(@"Software\Microsoft\Windows\CurrentVersion\Uninstall\XWire"))
                {
                    if (key != null) installDir = Convert.ToString(key.GetValue("InstallLocation"));
                }
                Registry.CurrentUser.DeleteSubKeyTree(@"Software\Microsoft\Windows\CurrentVersion\Uninstall\XWire", false);

                if (!string.IsNullOrEmpty(installDir) && Directory.Exists(installDir))
                {
                    string exe = Path.Combine(installDir, "XWire.exe");
                    if (File.Exists(exe)) File.Delete(exe);
                    string ico = Path.Combine(installDir, "XWire.ico");
                    if (File.Exists(ico)) File.Delete(ico);

                    // Schedule self-deletion of remaining folder after exit
                    Process.Start(new ProcessStartInfo
                    {
                        FileName = "cmd.exe",
                        Arguments = string.Format("/c ping 127.0.0.1 -n 3 > nul & rmdir /s /q \"{0}\"", installDir),
                        WindowStyle = ProcessWindowStyle.Hidden,
                        CreateNoWindow = true
                    });
                }

                MessageBox.Show("XWire başarıyla kaldırıldı.", "XWire", MessageBoxButton.OK, MessageBoxImage.Information);
            }
            catch (Exception ex)
            {
                MessageBox.Show("Kaldırma sırasında hata oluştu:\n" + ex.Message, "XWire", MessageBoxButton.OK, MessageBoxImage.Error);
            }
        }
    }

    public class SetupWindow : Window
    {
        private readonly TextBox _txtPath;
        private readonly CheckBox _chkDesktop;
        private readonly CheckBox _chkStartMenu;
        private readonly CheckBox _chkLaunch;
        private readonly ProgressBar _progress;
        private readonly TextBlock _lblStatus;
        private readonly Button _btnInstall;

        private static SolidColorBrush B(string hex)
        {
            SolidColorBrush b = new SolidColorBrush((Color)ColorConverter.ConvertFromString(hex));
            b.Freeze();
            return b;
        }

        public SetupWindow()
        {
            Title = "XWire Kurulum";
            Width = 520;
            Height = 400;
            WindowStartupLocation = WindowStartupLocation.CenterScreen;
            WindowStyle = WindowStyle.None;
            ResizeMode = ResizeMode.NoResize;
            Background = B("#18181B");

            BitmapImage logo = LoadLogo();
            if (logo != null) Icon = logo;

            Border shell = new Border
            {
                Background = B("#18181B"),
                BorderBrush = B("#2E2E35"),
                BorderThickness = new Thickness(1)
            };

            Grid grid = new Grid();
            grid.RowDefinitions.Add(new RowDefinition { Height = new GridLength(42) });
            grid.RowDefinitions.Add(new RowDefinition { Height = new GridLength(1, GridUnitType.Star) });
            grid.RowDefinitions.Add(new RowDefinition { Height = new GridLength(58) });

            // Titlebar
            Grid titleBar = new Grid { Background = B("#141417") };
            titleBar.MouseLeftButtonDown += delegate { DragMove(); };
            titleBar.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            titleBar.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

            StackPanel titleLeft = new StackPanel { Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(14, 0, 0, 0) };
            if (logo != null)
            {
                titleLeft.Children.Add(new Image { Source = logo, Width = 20, Height = 20, Margin = new Thickness(0, 0, 8, 0) });
            }
            titleLeft.Children.Add(new TextBlock { Text = "XWire 1.0 — Kurulum", Foreground = B("#F4F4F5"), FontSize = 13, FontWeight = FontWeights.SemiBold, VerticalAlignment = VerticalAlignment.Center });
            titleBar.Children.Add(titleLeft);

            Button btnClose = new Button
            {
                Content = "\uE8BB",
                FontFamily = new FontFamily("Segoe MDL2 Assets"),
                Width = 42,
                Height = 42,
                Background = Brushes.Transparent,
                Foreground = B("#A1A1AA"),
                BorderThickness = new Thickness(0),
                Cursor = Cursors.Hand
            };
            btnClose.Click += delegate { Close(); };
            Grid.SetColumn(btnClose, 1);
            titleBar.Children.Add(btnClose);
            Grid.SetRow(titleBar, 0);
            grid.Children.Add(titleBar);

            // Body
            StackPanel body = new StackPanel { Margin = new Thickness(24, 18, 24, 10) };

            StackPanel hero = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 0, 0, 18) };
            if (logo != null)
            {
                hero.Children.Add(new Image { Source = logo, Width = 52, Height = 52, Margin = new Thickness(0, 0, 14, 0) });
            }
            StackPanel heroText = new StackPanel { VerticalAlignment = VerticalAlignment.Center };
            heroText.Children.Add(new TextBlock { Text = "XWire Kurulum Sihirbazı", Foreground = B("#F4F4F5"), FontSize = 17, FontWeight = FontWeights.SemiBold });
            heroText.Children.Add(new TextBlock { Text = "Türkiye internetleri için tek tıkla DPI aşım & split-tunneling  ·  Developer: xv71cv", Foreground = B("#A1A1AA"), FontSize = 11.5, Margin = new Thickness(0, 3, 0, 0), TextWrapping = TextWrapping.Wrap });
            hero.Children.Add(heroText);
            body.Children.Add(hero);

            body.Children.Add(new TextBlock { Text = "Kurulum Klasörü", Foreground = B("#A1A1AA"), FontSize = 12, Margin = new Thickness(0, 0, 0, 5) });

            string defaultDir = Path.Combine(
                Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                "Programs",
                "XWire");

            Grid pathRow = new Grid { Margin = new Thickness(0, 0, 0, 14) };
            pathRow.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            pathRow.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

            _txtPath = new TextBox
            {
                Text = defaultDir,
                Background = B("#121215"),
                Foreground = B("#F4F4F5"),
                BorderBrush = B("#32323A"),
                Padding = new Thickness(8, 6, 8, 6),
                FontSize = 12
            };
            Grid.SetColumn(_txtPath, 0);

            Button btnBrowse = new Button
            {
                Content = "Gözat...",
                Background = B("#27272C"),
                Foreground = B("#E4E4E7"),
                BorderBrush = B("#383840"),
                Padding = new Thickness(12, 6, 12, 6),
                Margin = new Thickness(8, 0, 0, 0),
                Cursor = Cursors.Hand
            };
            btnBrowse.Click += delegate
            {
                using (System.Windows.Forms.FolderBrowserDialog fbd = new System.Windows.Forms.FolderBrowserDialog())
                {
                    fbd.SelectedPath = _txtPath.Text;
                    if (fbd.ShowDialog() == System.Windows.Forms.DialogResult.OK)
                    {
                        _txtPath.Text = Path.Combine(fbd.SelectedPath, "XWire");
                    }
                }
            };
            Grid.SetColumn(btnBrowse, 1);
            pathRow.Children.Add(_txtPath);
            pathRow.Children.Add(btnBrowse);
            body.Children.Add(pathRow);

            _chkDesktop = new CheckBox { Content = "Masaüstü kısayolu oluştur", IsChecked = true, Foreground = B("#E4E4E7"), Margin = new Thickness(0, 0, 0, 6) };
            _chkStartMenu = new CheckBox { Content = "Başlat Menüsü kısayolu oluştur", IsChecked = true, Foreground = B("#E4E4E7"), Margin = new Thickness(0, 0, 0, 6) };
            _chkLaunch = new CheckBox { Content = "Kurulum tamamlandığında XWire'ı başlat", IsChecked = true, Foreground = B("#E4E4E7"), Margin = new Thickness(0, 0, 0, 14) };
            body.Children.Add(_chkDesktop);
            body.Children.Add(_chkStartMenu);
            body.Children.Add(_chkLaunch);

            _progress = new ProgressBar { Height = 5, Minimum = 0, Maximum = 100, Value = 0, Background = B("#27272C"), Foreground = B("#3B82F6"), BorderThickness = new Thickness(0) };
            body.Children.Add(_progress);

            _lblStatus = new TextBlock { Text = "Kuruluma hazır.", Foreground = B("#71717A"), FontSize = 11.5, Margin = new Thickness(0, 6, 0, 0) };
            body.Children.Add(_lblStatus);

            Grid.SetRow(body, 1);
            grid.Children.Add(body);

            // Footer buttons
            Border footer = new Border { Background = B("#141417"), BorderBrush = B("#2E2E35"), BorderThickness = new Thickness(0, 1, 0, 0), Padding = new Thickness(20, 0, 20, 0) };
            StackPanel footBtns = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Right, VerticalAlignment = VerticalAlignment.Center };

            Button btnCancel = new Button
            {
                Content = "İptal",
                Background = B("#27272C"),
                Foreground = B("#E4E4E7"),
                BorderBrush = B("#383840"),
                Padding = new Thickness(16, 7, 16, 7),
                Margin = new Thickness(0, 0, 10, 0),
                Cursor = Cursors.Hand
            };
            btnCancel.Click += delegate { Close(); };

            _btnInstall = new Button
            {
                Content = "Kur",
                Background = B("#2563EB"),
                Foreground = Brushes.White,
                BorderBrush = B("#3B82F6"),
                FontWeight = FontWeights.SemiBold,
                Padding = new Thickness(26, 7, 26, 7),
                Cursor = Cursors.Hand
            };
            _btnInstall.Click += async delegate { await InstallAsync(); };

            footBtns.Children.Add(btnCancel);
            footBtns.Children.Add(_btnInstall);
            footer.Child = footBtns;
            Grid.SetRow(footer, 2);
            grid.Children.Add(footer);

            shell.Child = grid;
            Content = shell;
        }

        private async Task InstallAsync()
        {
            string targetDir = _txtPath.Text.Trim();
            if (string.IsNullOrEmpty(targetDir)) return;

            _btnInstall.IsEnabled = false;
            _lblStatus.Text = "Dosyalar çıkarılıyor...";
            _progress.Value = 20;

            bool makeDesktop = (_chkDesktop.IsChecked == true);
            bool makeStart = (_chkStartMenu.IsChecked == true);
            bool launchAfter = (_chkLaunch.IsChecked == true);

            try
            {
                string installedExe = await Task.Run(delegate
                {
                    foreach (Process p in Process.GetProcessesByName("XWire"))
                    {
                        try { p.Kill(); p.WaitForExit(2000); } catch { }
                    }

                    if (!Directory.Exists(targetDir)) Directory.CreateDirectory(targetDir);

                    string exeDst = Path.Combine(targetDir, "XWire.exe");
                    string icoDst = Path.Combine(targetDir, "XWire.ico");
                    string uninstDst = Path.Combine(targetDir, "XWire-Uninstall.exe");

                    ExtractResource("XWire.Payload.exe", exeDst);
                    ExtractResource("XWire.Payload.ico", icoDst);

                    string selfPath = Assembly.GetExecutingAssembly().Location;
                    if (!string.Equals(selfPath, uninstDst, StringComparison.OrdinalIgnoreCase))
                    {
                        File.Copy(selfPath, uninstDst, true);
                    }

                    if (makeDesktop)
                    {
                        string deskLnk = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory), "XWire.lnk");
                        CreateShortcut(deskLnk, exeDst, targetDir, icoDst, "XWire — DPI Bypass & Split-Tunneling (xv71cv)");
                    }

                    if (makeStart)
                    {
                        string smDir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Programs), "XWire");
                        if (!Directory.Exists(smDir)) Directory.CreateDirectory(smDir);
                        CreateShortcut(Path.Combine(smDir, "XWire.lnk"), exeDst, targetDir, icoDst, "XWire");
                        CreateShortcut(Path.Combine(smDir, "XWire Kaldır.lnk"), uninstDst, targetDir, icoDst, "XWire Kaldır", "--uninstall");
                    }

                    // Register Windows Apps & Features Uninstall entry
                    using (RegistryKey key = Registry.CurrentUser.CreateSubKey(@"Software\Microsoft\Windows\CurrentVersion\Uninstall\XWire"))
                    {
                        if (key != null)
                        {
                            key.SetValue("DisplayName", "XWire");
                            key.SetValue("DisplayVersion", "1.0.0");
                            key.SetValue("Publisher", "xv71cv");
                            key.SetValue("InstallLocation", targetDir);
                            key.SetValue("DisplayIcon", icoDst);
                            key.SetValue("UninstallString", string.Format("\"{0}\" --uninstall", uninstDst));
                            key.SetValue("NoModify", 1, RegistryValueKind.DWord);
                            key.SetValue("NoRepair", 1, RegistryValueKind.DWord);
                        }
                    }

                    return exeDst;
                });

                _progress.Value = 100;
                _lblStatus.Text = "Kurulum tamamlandı!";
                _lblStatus.Foreground = B("#22C55E");

                if (launchAfter && File.Exists(installedExe))
                {
                    Process.Start(new ProcessStartInfo
                    {
                        FileName = installedExe,
                        WorkingDirectory = targetDir,
                        UseShellExecute = true
                    });
                }

                MessageBox.Show("XWire başarıyla kuruldu!", "XWire Kurulum", MessageBoxButton.OK, MessageBoxImage.Information);
                Close();
            }
            catch (Exception ex)
            {
                _lblStatus.Text = "Hata: " + ex.Message;
                _lblStatus.Foreground = B("#EF4444");
                _btnInstall.IsEnabled = true;
                MessageBox.Show("Kurulum hatası:\n" + ex.Message, "XWire Kurulum", MessageBoxButton.OK, MessageBoxImage.Error);
            }
        }

        private static void ExtractResource(string resourceName, string outputPath)
        {
            Assembly asm = Assembly.GetExecutingAssembly();
            using (Stream s = asm.GetManifestResourceStream(resourceName))
            {
                if (s == null) throw new InvalidOperationException("Gömülü kurulum dosyası eksik: " + resourceName);
                using (FileStream fs = new FileStream(outputPath, FileMode.Create, FileAccess.Write))
                {
                    s.CopyTo(fs);
                }
            }
        }

        private static void CreateShortcut(string shortcutPath, string targetPath, string workDir, string iconPath, string desc, string arguments = "")
        {
            Type shellType = Type.GetTypeFromProgID("WScript.Shell");
            if (shellType == null) return;
            object shell = Activator.CreateInstance(shellType);
            object lnk = shellType.InvokeMember("CreateShortcut", BindingFlags.InvokeMethod, null, shell, new object[] { shortcutPath });
            Type lnkType = lnk.GetType();
            lnkType.InvokeMember("TargetPath", BindingFlags.SetProperty, null, lnk, new object[] { targetPath });
            lnkType.InvokeMember("WorkingDirectory", BindingFlags.SetProperty, null, lnk, new object[] { workDir });
            lnkType.InvokeMember("IconLocation", BindingFlags.SetProperty, null, lnk, new object[] { iconPath + ",0" });
            lnkType.InvokeMember("Description", BindingFlags.SetProperty, null, lnk, new object[] { desc });
            if (!string.IsNullOrEmpty(arguments))
            {
                lnkType.InvokeMember("Arguments", BindingFlags.SetProperty, null, lnk, new object[] { arguments });
            }
            lnkType.InvokeMember("Save", BindingFlags.InvokeMethod, null, lnk, null);
        }

        private static BitmapImage LoadLogo()
        {
            try
            {
                Assembly asm = Assembly.GetExecutingAssembly();
                using (Stream s = asm.GetManifestResourceStream("XWire.Logo.png"))
                {
                    if (s == null) return null;
                    BitmapImage bmp = new BitmapImage();
                    bmp.BeginInit();
                    bmp.CacheOption = BitmapCacheOption.OnLoad;
                    bmp.StreamSource = s;
                    bmp.EndInit();
                    bmp.Freeze();
                    return bmp;
                }
            }
            catch { return null; }
        }
    }
}
