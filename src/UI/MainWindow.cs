using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.Drawing;
using System.Reflection;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media.Imaging;
using XWire.Models;
using XWire.Services;
using XWire.UI.Pages;

namespace XWire.UI
{
    public class MainWindow : Window
    {
        public AppConfig Config { get; private set; }

        private readonly ContentControl _pageHost;
        private readonly Dictionary<string, Border> _navIndicators = new Dictionary<string, Border>();
        private readonly Dictionary<string, Button> _navButtons = new Dictionary<string, Button>();
        private readonly TextBlock _lblStatusBar;
        private readonly ProgressBar _progressBar;
        private readonly Border _globalStatusDot;
        private readonly TextBlock _lblGlobalStatus;
        private readonly System.Windows.Forms.NotifyIcon _trayIcon;

        private DashboardPage _dashboardPage;
        private AdvancedPage _advancedPage;
        private string _currentPageKey = "dashboard";
        private bool _forceExit = false;

        public MainWindow(AppConfig config)
        {
            Config = config;
            Loc.CurrentLanguage = config.Language;

            Title = "XWire";
            Width = 940;
            Height = 650;
            MinWidth = 820;
            MinHeight = 560;
            WindowStartupLocation = WindowStartupLocation.CenterScreen;
            WindowStyle = WindowStyle.None;
            AllowsTransparency = false;
            ResizeMode = ResizeMode.CanResize;
            Background = Theme.BgCanvas;

            BitmapImage logoBmp = Theme.LoadEmbeddedLogo();
            if (logoBmp != null) Icon = logoBmp;

            Resources.MergedDictionaries.Add(Theme.CreateResourceDictionary());

            Border outerShell = new Border
            {
                Background = Theme.BgCanvas,
                BorderBrush = Theme.BorderSubtle,
                BorderThickness = new Thickness(1)
            };

            Grid mainGrid = new Grid();
            mainGrid.RowDefinitions.Add(new RowDefinition { Height = new GridLength(42) });
            mainGrid.RowDefinitions.Add(new RowDefinition { Height = new GridLength(1, GridUnitType.Star) });
            mainGrid.RowDefinitions.Add(new RowDefinition { Height = new GridLength(30) });

            // ==================== TITLE BAR ====================
            Grid titleBar = new Grid { Background = Theme.BgSidebar };
            titleBar.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            titleBar.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            titleBar.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            titleBar.MouseLeftButtonDown += delegate(object s, MouseButtonEventArgs e)
            {
                if (e.ClickCount == 2) ToggleMaximize();
                else DragMove();
            };

            StackPanel brandPanel = new StackPanel
            {
                Orientation = Orientation.Horizontal,
                VerticalAlignment = VerticalAlignment.Center,
                Margin = new Thickness(14, 0, 0, 0)
            };

            if (logoBmp != null)
            {
                brandPanel.Children.Add(new System.Windows.Controls.Image
                {
                    Source = logoBmp,
                    Width = 22,
                    Height = 22,
                    VerticalAlignment = VerticalAlignment.Center,
                    Margin = new Thickness(0, 0, 9, 0)
                });
            }

            brandPanel.Children.Add(new TextBlock
            {
                Text = "XWire",
                FontSize = 14,
                FontWeight = FontWeights.SemiBold,
                Foreground = Theme.TextPrimary,
                VerticalAlignment = VerticalAlignment.Center
            });
            brandPanel.Children.Add(new TextBlock
            {
                Text = "1.0",
                FontSize = 11,
                Foreground = Theme.TextMuted,
                VerticalAlignment = VerticalAlignment.Center,
                Margin = new Thickness(6, 1, 0, 0)
            });
            Grid.SetColumn(brandPanel, 0);

            StackPanel rightControls = new StackPanel
            {
                Orientation = Orientation.Horizontal,
                VerticalAlignment = VerticalAlignment.Center
            };

            bool isAdmin = ProcessHelper.IsAdministrator();
            Border adminTag = new Border
            {
                Background = Theme.BgCard,
                BorderBrush = isAdmin ? Theme.BorderStrong : Theme.WarningAmber,
                BorderThickness = new Thickness(1),
                CornerRadius = new CornerRadius(4),
                Padding = new Thickness(8, 2, 8, 2),
                Margin = new Thickness(0, 0, 8, 0),
                VerticalAlignment = VerticalAlignment.Center,
                Child = new TextBlock
                {
                    Text = isAdmin ? Loc.T("AdminBadgeOk") : Loc.T("AdminBadgeNo"),
                    FontSize = 11,
                    Foreground = isAdmin ? Theme.TextSecondary : Theme.WarningAmber
                }
            };
            rightControls.Children.Add(adminTag);

            if (!isAdmin)
            {
                Button btnElev = Theme.CreateButton(Loc.T("ElevateBtn"), "SecondaryButton", delegate
                {
                    if (ProcessHelper.RestartAsAdministrator())
                    {
                        _forceExit = true;
                        Application.Current.Shutdown();
                    }
                }, new Thickness(0, 0, 8, 0));
                btnElev.Padding = new Thickness(9, 2, 9, 2);
                btnElev.FontSize = 11;
                rightControls.Children.Add(btnElev);
            }

            rightControls.Children.Add(CreateTitleBarBtn("\uE921", delegate { WindowState = WindowState.Minimized; }));
            rightControls.Children.Add(CreateTitleBarBtn("\uE922", delegate { ToggleMaximize(); }));
            Button btnClose = CreateTitleBarBtn("\uE8BB", delegate { Close(); });
            btnClose.MouseEnter += delegate { btnClose.Background = Theme.DangerRed; btnClose.Foreground = System.Windows.Media.Brushes.White; };
            btnClose.MouseLeave += delegate { btnClose.Background = System.Windows.Media.Brushes.Transparent; btnClose.Foreground = Theme.TextSecondary; };
            rightControls.Children.Add(btnClose);
            Grid.SetColumn(rightControls, 2);

            titleBar.Children.Add(brandPanel);
            titleBar.Children.Add(rightControls);

            Border titleBorder = new Border
            {
                BorderBrush = Theme.BorderSubtle,
                BorderThickness = new Thickness(0, 0, 0, 1),
                Child = titleBar
            };
            Grid.SetRow(titleBorder, 0);
            mainGrid.Children.Add(titleBorder);

            // ==================== BODY (SIDEBAR + CONTENT) ====================
            Grid bodyGrid = new Grid();
            bodyGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(198) });
            bodyGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });

            Border sidebarBorder = new Border
            {
                Background = Theme.BgSidebar,
                BorderBrush = Theme.BorderSubtle,
                BorderThickness = new Thickness(0, 0, 1, 0)
            };

            DockPanel sidebarDock = new DockPanel { LastChildFill = true };

            Border sideFooter = new Border
            {
                BorderBrush = Theme.BorderSubtle,
                BorderThickness = new Thickness(0, 1, 0, 0),
                Padding = new Thickness(14, 10, 14, 12)
            };
            StackPanel sfStack = new StackPanel();
            StackPanel sfTop = new StackPanel { Orientation = Orientation.Horizontal };
            _globalStatusDot = new Border
            {
                Width = 7,
                Height = 7,
                CornerRadius = new CornerRadius(4),
                Background = Theme.TextMuted,
                VerticalAlignment = VerticalAlignment.Center,
                Margin = new Thickness(0, 0, 7, 0)
            };
            _lblGlobalStatus = new TextBlock
            {
                Text = Loc.T("StatusInactive"),
                FontSize = 11.5,
                Foreground = Theme.TextSecondary,
                TextTrimming = TextTrimming.CharacterEllipsis
            };
            sfTop.Children.Add(_globalStatusDot);
            sfTop.Children.Add(_lblGlobalStatus);
            sfStack.Children.Add(sfTop);
            sfStack.Children.Add(new TextBlock
            {
                Text = "Developer: xv71cv",
                FontSize = 11,
                Foreground = Theme.TextMuted,
                Margin = new Thickness(0, 5, 0, 0)
            });
            sideFooter.Child = sfStack;
            DockPanel.SetDock(sideFooter, Dock.Bottom);
            sidebarDock.Children.Add(sideFooter);

            // Clean 4-tab navigation (no clutter)
            StackPanel navStack = new StackPanel { Margin = new Thickness(8, 12, 8, 8) };
            AddNavButton(navStack, "dashboard", "\uE80F", Loc.T("NavDashboard"));
            AddNavButton(navStack, "dns", "\uE774", Loc.T("NavDns"));
            AddNavButton(navStack, "repair", "\uE90F", Loc.T("NavRepair"));
            AddNavButton(navStack, "advanced", "\uE713", Loc.T("NavAdvanced"));
            sidebarDock.Children.Add(navStack);

            sidebarBorder.Child = sidebarDock;
            Grid.SetColumn(sidebarBorder, 0);
            bodyGrid.Children.Add(sidebarBorder);

            _pageHost = new ContentControl();
            Grid.SetColumn(_pageHost, 1);
            bodyGrid.Children.Add(_pageHost);

            Grid.SetRow(bodyGrid, 1);
            mainGrid.Children.Add(bodyGrid);

            // ==================== FOOTER STATUS BAR ====================
            Border footerBorder = new Border
            {
                Background = Theme.BgSidebar,
                BorderBrush = Theme.BorderSubtle,
                BorderThickness = new Thickness(0, 1, 0, 0),
                Padding = new Thickness(14, 0, 14, 0)
            };
            Grid footerGrid = new Grid();
            footerGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            footerGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(160) });

            _lblStatusBar = new TextBlock
            {
                Text = Loc.IsTr ? "Hazır." : "Ready.",
                FontSize = 11,
                Foreground = Theme.TextMuted,
                VerticalAlignment = VerticalAlignment.Center,
                TextTrimming = TextTrimming.CharacterEllipsis
            };
            Grid.SetColumn(_lblStatusBar, 0);

            _progressBar = new ProgressBar
            {
                Minimum = 0,
                Maximum = 100,
                Value = 0,
                Visibility = Visibility.Hidden,
                VerticalAlignment = VerticalAlignment.Center
            };
            Grid.SetColumn(_progressBar, 1);

            footerGrid.Children.Add(_lblStatusBar);
            footerGrid.Children.Add(_progressBar);
            footerBorder.Child = footerGrid;
            Grid.SetRow(footerBorder, 2);
            mainGrid.Children.Add(footerBorder);

            outerShell.Child = mainGrid;
            Content = outerShell;

            _trayIcon = CreateTrayIcon();

            Logger.OnLog += delegate(LogEntry entry)
            {
                Dispatcher.BeginInvoke(new Action(delegate
                {
                    _lblStatusBar.Text = entry.Formatted;
                }));
            };

            Closing += OnWindowClosing;
            Navigate("dashboard");
            Logger.Success("XWire 1.0 başlatıldı (dev: xv71cv).");
        }

        private Button CreateTitleBarBtn(string mdl2Glyph, Action onClick)
        {
            Button b = new Button
            {
                Content = mdl2Glyph,
                FontFamily = new System.Windows.Media.FontFamily("Segoe MDL2 Assets"),
                Width = 44,
                Height = 42,
                Background = System.Windows.Media.Brushes.Transparent,
                Foreground = Theme.TextSecondary,
                BorderThickness = new Thickness(0),
                FontSize = 10,
                Cursor = Cursors.Hand
            };
            b.Click += delegate { onClick(); };
            b.MouseEnter += delegate { b.Background = Theme.BgCardHover; b.Foreground = Theme.TextPrimary; };
            b.MouseLeave += delegate { b.Background = System.Windows.Media.Brushes.Transparent; b.Foreground = Theme.TextSecondary; };
            return b;
        }

        private void AddNavButton(StackPanel parent, string key, string mdl2Glyph, string label)
        {
            Grid row = new Grid();
            row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(3) });
            row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(28) });
            row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });

            Border indicator = new Border
            {
                Width = 3,
                Height = 16,
                CornerRadius = new CornerRadius(1.5),
                Background = System.Windows.Media.Brushes.Transparent,
                VerticalAlignment = VerticalAlignment.Center
            };
            Grid.SetColumn(indicator, 0);

            TextBlock iconTxt = new TextBlock
            {
                Text = mdl2Glyph,
                FontFamily = new System.Windows.Media.FontFamily("Segoe MDL2 Assets"),
                FontSize = 13.5,
                VerticalAlignment = VerticalAlignment.Center,
                HorizontalAlignment = HorizontalAlignment.Center,
                Margin = new Thickness(6, 0, 0, 0)
            };
            Grid.SetColumn(iconTxt, 1);

            TextBlock labelTxt = new TextBlock
            {
                Text = label,
                FontSize = 13,
                VerticalAlignment = VerticalAlignment.Center,
                Margin = new Thickness(6, 0, 0, 0)
            };
            Grid.SetColumn(labelTxt, 2);

            row.Children.Add(indicator);
            row.Children.Add(iconTxt);
            row.Children.Add(labelTxt);

            Button btn = new Button
            {
                Content = row,
                HorizontalContentAlignment = HorizontalAlignment.Stretch,
                Padding = new Thickness(4, 10, 10, 10),
                Margin = new Thickness(0, 0, 0, 3),
                Cursor = Cursors.Hand,
                Foreground = Theme.TextSecondary,
                Background = System.Windows.Media.Brushes.Transparent,
                BorderThickness = new Thickness(0)
            };
            btn.Click += delegate { Navigate(key); };

            _navIndicators[key] = indicator;
            _navButtons[key] = btn;
            parent.Children.Add(btn);
        }

        public void Navigate(string key)
        {
            _currentPageKey = key;
            foreach (KeyValuePair<string, Button> kv in _navButtons)
            {
                bool active = (kv.Key == key);
                kv.Value.Background = active ? Theme.BgCard : System.Windows.Media.Brushes.Transparent;
                kv.Value.Foreground = active ? Theme.TextPrimary : Theme.TextSecondary;
                _navIndicators[kv.Key].Background = active ? Theme.AccentBlue : System.Windows.Media.Brushes.Transparent;
            }

            if (key == "dashboard")
            {
                _dashboardPage = new DashboardPage(this);
                _pageHost.Content = _dashboardPage;
            }
            else if (key == "dns")
            {
                _pageHost.Content = new DnsPage(this);
            }
            else if (key == "repair")
            {
                _pageHost.Content = new RepairPage(this);
            }
            else if (key == "advanced")
            {
                _advancedPage = new AdvancedPage(this);
                _pageHost.Content = _advancedPage;
            }
        }

        public void SwitchLanguage(string lang)
        {
            Config.Language = lang;
            Config.Save();
            Loc.CurrentLanguage = lang;

            MainWindow fresh = new MainWindow(Config);
            fresh.Show();
            _forceExit = true;
            _trayIcon.Visible = false;
            _trayIcon.Dispose();
            Close();
        }

        public bool RequireAdminOrPrompt()
        {
            if (ProcessHelper.IsAdministrator()) return true;

            MessageBoxResult res = MessageBox.Show(
                Loc.IsTr
                    ? "Bu işlem için Yönetici yetkisi gerekiyor.\n\nXWire şimdi Yönetici olarak yeniden başlatılsın mı?"
                    : "This action requires Administrator privileges.\n\nRestart XWire as Administrator now?",
                "XWire",
                MessageBoxButton.YesNo,
                MessageBoxImage.Information);

            if (res == MessageBoxResult.Yes)
            {
                if (ProcessHelper.RestartAsAdministrator())
                {
                    _forceExit = true;
                    Application.Current.Shutdown();
                }
            }
            return false;
        }

        public void UpdateProgress(int pct)
        {
            Dispatcher.BeginInvoke(new Action(delegate
            {
                _progressBar.Visibility = Visibility.Visible;
                _progressBar.IsIndeterminate = false;
                _progressBar.Value = Math.Max(0, Math.Min(100, pct));
            }));
        }

        public async Task RunBusyAsync(string statusMessage, Func<Task> work)
        {
            _lblStatusBar.Text = statusMessage;
            _progressBar.Visibility = Visibility.Visible;
            _progressBar.IsIndeterminate = true;
            IsEnabled = false;
            try
            {
                await work();
            }
            catch (Exception ex)
            {
                Logger.Error("İşlem hatası: " + ex.Message);
                MessageBox.Show(ex.Message, "XWire", MessageBoxButton.OK, MessageBoxImage.Error);
            }
            finally
            {
                IsEnabled = true;
                _progressBar.IsIndeterminate = false;
                _progressBar.Visibility = Visibility.Hidden;
            }
        }

        public void UpdateGlobalStatus(bool active, string summary)
        {
            _globalStatusDot.Background = active ? Theme.SuccessGreen : Theme.TextMuted;
            _lblGlobalStatus.Text = active ? summary : Loc.T("StatusInactive");
            _lblGlobalStatus.Foreground = active ? Theme.TextPrimary : Theme.TextSecondary;
        }

        public void RefreshAllStatuses()
        {
            string summary = ServiceManager.GetActiveEngineSummary();
            bool hasActive = !summary.Contains("yok") && !summary.Contains("No active");
            UpdateGlobalStatus(hasActive, summary);

            if (_dashboardPage != null && _currentPageKey == "dashboard") _dashboardPage.RefreshStatus();
            if (_advancedPage != null && _currentPageKey == "advanced") _advancedPage.RefreshServices();
        }

        private void ToggleMaximize()
        {
            WindowState = (WindowState == WindowState.Maximized) ? WindowState.Normal : WindowState.Maximized;
        }

        private System.Windows.Forms.NotifyIcon CreateTrayIcon()
        {
            System.Windows.Forms.NotifyIcon ni = new System.Windows.Forms.NotifyIcon();
            ni.Text = "XWire — xv71cv";
            try
            {
                ni.Icon = System.Drawing.Icon.ExtractAssociatedIcon(Assembly.GetExecutingAssembly().Location);
            }
            catch
            {
                ni.Icon = SystemIcons.Application;
            }
            ni.Visible = true;
            ni.DoubleClick += delegate
            {
                Show();
                WindowState = WindowState.Normal;
                Activate();
            };

            System.Windows.Forms.ContextMenuStrip menu = new System.Windows.Forms.ContextMenuStrip();
            menu.Items.Add("XWire Aç", null, delegate
            {
                Show();
                WindowState = WindowState.Normal;
                Activate();
            });
            menu.Items.Add("Çıkış", null, delegate
            {
                _forceExit = true;
                ni.Visible = false;
                ni.Dispose();
                Application.Current.Shutdown();
            });
            ni.ContextMenuStrip = menu;
            return ni;
        }

        private void OnWindowClosing(object sender, CancelEventArgs e)
        {
            if (!_forceExit && Config.MinimizeToTray)
            {
                e.Cancel = true;
                Hide();
                try
                {
                    _trayIcon.ShowBalloonTip(1800, "XWire",
                        Loc.IsTr ? "XWire sistem tepsisinde çalışmaya devam ediyor." : "XWire is still running in the system tray.",
                        System.Windows.Forms.ToolTipIcon.Info);
                }
                catch { }
            }
            else
            {
                try
                {
                    _trayIcon.Visible = false;
                    _trayIcon.Dispose();
                }
                catch { }
            }
        }
    }
}
