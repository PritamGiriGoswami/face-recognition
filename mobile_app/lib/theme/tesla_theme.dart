import 'package:flutter/material.dart';

import 'glass_theme.dart';

/// Centralized design system for the Gurukul attendance app.
///
/// Exposes light + dark [ThemeData] built on a clean Material 3 palette
/// (blue/indigo seed), plus the shared design-system widgets used across
/// screens (cards, buttons, text fields, stat tiles, status chips, empty
/// states, skeletons and section headers).
///
/// The static color constants below keep the original dark palette for any
/// legacy screen that referenced them directly; new/redesigned screens
/// should always read colors from `Theme.of(context)` so they adapt to the
/// active brightness automatically.
class TeslaTheme {
  // Brand seed color used by both themes.
  static const primary = Color(0xFF3E6AE1);
  static const onPrimary = Color(0xFFFFFFFF);

  // Semantic / accent colors shared by both themes.
  static const success = Color(0xFF4ADE80);
  static const successOn = Color(0xFF2F9E5A);
  static const late = Color(0xFFF59E0B);
  static const error = Color(0xFFFF453A);

  // Legacy dark palette (kept for backwards compatibility).
  static const surface = Color(0xFF000000);
  static const surfaceHigh = Color(0xFF111111);
  static const surfaceHighest = Color(0xFF1C1C1E);
  static const surfaceHighlight = Color(0xFF242426);
  static const onSurface = Color(0xFFFFFFFF);
  static const onSurfaceVariant = Color(0xFFA0A0A5);
  static const outlineVariant = Color(0xFF2C2C2E);

  // Light palette.
  static const _lightSurface = Color(0xFFF5F6FA);
  static const _lightCard = Color(0xFFFFFFFF);
  static const _lightOnSurface = Color(0xFF16181D);
  static const _lightVariant = Color(0xFF5F6672);
  static const _lightOutline = Color(0xFFE6E8EF);

  /// Backwards-compatible default (dark) theme.
  static ThemeData theme() => dark();

  static ThemeData light() => _build(Brightness.light, isLight: true);

  static ThemeData dark() => _build(Brightness.dark, isLight: false);

  static ThemeData _build(Brightness brightness, {required bool isLight}) {
    final surface = isLight ? _lightSurface : const Color(0xFF0B0B0F);
    final card = isLight ? _lightCard : const Color(0xFF15151A);
    final cardElevated = isLight ? _lightCard : const Color(0xFF1C1C22);
    final onSurface = isLight ? _lightOnSurface : const Color(0xFFF4F4F6);
    final variant = isLight ? _lightVariant : const Color(0xFF9A9FA9);
    final outline = isLight ? _lightOutline : const Color(0xFF2A2A31);

    final scheme = ColorScheme.fromSeed(
      seedColor: primary,
      brightness: brightness,
    ).copyWith(
      primary: isLight ? primary : const Color(0xFF7E9CFF),
      onPrimary: onPrimary,
      primaryContainer: isLight
          ? const Color(0xFFDCE5FF)
          : const Color(0xFF1A2B5E),
      onPrimaryContainer: isLight
          ? const Color(0xFF001A4D)
          : const Color(0xFFDCE5FF),
      secondary: isLight ? const Color(0xFF54566E) : const Color(0xFFBFC2DE),
      surface: surface,
      onSurface: onSurface,
      onSurfaceVariant: variant,
      outline: outline,
      outlineVariant: outline,
      error: error,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      visualDensity: VisualDensity.adaptivePlatformDensity,
    );

    // Geometric system font (avoids offline Google Fonts dependency).
    final textTheme = base.textTheme.apply(
      fontFamily: 'sans-serif',
      bodyColor: onSurface,
      displayColor: onSurface,
    );

    return base.copyWith(
      scaffoldBackgroundColor: surface,
      colorScheme: scheme,
      textTheme: textTheme,
      canvasColor: surface,
      appBarTheme: AppBarTheme(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        foregroundColor: onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: textTheme.titleMedium?.copyWith(
          color: onSurface,
          fontWeight: FontWeight.w600,
        ),
        iconTheme: IconThemeData(color: onSurface),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: isLight
                ? outline.withValues(alpha: 0.7)
                : const Color(0xFF24242B),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: cardElevated,
        labelStyle: TextStyle(color: variant),
        hintStyle: TextStyle(color: variant.withValues(alpha: 0.8)),
        prefixIconColor: variant,
        suffixIconColor: variant,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
          borderSide: BorderSide(color: primary, width: 1.4),
        ),
        errorBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
          borderSide: BorderSide(color: error, width: 1.2),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 56),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          side: BorderSide(color: scheme.outlineVariant),
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          textStyle: textTheme.labelLarge?.copyWith(color: primary),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          textStyle: WidgetStatePropertyAll(
            textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
          ),
          side: WidgetStatePropertyAll(BorderSide(color: scheme.outlineVariant)),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: cardElevated,
        side: BorderSide(color: scheme.outlineVariant),
        labelStyle: TextStyle(color: onSurface, fontSize: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.primary.withValues(alpha: 0.14),
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        elevation: 0,
        labelTextStyle: WidgetStatePropertyAll(
          textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: card,
        selectedItemColor: primary,
        unselectedItemColor: variant,
        selectedLabelStyle:
            textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700),
        unselectedLabelStyle: textTheme.labelSmall,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isLight ? _lightOnSurface : const Color(0xFF2A2A31),
        contentTextStyle: TextStyle(color: onSurface),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: cardElevated,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        titleTextStyle: textTheme.titleLarge?.copyWith(
            color: onSurface, fontWeight: FontWeight.w700),
        contentTextStyle: TextStyle(color: variant, fontSize: 14),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: cardElevated,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant),
      progressIndicatorTheme:
          const ProgressIndicatorThemeData(color: primary),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? onPrimary
              : variant,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? primary
              : scheme.outlineVariant,
        ),
      ),
      listTileTheme: ListTileThemeData(
        textColor: onSurface,
        iconColor: variant,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: TeslaPageTransition(),
          TargetPlatform.iOS: TeslaPageTransition(),
          TargetPlatform.windows: TeslaPageTransition(),
          TargetPlatform.macOS: TeslaPageTransition(),
          TargetPlatform.linux: TeslaPageTransition(),
          TargetPlatform.fuchsia: TeslaPageTransition(),
        },
      ),
      extensions: [isLight ? GlassConfig.light() : GlassConfig.dark()],
    );
  }
}

/// Smooth fade + subtle slide-up used for every route push.
class TeslaPageTransition extends PageTransitionsBuilder {
  const TeslaPageTransition();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.035),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Design-system widgets
// ---------------------------------------------------------------------------

/// A sleek, flat card with optional press feedback (matches the Tesla style).
class TeslaCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;
  final BorderRadius? borderRadius;

  const TeslaCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.color,
    this.borderColor,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final radius = borderRadius ?? BorderRadius.circular(18);
    final card = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? scheme.surfaceContainerLow,
        borderRadius: radius,
        border: borderColor == null
            ? null
            : Border.all(color: borderColor!, width: 1),
      ),
      child: child,
    );

    if (onTap == null) return card;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        splashColor: scheme.primary.withValues(alpha: 0.08),
        highlightColor: scheme.primary.withValues(alpha: 0.06),
        child: card,
      ),
    );
  }
}

/// A premium, animated button that scales down slightly when pressed.
class TeslaButton extends StatefulWidget {
  final VoidCallback? onPressed;
  final Widget child;
  final bool isSecondary;
  final bool isLoading;
  final double height;

  const TeslaButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.isSecondary = false,
    this.isLoading = false,
    this.height = 56,
  });

  @override
  State<TeslaButton> createState() => _TeslaButtonState();
}

class _TeslaButtonState extends State<TeslaButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.97).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bool disabled = widget.onPressed == null || widget.isLoading;
    final Color bg;
    final Color fg;
    if (widget.isSecondary) {
      bg = scheme.surfaceContainerHighest;
      fg = scheme.onSurfaceVariant;
    } else {
      bg = disabled
          ? scheme.primary.withValues(alpha: 0.5)
          : scheme.primary;
      fg = scheme.onPrimary;
    }

    return GestureDetector(
      onTapDown: disabled ? null : (_) => _controller.forward(),
      onTapUp: disabled
          ? null
          : (_) {
              _controller.reverse();
              widget.onPressed?.call();
            },
      onTapCancel: disabled ? null : () => _controller.reverse(),
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: Container(
          height: widget.height,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(14),
          ),
          child: widget.isLoading
              ? SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    color: widget.isSecondary ? fg : Colors.white,
                    strokeWidth: 2,
                  ),
                )
              : DefaultTextStyle(
                  style: TextStyle(
                    color: fg,
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.center,
                      child: widget.child,
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

/// A sleek text field with no visible border, just a subtle background.
/// Pass `glass: true` for a translucent, glassy input over a [GlassBackground].
class TeslaTextField extends StatelessWidget {
  final TextEditingController controller;
  final String labelText;
  final IconData? prefixIcon;
  final Widget? suffixIcon;
  final bool obscureText;
  final TextInputType keyboardType;
  final ValueChanged<String>? onSubmitted;
  final bool glass;

  const TeslaTextField({
    super.key,
    required this.controller,
    required this.labelText,
    this.prefixIcon,
    this.suffixIcon,
    this.obscureText = false,
    this.keyboardType = TextInputType.text,
    this.onSubmitted,
    this.glass = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final config = GlassConfig.of(context);
    final radius = BorderRadius.circular(14);
    return Container(
      decoration: BoxDecoration(
        color: glass ? config.fill : scheme.surfaceContainerHigh,
        borderRadius: radius,
        border: glass ? Border.all(color: config.border) : null,
      ),
      child: TextField(
        controller: controller,
        obscureText: obscureText,
        keyboardType: keyboardType,
        onSubmitted: onSubmitted,
        style: TextStyle(color: scheme.onSurface, fontSize: 16),
        decoration: InputDecoration(
          labelText: labelText,
          labelStyle: TextStyle(color: scheme.onSurfaceVariant),
          prefixIcon: prefixIcon != null
              ? Icon(prefixIcon, color: scheme.onSurfaceVariant, size: 22)
              : null,
          suffixIcon: suffixIcon,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 16,
          ),
        ),
      ),
    );
  }
}

/// Headline row used to structure sections on dashboards.
class SectionHeader extends StatelessWidget {
  final String title;
  final String? trailingLabel;
  final VoidCallback? onTrailing;

  const SectionHeader({
    super.key,
    required this.title,
    this.trailingLabel,
    this.onTrailing,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: TextStyle(
            color: scheme.onSurface,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (trailingLabel != null && onTrailing != null)
          InkWell(
            onTap: onTrailing,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Text(
                trailingLabel!,
                style: TextStyle(
                  color: scheme.primary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Compact pill that renders an attendance status with an accent color.
class StatusChip extends StatelessWidget {
  final String status;

  const StatusChip({super.key, required this.status});

  static Color colorFor(String status) {
    final s = status.toLowerCase();
    if (s.contains('present') || s == 'on-time') return TeslaTheme.success;
    if (s.contains('late')) return TeslaTheme.late;
    if (s.contains('absent')) return TeslaTheme.error;
    return TeslaTheme.primary;
  }

  static IconData iconFor(String status) {
    final s = status.toLowerCase();
    if (s.contains('present') || s == 'on-time') return Icons.check_circle;
    if (s.contains('late')) return Icons.schedule;
    if (s.contains('absent')) return Icons.cancel_outlined;
    return Icons.circle_outlined;
  }

  @override
  Widget build(BuildContext context) {
    final color = colorFor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(iconFor(status), size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            status,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Single stat inside a grid of summary cards (value + label + optional icon).
class TeslaStatTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const TeslaStatTile({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final config = GlassConfig.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: config.fill,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: config.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(height: 10),
          Text(
            value,
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 21,
              fontWeight: FontWeight.w800,
              height: 1,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

/// Placeholder full-width state with icon, title, optional message and action.
class TeslaEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  const TeslaEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHigh,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 44, color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: scheme.onSurface,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (message != null) ...[
              const SizedBox(height: 6),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
              ),
            ],
            if (action != null) ...[
              const SizedBox(height: 20),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

/// Softly pulsing placeholder for content that is still loading.
class SkeletonBox extends StatefulWidget {
  final double width;
  final double height;
  final BorderRadius? borderRadius;

  const SkeletonBox({
    super.key,
    required this.width,
    required this.height,
    this.borderRadius,
  });

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: widget.borderRadius ?? BorderRadius.circular(12),
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: widget.borderRadius ?? BorderRadius.circular(12),
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            Colors.transparent,
            scheme.onSurface.withValues(alpha: 0.06),
            Colors.transparent,
          ],
          stops: const [0.0, 0.5, 1.0],
        ),
      ),
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final delta = (_controller.value - 0.35).abs() * 4;
          return Align(
            alignment: Alignment(-1.5 + delta.clamp(0.0, 1.6), 0),
            child: Container(
              width: widget.width * 0.3,
              height: widget.height,
              decoration: BoxDecoration(
                shape: BoxShape.rectangle,
                gradient: LinearGradient(
                  colors: [
                    scheme.surfaceContainerHigh.withValues(alpha: 0),
                    scheme.onSurface.withValues(alpha: 0.05),
                    scheme.surfaceContainerHigh.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Circular avatar derived from the first letters of a name.
class TeslaAvatar extends StatelessWidget {
  final String text;
  final double radius;

  const TeslaAvatar({super.key, required this.text, this.radius = 24});

  String get _initials {
    final parts = text
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      return parts.first.characters.first.toUpperCase();
    }
    return (parts.first.characters.first +
            parts.last.characters.first)
        .toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: radius * 2,
      height: radius * 2,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [scheme.primary, scheme.primary.withValues(alpha: 0.7)],
        ),
      ),
      child: Text(
        _initials,
        style: TextStyle(
          color: scheme.onPrimary,
          fontSize: radius * 0.8,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}