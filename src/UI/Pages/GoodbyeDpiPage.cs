using System;
using System.Windows;
using System.Windows.Controls;
using XWire.Models;
using XWire.Services;

namespace XWire.UI.Pages
{
    public class GoodbyeDpiPage : ScrollViewer
    {
        private readonly MainWindow _host;
        private readonly ComboBox _cmbPreset;
        private readonly TextBlock _lblPresetDesc;
        private readonly TextBox _txtArgs;
        private readonly CheckBox _chkBlacklist;

        public GoodbyeDpiPage(MainWindow host)
        {
            _host = host;
            VerticalScrollBarVisibility = ScrollBarVisibility.Auto;
            Padding = new Thickness(22, 16, 22, 20);

            StackPanel root = new StackPanel();
            root.Children.Add(Theme.CreatePageHeader(
                "GoodbyeDPI",
                Loc.IsTr
                    ? "WinDivert tabanlı DPI paket bölme. Türkiye ISS profilleri veya özel parametreler."
                    : "WinDivert-based DPI packet splitting with Turkey ISP presets or custom arguments."));

            StackPanel cfgPanel = new StackPanel();
            cfgPanel.Children.Add(new TextBlock
            {
                Text = Loc.IsTr ? "Profil" : "Preset",
                FontSize = 12.5,
                Foreground = Theme.TextSecondary,
                Margin = new Thickness(0, 0, 0, 5)
            });

            _cmbPreset = new ComboBox { Margin = new Thickness(0, 0, 0, 6) };
            foreach (EnginePreset p in Presets.GoodbyeDpiPresets)
            {
                _cmbPreset.Items.Add(Loc.IsTr ? p.NameTr : p.NameEn);
            }

            _lblPresetDesc = new TextBlock
            {
                FontSize = 12,
                Foreground = Theme.TextMuted,
                TextWrapping = TextWrapping.Wrap,
                Margin = new Thickness(0, 0, 0, 12)
            };

            cfgPanel.Children.Add(_cmbPreset);
            cfgPanel.Children.Add(_lblPresetDesc);

            cfgPanel.Children.Add(new TextBlock
            {
                Text = Loc.IsTr ? "Parametreler (goodbyedpi.exe)" : "Arguments (goodbyedpi.exe)",
                FontSize = 12.5,
                Foreground = Theme.TextSecondary,
                Margin = new Thickness(0, 0, 0, 5)
            });

            _txtArgs = new TextBox
            {
                FontFamily = new System.Windows.Media.FontFamily("Consolas"),
                TextWrapping = TextWrapping.Wrap,
                MinHeight = 48
            };
            cfgPanel.Children.Add(_txtArgs);

            _chkBlacklist = new CheckBox
            {
                Content = Loc.IsTr
                    ? "Sadece turkey-blacklist.txt alan adları için uygula"
                    : "Apply only to turkey-blacklist.txt domains",
                IsChecked = _host.Config.UseGoodbyeDpiBlacklist,
                Margin = new Thickness(0, 10, 0, 14)
            };
            cfgPanel.Children.Add(_chkBlacklist);

            _cmbPreset.SelectionChanged += delegate
            {
                int idx = _cmbPreset.SelectedIndex;
                if (idx >= 0 && idx < Presets.GoodbyeDpiPresets.Count)
                {
                    EnginePreset pr = Presets.GoodbyeDpiPresets[idx];
                    _lblPresetDesc.Text = Loc.IsTr ? pr.DescriptionTr : pr.DescriptionEn;
                    _txtArgs.Text = (pr.Id == "CUSTOM") ? _host.Config.CustomGoodbyeDpiArgs : pr.Arguments;
                    _host.Config.SelectedGoodbyeDpiPreset = pr.Id;
                    _host.Config.Save();
                }
            };

            int initialIdx = Presets.GoodbyeDpiPresets.FindIndex(delegate(EnginePreset p) { return p.Id == _host.Config.SelectedGoodbyeDpiPreset; });
            _cmbPreset.SelectedIndex = initialIdx >= 0 ? initialIdx : 0;

            WrapPanel actions = new WrapPanel();
            actions.Children.Add(Theme.CreateButton(Loc.T("InstallServiceBtn"), "PrimaryButton", async delegate
            {
                if (!_host.RequireAdminOrPrompt()) return;
                SaveCustom();
                await _host.RunBusyAsync("GoodbyeDPI servisi kuruluyor...", async delegate
                {
                    await DpiEngines.StartGoodbyeDpiAsync(_txtArgs.Text, _chkBlacklist.IsChecked == true, true, _host.Config, _host.UpdateProgress);
                });
                _host.RefreshAllStatuses();
            }, new Thickness(0, 0, 8, 6)));

            actions.Children.Add(Theme.CreateButton(Loc.T("RunOnceBtn"), "SecondaryButton", async delegate
            {
                if (!_host.RequireAdminOrPrompt()) return;
                SaveCustom();
                await _host.RunBusyAsync("GoodbyeDPI başlatılıyor...", async delegate
                {
                    await DpiEngines.StartGoodbyeDpiAsync(_txtArgs.Text, _chkBlacklist.IsChecked == true, false, _host.Config, _host.UpdateProgress);
                });
                _host.RefreshAllStatuses();
            }, new Thickness(0, 0, 8, 6)));

            actions.Children.Add(Theme.CreateButton(Loc.T("StopServiceBtn"), "SecondaryButton", async delegate
            {
                await _host.RunBusyAsync("GoodbyeDPI durduruluyor...", async delegate
                {
                    await ServiceManager.StopServiceAsync(ServiceManager.SvcGoodbyeDpi);
                    ProcessHelper.KillProcessesByName("goodbyedpi");
                });
                _host.RefreshAllStatuses();
            }, new Thickness(0, 0, 8, 6)));

            actions.Children.Add(Theme.CreateButton(Loc.T("RemoveServiceBtn"), "DangerButton", async delegate
            {
                if (!_host.RequireAdminOrPrompt()) return;
                await _host.RunBusyAsync("GoodbyeDPI servisi kaldırılıyor...", async delegate
                {
                    await ServiceManager.StopAndDeleteServiceAsync(ServiceManager.SvcGoodbyeDpi);
                });
                _host.RefreshAllStatuses();
            }, new Thickness(0, 0, 8, 6)));

            actions.Children.Add(Theme.CreateButton(Loc.T("DownloadOnlyBtn"), "SecondaryButton", async delegate
            {
                await _host.RunBusyAsync("GoodbyeDPI indiriliyor...", async delegate
                {
                    await DpiEngines.EnsureGoodbyeDpiAsync(_host.UpdateProgress);
                });
            }, new Thickness(0, 0, 0, 6)));

            cfgPanel.Children.Add(actions);
            root.Children.Add(Theme.CreateCard(cfgPanel));

            StackPanel note = new StackPanel();
            note.Children.Add(new TextBlock
            {
                Text = Loc.IsTr ? "Notlar" : "Notes",
                FontSize = 13,
                FontWeight = FontWeights.SemiBold,
                Margin = new Thickness(0, 0, 0, 5)
            });
            note.Children.Add(new TextBlock
            {
                Text = Loc.IsTr
                    ? "• Türk Telekom / TurkNet: 'Türkiye Genel (TTL 5 + DNS)' çoğu hatta doğrudan çalışır.\n• Superonline / Kablonet: 'Alternatif 1 (TTL 3)' veya 'Alternatif 2 (Wrong Seq)' deneyin; olmazsa Kurulum sekmesinden WireSock + WARP kullanın."
                    : "• Turk Telekom / TurkNet: 'Turkey General (TTL 5 + DNS)' works on most lines.\n• Superonline / Kablonet: Try Alt 1 (TTL 3) or Alt 2 (Wrong Seq), or switch to WireSock + WARP.",
                FontSize = 12,
                Foreground = Theme.TextSecondary,
                TextWrapping = TextWrapping.Wrap
            });
            root.Children.Add(Theme.CreateCard(note, 0));

            Content = root;
        }

        private void SaveCustom()
        {
            _host.Config.UseGoodbyeDpiBlacklist = (_chkBlacklist.IsChecked == true);
            _host.Config.CustomGoodbyeDpiArgs = _txtArgs.Text.Trim();
            _host.Config.Save();
        }
    }
}
