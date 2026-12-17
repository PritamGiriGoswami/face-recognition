import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/attendance_record.dart';
import '../models/attendance_stats.dart';
import '../models/current_user.dart';
import '../services/attendance_service.dart';
import '../theme/glass_theme.dart';
import '../theme/tesla_theme.dart';
import '../theme/theme_controller.dart';
import 'attendance_history_screen.dart';
import 'attendance_reports_screen.dart';
import 'face_scan_screen.dart';
import 'login_screen.dart';
import 'notifications_screen.dart';
import 'profile_screen.dart';

/// Landing dashboard for the logged-in (non-admin) user.
///
/// Shows a greeting header with avatar, today's attendance status card with
/// check-in/check-out times, a primary "Scan Face & Mark Attendance" action,
/// quick actions, and a compact monthly summary. Bottom navigation gives
/// access to Home, Scan, History and Profile.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  CurrentUser? _user;
  AttendanceRecord? _todayStatus;
  String? _statusError;
  List<AttendanceRecord>? _records;
  bool _loadingUser = true;
  bool _loadingStatus = false;
  bool _loadingRecords = false;
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  Future<void> _loadUser() async {
    final user = await AttendanceService.currentUser();
    if (!mounted) return;
    setState(() {
      _user = user;
      _loadingUser = false;
    });
    if (user == null) return;
    _loadTodayStatus(user);
    _loadRecords(user);
  }

  Future<void> _loadTodayStatus(CurrentUser user) async {
    setState(() {
      _loadingStatus = true;
      _statusError = null;
    });
    try {
      final status = await AttendanceService.todayStatus(user);
      if (mounted) setState(() => _todayStatus = status);
    } catch (e) {
      debugPrint('Today status load failed: $e');
      if (mounted) {
        setState(() =>
            _statusError = e.toString().replaceAll('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _loadingStatus = false);
    }
  }

  Future<void> _loadRecords(CurrentUser user) async {
    setState(() => _loadingRecords = true);
    try {
      final records = await AttendanceService.history(user);
      if (mounted) setState(() => _records = records);
    } catch (e) {
      debugPrint('Records load failed: $e');
    } finally {
      if (mounted) setState(() => _loadingRecords = false);
    }
  }

  Future<void> _openFaceScan() async {
    final user = _user;
    if (user == null) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => FaceScanScreen(user: user)),
    );
    if (mounted) _loadTodayStatus(user);
  }

  Future<void> _openHistory() async {
    final user = _user;
    if (user == null) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => AttendanceHistoryScreen(user: user)),
    );
  }

  Future<void> _openReports() async {
    final user = _user;
    if (user == null) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => AttendanceReportsScreen(user: user)),
    );
  }

  Future<void> _openNotifications() async {
    final user = _user;
    if (user == null) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => NotificationsScreen(user: user)),
    );
  }

  Future<void> _openProfile() async {
    final user = _user;
    if (user == null) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ProfileScreen(user: user)),
    );
    if (mounted) _loadUser();
  }

  Future<void> _checkOut() async {
    final user = _user;
    if (user == null) return;
    try {
      await AttendanceService.checkOut(user);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('You have checked out for today.')),
        );
        _loadTodayStatus(user);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))),
        );
      }
    }
  }

  void _goToLogin() {
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  void _handleNav(int index) {
    setState(() => _selectedIndex = index);
    switch (index) {
      case 1:
        _openFaceScan();
        if (mounted) setState(() => _selectedIndex = 0);
      case 2:
        _openHistory();
        if (mounted) setState(() => _selectedIndex = 0);
      case 3:
        _openProfile();
        if (mounted) setState(() => _selectedIndex = 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: GlassBackground(
        child: Column(
          children: [
            Expanded(
              child: SafeArea(
                bottom: false,
                child: _buildBody(),
              ),
            ),
            _buildNavBar(),
          ],
        ),
      ),
    );
  }

  Widget _buildNavBar() {
    final items = [
      GlassNavItem(
        icon: Icons.home_outlined,
        selectedIcon: Icons.home,
        label: 'Home',
        onTap: () => _handleNav(0),
      ),
      GlassNavItem(
        icon: Icons.face_outlined,
        selectedIcon: Icons.face_retouching_natural,
        label: 'Scan',
        onTap: () => _handleNav(1),
      ),
      GlassNavItem(
        icon: Icons.history_outlined,
        selectedIcon: Icons.history,
        label: 'History',
        onTap: () => _handleNav(2),
      ),
      GlassNavItem(
        icon: Icons.person_outline,
        selectedIcon: Icons.person,
        label: 'Profile',
        onTap: () => _handleNav(3),
      ),
    ];
    return GlassNavigationDock(items: items, selectedIndex: _selectedIndex);
  }

  Widget _buildBody() {
    if (_loadingUser) {
      return const Center(child: CircularProgressIndicator());
    }

    final user = _user;
    if (user == null) {
      return _buildSignInRequired();
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 120),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(user),
          const SizedBox(height: 24),
          SectionHeader(
            title: "Today's Attendance",
            trailingLabel: _todayDate(),
          ),
          const SizedBox(height: 12),
          _buildStatusCard(),
          const SizedBox(height: 24),
          _buildScanCta(),
          const SizedBox(height: 28),
          const SectionHeader(title: 'Quick Actions'),
          const SizedBox(height: 12),
          _buildQuickActions(),
          const SizedBox(height: 28),
          SectionHeader(
            title: 'This Month',
            trailingLabel: 'Report',
            onTrailing: _openReports,
          ),
          const SizedBox(height: 12),
          _buildMonthStats(),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  String _todayDate() => DateFormat('EEE, d MMM').format(DateTime.now());

  Widget _buildHeader(CurrentUser user) {
    final scheme = Theme.of(context).colorScheme;
    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? 'Good morning'
        : hour < 17
            ? 'Good afternoon'
            : 'Good evening';
    return Row(
      children: [
        GestureDetector(
          onTap: _openProfile,
          child: TeslaAvatar(text: user.displayName, radius: 24),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$greeting, ${user.displayName.split(' ').first}',
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                'AI attendance dashboard',
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        GlassIconButton(
          icon: Icons.notifications_none,
          tooltip: 'Notifications',
          onTap: _openNotifications,
        ),
        const SizedBox(width: 8),
        const ThemeToggleButton(),
      ],
    );
  }

  Widget _buildScanCta() {
    final scheme = Theme.of(context).colorScheme;
    return GlassCard(
      padding: const EdgeInsets.all(20),
      gradient: [
        scheme.primary,
        scheme.primary.withValues(alpha: 0.82),
      ],
      highlight: Colors.white.withValues(alpha: 0.10),
      shimmer: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Attendance Check',
            style: TextStyle(
              color: scheme.onPrimary.withValues(alpha: 0.9),
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Scan your face to mark attendance for today.',
            style: TextStyle(
              color: scheme.onPrimary,
              fontSize: 19,
              fontWeight: FontWeight.w700,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 18),
          TeslaButton(
            onPressed: _openFaceScan,
            height: 52,
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.face_outlined, size: 22),
                SizedBox(width: 10),
                Text('Scan Face & Mark Attendance'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActions() {
    final quickActions = [
      (Icons.history_outlined, 'My Attendance', _openHistory),
      (Icons.analytics_outlined, 'Monthly Report', _openReports),
      (Icons.notifications_outlined, 'Notifications', _openNotifications),
      (Icons.person_outline, 'Profile', _openProfile),
    ];
    return Column(
      children: [
        for (var row = 0; row < 2; row++)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              children: [
                for (var col = 0; col < 2; col++)
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        right: col == 0 ? 10 : 0,
                      ),
                      child: _QuickActionCard(
                        icon: quickActions[row * 2 + col].$1,
                        label: quickActions[row * 2 + col].$2,
                        onTap: quickActions[row * 2 + col].$3,
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildMonthStats() {
    final scheme = Theme.of(context).colorScheme;
    if (_loadingRecords) {
      return Row(
        children: [
          for (var i = 0; i < 3; i++)
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: i < 2 ? 10 : 0),
                child: const SkeletonBox(
                    width: double.infinity, height: 92),
              ),
            ),
        ],
      );
    }

    final records = _records ?? const <AttendanceRecord>[];
    final now = DateTime.now();
    final month = AttendanceStats.forMonth(records, now.year, now.month);
    final percentage = month.percentage;

    return Row(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(right: 10),
            child: TeslaStatTile(
              label: 'Attendance',
              value: '${percentage.round()}%',
              icon: Icons.percent,
              color: scheme.primary,
            ),
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(right: 10),
            child: TeslaStatTile(
              label: 'Present',
              value: '${month.present}',
              icon: Icons.check_circle_outline,
              color: TeslaTheme.success,
            ),
          ),
        ),
        Expanded(
          child: TeslaStatTile(
            label: 'Late',
            value: '${month.late}',
            icon: Icons.schedule,
            color: TeslaTheme.late,
          ),
        ),
      ],
    );
  }

  Widget _buildStatusCard() {
    final scheme = Theme.of(context).colorScheme;

    if (_loadingStatus) {
      return const GlassCard(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                SkeletonBox(
                    width: 44,
                    height: 44,
                    borderRadius:
                        BorderRadius.all(Radius.circular(22))),
                SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonBox(width: 140, height: 16),
                      SizedBox(height: 8),
                      SkeletonBox(width: 200, height: 12),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: 14),
            SkeletonBox(width: double.infinity, height: 40),
          ],
        ),
      );
    }

    if (_statusError != null) {
      return GlassCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: TeslaTheme.error.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.cloud_off_outlined,
                      color: TeslaTheme.error, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Could not load today\'s status',
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              _statusError!,
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
            ),
            const SizedBox(height: 12),
            TeslaButton(
              isSecondary: true,
              height: 40,
              onPressed: _user == null ? null : () => _loadTodayStatus(_user!),
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    final status = _todayStatus;
    if (status != null) {
      final accent =
          status.isCheckedOut ? const Color(0xFF60A5FA) : TeslaTheme.success;
      return GlassCard(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    status.isCheckedOut ? Icons.logout : Icons.check_circle_outline,
                    color: accent,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        status.isCheckedOut ? 'Checked Out' : 'Marked Present',
                        style: TextStyle(
                          color: accent,
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${status.dateStr}  •  ${(status.confidence * 100).toStringAsFixed(0)}% face match',
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                StatusChip(status: status.status),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _TimeTile(
                    icon: Icons.login,
                    label: 'Check-in',
                    time: status.timeStr,
                    color: TeslaTheme.success,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _TimeTile(
                    icon: Icons.logout,
                    label: 'Check-out',
                    time: status.isCheckedOut
                        ? status.checkOutTime
                        : '--:--',
                    color: status.isCheckedOut
                        ? const Color(0xFF60A5FA)
                        : scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            if (!status.isCheckedOut) ...[
              const SizedBox(height: 14),
              TeslaButton(
                isSecondary: true,
                height: 44,
                onPressed: _checkOut,
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.logout, size: 18),
                    SizedBox(width: 8),
                    Text('Check Out'),
                  ],
                ),
              ),
            ],
          ],
        ),
      );
    }

    return GlassCard(
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.hourglass_empty, color: scheme.primary, size: 28),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Not marked yet',
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Start a face scan to mark your attendance for today.',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh, size: 20),
            onPressed: _user == null ? null : () => _loadTodayStatus(_user!),
          ),
        ],
      ),
    );
  }

  Widget _buildSignInRequired() {
    return TeslaEmptyState(
      icon: Icons.lock_outline,
      title: 'Sign in required',
      message:
          'Attendance features are only available to authenticated users.',
      action: TeslaButton(
        onPressed: _goToLogin,
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.login, size: 20),
            SizedBox(width: 8),
            Text('Go to Login'),
          ],
        ),
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _QuickActionCard({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GlassCard(
      onTap: onTap,
      blur: false,
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 22, color: scheme.primary),
          ),
          const SizedBox(height: 12),
          Text(
            label,
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _TimeTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String time;
  final Color color;

  const _TimeTile({
    required this.icon,
    required this.label,
    required this.time,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: 11,
                ),
              ),
              Text(
                time,
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}