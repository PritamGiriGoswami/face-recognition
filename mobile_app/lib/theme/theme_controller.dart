import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Global app theme mode (light / dark / system) with local persistence.
///
/// The selected mode is stored under the `theme_mode` preference so it
/// survives app restarts. [ThemeScope] is an inherited notifier that keeps
/// the whole widget tree in sync; screens read it via [ThemeScope.maybeOf].
class ThemeController extends ChangeNotifier {
  static const String _prefKey = 'theme_mode';

  ThemeMode _mode;

  ThemeController(this._mode);

  ThemeController.system() : this(ThemeMode.system);

  ThemeMode get mode => _mode;

  bool get isDark => _mode == ThemeMode.dark;

  bool get isLight => _mode == ThemeMode.light;

  String get label => switch (_mode) {
        ThemeMode.light => 'Light',
        ThemeMode.dark => 'Dark',
        ThemeMode.system => 'System',
      };

  IconData get icon => switch (_mode) {
        ThemeMode.light => Icons.light_mode_outlined,
        ThemeMode.dark => Icons.dark_mode_outlined,
        ThemeMode.system => Icons.brightness_auto_outlined,
      };

  /// Loads the persisted mode, falling back to system when unavailable.
  static Future<ThemeController> load() async {
    var mode = ThemeMode.system;
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefKey);
      mode = switch (saved) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
    } catch (_) {
      // Non-fatal: default to system when preferences are unavailable.
    }
    return ThemeController(mode);
  }

  /// Cycles System -> Light -> Dark (used by quick-toggle buttons).
  Future<ThemeMode> cycle() async {
    final next = switch (_mode) {
      ThemeMode.system => ThemeMode.light,
      ThemeMode.light => ThemeMode.dark,
      ThemeMode.dark => ThemeMode.system,
    };
    await setMode(next);
    return next;
  }

  Future<void> setMode(ThemeMode mode) async {
    if (_mode == mode) return;
    _mode = mode;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefKey,
        switch (mode) {
          ThemeMode.light => 'light',
          ThemeMode.dark => 'dark',
          ThemeMode.system => 'system',
        },
      );
    } catch (_) {
      // Non-fatal: mode still applies for this session.
    }
  }
}

/// Inherited provider that rebuilds dependents when the theme mode changes.
class ThemeScope extends InheritedNotifier<ThemeController> {
  const ThemeScope({
    super.key,
    required ThemeController controller,
    required super.child,
  }) : super(notifier: controller);

  static ThemeController? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ThemeScope>()?.notifier;

  static ThemeController? maybeOf(BuildContext context) => of(context);
}

/// Compact circular toggle that cycles the theme mode in one tap.
class ThemeToggleButton extends StatelessWidget {
  final Color? backgroundColor;
  final Color? foregroundColor;

  const ThemeToggleButton({
    super.key,
    this.backgroundColor,
    this.foregroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final controller = ThemeScope.maybeOf(context);
    if (controller == null) return const SizedBox.shrink();

    final scheme = Theme.of(context).colorScheme;
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        return IconButton(
          tooltip: 'Appearance: ${controller.label} (tap to change)',
          onPressed: controller.cycle,
          icon: Icon(
            controller.icon,
            size: 22,
            color: foregroundColor ?? scheme.onSurfaceVariant,
          ),
        );
      },
    );
  }
}