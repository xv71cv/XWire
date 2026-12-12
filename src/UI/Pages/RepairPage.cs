using System;
using System.Windows;
using System.Windows.Controls;
using XWire.Services;

namespace XWire.UI.Pages
{
    public class RepairPage : ScrollViewer
    {
        private readonly MainWindow _host;
        private readonly TextBox _txtResult;

        public RepairPage(MainWindow host)
        {
            _host = host;
            VerticalScrollBarVisibility = ScrollBarVisibility.Auto;
            Padding = new Thickness(22, 16, 22, 20);

            StackPanel root = new StackPanel();
            root.Children.Add(Theme.CreatePageHeader(
                Loc.IsTr ? "Discord Onarım" : "Discord Repair",
                Loc.IsTr
                    ? "Güncelleme ekranında takılma onarımı, önbellek temizliği, Discord PTB kurulumu ve hosts kontrolü."
                    : "Fix update loops, clear caches, install Discord PTB, and inspect the hosts file."));

            Grid grid = new Grid { Margin = new Thickness(0, 0, 0, 12) };
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(12) });
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });

            StackPanel p1 = new StackPanel();
            p1.Children.Add(new TextBlock
            {
                Text = Loc.IsTr ? "Güncelleme & Önbellek Onarımı" : "Update & Cache Repair",
                FontSize = 14,
                FontWeight = FontWeights.SemiBold,
                Margin = new Thickness(0, 0, 0, 6)
            });
            p1.Children.Add(new TextBlock
            {
                Text = Loc.IsTr
                    ? "Discord süreçlerini kapatır, Cache klasörlerini ve DNS'i temizleyip yeniden başlatır. Oturumlar silinmez."
                    : "Closes Discord, clears cache & DNS, and relaunches without deleting logins.",
                FontSize = 12,
                Foreground = Theme.TextSecondary,
                TextWrapping = TextWrapping.Wrap,
                Margin = new Thickness(0, 0, 0, 12)
            });
            WrapPanel w1 = new WrapPanel();
            w1.Children.Add(Theme.CreateButton(
                Loc.IsTr ? "Onar ve Başlat" : "Repair & Launch",
                "PrimaryButton",
                async delegate
                {
                    await _host.RunBusyAsync("Discord onarılıyor...", async delegate
                    {
                        _txtResult.Text = await DiscordRepairService.FixUpdateLoopAsync();
                    });
                }, new Thickness(0, 0, 8, 6)));

            w1.Children.Add(Theme.CreateButton(
                Loc.IsTr ? "Önbellek Temizle" : "Clear Cache",
                "SecondaryButton",
                async delegate
                {
                    await _host.RunBusyAsync("Önbellek temizleniyor...", async delegate
                    {
                        _txtResult.Text = await DiscordRepairService.CleanDiscordCachesAsync();
                    });
                }, new Thickness(0, 0, 0, 6)));
            p1.Children.Add(w1);

            Border c1 = Theme.CreateCard(p1, 0);
            Grid.SetColumn(c1, 0);
            grid.Children.Add(c1);

            StackPanel p2 = new StackPanel();
            p2.Children.Add(new TextBlock
            {
                Text = Loc.IsTr ? "Discord PTB / Standart Kurulum" : "Discord PTB / Stable Installer",
                FontSize = 14,
                FontWeight = FontWeights.SemiBold,
                Margin = new Thickness(0, 0, 0, 6)
            });
            p2.Children.Add(new TextBlock
            {
                Text = Loc.IsTr
                    ? "Standart sürüm açılmıyorsa resmi Discord PTB sürümünü doğrudan indirip kurabilirsiniz."
                    : "Download and launch the official Discord PTB or Stable Windows installer.",
                FontSize = 12,
                Foreground = Theme.TextSecondary,
                TextWrapping = TextWrapping.Wrap,
                Margin = new Thickness(0, 0, 0, 12)
            });
            WrapPanel w2 = new WrapPanel();
            w2.Children.Add(Theme.CreateButton(
                "Discord PTB İndir",
                "PrimaryButton",
                async delegate
                {
                    await _host.RunBusyAsync("Discord PTB indiriliyor...", async delegate
                    {
                        bool ok = await DiscordRepairService.DownloadAndRunDiscordInstallerAsync("ptb", _host.UpdateProgress);
                        _txtResult.Text = ok
                            ? "Discord PTB kurulumu indirildi ve başlatıldı."
                            : "İndirilemedi. Önce tünelleme veya DPI aşımını etkinleştirin.";
                    });
                }, new Thickness(0, 0, 8, 6)));

            w2.Children.Add(Theme.CreateButton(
                "Standart Discord İndir",
                "SecondaryButton",
                async delegate
                {
                    await _host.RunBusyAsync("Discord indiriliyor...", async delegate
                    {
                        bool ok = await DiscordRepairService.DownloadAndRunDiscordInstallerAsync("stable", _host.UpdateProgress);
                        _txtResult.Text = ok
                            ? "Discord kurulumu indirildi ve başlatıldı."
                            : "İndirilemedi. Önce tünelleme veya DPI aşımını etkinleştirin.";
                    });
                }, new Thickness(0, 0, 0, 6)));
            p2.Children.Add(w2);

            Border c2 = Theme.CreateCard(p2, 0);
            Grid.SetColumn(c2, 2);
            grid.Children.Add(c2);
            root.Children.Add(grid);

            StackPanel hostsPanel = new StackPanel();
            hostsPanel.Children.Add(new TextBlock
            {
                Text = Loc.IsTr ? "Hosts Dosyası Kontrolü" : "Hosts File Check",
                FontSize = 14,
                FontWeight = FontWeights.SemiBold,
                Margin = new Thickness(0, 0, 0, 5)
            });
            hostsPanel.Children.Add(new TextBlock
            {
                Text = Loc.IsTr
                    ? "Eski araçlardan kalan Discord/Roblox kayıtlarını tespit eder ve yedek alarak temizler."
                    : "Detects stale Discord/Roblox entries in Windows hosts and backs up before cleaning.",
                FontSize = 12,
                Foreground = Theme.TextSecondary,
                TextWrapping = TextWrapping.Wrap,
                Margin = new Thickness(0, 0, 0, 10)
            });

            WrapPanel hw = new WrapPanel { Margin = new Thickness(0, 0, 0, 10) };
            hw.Children.Add(Theme.CreateButton(Loc.IsTr ? "Hosts Dosyasını Tara" : "Inspect Hosts", "SecondaryButton", delegate
            {
                _txtResult.Text = DiscordRepairService.InspectHostsFile();
            }, new Thickness(0, 0, 8, 6)));

            hw.Children.Add(Theme.CreateButton(Loc.IsTr ? "Yedekle ve Temizle" : "Backup & Clean", "DangerButton", async delegate
            {
                if (!_host.RequireAdminOrPrompt()) return;
                await _host.RunBusyAsync("Hosts temizleniyor...", async delegate
                {
                    _txtResult.Text = await DiscordRepairService.CleanHostsDiscordEntriesAsync();
                });
            }, new Thickness(0, 0, 0, 6)));

            hostsPanel.Children.Add(hw);

            _txtResult = new TextBox
            {
                IsReadOnly = true,
                FontFamily = new System.Windows.Media.FontFamily("Consolas"),
                FontSize = 12,
                MinHeight = 84,
                TextWrapping = TextWrapping.Wrap,
                Text = Loc.IsTr ? "İşlem çıktısı burada görünür." : "Output appears here."
            };
            hostsPanel.Children.Add(_txtResult);
            root.Children.Add(Theme.CreateCard(hostsPanel, 0));

            Content = root;
        }
    }
}
