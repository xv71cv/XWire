using System;
using System.Collections.Generic;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using XWire.Models;
using XWire.Services;

namespace XWire.UI.Pages
{
    public class DashboardPage : ScrollViewer
    {
        private readonly MainWindow _host;
        private readonly TextBlock _lblActiveEngine;
        private readonly Border _statusDot;
        private readonly Dictionary<string, Border> _ispTiles = new Dictionary<string, Border>();
        private readonly ComboBox _cmbMethods;
        private readonly CheckBox _chkAutoDns;
        private readonly TextBlock _lblFeedback;

        private IspProfile _selectedIsp;

        public DashboardPage(MainWindow host)
        {
            _host = host;
            VerticalScrollBarVisibility = ScrollBarVisibility.Auto;
            Padding = new Thickness(22, 16, 22, 20);

            StackPanel root = new StackPanel();
            root.Children.Add(Theme.CreatePageHeader(
                Loc.T("DashboardTitle"),
                Loc.T("DashboardSub")));

            // Top live status strip
            Grid statusGrid = new Grid();
            statusGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            statusGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

            StackPanel statusLine = new StackPanel { Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center };
            _statusDot = new Border
            {
                Width = 8,
                Height = 8,
                CornerRadius = new CornerRadius(4),
                Background = Theme.TextMuted,
                Margin = new Thickness(0, 0, 9, 0),
                VerticalAlignment = VerticalAlignment.Center
            };
            _lblActiveEngine = new TextBlock
            {
                Text = Loc.IsTr ? "Durum kontrol ediliyor..." : "Checking...",
                FontSize = 13.5,
                FontWeight = FontWeights.SemiBold,
                Foreground = Theme.TextPrimary
            };
            statusLine.Children.Add(_statusDot);
            statusLine.Children.Add(_lblActiveEngine);

            StackPanel topBtns = new StackPanel { Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center };
            topBtns.Children.Add(Theme.CreateButton(Loc.T("TestConnBtn"), "SecondaryButton", async delegate
            {
                _lblFeedback.Text = Loc.IsTr ? "Discord ve Cloudflare bağlantısı test ediliyor..." : "Testing Discord & Cloudflare...";
                _lblFeedback.Foreground = Theme.TextSecondary;
                string report = await DnsManager.RunConnectivityCheckAsync();
                _lblFeedback.Text = report;
                _lblFeedback.Foreground = report.Contains("[OK] Discord") ? Theme.SuccessGreen : Theme.TextSecondary;
            }, new Thickness(0, 0, 8, 0)));

            topBtns.Children.Add(Theme.CreateButton(Loc.T("RemoveAllBtn"), "DangerButton", async delegate
            {
                if (!_host.RequireAdminOrPrompt()) return;
                await _host.RunBusyAsync(
                    Loc.IsTr ? "Servisler durdurulup kaldırılıyor..." : "Stopping & removing services...",
                    async delegate { await ServiceManager.FullCleanupAsync(false, false); });
                _lblFeedback.Text = Loc.IsTr ? "Tüm XWire servisleri durduruldu ve kaldırıldı." : "All XWire services stopped and removed.";
                _lblFeedback.Foreground = Theme.TextSecondary;
                RefreshStatus();
            }));
            Grid.SetColumn(topBtns, 1);

            statusGrid.Children.Add(statusLine);
            statusGrid.Children.Add(topBtns);
            root.Children.Add(Theme.CreateCard(statusGrid, 12));

            // STEP 1: ISP Selection Grid (2 columns x 4 rows)
            StackPanel ispSection = new StackPanel();
            ispSection.Children.Add(new TextBlock
            {
                Text = Loc.T("Step1Isp"),
                FontSize = 14,
                FontWeight = FontWeights.SemiBold,
                Margin = new Thickness(0, 0, 0, 10)
            });

            Grid ispGrid = new Grid();
            ispGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            ispGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(10) });
            ispGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });

            int rows = (IspCatalog.Providers.Count + 1) / 2;
            for (int r = 0; r < rows; r++)
            {
                ispGrid.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            }

            for (int i = 0; i < IspCatalog.Providers.Count; i++)
            {
                IspProfile isp = IspCatalog.Providers[i];
                Border tile = CreateIspTile(isp);
                int row = i / 2;
                int col = (i % 2 == 0) ? 0 : 2;
                Grid.SetRow(tile, row);
                Grid.SetColumn(tile, col);
                ispGrid.Children.Add(tile);
                _ispTiles[isp.Id] = tile;
            }
            ispSection.Children.Add(ispGrid);
            root.Children.Add(Theme.CreateCard(ispSection, 12));

            // STEP 2: Install & One-Click Fallback Action Card
            StackPanel actionSection = new StackPanel();
            actionSection.Children.Add(new TextBlock
            {
                Text = Loc.T("Step2Action"),
                FontSize = 14,
                FontWeight = FontWeights.SemiBold,
                Margin = new Thickness(0, 0, 0, 8)
            });

            actionSection.Children.Add(new TextBlock
            {
                Text = Loc.IsTr ? "Seçili internet için otomatik ayar (değiştirmeden doğrudan Kur'a basabilirsin):" : "Recommended preset for selected ISP (just click Install):",
                FontSize = 12,
                Foreground = Theme.TextSecondary,
                Margin = new Thickness(0, 0, 0, 6)
            });

            _cmbMethods = new ComboBox { Margin = new Thickness(0, 0, 0, 10) };
            actionSection.Children.Add(_cmbMethods);

            _chkAutoDns = new CheckBox
            {
                Content = Loc.T("AutoApplyDns"),
                IsChecked = _host.Config.AutoApplyDns,
                Margin = new Thickness(0, 0, 0, 12)
            };
            _chkAutoDns.Checked += delegate { _host.Config.AutoApplyDns = true; _host.Config.Save(); };
            _chkAutoDns.Unchecked += delegate { _host.Config.AutoApplyDns = false; _host.Config.Save(); };
            actionSection.Children.Add(_chkAutoDns);

            WrapPanel btnBar = new WrapPanel { Margin = new Thickness(0, 0, 0, 8) };

            Button btnInstall = Theme.CreateButton(Loc.T("InstallNowBtn"), "PrimaryButton", async delegate
            {
                await RunInstallAsync(_cmbMethods.SelectedIndex);
            }, new Thickness(0, 0, 10, 6));
            btnInstall.Padding = new Thickness(24, 9, 24, 9);
            btnInstall.FontSize = 13.5;

            Button btnTryNext = Theme.CreateButton(Loc.T("TryNextBtn"), "SecondaryButton", async delegate
            {
                if (_selectedIsp == null || _selectedIsp.Methods.Count <= 1) return;
                int nextIdx = (_cmbMethods.SelectedIndex + 1) % _selectedIsp.Methods.Count;
                _cmbMethods.SelectedIndex = nextIdx;
                await RunInstallAsync(nextIdx);
            }, new Thickness(0, 0, 0, 6));
            btnTryNext.Padding = new Thickness(14, 9, 14, 9);

            btnBar.Children.Add(btnInstall);
            btnBar.Children.Add(btnTryNext);
            actionSection.Children.Add(btnBar);

            _lblFeedback = new TextBlock
            {
                Text = Loc.IsTr
                    ? "İpucu: İlk ayar çalışmazsa 'Çalışmadıysa Sonraki Yöntemi Dene' butonuna basman yeterli."
                    : "Tip: If the first preset doesn't open Discord, click 'Try Next Method'.",
                FontSize = 12,
                FontFamily = new System.Windows.Media.FontFamily("Consolas"),
                Foreground = Theme.TextMuted,
                TextWrapping = TextWrapping.Wrap,
                Margin = new Thickness(0, 4, 0, 0)
            };
            actionSection.Children.Add(_lblFeedback);

            root.Children.Add(Theme.CreateCard(actionSection, 0));
            Content = root;

            // Initialize saved ISP selection
            SelectIsp(IspCatalog.FindById(_host.Config.SelectedIspId), _host.Config.SelectedIspMethodIndex);
            RefreshStatus();
        }

        private string GetIspGlyph(string ispId)
        {
            if (ispId == "mobil") return "\uE8EA";       // Cellular / Mobile
            if (ispId == "warp_only") return "\uE72E";   // Shield / Split-Tunnel
            if (ispId == "superonline") return "\uE968"; // Fiber/Signal
            if (ispId == "kablonet") return "\uE839";    // Ethernet/Cable
            return "\uE774";                              // Globe/Internet
        }

        private Border CreateIspTile(IspProfile isp)
        {
            IspProfile current = isp;
            Grid g = new Grid();
            g.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(30) });
            g.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });

            TextBlock icon = new TextBlock
            {
                Text = GetIspGlyph(current.Id),
                FontFamily = new System.Windows.Media.FontFamily("Segoe MDL2 Assets"),
                FontSize = 15,
                Foreground = Theme.AccentBlue,
                VerticalAlignment = VerticalAlignment.Center,
                HorizontalAlignment = HorizontalAlignment.Left
            };
            Grid.SetColumn(icon, 0);

            StackPanel sp = new StackPanel { VerticalAlignment = VerticalAlignment.Center };
            sp.Children.Add(new TextBlock
            {
                Text = current.Name,
                FontSize = 13,
                FontWeight = FontWeights.SemiBold,
                Foreground = Theme.TextPrimary
            });
            sp.Children.Add(new TextBlock
            {
                Text = Loc.IsTr ? current.ShortNoteTr : current.ShortNoteEn,
                FontSize = 11.5,
                Foreground = Theme.TextMuted,
                Margin = new Thickness(0, 2, 0, 0),
                TextTrimming = TextTrimming.CharacterEllipsis
            });
            Grid.SetColumn(sp, 1);

            g.Children.Add(icon);
            g.Children.Add(sp);

            Border tile = new Border
            {
                Background = Theme.BgInput,
                BorderBrush = Theme.BorderSubtle,
                BorderThickness = new Thickness(1),
                CornerRadius = new CornerRadius(5),
                Padding = new Thickness(12, 9, 12, 9),
                Margin = new Thickness(0, 0, 0, 8),
                Cursor = Cursors.Hand,
                Child = g
            };

            tile.MouseLeftButtonDown += delegate
            {
                SelectIsp(current, 0);
            };
            tile.MouseEnter += delegate
            {
                if (_selectedIsp == null || _selectedIsp.Id != current.Id)
                    tile.Background = Theme.BgCardHover;
            };
            tile.MouseLeave += delegate
            {
                if (_selectedIsp == null || _selectedIsp.Id != current.Id)
                    tile.Background = Theme.BgInput;
            };
            return tile;
        }

        private void SelectIsp(IspProfile isp, int methodIdx)
        {
            _selectedIsp = isp;
            foreach (KeyValuePair<string, Border> kv in _ispTiles)
            {
                bool active = (kv.Key == isp.Id);
                kv.Value.BorderBrush = active ? Theme.AccentBlue : Theme.BorderSubtle;
                kv.Value.BorderThickness = active ? new Thickness(1.5) : new Thickness(1);
                kv.Value.Background = active ? Theme.Brush("#1B2434") : Theme.BgInput;
            }

            _cmbMethods.Items.Clear();
            for (int i = 0; i < isp.Methods.Count; i++)
            {
                IspMethod m = isp.Methods[i];
                string prefix = (i == 0) ? (Loc.IsTr ? "[Önerilen] " : "[Recommended] ") : string.Format("[Alternatif {0}] ", i);
                _cmbMethods.Items.Add(prefix + (Loc.IsTr ? m.LabelTr : m.LabelEn));
            }
            if (methodIdx < 0 || methodIdx >= isp.Methods.Count) methodIdx = 0;
            _cmbMethods.SelectedIndex = methodIdx;

            _host.Config.SelectedIspId = isp.Id;
            _host.Config.SelectedIspMethodIndex = methodIdx;
            _host.Config.Save();
        }

        private async System.Threading.Tasks.Task RunInstallAsync(int methodIndex)
        {
            if (_selectedIsp == null) return;
            if (!_host.RequireAdminOrPrompt()) return;

            bool ok = false;
            await _host.RunBusyAsync(
                string.Format(Loc.IsTr ? "{0} için kurulum yapılıyor..." : "Installing for {0}...", _selectedIsp.Name),
                async delegate
                {
                    ok = await IspInstallerService.InstallForIspAsync(_selectedIsp, methodIndex, _host.Config, _host.UpdateProgress);
                });

            if (ok)
            {
                _lblFeedback.Text = string.Format(
                    Loc.IsTr ? "[OK] {0} kurulumu tamamlandı ve çalışıyor! Şimdi Discord'u açabilir veya 'Erişimi Test Et'e basabilirsin."
                             : "[OK] Installed and running for {0}! Open Discord or click 'Test Connection'.",
                    _selectedIsp.Name);
                _lblFeedback.Foreground = Theme.SuccessGreen;
            }
            else
            {
                _lblFeedback.Text = Loc.IsTr
                    ? "Kurulum tamamlanamadı. 'Çalışmadıysa Sonraki Yöntemi Dene' butonunu deneyin veya Gelişmiş -> Loglara bakın."
                    : "Setup failed. Try 'Try Next Method' or inspect Advanced -> Logs.";
                _lblFeedback.Foreground = Theme.WarningAmber;
            }
            RefreshStatus();
        }

        public void RefreshStatus()
        {
            string summary = ServiceManager.GetActiveEngineSummary();
            bool hasActive = !summary.Contains("yok") && !summary.Contains("No active");
            _lblActiveEngine.Text = hasActive
                ? (Loc.IsTr ? "Durum: Çalışıyor (" + summary + ")" : "Status: Running (" + summary + ")")
                : (Loc.IsTr ? "Durum: " + summary : "Status: " + summary);
            _statusDot.Background = hasActive ? Theme.SuccessGreen : Theme.TextMuted;
            _host.UpdateGlobalStatus(hasActive, summary);
        }
    }
}
