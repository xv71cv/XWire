using System;
using System.Collections.Generic;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media.Imaging;
using XWire.Models;
using XWire.Services;

namespace XWire.UI.Pages
{
    public class AdvancedPage : Grid
    {
        private readonly MainWindow _host;
        private readonly ContentControl _subHost;
        private readonly Button _btnTabServices;
        private readonly Button _btnTabGoodbye;
        private readonly Button _btnTabByeDpi;

        private StackPanel _servicesContainer;
        private TextBox _txtLogs;
        private CheckBox _chkCleanTools;
        private CheckBox _chkResetDns;
        private CheckBox _chkTray;

        public AdvancedPage(MainWindow host)
        {
            _host = host;

            RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            RowDefinitions.Add(new RowDefinition { Height = new GridLength(1, GridUnitType.Star) });

            // Clean sub-tab bar for power users (keeps sidebar uncluttered)
            Border tabStrip = new Border
            {
                Background = Theme.BgSidebar,
                BorderBrush = Theme.BorderSubtle,
                BorderThickness = new Thickness(0, 0, 0, 1),
                Padding = new Thickness(22, 10, 22, 10)
            };
            StackPanel tabs = new StackPanel { Orientation = Orientation.Horizontal };
            _btnTabServices = Theme.CreateButton(Loc.IsTr ? "Servisler & Log" : "Services & Logs", "PrimaryButton", delegate { ShowSubTab("services"); }, new Thickness(0, 0, 8, 0));
            _btnTabGoodbye = Theme.CreateButton(Loc.IsTr ? "Manuel GoodbyeDPI" : "Manual GoodbyeDPI", "SecondaryButton", delegate { ShowSubTab("goodbyedpi"); }, new Thickness(0, 0, 8, 0));
            _btnTabByeDpi = Theme.CreateButton(Loc.IsTr ? "Manuel ByeDPI" : "Manual ByeDPI", "SecondaryButton", delegate { ShowSubTab("byedpi"); });
            tabs.Children.Add(_btnTabServices);
            tabs.Children.Add(_btnTabGoodbye);
            tabs.Children.Add(_btnTabByeDpi);
            tabStrip.Child = tabs;
            Grid.SetRow(tabStrip, 0);
            Children.Add(tabStrip);

            _subHost = new ContentControl();
            Grid.SetRow(_subHost, 1);
            Children.Add(_subHost);

            Unloaded += delegate { Logger.OnLog -= OnNewLog; };
            ShowSubTab("services");
        }

        private void ShowSubTab(string tab)
        {
            _btnTabServices.SetResourceReference(FrameworkElement.StyleProperty, tab == "services" ? "PrimaryButton" : "SecondaryButton");
            _btnTabGoodbye.SetResourceReference(FrameworkElement.StyleProperty, tab == "goodbyedpi" ? "PrimaryButton" : "SecondaryButton");
            _btnTabByeDpi.SetResourceReference(FrameworkElement.StyleProperty, tab == "byedpi" ? "PrimaryButton" : "SecondaryButton");

            Logger.OnLog -= OnNewLog;

            if (tab == "goodbyedpi")
            {
                _subHost.Content = new GoodbyeDpiPage(_host);
            }
            else if (tab == "byedpi")
            {
                _subHost.Content = new ByeDpiPage(_host);
            }
            else
            {
                _subHost.Content = BuildServicesAndLogsView();
                Logger.OnLog += OnNewLog;
                RefreshServices();
            }
        }

        private ScrollViewer BuildServicesAndLogsView()
        {
            ScrollViewer sv = new ScrollViewer
            {
                VerticalScrollBarVisibility = ScrollBarVisibility.Auto,
                Padding = new Thickness(22, 16, 22, 20)
            };

            StackPanel root = new StackPanel();
            root.Children.Add(Theme.CreatePageHeader(
                Loc.IsTr ? "Servisler, Ayarlar & Log" : "Services, Settings & Logs",
                Loc.IsTr
                    ? "Arka plan servislerini yönet, tam temizlik yap ve günlük kayıtlarını incele."
                    : "Manage background services, run full cleanup, and inspect logs."));

            // Services card
            StackPanel svcCard = new StackPanel();
            Grid svcHeader = new Grid { Margin = new Thickness(0, 0, 0, 8) };
            svcHeader.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            svcHeader.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

            svcHeader.Children.Add(new TextBlock
            {
                Text = Loc.IsTr ? "Windows Servisleri" : "Windows Services",
                FontSize = 14,
                FontWeight = FontWeights.SemiBold,
                VerticalAlignment = VerticalAlignment.Center
            });

            Button btnRefresh = Theme.CreateButton(Loc.IsTr ? "Yenile" : "Refresh", "SecondaryButton", delegate { RefreshServices(); });
            btnRefresh.Padding = new Thickness(10, 4, 10, 4);
            Grid.SetColumn(btnRefresh, 1);
            svcHeader.Children.Add(btnRefresh);
            svcCard.Children.Add(svcHeader);

            _servicesContainer = new StackPanel();
            svcCard.Children.Add(_servicesContainer);
            root.Children.Add(Theme.CreateCard(svcCard));

            // Cleanup + Settings two columns
            Grid twoCol = new Grid { Margin = new Thickness(0, 0, 0, 12) };
            twoCol.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            twoCol.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(12) });
            twoCol.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });

            StackPanel cleanPanel = new StackPanel();
            cleanPanel.Children.Add(new TextBlock
            {
                Text = Loc.IsTr ? "Tam Temizlik" : "Full Cleanup",
                FontSize = 14,
                FontWeight = FontWeights.SemiBold,
                Margin = new Thickness(0, 0, 0, 6)
            });
            _chkCleanTools = new CheckBox { Content = Loc.IsTr ? "İndirilen araçları sil (/tools)" : "Delete downloaded binaries (/tools)", IsChecked = false };
            _chkResetDns = new CheckBox { Content = Loc.IsTr ? "DNS ayarlarını DHCP'ye sıfırla" : "Reset DNS to DHCP", IsChecked = false };
            cleanPanel.Children.Add(_chkCleanTools);
            cleanPanel.Children.Add(_chkResetDns);
            cleanPanel.Children.Add(Theme.CreateButton(
                Loc.IsTr ? "Tüm Servisleri Temizle" : "Clean All Services",
                "DangerButton",
                async delegate
                {
                    if (!_host.RequireAdminOrPrompt()) return;
                    bool delTools = (_chkCleanTools.IsChecked == true);
                    bool rstDns = (_chkResetDns.IsChecked == true);
                    await _host.RunBusyAsync("Temizlik yapılıyor...", async delegate
                    {
                        await ServiceManager.FullCleanupAsync(delTools, rstDns);
                    });
                    _host.RefreshAllStatuses();
                }, new Thickness(0, 8, 0, 0)));

            Border cleanBorder = Theme.CreateCard(cleanPanel, 0);
            Grid.SetColumn(cleanBorder, 0);
            twoCol.Children.Add(cleanBorder);

            StackPanel setPanel = new StackPanel();
            setPanel.Children.Add(new TextBlock
            {
                Text = Loc.IsTr ? "Ayarlar & Hakkında" : "Settings & About",
                FontSize = 14,
                FontWeight = FontWeights.SemiBold,
                Margin = new Thickness(0, 0, 0, 8)
            });

            StackPanel langRow = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 0, 0, 6) };
            langRow.Children.Add(new TextBlock { Text = Loc.IsTr ? "Dil:" : "Language:", VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 0, 8, 0), Foreground = Theme.TextSecondary });
            langRow.Children.Add(Theme.CreateButton("TR", Loc.IsTr ? "PrimaryButton" : "SecondaryButton", delegate
            {
                _host.SwitchLanguage("TR");
            }, new Thickness(0, 0, 6, 0)));
            langRow.Children.Add(Theme.CreateButton("EN", !Loc.IsTr ? "PrimaryButton" : "SecondaryButton", delegate
            {
                _host.SwitchLanguage("EN");
            }));
            setPanel.Children.Add(langRow);

            _chkTray = new CheckBox
            {
                Content = Loc.IsTr ? "Kapatıldığında sistem tepsisine küçült" : "Minimize to system tray on close",
                IsChecked = _host.Config.MinimizeToTray
            };
            _chkTray.Checked += delegate { _host.Config.MinimizeToTray = true; _host.Config.Save(); };
            _chkTray.Unchecked += delegate { _host.Config.MinimizeToTray = false; _host.Config.Save(); };
            setPanel.Children.Add(_chkTray);

            WrapPanel folderBtns = new WrapPanel { Margin = new Thickness(0, 8, 0, 10) };
            folderBtns.Children.Add(Theme.CreateButton(Loc.IsTr ? "Veri Klasörü" : "Data Folder", "SecondaryButton", delegate
            {
                ProcessHelper.OpenFolder(AppConfig.BaseDataDir);
            }, new Thickness(0, 0, 6, 4)));
            folderBtns.Children.Add(Theme.CreateButton(Loc.IsTr ? "Log Klasörü" : "Logs Folder", "SecondaryButton", delegate
            {
                ProcessHelper.OpenFolder(AppConfig.LogsDir);
            }, new Thickness(0, 0, 0, 4)));
            setPanel.Children.Add(folderBtns);

            Border aboutStrip = new Border
            {
                Background = Theme.BgInput,
                BorderBrush = Theme.BorderSubtle,
                BorderThickness = new Thickness(1),
                CornerRadius = new CornerRadius(5),
                Padding = new Thickness(10, 8, 10, 8)
            };
            StackPanel aboutRow = new StackPanel { Orientation = Orientation.Horizontal };
            BitmapImage logoBmp = Theme.LoadEmbeddedLogo();
            if (logoBmp != null)
            {
                aboutRow.Children.Add(new Image
                {
                    Source = logoBmp,
                    Width = 28,
                    Height = 28,
                    VerticalAlignment = VerticalAlignment.Center,
                    Margin = new Thickness(0, 0, 10, 0)
                });
            }
            StackPanel aboutTxt = new StackPanel { VerticalAlignment = VerticalAlignment.Center };
            aboutTxt.Children.Add(new TextBlock { Text = "XWire v1.0", FontSize = 12.5, FontWeight = FontWeights.SemiBold });
            aboutTxt.Children.Add(new TextBlock { Text = "Developer: xv71cv", FontSize = 11.5, Foreground = Theme.TextSecondary });
            aboutRow.Children.Add(aboutTxt);
            aboutStrip.Child = aboutRow;
            setPanel.Children.Add(aboutStrip);

            Border setBorder = Theme.CreateCard(setPanel, 0);
            Grid.SetColumn(setBorder, 2);
            twoCol.Children.Add(setBorder);
            root.Children.Add(twoCol);

            // Logs card
            StackPanel logCard = new StackPanel();
            Grid logHeader = new Grid { Margin = new Thickness(0, 0, 0, 8) };
            logHeader.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            logHeader.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

            logHeader.Children.Add(new TextBlock
            {
                Text = Loc.IsTr ? "İşlem Günlüğü" : "Operation Log",
                FontSize = 14,
                FontWeight = FontWeights.SemiBold,
                VerticalAlignment = VerticalAlignment.Center
            });

            Button btnCopy = Theme.CreateButton(Loc.IsTr ? "Kopyala" : "Copy", "SecondaryButton", delegate
            {
                try
                {
                    Clipboard.SetText(Logger.GetFullText());
                    Logger.Info("Log panoya kopyalandı.");
                }
                catch { }
            });
            btnCopy.Padding = new Thickness(10, 4, 10, 4);
            Grid.SetColumn(btnCopy, 1);
            logHeader.Children.Add(btnCopy);
            logCard.Children.Add(logHeader);

            _txtLogs = new TextBox
            {
                IsReadOnly = true,
                FontFamily = new System.Windows.Media.FontFamily("Consolas"),
                FontSize = 11.5,
                Height = 160,
                VerticalScrollBarVisibility = ScrollBarVisibility.Auto,
                HorizontalScrollBarVisibility = ScrollBarVisibility.Auto,
                Text = Logger.GetFullText()
            };
            logCard.Children.Add(_txtLogs);
            root.Children.Add(Theme.CreateCard(logCard, 0));

            sv.Content = root;
            return sv;
        }

        private void OnNewLog(LogEntry entry)
        {
            if (_txtLogs == null) return;
            Dispatcher.BeginInvoke(new Action(delegate
            {
                _txtLogs.AppendText(entry.Formatted + Environment.NewLine);
                _txtLogs.ScrollToEnd();
            }));
        }

        public void RefreshServices()
        {
            if (_servicesContainer == null) return;
            _servicesContainer.Children.Clear();
            List<ManagedServiceItem> items = ServiceManager.GetAllTrackedServices();

            foreach (ManagedServiceItem item in items)
            {
                ManagedServiceItem current = item;
                Border rowBorder = new Border
                {
                    Background = Theme.BgInput,
                    BorderBrush = Theme.BorderSubtle,
                    BorderThickness = new Thickness(1),
                    CornerRadius = new CornerRadius(4),
                    Padding = new Thickness(10, 7, 10, 7),
                    Margin = new Thickness(0, 0, 0, 5)
                };

                Grid g = new Grid();
                g.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
                g.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(120) });
                g.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

                StackPanel info = new StackPanel { VerticalAlignment = VerticalAlignment.Center };
                info.Children.Add(new TextBlock { Text = current.DisplayName, FontSize = 12.5, FontWeight = FontWeights.SemiBold });
                info.Children.Add(new TextBlock { Text = current.ServiceName, FontSize = 11, Foreground = Theme.TextMuted });
                Grid.SetColumn(info, 0);

                TextBlock st = new TextBlock
                {
                    Text = current.Status,
                    FontSize = 11.5,
                    FontWeight = FontWeights.SemiBold,
                    VerticalAlignment = VerticalAlignment.Center,
                    Foreground = current.IsRunning ? Theme.SuccessGreen : (current.IsInstalled ? Theme.WarningAmber : Theme.TextMuted)
                };
                Grid.SetColumn(st, 1);

                StackPanel btns = new StackPanel { Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center };
                if (current.IsInstalled && !current.IsRunning)
                {
                    Button bStart = Theme.CreateButton(Loc.IsTr ? "Başlat" : "Start", "SecondaryButton", async delegate
                    {
                        if (!_host.RequireAdminOrPrompt()) return;
                        await ServiceManager.StartServiceAsync(current.ServiceName);
                        _host.RefreshAllStatuses();
                    }, new Thickness(0, 0, 5, 0));
                    bStart.Padding = new Thickness(9, 3, 9, 3);
                    btns.Children.Add(bStart);
                }
                if (current.IsRunning)
                {
                    Button bStop = Theme.CreateButton(Loc.IsTr ? "Durdur" : "Stop", "SecondaryButton", async delegate
                    {
                        await ServiceManager.StopServiceAsync(current.ServiceName);
                        _host.RefreshAllStatuses();
                    }, new Thickness(0, 0, 5, 0));
                    bStop.Padding = new Thickness(9, 3, 9, 3);
                    btns.Children.Add(bStop);
                }
                if (current.IsInstalled)
                {
                    Button bDel = Theme.CreateButton(Loc.IsTr ? "Sil" : "Remove", "DangerButton", async delegate
                    {
                        if (!_host.RequireAdminOrPrompt()) return;
                        await ServiceManager.StopAndDeleteServiceAsync(current.ServiceName);
                        _host.RefreshAllStatuses();
                    });
                    bDel.Padding = new Thickness(9, 3, 9, 3);
                    btns.Children.Add(bDel);
                }
                Grid.SetColumn(btns, 2);

                g.Children.Add(info);
                g.Children.Add(st);
                g.Children.Add(btns);
                rowBorder.Child = g;
                _servicesContainer.Children.Add(rowBorder);
            }
        }
    }
}
