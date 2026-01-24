using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Shapes;
using System.Windows.Threading;
using MashDeck.Windows.Models;

namespace MashDeck.Windows.Controls;

/// <summary>
/// Custom control for rendering the radial menu with glass effects.
/// </summary>
public partial class RadialMenuControl : UserControl
{
    private const double CenterX = 210;
    private const double CenterY = 210;
    private const double InnerRadius = 63;  // 15% of 420
    private const double OuterRadius = 176; // 42% of 420
    private const double SegmentGap = 2;

    private readonly List<RadialMenuSlot> _slots = new();
    private readonly Dictionary<RadialDirection, Path> _segments = new();
    private readonly Dictionary<RadialDirection, TextBlock> _labels = new();

    private RadialDirection? _selectedDirection;
    private readonly DispatcherTimer _animationTimer;
    private double _selectionPulse;
    private bool _pulseIncreasing = true;

    public RadialDirection? SelectedDirection => _selectedDirection;

    public RadialMenuControl()
    {
        InitializeComponent();

        // Set up animation timer for selection pulse
        _animationTimer = new DispatcherTimer
        {
            Interval = TimeSpan.FromMilliseconds(16) // ~60fps
        };
        _animationTimer.Tick += OnAnimationTick;

        Loaded += (s, e) => DrawMenu();
        IsVisibleChanged += (s, e) =>
        {
            if (IsVisible)
            {
                _animationTimer.Start();
                DrawMenu();
            }
            else
            {
                _animationTimer.Stop();
            }
        };
    }

    /// <summary>
    /// Set the radial menu slots.
    /// </summary>
    public void SetSlots(IList<RadialMenuSlot> slots)
    {
        _slots.Clear();
        _slots.AddRange(slots);
        DrawMenu();
    }

    /// <summary>
    /// Update the direction from controller stick input.
    /// </summary>
    public void UpdateDirection(float x, float y)
    {
        var newDirection = RadialDirectionExtensions.FromStick(x, -y); // Invert Y for screen coordinates
        if (newDirection != _selectedDirection)
        {
            _selectedDirection = newDirection;
            UpdateSelection();
        }
    }

    private void OnAnimationTick(object? sender, EventArgs e)
    {
        // Update pulse animation
        if (_pulseIncreasing)
        {
            _selectionPulse += 0.05;
            if (_selectionPulse >= 1.0)
            {
                _selectionPulse = 1.0;
                _pulseIncreasing = false;
            }
        }
        else
        {
            _selectionPulse -= 0.05;
            if (_selectionPulse <= 0.0)
            {
                _selectionPulse = 0.0;
                _pulseIncreasing = true;
            }
        }

        UpdateSelection();
    }

    private void DrawMenu()
    {
        MenuCanvas.Children.Clear();
        _segments.Clear();
        _labels.Clear();

        // Draw background blur effect (simulated with semi-transparent circle)
        var background = new Ellipse
        {
            Width = OuterRadius * 2 + 20,
            Height = OuterRadius * 2 + 20,
            Fill = new SolidColorBrush(Color.FromArgb(180, 30, 30, 35))
        };
        Canvas.SetLeft(background, CenterX - OuterRadius - 10);
        Canvas.SetTop(background, CenterY - OuterRadius - 10);
        MenuCanvas.Children.Add(background);

        // Add blur effect
        background.Effect = new System.Windows.Media.Effects.BlurEffect { Radius = 20 };

        // Draw each segment
        foreach (var direction in RadialDirectionExtensions.All)
        {
            DrawSegment(direction);
        }
    }

    private void DrawSegment(RadialDirection direction)
    {
        var slot = _slots.FirstOrDefault(s => s.Direction == direction) ?? new RadialMenuSlot(direction);
        var angle = direction.AngleRadians();

        // Each segment is 45 degrees (PI/4 radians)
        var halfAngle = Math.PI / 8;
        var startAngle = angle - halfAngle;
        var endAngle = angle + halfAngle;

        // Create segment path
        var segment = CreateSegmentPath(startAngle, endAngle, InnerRadius, OuterRadius);
        segment.Fill = CreateSegmentBrush(slot.Color, false);
        segment.Stroke = new SolidColorBrush(Color.FromArgb(60, 255, 255, 255));
        segment.StrokeThickness = 1;

        MenuCanvas.Children.Add(segment);
        _segments[direction] = segment;

        // Add label
        var labelAngle = angle;
        var labelRadius = (InnerRadius + OuterRadius) / 2;
        var labelX = CenterX + Math.Cos(labelAngle) * labelRadius;
        var labelY = CenterY - Math.Sin(labelAngle) * labelRadius;

        var label = new TextBlock
        {
            Text = TruncateLabel(slot.DisplayLabel, 10),
            FontSize = 11,
            FontWeight = FontWeights.SemiBold,
            Foreground = new SolidColorBrush(Colors.White),
            TextAlignment = TextAlignment.Center
        };

        // Measure text for centering
        label.Measure(new Size(double.PositiveInfinity, double.PositiveInfinity));
        Canvas.SetLeft(label, labelX - label.DesiredSize.Width / 2);
        Canvas.SetTop(label, labelY - label.DesiredSize.Height / 2);

        MenuCanvas.Children.Add(label);
        _labels[direction] = label;
    }

    private Path CreateSegmentPath(double startAngle, double endAngle, double innerR, double outerR)
    {
        var path = new Path();

        // Calculate points
        var outerStart = new Point(CenterX + Math.Cos(startAngle) * outerR, CenterY - Math.Sin(startAngle) * outerR);
        var outerEnd = new Point(CenterX + Math.Cos(endAngle) * outerR, CenterY - Math.Sin(endAngle) * outerR);
        var innerStart = new Point(CenterX + Math.Cos(startAngle) * innerR, CenterY - Math.Sin(startAngle) * innerR);
        var innerEnd = new Point(CenterX + Math.Cos(endAngle) * innerR, CenterY - Math.Sin(endAngle) * innerR);

        var figure = new PathFigure { StartPoint = outerStart };

        // Outer arc
        figure.Segments.Add(new ArcSegment
        {
            Point = outerEnd,
            Size = new Size(outerR, outerR),
            IsLargeArc = false,
            SweepDirection = SweepDirection.Clockwise
        });

        // Line to inner
        figure.Segments.Add(new LineSegment(innerEnd, true));

        // Inner arc (reverse direction)
        figure.Segments.Add(new ArcSegment
        {
            Point = innerStart,
            Size = new Size(innerR, innerR),
            IsLargeArc = false,
            SweepDirection = SweepDirection.Counterclockwise
        });

        // Close
        figure.IsClosed = true;

        var geometry = new PathGeometry();
        geometry.Figures.Add(figure);
        path.Data = geometry;

        return path;
    }

    private Brush CreateSegmentBrush(string hexColor, bool selected)
    {
        var baseColor = ParseColor(hexColor);

        if (selected)
        {
            // Brighter when selected with pulse effect
            var intensity = (byte)(180 + 75 * _selectionPulse);
            return new LinearGradientBrush
            {
                StartPoint = new Point(0, 0),
                EndPoint = new Point(0, 1),
                GradientStops = new GradientStopCollection
                {
                    new(Color.FromArgb(intensity, baseColor.R, baseColor.G, baseColor.B), 0),
                    new(Color.FromArgb((byte)(intensity * 0.7), baseColor.R, baseColor.G, baseColor.B), 1)
                }
            };
        }

        // Normal state - glass effect
        return new LinearGradientBrush
        {
            StartPoint = new Point(0, 0),
            EndPoint = new Point(0, 1),
            GradientStops = new GradientStopCollection
            {
                new(Color.FromArgb(100, baseColor.R, baseColor.G, baseColor.B), 0),
                new(Color.FromArgb(60, baseColor.R, baseColor.G, baseColor.B), 0.5),
                new(Color.FromArgb(80, baseColor.R, baseColor.G, baseColor.B), 1)
            }
        };
    }

    private void UpdateSelection()
    {
        foreach (var (direction, segment) in _segments)
        {
            var slot = _slots.FirstOrDefault(s => s.Direction == direction) ?? new RadialMenuSlot(direction);
            var isSelected = direction == _selectedDirection;

            segment.Fill = CreateSegmentBrush(slot.Color, isSelected);
            segment.StrokeThickness = isSelected ? 2 : 1;

            if (_labels.TryGetValue(direction, out var label))
            {
                label.FontWeight = isSelected ? FontWeights.Bold : FontWeights.SemiBold;
                label.FontSize = isSelected ? 12 : 11;
            }
        }
    }

    private static Color ParseColor(string hex)
    {
        try
        {
            if (hex.StartsWith("#"))
                hex = hex[1..];

            if (hex.Length == 6)
            {
                return Color.FromRgb(
                    Convert.ToByte(hex[..2], 16),
                    Convert.ToByte(hex[2..4], 16),
                    Convert.ToByte(hex[4..6], 16));
            }
        }
        catch { }

        return Color.FromRgb(128, 128, 128);
    }

    private static string TruncateLabel(string label, int maxLength)
    {
        if (string.IsNullOrEmpty(label))
            return "";
        if (label.Length <= maxLength)
            return label;
        return label[..(maxLength - 1)] + "…";
    }
}
