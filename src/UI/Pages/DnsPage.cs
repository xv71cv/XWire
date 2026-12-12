using System;
using System.Collections.Generic;
using System.IO;
using System.Windows;
using System.Windows.Controls;
using Microsoft.Win32;
using XWire.Models;
using XWire.Services;

namespace XWire.UI.Pages
{
    public class DnsPage : ScrollViewer
    {
        private readonly MainWindow _host;
        private readonly ComboBox _cmbAdapters;
        private readonly ComboBox _cmbProfiles;
        private readonly TextBox _txtPrimary;
        private readonly TextBox _txtSecondary;
        private readonly TextBox _txtDoH;
        private readonly CheckBox _chkDoH;
        private readonly TextBox _txtTestOutput;
        private readonly ListBox _lstApps;
        private readonly TextBox _txtNewApp;
        private readonly CheckBox _chkBrowsers;
        private List<NetworkAdapterInfo> _adapters = new List<NetworkAdapterInfo>();

        public DnsPage(MainWindow host)
        {
            _host = host;
            VerticalScrollBarVisibility = ScrollBarVisibility.Auto;
            Padding = new Thickness(22, 16, 22, 20);

            StackPanel root = new StackPanel();
            root.Children.Add(Theme.CreatePageHeader(
                Loc.T("NavDns"),
                Loc.IsTr
                    ? "DNS / DoH ayarlarını yönet ve WireSock / ByeDPI Split-Tunnel uygulama listesini düzenle."
                    : "Manage DNS / DoH settings and customize the Split-Tunnel application list."));

            // DNS & DoH Card
            StackPanel card = new StackPanel();
            Grid adapterHeader = new Grid { Margin = new Thickness(0, 0, 0, 5) };
            adapterHeader.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            adapterHeader.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

            adapterHeader.Children.Add(new TextBlock
            {
                Text = Loc.IsTr ? "Ağ Adaptörü" : "Network Adapter",
                FontSize = 12.5,
                Foreground = Theme.TextSecondary,
                VerticalAlignment = VerticalAlignment.Center
            });
            Button btnRefresh = Theme.CreateButton(Loc.IsTr ? "Yenile" : "Refresh", "SecondaryButton", delegate { LoadAdapters(); });
            btnRefresh.Padding = new Thickness(10, 4, 10, 4);
            Grid.SetColumn(btnRefresh, 1);
            adapterHeader.Children.Add(btnRefresh);
            card.Children.Add(adapterHeader);

            _cmbAdapters = new ComboBox { Margin = new Thickness(0, 0, 0, 10) };
            card.Children.Add(_cmbAdapters);

            card.Children.Add(new TextBlock
            {
                Text = Loc.IsTr ? "DNS Sağlayıcı" : "DNS Provider",
                FontSize = 12.5,
                Foreground = Theme.TextSecondary,
                Margin = new Thickness(0, 0, 0, 5)
            });

            _cmbProfiles = new ComboBox { Margin = new Thickness(0, 0, 0, 10) };
            foreach (DnsProfile p in Presets.DnsProfiles)
            {
                _cmbProfiles.Items.Add(p.Name);
            }
            _cmbProfiles.Items.Add(Loc.IsTr ? "Özel DNS" : "Custom DNS");
            card.Children.Add(_cmbProfiles);

            Grid ipGrid = new Grid { Margin = new Thickness(0, 0, 0, 8) };
            ipGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            ipGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(10) });
            ipGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });

            StackPanel sp1 = new StackPanel();
            sp1.Children.Add(new TextBlock { Text = Loc.IsTr ? "Birincil DNS" : "Primary DNS", FontSize = 12, Foreground = Theme.TextSecondary, Margin = new Thickness(0, 0, 0, 4) });
            _txtPrimary = new TextBox();
            sp1.Children.Add(_txtPrimary);
            Grid.SetColumn(sp1, 0);

            StackPanel sp2 = new StackPanel();
            sp2.Children.Add(new TextBlock { Text = Loc.IsTr ? "İkincil DNS" : "Secondary DNS", FontSize = 12, Foreground = Theme.TextSecondary, Margin = new Thickness(0, 0, 0, 4) });
            _txtSecondary = new TextBox();
            sp2.Children.Add(_txtSecondary);
            Grid.SetColumn(sp2, 2);

            ipGrid.Children.Add(sp1);
            ipGrid.Children.Add(sp2);
            card.Children.Add(ipGrid);

            card.Children.Add(new TextBlock
            {
                Text = "DoH URL",
                FontSize = 12,
                Foreground = Theme.TextSecondary,
                Margin = new Thickness(0, 0, 0, 4)
            });
            _txtDoH = new TextBox { Margin = new Thickness(0, 0, 0, 8) };
            card.Children.Add(_txtDoH);

            _chkDoH = new CheckBox
            {
                Content = Loc.IsTr ? "DNS-over-HTTPS (DoH) şifrelemesini etkinleştir" : "Enable DNS-over-HTTPS (DoH) encryption",
                IsChecked = _host.Config.EnableDoH,
                Margin = new Thickness(0, 0, 0, 10)
            };
            card.Children.Add(_chkDoH);

            _cmbProfiles.SelectionChanged += delegate
            {
                int idx = _cmbProfiles.SelectedIndex;
                if (idx >= 0 && idx < Presets.DnsProfiles.Count)
                {
                    DnsProfile p = Presets.DnsProfiles[idx];
                    _txtPrimary.Text = p.PrimaryV4;
                    _txtSecondary.Text = p.SecondaryV4;
                    _txtDoH.Text = p.DoHTemplate;
                }
                else
                {
                    _txtPrimary.Text = _host.Config.CustomDnsPrimary;
                    _txtSecondary.Text = _host.Config.CustomDnsSecondary;
                    _txtDoH.Text = _host.Config.CustomDnsDoH;
                }
            };
            _cmbProfiles.SelectedIndex = 0;

            WrapPanel actions = new WrapPanel();
            actions.Children.Add(Theme.CreateButton(Loc.IsTr ? "Seçili Adaptöre Uygula" : "Apply Selected", "PrimaryButton", async delegate
            {
                if (!_host.RequireAdminOrPrompt()) return;
                int aIdx = _cmbAdapters.SelectedIndex;
                if (aIdx < 0 || aIdx >= _adapters.Count) return;
                string adapterName = _adapters[aIdx].Name;
                SaveDnsPrefs();
                await _host.RunBusyAsync("DNS uygulanıyor: " + adapterName, async delegate
                {
                    await DnsManager.ApplyDnsAsync(adapterName, _txtPrimary.Text.Trim(), _txtSecondary.Text.Trim(), _txtDoH.Text.Trim(), _chkDoH.IsChecked == true);
                });
                LoadAdapters();
            }, new Thickness(0, 0, 8, 6)));

            actions.Children.Add(Theme.CreateButton(Loc.IsTr ? "Tüm Adaptörlere Uygula" : "Apply All", "SecondaryButton", async delegate
            {
                if (!_host.RequireAdminOrPrompt()) return;
                SaveDnsPrefs();
                await _host.RunBusyAsync("DNS uygulanıyor...", async delegate
                {
                    DnsProfile custom = new DnsProfile("Custom", "Custom", _txtPrimary.Text.Trim(), _txtSecondary.Text.Trim(), "", "", _txtDoH.Text.Trim(), "", "");
                    await DnsManager.ApplyDnsToAllActiveAdaptersAsync(custom, _chkDoH.IsChecked == true);
                });
                LoadAdapters();
            }, new Thickness(0, 0, 8, 6)));

            actions.Children.Add(Theme.CreateButton(Loc.IsTr ? "DHCP'ye Sıfırla" : "Reset DHCP", "DangerButton", async delegate
            {
                if (!_host.RequireAdminOrPrompt()) return;
                await _host.RunBusyAsync("DNS sıfırlanıyor...", async delegate
                {
                    await DnsManager.ResetAllAdaptersToDhcpAsync();
                });
                LoadAdapters();
            }, new Thickness(0, 0, 8, 6)));

            actions.Children.Add(Theme.CreateButton(Loc.IsTr ? "Önbellek Temizle" : "Flush Cache", "SecondaryButton", async delegate
            {
                await _host.RunBusyAsync("DNS önbelleği temizleniyor...", async delegate
                {
                    await DnsManager.FlushDnsAsync();
                });
            }, new Thickness(0, 0, 0, 6)));

            card.Children.Add(actions);
            root.Children.Add(Theme.CreateCard(card));

            // Split-Tunnel App List Card
            StackPanel appsPanel = new StackPanel();
            appsPanel.Children.Add(new TextBlock
            {
                Text = Loc.T("SplitAppsTitle"),
                FontSize = 14,
                FontWeight = FontWeights.SemiBold,
                Margin = new Thickness(0, 0, 0, 4)
            });
            appsPanel.Children.Add(new TextBlock
            {
                Text = Loc.IsTr
                    ? "WireSock + WARP veya ByeDPI Split-Tunnel kullanıldığında yalnızca bu uygulamalar tünellenir."
                    : "Only these applications are tunneled when using WireSock + WARP or ByeDPI Split-Tunnel.",
                FontSize = 12,
                Foreground = Theme.TextSecondary,
                Margin = new Thickness(0, 0, 0, 6)
            });

            _chkBrowsers = new CheckBox
            {
                Content = Loc.T("IncludeBrowsers"),
                IsChecked = _host.Config.IncludeBrowsers
            };
            _chkBrowsers.Checked += delegate { _host.Config.IncludeBrowsers = true; _host.Config.Save(); };
            _chkBrowsers.Unchecked += delegate { _host.Config.IncludeBrowsers = false; _host.Config.Save(); };
            appsPanel.Children.Add(_chkBrowsers);

            Grid addRow = new Grid { Margin = new Thickness(0, 8, 0, 8) };
            addRow.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            addRow.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            addRow.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            addRow.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

            _txtNewApp = new TextBox { ToolTip = "Örnek: Discord, RobloxPlayerBeta" };
            Grid.SetColumn(_txtNewApp, 0);

            Button btnAdd = Theme.CreateButton(Loc.T("AddAppBtn"), "SecondaryButton", delegate
            {
                string val = _txtNewApp.Text.Trim();
                if (!string.IsNullOrEmpty(val) && !_host.Config.SplitApps.Contains(val))
                {
                    _host.Config.SplitApps.Add(val);
                    _txtNewApp.Text = "";
                    BindApps();
                    _host.Config.Save();
                }
            }, new Thickness(6, 0, 0, 0));
            Grid.SetColumn(btnAdd, 1);

            Button btnBrowse = Theme.CreateButton(Loc.T("BrowseExeBtn"), "SecondaryButton", delegate
            {
                OpenFileDialog ofd = new OpenFileDialog
                {
                    Filter = "Uygulamalar (*.exe)|*.exe|Tüm Dosyalar (*.*)|*.*",
                    Title = "Uygulama Seç"
                };
                if (ofd.ShowDialog() == true)
                {
                    string name = Path.GetFileNameWithoutExtension(ofd.FileName);
                    if (!string.IsNullOrEmpty(name) && !_host.Config.SplitApps.Contains(name))
                    {
                        _host.Config.SplitApps.Add(name);
                        BindApps();
                        _host.Config.Save();
                    }
                }
            }, new Thickness(6, 0, 0, 0));
            Grid.SetColumn(btnBrowse, 2);

            Button btnRemove = Theme.CreateButton(Loc.T("RemoveSelectedBtn"), "DangerButton", delegate
            {
                string sel = _lstApps.SelectedItem as string;
                if (sel != null)
                {
                    _host.Config.SplitApps.Remove(sel);
                    BindApps();
                    _host.Config.Save();
                }
            }, new Thickness(6, 0, 0, 0));
            Grid.SetColumn(btnRemove, 3);

            addRow.Children.Add(_txtNewApp);
            addRow.Children.Add(btnAdd);
            addRow.Children.Add(btnBrowse);
            addRow.Children.Add(btnRemove);
            appsPanel.Children.Add(addRow);

            _lstApps = new ListBox { Height = 110 };
            BindApps();
            appsPanel.Children.Add(_lstApps);
            root.Children.Add(Theme.CreateCard(appsPanel));

            // Connectivity test card
            StackPanel testPanel = new StackPanel();
            Grid testHeader = new Grid { Margin = new Thickness(0, 0, 0, 8) };
            testHeader.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            testHeader.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

            testHeader.Children.Add(new TextBlock
            {
                Text = Loc.IsTr ? "Bağlantı Testi" : "Connectivity Check",
                FontSize = 13.5,
                FontWeight = FontWeights.SemiBold,
                VerticalAlignment = VerticalAlignment.Center
            });

            Button btnTest = Theme.CreateButton(Loc.IsTr ? "Test Et" : "Run Test", "SecondaryButton", async delegate
            {
                _txtTestOutput.Text = Loc.IsTr ? "Test ediliyor..." : "Testing...";
                _txtTestOutput.Text = await DnsManager.RunConnectivityCheckAsync();
            });
            Grid.SetColumn(btnTest, 1);
            testHeader.Children.Add(btnTest);
            testPanel.Children.Add(testHeader);

            _txtTestOutput = new TextBox
            {
                IsReadOnly = true,
                FontFamily = new System.Windows.Media.FontFamily("Consolas"),
                FontSize = 12,
                MinHeight = 76,
                TextWrapping = TextWrapping.Wrap,
                Text = Loc.IsTr ? "Cloudflare, Discord, Roblox ve GitHub erişimini test etmek için 'Test Et'e basın." : "Click 'Run Test' to check reachability."
            };
            testPanel.Children.Add(_txtTestOutput);
            root.Children.Add(Theme.CreateCard(testPanel, 0));

            Content = root;
            LoadAdapters();
        }

        private void BindApps()
        {
            _lstApps.Items.Clear();
            foreach (string app in _host.Config.SplitApps)
            {
                _lstApps.Items.Add(app);
            }
        }

        private void SaveDnsPrefs()
        {
            _host.Config.EnableDoH = (_chkDoH.IsChecked == true);
            _host.Config.CustomDnsPrimary = _txtPrimary.Text.Trim();
            _host.Config.CustomDnsSecondary = _txtSecondary.Text.Trim();
            _host.Config.CustomDnsDoH = _txtDoH.Text.Trim();
            _host.Config.Save();
        }

        private void LoadAdapters()
        {
            _adapters = DnsManager.GetActiveAdapters();
            _cmbAdapters.Items.Clear();
            foreach (NetworkAdapterInfo a in _adapters)
            {
                _cmbAdapters.Items.Add(a.ToString());
            }
            if (_cmbAdapters.Items.Count > 0) _cmbAdapters.SelectedIndex = 0;
        }
    }
}
