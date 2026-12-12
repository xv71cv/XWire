using System;
using System.Windows;
using System.Windows.Controls;
using XWire.Models;
using XWire.Services;

namespace XWire.UI.Pages
{
    public class ByeDpiPage : ScrollViewer
    {
        private readonly MainWindow _host;
        private readonly ComboBox _cmbPreset;
        private readonly TextBlock _lblDesc;
        private readonly TextBox _txtArgs;
        private readonly TextBox _txtPort;
        private readonly RadioButton _rbSplitTunnel;
        private readonly RadioButton _rbSystemProxy;

        public ByeDpiPage(MainWindow host)
        {
            _host = host;
            VerticalScrollBarVisibility = ScrollBarVisibility.Auto;
            Padding = new Thickness(22, 16, 22, 20);

            StackPanel root = new StackPanel();
            root.Children.Add(Theme.CreatePageHeader(
                "ByeDPI & ProxiFyre",
                Loc.IsTr
                    ? "Yerel SOCKS5 (ciadpi) ile WinDivert gerektirmeden DPI aşımı. ProxiFyre ile uygulama bazlı yönlendirme veya sistem proxy."
                    : "Userspace local SOCKS5 (ciadpi) DPI bypass without WinDivert. Per-app routing via ProxiFyre or system proxy."));

            StackPanel panel = new StackPanel();
            panel.Children.Add(new TextBlock
            {
                Text = Loc.IsTr ? "Mod" : "Mode",
                FontSize = 12.5,
                Foreground = Theme.TextSecondary,
                Margin = new Thickness(0, 0, 0, 6)
            });

            _rbSplitTunnel = new RadioButton
            {
                Content = Loc.IsTr
                    ? "Split-Tunnel (ByeDPI + ProxiFyre — yalnızca seçili uygulamalar)"
                    : "Split-Tunnel (ByeDPI + ProxiFyre — selected apps only)",
                IsChecked = true,
                Margin = new Thickness(0, 0, 0, 5)
            };

            _rbSystemProxy = new RadioButton
            {
                Content = Loc.IsTr
                    ? "Sistem Proxy (Windows SOCKS5 proxy olarak etkinleştir)"
                    : "System Proxy (enable as Windows SOCKS5 proxy)",
                Margin = new Thickness(0, 0, 0, 14)
            };

            panel.Children.Add(_rbSplitTunnel);
            panel.Children.Add(_rbSystemProxy);

            Grid portRow = new Grid { Margin = new Thickness(0, 0, 0, 8) };
            portRow.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            portRow.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(12) });
            portRow.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(110) });

            StackPanel presetBox = new StackPanel();
            presetBox.Children.Add(new TextBlock
            {
                Text = Loc.IsTr ? "Profil" : "Preset",
                FontSize = 12.5,
                Foreground = Theme.TextSecondary,
                Margin = new Thickness(0, 0, 0, 5)
            });
            _cmbPreset = new ComboBox();
            foreach (EnginePreset p in Presets.ByeDpiPresets)
            {
                _cmbPreset.Items.Add(Loc.IsTr ? p.NameTr : p.NameEn);
            }
            presetBox.Children.Add(_cmbPreset);
            Grid.SetColumn(presetBox, 0);

            StackPanel portBox = new StackPanel();
            portBox.Children.Add(new TextBlock
            {
                Text = "Port",
                FontSize = 12.5,
                Foreground = Theme.TextSecondary,
                Margin = new Thickness(0, 0, 0, 5)
            });
            _txtPort = new TextBox { Text = _host.Config.ByeDpiPort.ToString() };
            portBox.Children.Add(_txtPort);
            Grid.SetColumn(portBox, 2);

            portRow.Children.Add(presetBox);
            portRow.Children.Add(portBox);
            panel.Children.Add(portRow);

            _lblDesc = new TextBlock
            {
                FontSize = 12,
                Foreground = Theme.TextMuted,
                TextWrapping = TextWrapping.Wrap,
                Margin = new Thickness(0, 0, 0, 10)
            };
            panel.Children.Add(_lblDesc);

            panel.Children.Add(new TextBlock
            {
                Text = Loc.IsTr ? "Parametreler (ciadpi.exe)" : "Arguments (ciadpi.exe)",
                FontSize = 12.5,
                Foreground = Theme.TextSecondary,
                Margin = new Thickness(0, 0, 0, 5)
            });

            _txtArgs = new TextBox
            {
                FontFamily = new System.Windows.Media.FontFamily("Consolas"),
                TextWrapping = TextWrapping.Wrap,
                MinHeight = 48,
                Margin = new Thickness(0, 0, 0, 14)
            };
            panel.Children.Add(_txtArgs);

            _cmbPreset.SelectionChanged += delegate
            {
                int idx = _cmbPreset.SelectedIndex;
                if (idx >= 0 && idx < Presets.ByeDpiPresets.Count)
                {
                    EnginePreset pr = Presets.ByeDpiPresets[idx];
                    _lblDesc.Text = Loc.IsTr ? pr.DescriptionTr : pr.DescriptionEn;
                    _txtArgs.Text = (pr.Id == "CUSTOM") ? _host.Config.CustomByeDpiArgs : pr.Arguments;
                    _host.Config.SelectedByeDpiPreset = pr.Id;
                    _host.Config.Save();
                }
            };

            int initial = Presets.ByeDpiPresets.FindIndex(delegate(EnginePreset p) { return p.Id == _host.Config.SelectedByeDpiPreset; });
            _cmbPreset.SelectedIndex = initial >= 0 ? initial : 0;

            WrapPanel actions = new WrapPanel();
            actions.Children.Add(Theme.CreateButton(
                Loc.IsTr ? "Başlat" : "Start",
                "PrimaryButton",
                async delegate
                {
                    int port;
                    if (!int.TryParse(_txtPort.Text.Trim(), out port) || port < 1 || port > 65535) port = 1080;
                    _host.Config.ByeDpiPort = port;
                    _host.Config.CustomByeDpiArgs = _txtArgs.Text.Trim();
                    _host.Config.Save();

                    bool sysProxy = (_rbSystemProxy.IsChecked == true);
                    await _host.RunBusyAsync("ByeDPI başlatılıyor...", async delegate
                    {
                        await DpiEngines.StartByeDpiSplitTunnelAsync(_txtArgs.Text, _host.Config, sysProxy, _host.UpdateProgress);
                    });
                    _host.RefreshAllStatuses();
                }, new Thickness(0, 0, 8, 6)));

            actions.Children.Add(Theme.CreateButton(
                Loc.IsTr ? "Durdur" : "Stop",
                "DangerButton",
                async delegate
                {
                    await _host.RunBusyAsync("ByeDPI durduruluyor...", async delegate
                    {
                        await ServiceManager.StopServiceAsync(ServiceManager.SvcByeDpi);
                        await ServiceManager.StopServiceAsync(ServiceManager.SvcProxiFyre);
                        ProcessHelper.KillProcessesByName("ciadpi");
                        ProcessHelper.KillProcessesByName("proxifyre");
                        await ServiceManager.DisableSystemProxyAsync();
                    });
                    _host.RefreshAllStatuses();
                }, new Thickness(0, 0, 8, 6)));

            actions.Children.Add(Theme.CreateButton(Loc.T("DownloadOnlyBtn"), "SecondaryButton", async delegate
            {
                await _host.RunBusyAsync("ByeDPI & ProxiFyre indiriliyor...", async delegate
                {
                    await DpiEngines.EnsureByeDpiAsync(delegate(int p) { _host.UpdateProgress(p / 2); });
                    await DpiEngines.EnsureProxiFyreAsync(delegate(int p) { _host.UpdateProgress(50 + p / 2); });
                });
            }, new Thickness(0, 0, 0, 6)));

            panel.Children.Add(actions);
            root.Children.Add(Theme.CreateCard(panel, 0));
            Content = root;
        }
    }
}
