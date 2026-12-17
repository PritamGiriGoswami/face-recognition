import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

/// Reusable glassmorphism design system for the Gurukul attendance app.
///
/// Builds on the existing Tesla theme instead of replacing it: screens keep
/// their layout and content, but surface containers are swapped for a
/// translucent "glass-mirror" style that adapts to Light / Dark / System
/// automatically.
///
/// Components
/// ----------
/// * [GlassCard] — a glass surface with optional backdrop blur, thin
///   semi-transparent border, soft shadow, rounded corners and a subtle top
///   highlight. `blur` should stay on only for a handful of primary surfaces
///   (form containers, scan CTA, navigation dock) to keep low-end devices
///   smooth; list tiles should use `blur: false` (cheap frosted tiles).
/// * [GlassBackground] — a soft gradient with a few blurred decorative
///   shapes behind the content.
/// * [GlassNavigationDock] — floating glass bottom navigation with a
///   selected pill.
/// * [GlassIconButton] — circular glass icon button for headers.
///
/// All parameters are centralized in [GlassConfig] (a `ThemeExtension`
/// registered on both Tesla themes) so there are no per-screen glass colors.
class GlassTheme {
  const GlassTheme._();

  static const double blurSigma = 20;
  static const double radius = 20;
}

/// Theme extension holding the resolved glassmorphism parameters for the
/// active brightness. Falls back to sensible Light/Dark defaults when the
/// app is not running under a Tesla theme (e.g. plain `MaterialApp` in tests).
class GlassConfig extends ThemeExtension<GlassConfig> {
  /// Amount of background blur applied to glass surfaces.
  final double blurSigma;

  /// Default corner radius for glass cards.
  final double radius;

  /// Translucent fill tint at the light end of the glass gradient.
  final Color fill;

  /// Translucent fill tint at the deep end of the glass gradient.
  final Color fillDeep;

  /// Thin semi-transparent border of glass surfaces.
  final Color border;

  /// Subtle top sheen painted over the fill.
  final Color highlight;

  /// Soft shadow dropped under glass surfaces.
  final Color shadow;

  /// Background gradient stops for [GlassBackground].
  final Color gradientTop;
  final Color gradientBottom;

  /// Decorative blurred shapes in the background.
  final Color blobPrimary;
  final Color blobSecondary;
  final Color blobTertiary;

  const GlassConfig({
    required this.blurSigma,
    required this.radius,
    required this.fill,
    required this.fillDeep,
    required this.border,
    required this.highlight,
    required this.shadow,
    required this.gradientTop,
    required this.gradientBottom,
    required this.blobPrimary,
    required this.blobSecondary,
    required this.blobTertiary,
  });

  /// Bright, blue-tinted glass for the Light theme.
  static GlassConfig light() => const GlassConfig(
        blurSigma: GlassTheme.blurSigma,
        radius: GlassTheme.radius,
        fill: Color(0x9DF6F8FF), // white 61%
        fillDeep: Color(0xB3EAF0FF), // white 70% w/ blue hint
        border: Color(0xCFFFFFFF), // white 81%
        highlight: Color(0x38FFFFFF), // white 22% top sheen
        shadow: Color(0x1F24305C), // soft navy shadow
        gradientTop: Color(0xFFF0F4FF),
        gradientBottom: Color(0xFFDCE5F6),
        blobPrimary: Color(0x8CB9CBFB), // soft blue
        blobSecondary: Color(0x73C7B6F8), // soft violet
        blobTertiary: Color(0x66B7E4DC), // soft mint
      );

  /// Cool, blue/charcoal-tinted glass for the Dark theme.
  static GlassConfig dark() => const GlassConfig(
        blurSigma: GlassTheme.blurSigma,
        radius: GlassTheme.radius,
        fill: Color(0x730F1420), // charcoal 45%
        fillDeep: Color(0x8A101827), // charcoal 54%
        border: Color(0x26809DF0), // faint blue-white border
        highlight: Color(0x0FFFFFFF), // white 6% top sheen
        shadow: Color(0x66000000), // deep black shadow
        gradientTop: Color(0xFF0C0E14),
        gradientBottom: Color(0xFF141A2A),
        blobPrimary: Color(0x3D203258), // deep blue
        blobSecondary: Color(0x332A2048), // deep violet
        blobTertiary: Color(0x28123D3A), // deep teal
      );

  /// Resolves the active glass config, defaulting to Light/Dark when the
  /// theme does not register a [GlassConfig] extension.
  static GlassConfig of(BuildContext context) {
    final ext = Theme.of(context).extension<GlassConfig>();
    if (ext != null) return ext;
    return Theme.of(context).brightness == Brightness.dark ? dark() : light();
  }

  @override
  GlassConfig copyWith({
    double? blurSigma,
    double? radius,
    Color? fill,
    Color? fillDeep,
    Color? border,
    Color? highlight,
    Color? shadow,
    Color? gradientTop,
    Color? gradientBottom,
    Color? blobPrimary,
    Color? blobSecondary,
    Color? blobTertiary,
  }) {
    return GlassConfig(
      blurSigma: blurSigma ?? this.blurSigma,
      radius: radius ?? this.radius,
      fill: fill ?? this.fill,
      fillDeep: fillDeep ?? this.fillDeep,
      border: border ?? this.border,
      highlight: highlight ?? this.highlight,
      shadow: shadow ?? this.shadow,
      gradientTop: gradientTop ?? this.gradientTop,
      gradientBottom: gradientBottom ?? this.gradientBottom,
      blobPrimary: blobPrimary ?? this.blobPrimary,
      blobSecondary: blobSecondary ?? this.blobSecondary,
      blobTertiary: blobTertiary ?? this.blobTertiary,
    );
  }

  @override
  GlassConfig lerp(ThemeExtension<GlassConfig>? other, double t) {
    if (other is! GlassConfig) return this;
    Color lerpColor(Color a, Color b) => Color.lerp(a, b, t)!;
    double lerpNum(double a, double b, double t) => a + (b - a) * t;
    return GlassConfig(
      blurSigma: lerpNum(blurSigma, other.blurSigma, t),
      radius: lerpNum(radius, other.radius, t),
      fill: lerpColor(fill, other.fill),
      fillDeep: lerpColor(fillDeep, other.fillDeep),
      border: lerpColor(border, other.border),
      highlight: lerpColor(highlight, other.highlight),
      shadow: lerpColor(shadow, other.shadow),
      gradientTop: lerpColor(gradientTop, other.gradientTop),
      gradientBottom: lerpColor(gradientBottom, other.gradientBottom),
      blobPrimary: lerpColor(blobPrimary, other.blobPrimary),
      blobSecondary: lerpColor(blobSecondary, other.blobSecondary),
      blobTertiary: lerpColor(blobTertiary, other.blobTertiary),
    );
  }
}

/// A reusable glass surface.
///
/// Set [blur] to `true` for primary surfaces (single large cards, the login
/// form container, the CTA card, navigation dock). Use `blur: false` for
/// list tiles and secondary cards — they still read as glass thanks to the
/// translucent fill + border + highlight, without stacking expensive
/// `BackdropFilter`s.
class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final double? radius;
  final BorderRadius? borderRadius;

  /// Whether a backdrop blur is applied behind this surface.
  final bool blur;

  /// Whether a slow, subtle highlight sweep runs over the surface
  /// (use sparingly — the scan CTA only).
  final bool shimmer;

  /// Optional solid tint override (replaces the default glass fill).
  final Color? tint;
  final Color? tintDeep;

  /// Optional gradient override (e.g. the brand gradient on the scan CTA).
  final List<Color>? gradient;

  /// Optional highlight override for the top sheen.
  final Color? highlight;

  /// Optional border override.
  final Color? borderColor;

  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.radius,
    this.borderRadius,
    this.blur = true,
    this.shimmer = false,
    this.tint,
    this.tintDeep,
    this.gradient,
    this.highlight,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final config = GlassConfig.of(context);
    final r = borderRadius ?? BorderRadius.circular(radius ?? config.radius);

    final top = gradient != null ? gradient!.first : (tint ?? config.fill);
    final deep = gradient != null ? gradient!.last : (tintDeep ?? config.fillDeep);
    final border = borderColor ?? config.border;
    final sheen = highlight ?? config.highlight;

    Widget surface = Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: r,
        splashColor: scheme.primary.withValues(alpha: 0.08),
        highlightColor: Colors.transparent,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: r,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [top, deep],
            ),
            border: Border.all(color: border),
            boxShadow: [
              BoxShadow(
                color: config.shadow,
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          foregroundDecoration: BoxDecoration(
            borderRadius: r,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [sheen, Colors.transparent],
              stops: const [0.0, 0.5],
            ),
          ),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );

    if (shimmer) {
      surface = Stack(
        children: [
          surface,
          const Positioned.fill(child: _GlassShimmerOverlay()),
        ],
      );
    }

    if (!blur) return surface;

    return ClipRRect(
      borderRadius: r,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: config.blurSigma, sigmaY: config.blurSigma),
        child: surface,
      ),
    );
  }
}

/// A soft, animated highlight sweep used as a decorative overlay on
/// hero/CTA glass cards. Runs once per frame budget; keep enabled only on
/// one or two accents at a time.
class _GlassShimmerOverlay extends StatefulWidget {
  const _GlassShimmerOverlay();

  @override
  State<_GlassShimmerOverlay> createState() => _GlassShimmerOverlayState();
}

class _GlassShimmerOverlayState extends State<_GlassShimmerOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = (_controller.value * 2.4 - 0.6).clamp(-0.2, 1.0);
          return Align(
            alignment: Alignment(-1.8 + (t * 3.6), -0.7),
            child: Transform.rotate(
              angle: -0.35,
              child: Container(
                width: 160,
                height: 40,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  gradient: LinearGradient(
                    colors: [
                      Colors.transparent,
                      scheme.onPrimary.withValues(alpha: 0.22),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Full-bleed soft gradient with a few blurred decorative shapes. Content is
/// layered above the shapes so glass surfaces have something to reflect.
class GlassBackground extends StatelessWidget {
  final Widget child;

  const GlassBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final config = GlassConfig.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [config.gradientTop, config.gradientBottom],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          _GlassBlob(
            alignment: const Alignment(-0.8, -1.0),
            sizeFactor: 0.95,
            color: config.blobPrimary,
          ),
          _GlassBlob(
            alignment: const Alignment(1.0, 0.25),
            sizeFactor: 0.75,
            color: config.blobSecondary,
          ),
          _GlassBlob(
            alignment: const Alignment(-0.95, 1.0),
            sizeFactor: 1.0,
            color: config.blobTertiary,
          ),
          child,
        ],
      ),
    );
  }
}

class _GlassBlob extends StatelessWidget {
  final Alignment alignment;
  final double sizeFactor;
  final Color color;

  const _GlassBlob({
    required this.alignment,
    required this.sizeFactor,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: IgnorePointer(
        child: FractionallySizedBox(
          widthFactor: sizeFactor,
          heightFactor: sizeFactor,
          child: ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 80, sigmaY: 80),
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [color, color.withValues(alpha: 0)],
                  stops: const [0.0, 0.75],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One destination of a floating glass navigation dock.
class GlassNavItem {
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final VoidCallback onTap;

  const GlassNavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.onTap,
  });
}

/// Floating glass navigation dock with a selected pill.
///
/// * [selectedOnly] `false` (default): every item shows icon + label, the
///   selected one gets the filled pill — used for the 4-tab user dock.
/// * [selectedOnly] `true`: labels only expand on the selected item —
///   used for the scrolling admin dock.
class GlassNavigationDock extends StatelessWidget {
  final List<GlassNavItem> items;
  final int selectedIndex;
  final bool selectedOnly;
  final bool scrollable;
  final bool fillHeight;

  const GlassNavigationDock({
    super.key,
    required this.items,
    required this.selectedIndex,
    this.selectedOnly = false,
    this.scrollable = false,
    this.fillHeight = true,
  });

  @override
  Widget build(BuildContext context) {
    final config = GlassConfig.of(context);

    final itemsWidgets = <Widget>[];
    for (var i = 0; i < items.length; i++) {
      final selected = i == selectedIndex;
      final pill = _DockPill(
        item: items[i],
        selected: selected,
        selectedOnly: selectedOnly,
      );
      itemsWidgets.add(
        scrollable
            ? Padding(padding: const EdgeInsets.only(right: 2), child: pill)
            : Expanded(child: pill),
      );
    }

    final content = scrollable
        ? SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: itemsWidgets,
            ),
          )
        : Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Row(children: itemsWidgets),
          );

    final dock = ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: BackdropFilter(
        filter: ImageFilter.blur(
            sigmaX: config.blurSigma, sigmaY: config.blurSigma),
        child: Stack(
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [config.fill, config.fillDeep],
                ),
                border: Border.all(color: config.border),
                boxShadow: [
                  BoxShadow(
                    color: config.shadow,
                    blurRadius: 22,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: content,
            ),
            // Subtle top hairline highlights the glass edge for premium depth.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Container(
                  height: 1.5,
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(2),
                    gradient: LinearGradient(
                      colors: [
                        config.highlight.withValues(alpha: 0.8),
                        config.highlight.withValues(alpha: 0.25),
                        config.highlight.withValues(alpha: 0.0),
                      ],
                      stops: const [0.0, 0.45, 1.0],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return Align(
      alignment: Alignment.bottomCenter,
      heightFactor: fillHeight ? null : 1.0,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.only(bottom: 8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: dock,
          ),
        ),
      ),
    );
  }
}

class _DockPill extends StatelessWidget {
  final GlassNavItem item;
  final bool selected;
  final bool selectedOnly;

  const _DockPill({
    required this.item,
    required this.selected,
    required this.selectedOnly,
  });

  static const double _radius = 16;
  static const double _minHeight = 46;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final showLabel = selected || !selectedOnly;
    final fg = selected ? scheme.primary : scheme.onSurfaceVariant;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: Colors.transparent,
          gradient: selected
              ? LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    scheme.primary.withValues(alpha: 0.34),
                    scheme.primary.withValues(alpha: 0.12),
                  ],
                )
              : null,
          borderRadius: BorderRadius.circular(_radius),
          border: Border.all(
            color: selected
                ? scheme.primary.withValues(alpha: 0.45)
                : Colors.transparent,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: scheme.primary.withValues(alpha: 0.22),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ]
              : const [],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: item.onTap,
            borderRadius: BorderRadius.circular(_radius),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: _minHeight),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  // Keep horizontal padding modest on very narrow slots so the
                  // label keeps the maximum possible room.
                  final hPad = constraints.maxWidth < 90 ? 6.0 : 12.0;
                  return Padding(
                    padding: EdgeInsets.symmetric(
                        horizontal: hPad, vertical: 2),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          selected ? item.selectedIcon : item.icon,
                          size: 22,
                          color: fg,
                        ),
                        if (showLabel) ...[
                          const SizedBox(width: 6),
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.center,
                              child: Text(
                                item.label,
                                maxLines: 1,
                                textScaler: MediaQuery.textScalerOf(context)
                                    .clamp(maxScaleFactor: 1.4),
                                style: TextStyle(
                                  color: fg,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  height: 1.2,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Circular glass icon button used in app bar / header spots.
class GlassIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final Color? color;
  final String? tooltip;
  final double size;

  const GlassIconButton({
    super.key,
    required this.icon,
    this.onTap,
    this.color,
    this.tooltip,
    this.size = 44,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final config = GlassConfig.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: config.fill,
        shape: BoxShape.circle,
        border: Border.all(color: config.border),
      ),
      child: IconButton(
        tooltip: tooltip,
        icon: Icon(icon, size: 20, color: color ?? scheme.onSurfaceVariant),
        padding: EdgeInsets.zero,
        onPressed: onTap,
      ),
    );
  }
}