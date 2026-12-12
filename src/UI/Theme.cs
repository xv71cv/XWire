using System;
using System.IO;
using System.Reflection;
using System.Text;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Markup;
using System.Windows.Media;
using System.Windows.Media.Imaging;

namespace XWire.UI
{
    public static class Theme
    {
        // Authentic matte Windows 11 neutral dark palette (no AI neon gradients)
        public static readonly SolidColorBrush BgCanvas = Brush("#18181B");
        public static readonly SolidColorBrush BgSidebar = Brush("#141417");
        public static readonly SolidColorBrush BgCard = Brush("#1F1F23");
        public static readonly SolidColorBrush BgCardHover = Brush("#26262B");
        public static readonly SolidColorBrush BgInput = Brush("#121215");
        public static readonly SolidColorBrush BorderSubtle = Brush("#2D2D33");
        public static readonly SolidColorBrush BorderStrong = Brush("#3F3F46");
        public static readonly SolidColorBrush TextPrimary = Brush("#F4F4F5");
        public static readonly SolidColorBrush TextSecondary = Brush("#A1A1AA");
        public static readonly SolidColorBrush TextMuted = Brush("#71717A");
        public static readonly SolidColorBrush AccentBlue = Brush("#3B82F6");
        public static readonly SolidColorBrush AccentPrimary = Brush("#2563EB");
        public static readonly SolidColorBrush SuccessGreen = Brush("#22C55E");
        public static readonly SolidColorBrush WarningAmber = Brush("#EAB308");
        public static readonly SolidColorBrush DangerRed = Brush("#DC2626");

        private static BitmapImage _cachedLogo;

        public static SolidColorBrush Brush(string hex)
        {
            SolidColorBrush b = new SolidColorBrush((Color)ColorConverter.ConvertFromString(hex));
            b.Freeze();
            return b;
        }

        public static BitmapImage LoadEmbeddedLogo()
        {
            if (_cachedLogo != null) return _cachedLogo;
            try
            {
                Assembly asm = Assembly.GetExecutingAssembly();
                using (Stream s = asm.GetManifestResourceStream("XWire.Logo.png"))
                {
                    if (s != null)
                    {
                        BitmapImage bmp = new BitmapImage();
                        bmp.BeginInit();
                        bmp.CacheOption = BitmapCacheOption.OnLoad;
                        bmp.StreamSource = s;
                        bmp.EndInit();
                        bmp.Freeze();
                        _cachedLogo = bmp;
                        return _cachedLogo;
                    }
                }
            }
            catch { }
            return null;
        }

        public static ResourceDictionary CreateResourceDictionary()
        {
            string xaml = @"
<ResourceDictionary xmlns=""http://schemas.microsoft.com/winfx/2006/xaml/presentation""
                    xmlns:x=""http://schemas.microsoft.com/winfx/2006/xaml"">

    <Style TargetType=""TextBlock"">
        <Setter Property=""Foreground"" Value=""#F4F4F5""/>
        <Setter Property=""FontFamily"" Value=""Segoe UI""/>
    </Style>

    <Style x:Key=""PrimaryButton"" TargetType=""Button"">
        <Setter Property=""Foreground"" Value=""#FFFFFF""/>
        <Setter Property=""FontFamily"" Value=""Segoe UI Semibold""/>
        <Setter Property=""FontSize"" Value=""12.5""/>
        <Setter Property=""Padding"" Value=""14,7""/>
        <Setter Property=""Cursor"" Value=""Hand""/>
        <Setter Property=""Background"" Value=""#2563EB""/>
        <Setter Property=""BorderBrush"" Value=""#3B82F6""/>
        <Setter Property=""BorderThickness"" Value=""1""/>
        <Setter Property=""Template"">
            <Setter.Value>
                <ControlTemplate TargetType=""Button"">
                    <Border x:Name=""bd"" Background=""{TemplateBinding Background}""
                            BorderBrush=""{TemplateBinding BorderBrush}""
                            BorderThickness=""{TemplateBinding BorderThickness}""
                            CornerRadius=""5"" Padding=""{TemplateBinding Padding}"">
                        <ContentPresenter HorizontalAlignment=""Center"" VerticalAlignment=""Center""/>
                    </Border>
                    <ControlTemplate.Triggers>
                        <Trigger Property=""IsMouseOver"" Value=""True"">
                            <Setter TargetName=""bd"" Property=""Background"" Value=""#3B82F6""/>
                        </Trigger>
                        <Trigger Property=""IsPressed"" Value=""True"">
                            <Setter TargetName=""bd"" Property=""Background"" Value=""#1D4ED8""/>
                        </Trigger>
                        <Trigger Property=""IsEnabled"" Value=""False"">
                            <Setter TargetName=""bd"" Property=""Opacity"" Value=""0.45""/>
                        </Trigger>
                    </ControlTemplate.Triggers>
                </ControlTemplate>
            </Setter.Value>
        </Setter>
    </Style>

    <Style x:Key=""SecondaryButton"" TargetType=""Button"">
        <Setter Property=""Foreground"" Value=""#E4E4E7""/>
        <Setter Property=""FontFamily"" Value=""Segoe UI""/>
        <Setter Property=""FontSize"" Value=""12.5""/>
        <Setter Property=""Padding"" Value=""12,7""/>
        <Setter Property=""Cursor"" Value=""Hand""/>
        <Setter Property=""Background"" Value=""#27272C""/>
        <Setter Property=""BorderBrush"" Value=""#383840""/>
        <Setter Property=""BorderThickness"" Value=""1""/>
        <Setter Property=""Template"">
            <Setter.Value>
                <ControlTemplate TargetType=""Button"">
                    <Border x:Name=""bd"" Background=""{TemplateBinding Background}""
                            BorderBrush=""{TemplateBinding BorderBrush}""
                            BorderThickness=""{TemplateBinding BorderThickness}""
                            CornerRadius=""5"" Padding=""{TemplateBinding Padding}"">
                        <ContentPresenter HorizontalAlignment=""Center"" VerticalAlignment=""Center""/>
                    </Border>
                    <ControlTemplate.Triggers>
                        <Trigger Property=""IsMouseOver"" Value=""True"">
                            <Setter TargetName=""bd"" Property=""Background"" Value=""#323239""/>
                            <Setter TargetName=""bd"" Property=""BorderBrush"" Value=""#52525B""/>
                        </Trigger>
                        <Trigger Property=""IsPressed"" Value=""True"">
                            <Setter TargetName=""bd"" Property=""Background"" Value=""#202025""/>
                        </Trigger>
                        <Trigger Property=""IsEnabled"" Value=""False"">
                            <Setter TargetName=""bd"" Property=""Opacity"" Value=""0.45""/>
                        </Trigger>
                    </ControlTemplate.Triggers>
                </ControlTemplate>
            </Setter.Value>
        </Setter>
    </Style>

    <Style x:Key=""DangerButton"" TargetType=""Button"">
        <Setter Property=""Foreground"" Value=""#FECACA""/>
        <Setter Property=""FontFamily"" Value=""Segoe UI""/>
        <Setter Property=""FontSize"" Value=""12.5""/>
        <Setter Property=""Padding"" Value=""12,7""/>
        <Setter Property=""Cursor"" Value=""Hand""/>
        <Setter Property=""Background"" Value=""#451A1A""/>
        <Setter Property=""BorderBrush"" Value=""#7F1D1D""/>
        <Setter Property=""BorderThickness"" Value=""1""/>
        <Setter Property=""Template"">
            <Setter.Value>
                <ControlTemplate TargetType=""Button"">
                    <Border x:Name=""bd"" Background=""{TemplateBinding Background}""
                            BorderBrush=""{TemplateBinding BorderBrush}""
                            BorderThickness=""{TemplateBinding BorderThickness}""
                            CornerRadius=""5"" Padding=""{TemplateBinding Padding}"">
                        <ContentPresenter HorizontalAlignment=""Center"" VerticalAlignment=""Center""/>
                    </Border>
                    <ControlTemplate.Triggers>
                        <Trigger Property=""IsMouseOver"" Value=""True"">
                            <Setter TargetName=""bd"" Property=""Background"" Value=""#7F1D1D""/>
                        </Trigger>
                        <Trigger Property=""IsEnabled"" Value=""False"">
                            <Setter TargetName=""bd"" Property=""Opacity"" Value=""0.45""/>
                        </Trigger>
                    </ControlTemplate.Triggers>
                </ControlTemplate>
            </Setter.Value>
        </Setter>
    </Style>

    <Style x:Key=""SuccessButton"" TargetType=""Button"">
        <Setter Property=""Foreground"" Value=""#FFFFFF""/>
        <Setter Property=""FontFamily"" Value=""Segoe UI Semibold""/>
        <Setter Property=""FontSize"" Value=""12.5""/>
        <Setter Property=""Padding"" Value=""14,7""/>
        <Setter Property=""Cursor"" Value=""Hand""/>
        <Setter Property=""Background"" Value=""#15803D""/>
        <Setter Property=""BorderBrush"" Value=""#16A34A""/>
        <Setter Property=""BorderThickness"" Value=""1""/>
        <Setter Property=""Template"">
            <Setter.Value>
                <ControlTemplate TargetType=""Button"">
                    <Border x:Name=""bd"" Background=""{TemplateBinding Background}""
                            BorderBrush=""{TemplateBinding BorderBrush}""
                            BorderThickness=""{TemplateBinding BorderThickness}""
                            CornerRadius=""5"" Padding=""{TemplateBinding Padding}"">
                        <ContentPresenter HorizontalAlignment=""Center"" VerticalAlignment=""Center""/>
                    </Border>
                    <ControlTemplate.Triggers>
                        <Trigger Property=""IsMouseOver"" Value=""True"">
                            <Setter TargetName=""bd"" Property=""Background"" Value=""#16A34A""/>
                        </Trigger>
                        <Trigger Property=""IsEnabled"" Value=""False"">
                            <Setter TargetName=""bd"" Property=""Opacity"" Value=""0.45""/>
                        </Trigger>
                    </ControlTemplate.Triggers>
                </ControlTemplate>
            </Setter.Value>
        </Setter>
    </Style>

    <Style TargetType=""TextBox"">
        <Setter Property=""Background"" Value=""#121215""/>
        <Setter Property=""Foreground"" Value=""#F4F4F5""/>
        <Setter Property=""CaretBrush"" Value=""#3B82F6""/>
        <Setter Property=""BorderBrush"" Value=""#32323A""/>
        <Setter Property=""BorderThickness"" Value=""1""/>
        <Setter Property=""Padding"" Value=""9,6""/>
        <Setter Property=""FontSize"" Value=""12.5""/>
        <Setter Property=""FontFamily"" Value=""Segoe UI""/>
        <Setter Property=""Template"">
            <Setter.Value>
                <ControlTemplate TargetType=""TextBox"">
                    <Border x:Name=""bd"" Background=""{TemplateBinding Background}""
                            BorderBrush=""{TemplateBinding BorderBrush}""
                            BorderThickness=""{TemplateBinding BorderThickness}"" CornerRadius=""4"">
                        <ScrollViewer x:Name=""PART_ContentHost"" Margin=""2""/>
                    </Border>
                    <ControlTemplate.Triggers>
                        <Trigger Property=""IsFocused"" Value=""True"">
                            <Setter TargetName=""bd"" Property=""BorderBrush"" Value=""#3B82F6""/>
                        </Trigger>
                    </ControlTemplate.Triggers>
                </ControlTemplate>
            </Setter.Value>
        </Setter>
    </Style>

    <Style TargetType=""CheckBox"">
        <Setter Property=""Foreground"" Value=""#E4E4E7""/>
        <Setter Property=""FontSize"" Value=""12.5""/>
        <Setter Property=""Cursor"" Value=""Hand""/>
        <Setter Property=""Margin"" Value=""0,3""/>
    </Style>

    <Style TargetType=""RadioButton"">
        <Setter Property=""Foreground"" Value=""#E4E4E7""/>
        <Setter Property=""FontSize"" Value=""12.5""/>
        <Setter Property=""Cursor"" Value=""Hand""/>
    </Style>

    <Style TargetType=""ListBox"">
        <Setter Property=""Background"" Value=""#121215""/>
        <Setter Property=""Foreground"" Value=""#F4F4F5""/>
        <Setter Property=""BorderBrush"" Value=""#2D2D33""/>
        <Setter Property=""BorderThickness"" Value=""1""/>
        <Setter Property=""FontSize"" Value=""12.5""/>
    </Style>

    <Style TargetType=""ComboBox"">
        <Setter Property=""Foreground"" Value=""#18181B""/>
        <Setter Property=""Background"" Value=""#E4E4E7""/>
        <Setter Property=""FontSize"" Value=""12.5""/>
        <Setter Property=""Padding"" Value=""8,5""/>
    </Style>

    <Style TargetType=""ProgressBar"">
        <Setter Property=""Background"" Value=""#27272C""/>
        <Setter Property=""Foreground"" Value=""#3B82F6""/>
        <Setter Property=""Height"" Value=""4""/>
        <Setter Property=""BorderThickness"" Value=""0""/>
    </Style>
</ResourceDictionary>";

            using (MemoryStream ms = new MemoryStream(Encoding.UTF8.GetBytes(xaml)))
            {
                return (ResourceDictionary)XamlReader.Load(ms);
            }
        }

        public static Border CreateCard(UIElement child, double marginBottom = 12)
        {
            return new Border
            {
                Background = BgCard,
                BorderBrush = BorderSubtle,
                BorderThickness = new Thickness(1),
                CornerRadius = new CornerRadius(6),
                Padding = new Thickness(16),
                Margin = new Thickness(0, 0, 0, marginBottom),
                Child = child
            };
        }

        public static StackPanel CreatePageHeader(string title, string subtitle)
        {
            StackPanel sp = new StackPanel { Margin = new Thickness(0, 0, 0, 14) };
            sp.Children.Add(new TextBlock
            {
                Text = title,
                FontSize = 19,
                FontWeight = FontWeights.SemiBold,
                Foreground = TextPrimary
            });
            if (!string.IsNullOrEmpty(subtitle))
            {
                sp.Children.Add(new TextBlock
                {
                    Text = subtitle,
                    FontSize = 12.5,
                    Foreground = TextSecondary,
                    TextWrapping = TextWrapping.Wrap,
                    Margin = new Thickness(0, 3, 0, 0)
                });
            }
            return sp;
        }

        public static Button CreateButton(string text, string styleKey, RoutedEventHandler onClick, Thickness? margin = null)
        {
            Button btn = new Button
            {
                Content = text,
                Margin = margin.HasValue ? margin.Value : new Thickness(0)
            };
            btn.SetResourceReference(FrameworkElement.StyleProperty, styleKey);
            if (onClick != null) btn.Click += onClick;
            return btn;
        }
    }
}
