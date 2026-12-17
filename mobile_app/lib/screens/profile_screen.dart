import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/current_user.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../theme/glass_theme.dart';
import '../theme/tesla_theme.dart';
import '../theme/theme_controller.dart';
import 'login_screen.dart';
import 'notifications_screen.dart';

/// User profile and app settings screen.
///
/// Shows the signed-in profile, an Appearance section that switches the app
/// theme (Light / Dark / System, persisted via [ThemeController]) and account
/// actions including sign out.
class ProfileScreen extends StatefulWidget {
  final CurrentUser user;

  const ProfileScreen({super.key, required this.user});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _loggingOut = false;

  Future<void> _logout() async {
    setState(() => _loggingOut = true);
    try {
      await AuthService().signOut();
    } catch (_) {
      // Firebase may still be initializing; local session is cleared below.
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('user_role');
      await prefs.remove('user_email');
      await prefs.remove('admin_token');
    } catch (_) {}
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  void _showServerSettings() {
    final controller = TextEditingController(text: ApiService.customBaseUrl);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Backend Server Settings'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Enter the backend server URL or IP address.',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 16),
            TeslaTextField(
              controller: controller,
              labelText: 'Server URL / IP',
              prefixIcon: Icons.dns,
            ),
            const SizedBox(height: 8),
            Text(
              'Current active URL: ${ApiService.baseUrl}',
              style: const TextStyle(fontSize: 12, color: TeslaTheme.primary),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              final newUrl = controller.text.trim();
              try {
                final prefs = await SharedPreferences.getInstance();
                if (newUrl.isEmpty) {
                  await prefs.remove('custom_backend_url');
                  ApiService.setCustomBaseUrl('');
                } else {
                  await prefs.setString('custom_backend_url', newUrl);
                  ApiService.setCustomBaseUrl(newUrl);
                }
                if (context.mounted) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content:
                          Text('Backend URL updated: ${ApiService.baseUrl}'),
                    ),
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Error saving settings: $e')),
                  );
                }
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Widget _buildAppearance() {
    final controller = ThemeScope.maybeOf(context);
    if (controller == null) return const SizedBox.shrink();

    final scheme = Theme.of(context).colorScheme;
    return GlassCard(
      blur: false,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: SectionHeader(title: 'Appearance'),
          ),
          AnimatedBuilder(
            animation: controller,
            builder: (context, _) {
              return Column(
                children: [
                  for (final entry in const [
                    (ThemeMode.light, Icons.light_mode_outlined, 'Light',
                        'Bright and clean'),
                    (ThemeMode.dark, Icons.dark_mode_outlined, 'Dark',
                        'Easy on the eyes'),
                    (ThemeMode.system, Icons.brightness_auto_outlined, 'System',
                        'Follow your device'),
                  ])
                    InkWell(
                      onTap: () => controller.setMode(entry.$1),
                      borderRadius: BorderRadius.circular(14),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        child: Row(
                          children: [
                            Icon(
                              entry.$2,
                              size: 22,
                              color: controller.mode == entry.$1
                                  ? scheme.primary
                                  : scheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    entry.$3,
                                    style: TextStyle(
                                      color: scheme.onSurface,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    entry.$4,
                                    style: TextStyle(
                                      color: scheme.onSurfaceVariant,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              controller.mode == entry.$1
                                  ? Icons.radio_button_checked
                                  : Icons.radio_button_off,
                              color: controller.mode == entry.$1
                                  ? scheme.primary
                                  : scheme.onSurfaceVariant,
                              size: 20,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    final scheme = Theme.of(context).colorScheme;
    final roleLabel = user.role.isEmpty
        ? 'Member'
        : user.role[0].toUpperCase() + user.role.substring(1);

    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('Profile'),
      ),
      body: GlassBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              // Profile header
              GlassCard(
                blur: false,
                padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  TeslaAvatar(text: user.displayName, radius: 30),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user.displayName,
                          style: TextStyle(
                            color: scheme.onSurface,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          user.email,
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: scheme.primary.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            roleLabel.toUpperCase(),
                            style: TextStyle(
                              color: scheme.primary,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _buildAppearance(),
            const SizedBox(height: 16),
            // Account shortcuts
            GlassCard(
              blur: false,
              padding: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
                    child: SectionHeader(title: 'Account'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.dns_outlined),
                    title: const Text('Backend Server Settings'),
                    subtitle: const Text('Configure the backend URL / IP'),
                    trailing: const Icon(Icons.chevron_right, size: 20),
                    onTap: _showServerSettings,
                  ),
                  ListTile(
                    leading: const Icon(Icons.notifications_none),
                    title: const Text('Notifications'),
                    subtitle: const Text('View your recent alerts'),
                    trailing: const Icon(Icons.chevron_right, size: 20),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => NotificationsScreen(user: user),
                      ),
                    ),
                  ),
                  const ListTile(
                    leading: Icon(Icons.info_outline),
                    title: Text('About'),
                    subtitle: Text('Gurukul School Attendance · v1.0.0'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            TeslaButton(
              onPressed: _loggingOut ? null : _logout,
              height: 54,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.logout, size: 20),
                  const SizedBox(width: 8),
                  Text(_loggingOut ? 'Signing out...' : 'Sign Out'),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Signing out returns you to the login screen.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
      ),
    );
  }
}