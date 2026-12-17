import 'login_screen.dart';
import '../theme/tesla_theme.dart';
import 'dart:convert';
import 'dart:io' show File;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/api_service.dart';
import '../theme/glass_theme.dart';
import 'student_dashboard_screen.dart';
import 'registration_screen.dart';

/// Loads the data rendered by the admin panel.
///
/// This is a plain injectable function so the dashboard can be exercised in
/// widget tests without a live Google/Firebase backend. The seam is only used
/// when a custom loader is provided; the production app keeps reading stats,
/// attendance and users directly from Firestore (plus HTTP for the backend
/// tabs), exactly as before.
typedef AdminPanelDataLoader = Future<AdminPanelData> Function(
    String token, String email, Map<String, String> filters);

class AdminPanelScreen extends StatefulWidget {
  final String token;
  final String email;

  const AdminPanelScreen({
    super.key,
    required this.token,
    required this.email,
    this.panelDataLoader,
  });

  /// Optional seam over [ApiService] used only by widget tests (and any
  /// embedder that wants to provide its own data source). When `null`, the
  /// panel loads its stats / attendance / users directly from Firestore.
  final AdminPanelDataLoader? panelDataLoader;

  @override
  State<AdminPanelScreen> createState() => _AdminPanelScreenState();
}

class _AdminPanelScreenState extends State<AdminPanelScreen> {
  late Future<AdminPanelData> _panelFuture;
  int _currentIndex = 0;
  bool _denied = false;
  final _startDateController = TextEditingController();
  final _endDateController = TextEditingController();
  final _classController = TextEditingController();
  final _departmentController = TextEditingController();
  final _lateAfterController = TextEditingController(text: '09:15');
  String _statusFilter = '';

  @override
  void initState() {
    super.initState();
    _panelFuture = _loadPanelData();
  }

  Future<AdminPanelData> _loadPanelData() async {
    // When an embedder injected its own data source (widget tests, or any
    // custom backend) the panel renders that directly, skipping Firestore.
    final loader = widget.panelDataLoader;
    if (loader != null) {
      return loader(widget.token, widget.email, _currentFilters());
    }

    // Service-layer authorization: only verified admins may manage
    // attendance data (roles are enforced from Firestore, not just the UI).
    final allowed = await ApiService.isAdminEmail(widget.email);
    if (!mounted) {
      return const AdminPanelData(stats: {}, attendance: [], users: []);
    }
    if (!allowed) {
      setState(() => _denied = true);
      return const AdminPanelData(stats: {}, attendance: [], users: []);
    }

    final filters = _currentFilters();
    final results = await Future.wait([
      ApiService.getAdminStats(widget.token, filters: filters),
      ApiService.getAttendance(widget.token, filters: filters),
      ApiService.getUsers(widget.token),
    ]);
    return AdminPanelData(
      stats: results[0] as Map<String, dynamic>,
      attendance: results[1] as List<dynamic>,
      users: results[2] as List<dynamic>,
    );
  }

  @override
  void dispose() {
    _startDateController.dispose();
    _endDateController.dispose();
    _classController.dispose();
    _departmentController.dispose();
    _lateAfterController.dispose();
    super.dispose();
  }

  Map<String, String> _currentFilters() {
    return {
      if (_startDateController.text.trim().isNotEmpty)
        'start_date': _startDateController.text.trim(),
      if (_endDateController.text.trim().isNotEmpty)
        'end_date': _endDateController.text.trim(),
      if (_classController.text.trim().isNotEmpty)
        'class_name': _classController.text.trim(),
      if (_departmentController.text.trim().isNotEmpty)
        'department': _departmentController.text.trim(),
      if (_lateAfterController.text.trim().isNotEmpty)
        'late_after': _lateAfterController.text.trim(),
      if (_statusFilter.isNotEmpty) 'status_filter': _statusFilter,
    };
  }

  String _filterSummary() {
    final filters = _currentFilters();
    if (filters.isEmpty ||
        (filters.length == 1 && filters.containsKey('late_after'))) {
      return 'All records';
    }
    return filters.entries
        .where((entry) => entry.key != 'late_after')
        .map((entry) => '${entry.key.replaceAll('_', ' ')}: ${entry.value}')
        .join('  |  ');
  }

  void _refresh() {
    setState(() => _panelFuture = _loadPanelData());
  }

  void _setTodayFilter() {
    final now = DateTime.now();
    final today =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    _startDateController.text = today;
    _endDateController.text = today;
    _refresh();
  }

  void _setMonthFilter() {
    final now = DateTime.now();
    final firstDay = DateTime(now.year, now.month, 1);
    final lastDay = DateTime(now.year, now.month + 1, 0);
    _startDateController.text =
        '${firstDay.year.toString().padLeft(4, '0')}-${firstDay.month.toString().padLeft(2, '0')}-${firstDay.day.toString().padLeft(2, '0')}';
    _endDateController.text =
        '${lastDay.year.toString().padLeft(4, '0')}-${lastDay.month.toString().padLeft(2, '0')}-${lastDay.day.toString().padLeft(2, '0')}';
    _refresh();
  }

  void _clearFilters() {
    _startDateController.clear();
    _endDateController.clear();
    _classController.clear();
    _departmentController.clear();
    _lateAfterController.text = '09:15';
    _statusFilter = '';
    _refresh();
  }

  Future<void> _openFilterDialog() async {
    var dialogStatus = _statusFilter;
    final applied = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Report Filters'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _FilterTextField(
                  controller: _startDateController,
                  label: 'Start Date',
                  hint: 'YYYY-MM-DD',
                  icon: Icons.calendar_today_outlined,
                ),
                const SizedBox(height: 12),
                _FilterTextField(
                  controller: _endDateController,
                  label: 'End Date',
                  hint: 'YYYY-MM-DD',
                  icon: Icons.event_outlined,
                ),
                const SizedBox(height: 12),
                _FilterTextField(
                  controller: _classController,
                  label: 'Class',
                  icon: Icons.school_outlined,
                ),
                const SizedBox(height: 12),
                _FilterTextField(
                  controller: _departmentController,
                  label: 'Department',
                  icon: Icons.business_outlined,
                ),
                const SizedBox(height: 12),
                _FilterTextField(
                  controller: _lateAfterController,
                  label: 'Late After',
                  hint: '09:15',
                  icon: Icons.schedule,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: dialogStatus,
                  decoration: const InputDecoration(
                    labelText: 'Status',
                    prefixIcon: Icon(Icons.filter_alt_outlined),
                  ),
                  items: const [
                    DropdownMenuItem(value: '', child: Text('Any')),
                    DropdownMenuItem(value: 'Present', child: Text('Present')),
                    DropdownMenuItem(
                        value: 'Checked Out', child: Text('Checked Out')),
                    DropdownMenuItem(value: 'Late', child: Text('Late')),
                  ],
                  onChanged: (value) {
                    setDialogState(() => dialogStatus = value ?? '');
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                _clearFilters();
                Navigator.pop(context, false);
              },
              child: const Text('Clear'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Apply'),
            ),
          ],
        ),
      ),
    );
    if (applied == true) {
      setState(() {
        _statusFilter = dialogStatus;
        _panelFuture = _loadPanelData();
      });
    }
  }

  Future<void> _exportReport(String format) async {
    final directory = await getApplicationDocumentsDirectory();
    final path =
        '${directory.path}/attendance_report_${DateTime.now().millisecondsSinceEpoch}.$format';

    // CSV is generated client-side from Firestore data so the admin can
    // export reports without depending on the external backend/tunnel.
    if (format == 'csv') {
      try {
        final records =
            await ApiService.getAttendance(widget.token, filters: _currentFilters());
        final csv = ApiService.buildAttendanceCsv(records);
        await File(path).writeAsString(csv);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('CSV report saved: $path')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Export failed: ${e.toString()}')),
          );
        }
      }
      return;
    }

    try {
      final response = await ApiService.downloadAttendanceReport(
        widget.token,
        format,
        filters: _currentFilters(),
      );
      if (response.statusCode != 200) {
        throw Exception('Export failed with status ${response.statusCode}');
      }
      final file = File(path);
      await file.writeAsBytes(response.bodyBytes);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${format.toUpperCase()} report saved: $path'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Export failed: ${e.toString()}')),
        );
      }
    }
  }

  Future<void> _logout() async {
    try {
      await ApiService.adminLogout(widget.token);
    } finally {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('admin_token');
      await prefs.remove('admin_email');
      if (mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const LoginScreen()),
          (route) => false,
        );
      }
    }
  }

  Future<void> _deleteUser(Map<String, dynamic> user) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete User'),
        content: Text('Delete ${user['name']} and their attendance records?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await ApiService.deleteUser(widget.token, user['id']);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${user['name']} deleted')),
        );
      }
      _refresh();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Delete failed: ${e.toString()}')),
        );
      }
    }
  }

  Future<void> _editUser(Map<String, dynamic> user) async {
    final nameController = TextEditingController(text: user['name'] ?? '');
    final emailController = TextEditingController(text: user['email'] ?? '');
    final classController =
        TextEditingController(text: user['class_name'] ?? '');
    final departmentController =
        TextEditingController(text: user['department'] ?? '');
    var role = user['role']?.toString() ?? 'user';

    final updated = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Edit User'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: 'Full Name',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email Address',
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: classController,
                  decoration: const InputDecoration(
                    labelText: 'Class',
                    prefixIcon: Icon(Icons.school_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: departmentController,
                  decoration: const InputDecoration(
                    labelText: 'Department',
                    prefixIcon: Icon(Icons.business_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: role,
                  decoration: const InputDecoration(
                    labelText: 'Role',
                    prefixIcon: Icon(Icons.admin_panel_settings_outlined),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'user', child: Text('User')),
                    DropdownMenuItem(value: 'admin', child: Text('Admin')),
                  ],
                  onChanged: (value) {
                    setDialogState(() => role = value ?? 'user');
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (updated != true) {
      nameController.dispose();
      emailController.dispose();
      classController.dispose();
      departmentController.dispose();
      return;
    }

    try {
      final name = nameController.text.trim();
      final email = emailController.text.trim();
      await ApiService.updateUser(
        widget.token,
        user['id'],
        name,
        email,
        className: classController.text.trim(),
        department: departmentController.text.trim(),
        role: role,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$name updated')),
        );
      }
      _refresh();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Update failed: ${e.toString()}')),
        );
      }
    } finally {
      nameController.dispose();
      emailController.dispose();
      classController.dispose();
      departmentController.dispose();
    }
  }

  Future<void> _toggleUserActive(Map<String, dynamic> user) async {
    final nextStatus = user['is_active'] != true;
    try {
      await ApiService.setUserActive(widget.token, user, nextStatus);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              nextStatus
                  ? '${user['name']} activated'
                  : '${user['name']} deactivated',
            ),
          ),
        );
      }
      _refresh();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Status update failed: ${e.toString()}')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final config = GlassConfig.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(70),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: config.fill,
            border: Border(bottom: BorderSide(color: config.border, width: 1)),
          ),
          child: Padding(
            padding: EdgeInsets.only(
              top: MediaQuery.of(context).padding.top + 4,
              left: 24,
              right: 12,
              bottom: 8,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Admin Panel',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: scheme.onSurface,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        widget.email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildTopIconButton(
                        context, Icons.filter_list_rounded, _openFilterDialog),
                    const SizedBox(width: 12),
                    _buildTopIconButton(
                        context, Icons.refresh_rounded, _refresh),
                    const SizedBox(width: 12),
                    _buildTopIconButton(
                        context, Icons.logout_rounded, _logout,
                        color: scheme.error),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      body: GlassBackground(
        child: _denied
            ? _buildAccessDenied()
            : FutureBuilder<AdminPanelData>(
                future: _panelFuture,
                builder: (context, snapshot) {
                  final scheme = Theme.of(context).colorScheme;
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return Center(
                      child: CircularProgressIndicator(color: scheme.primary),
                    );
                  }
                  if (snapshot.hasError) {
                    return const TeslaEmptyState(
                      icon: Icons.cloud_off_outlined,
                      title: 'Error loading data',
                      message: 'Please pull down to refresh.',
                    );
                  }
                  final data = snapshot.data!;
                  final tabs = [
                    _OverviewTab(
                      stats: data.stats,
                      recent: data.attendance,
                      filterSummary: _filterSummary(),
                      onToday: _setTodayFilter,
                      onThisMonth: _setMonthFilter,
                    ),
                    _AttendanceTab(
                      records: data.attendance,
                      filterSummary: _filterSummary(),
                      onExportCsv: () => _exportReport('csv'),
                      onExportPdf: () => _exportReport('pdf'),
                      onExportExcel: () => _exportReport('xlsx'),
                    ),
                    _UsersTab(
                      users: data.users,
                      onEditUser: _editUser,
                      onToggleUserActive: _toggleUserActive,
                      onDeleteUser: _deleteUser,
                      onRefresh: _refresh,
                    ),
                    _LiveCameraTab(token: widget.token),
                    _OrganizationTab(token: widget.token),
                    _DevicesTab(token: widget.token),
                    _SettingsTab(token: widget.token),
                  ];
                  return IndexedStack(
                    index: _currentIndex,
                    children: tabs,
                  );
                },
              ),
      ),
      bottomNavigationBar: GlassNavigationDock(
        selectedOnly: true,
        scrollable: true,
        fillHeight: false,
        selectedIndex: _currentIndex,
        items: [
          GlassNavItem(
              icon: Icons.insights_rounded,
              selectedIcon: Icons.insights_rounded,
              label: 'Dashboard',
              onTap: () => setState(() => _currentIndex = 0)),
          GlassNavItem(
              icon: Icons.event_available_rounded,
              selectedIcon: Icons.event_available_rounded,
              label: 'Attendance',
              onTap: () => setState(() => _currentIndex = 1)),
          GlassNavItem(
              icon: Icons.people_alt_rounded,
              selectedIcon: Icons.people_alt_rounded,
              label: 'Users',
              onTap: () => setState(() => _currentIndex = 2)),
          GlassNavItem(
              icon: Icons.camera_outdoor_rounded,
              selectedIcon: Icons.camera_outdoor_rounded,
              label: 'Camera',
              onTap: () => setState(() => _currentIndex = 3)),
          GlassNavItem(
              icon: Icons.business_rounded,
              selectedIcon: Icons.business_rounded,
              label: 'Organization',
              onTap: () => setState(() => _currentIndex = 4)),
          GlassNavItem(
              icon: Icons.devices_rounded,
              selectedIcon: Icons.devices_rounded,
              label: 'Devices',
              onTap: () => setState(() => _currentIndex = 5)),
          GlassNavItem(
              icon: Icons.settings_rounded,
              selectedIcon: Icons.settings_rounded,
              label: 'Settings',
              onTap: () => setState(() => _currentIndex = 6)),
        ],
      ),
    );
  }

  Widget _buildTopIconButton(
      BuildContext context, IconData icon, VoidCallback onTap,
      {Color? color}) {
    final scheme = Theme.of(context).colorScheme;
    final config = GlassConfig.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: config.fill,
          shape: BoxShape.circle,
          border: Border.all(color: config.border),
        ),
        child: Icon(icon, size: 20, color: color ?? scheme.onSurfaceVariant),
      ),
    );
  }

  Widget _buildAccessDenied() {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.gpp_bad_outlined, size: 72, color: scheme.error),
            const SizedBox(height: 16),
            Text(
              'Access denied',
              style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 20,
                  fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(
              'You do not have administrator privileges to manage '
              'attendance records.',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: scheme.onSurfaceVariant, fontSize: 14),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _logout,
              icon: const Icon(Icons.login),
              label: const Text('Sign in as a different user'),
            ),
          ],
        ),
      ),
    );
  }
}

class _OverviewTab extends StatelessWidget {
  final Map<String, dynamic> stats;
  final List<dynamic> recent;
  final String filterSummary;
  final VoidCallback onToday;
  final VoidCallback onThisMonth;

  const _OverviewTab({
    required this.stats,
    required this.recent,
    required this.filterSummary,
    required this.onToday,
    required this.onThisMonth,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final config = GlassConfig.of(context);
    final tiles = [
      _StatTileData('Total Users', stats['total_users'], Icons.people,
          scheme.primary),
      _StatTileData('Present Today', stats['today_present'], Icons.task_alt,
          TeslaTheme.success),
      _StatTileData('Absent Today', stats['today_absent'], Icons.person_off,
          TeslaTheme.error),
      _StatTileData('Late Today', stats['late_arrivals'], Icons.schedule,
          TeslaTheme.late),
      _StatTileData(
          'Checked In',
          stats['currently_checked_in'],
          Icons.login,
          scheme.tertiary),
      _StatTileData(
          'Records',
          stats['total_attendance_records'],
          Icons.receipt_long,
          scheme.onSurfaceVariant),
    ];

    return RefreshIndicator(
      onRefresh: () async => onToday(),
      child: ListView(
        padding: const EdgeInsets.only(bottom: 16),
        children: [
          _ReportToolbar(
            filterSummary: filterSummary,
            actions: [
              OutlinedButton.icon(
                onPressed: onToday,
                icon: const Icon(Icons.today),
                label: const Text('Today'),
              ),
              OutlinedButton.icon(
                onPressed: onThisMonth,
                icon: const Icon(Icons.calendar_month),
                label: const Text('Month'),
              ),
            ],
          ),
          GridView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 240,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.15,
            ),
            itemCount: tiles.length,
            itemBuilder: (context, index) {
              final tile = tiles[index];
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
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: tile.color.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(tile.icon, size: 18, color: tile.color),
                    ),
                    const Spacer(),
                    Text(
                      '${tile.value ?? 0}',
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        height: 1,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      tile.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              'Recent Attendance',
              style: TextStyle(
                color: TeslaTheme.onSurface,
                fontWeight: FontWeight.w600,
                fontSize: 16,
              ),
            ),
          ),
          if (recent.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('No recent attendance records.',
                  style: TextStyle(color: TeslaTheme.onSurfaceVariant)),
            )
          else
            ...recent.take(10).map((record) => ListTile(
                  dense: true,
                  leading: Icon(
                    record['status'] == 'Present'
                        ? Icons.check_circle
                        : Icons.logout,
                    color: record['status'] == 'Present'
                        ? TeslaTheme.success
                        : scheme.primary,
                  ),
                  title: Text(record['name'] ?? 'Unknown',
                      style: TextStyle(color: scheme.onSurface)),
                  subtitle: Text(
                    '${record['date']}  •  In ${record['check_in_time']}'
                    '  •  Out ${record['check_out_time']}',
                    style: TextStyle(
                        color: scheme.onSurfaceVariant, fontSize: 12),
                  ),
                  trailing: StatusChip(status: record['status'] ?? '--'),
                )),
        ],
      ),
    );
  }
}

class _AttendanceTab extends StatelessWidget {
  final List<dynamic> records;
  final String filterSummary;
  final VoidCallback onExportCsv;
  final VoidCallback onExportPdf;
  final VoidCallback onExportExcel;

  const _AttendanceTab({
    required this.records,
    required this.filterSummary,
    required this.onExportCsv,
    required this.onExportPdf,
    required this.onExportExcel,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final config = GlassConfig.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ReportToolbar(
          filterSummary: filterSummary,
          actions: [
            FilledButton.icon(
              onPressed: onExportCsv,
              icon: const Icon(Icons.table_view),
              label: const Text('CSV'),
            ),
            FilledButton.icon(
              onPressed: onExportPdf,
              icon: const Icon(Icons.picture_as_pdf),
              label: const Text('PDF'),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: onExportExcel,
              icon: const Icon(Icons.grid_on_outlined),
              label: const Text('EXCEL'),
            ),
          ],
        ),
        Expanded(
          child: records.isEmpty
              ? const TeslaEmptyState(
                  icon: Icons.event_busy_outlined,
                  title: 'No attendance records found',
                  message: 'Try adjusting your filters and try again.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: records.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final record = records[index];
                    final isPresent = record['status'] == 'Present';
                    final isLate = record['is_late'] == true;
                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: config.fill,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: config.border),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CircleAvatar(
                            backgroundColor: (isPresent
                                    ? TeslaTheme.success
                                    : scheme.primary)
                                .withValues(alpha: 0.16),
                            child: Icon(
                              isPresent ? Icons.check : Icons.logout,
                              color: isPresent
                                  ? TeslaTheme.success
                                  : scheme.primary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  record['name'] ?? 'Unknown',
                                  style: TextStyle(
                                    color: scheme.onSurface,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Date: ${record['date']}\n'
                                  'Class: ${record['class_name'] ?? '--'}  '
                                  'Department: ${record['department'] ?? '--'}\n'
                                  'In: ${record['check_in_time']}  '
                                  'Out: ${record['check_out_time'] ?? '--'}',
                                  style: TextStyle(
                                    color: scheme.onSurfaceVariant,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              StatusChip(status: record['status'] ?? '--'),
                              if (isLate) ...[
                                const SizedBox(height: 6),
                                const Text(
                                  'Late',
                                  style: TextStyle(
                                    color: TeslaTheme.late,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _ReportToolbar extends StatelessWidget {
  final String filterSummary;
  final List<Widget> actions;

  const _ReportToolbar({
    required this.filterSummary,
    required this.actions,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Chip(
            avatar: const Icon(Icons.filter_alt_outlined, size: 18),
            label: Text(filterSummary),
          ),
          ...actions,
        ],
      ),
    );
  }
}

class _FilterTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String? hint;
  final IconData icon;

  const _FilterTextField({
    required this.controller,
    required this.label,
    required this.icon,
    this.hint,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon),
      ),
    );
  }
}

class _UsersTab extends StatelessWidget {
  final List<dynamic> users;
  final ValueChanged<Map<String, dynamic>> onEditUser;
  final ValueChanged<Map<String, dynamic>> onToggleUserActive;
  final ValueChanged<Map<String, dynamic>> onDeleteUser;
  final VoidCallback onRefresh;

  const _UsersTab({
    required this.users,
    required this.onEditUser,
    required this.onToggleUserActive,
    required this.onDeleteUser,
    required this.onRefresh,
  });

  void _showFacePreview(BuildContext context, Map<String, dynamic> user) {
    final imageBytes = _decodeFaceImage(user['face_image_base64']);
    if (imageBytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No registered face image available.')),
      );
      return;
    }

    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: Image.memory(imageBytes, fit: BoxFit.cover),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                user['name'] ?? 'Registered Face',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget content;
    if (users.isEmpty) {
      content = const Center(child: Text('No registered users found.'));
    } else {
      content = ListView.separated(
        padding: const EdgeInsets.all(12),
        itemCount: users.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final user = users[index] as Map<String, dynamic>;
          final isActive = user['is_active'] == true;
          final faceBytes = _decodeFaceImage(user['face_image_base64']);
          return GlassCard(
            blur: false,
            radius: 14,
            padding: EdgeInsets.zero,
            child: ListTile(
              leading: GestureDetector(
                onTap: () => _showFacePreview(context, user),
                child: CircleAvatar(
                  backgroundImage:
                      faceBytes == null ? null : MemoryImage(faceBytes),
                  child: faceBytes == null ? const Icon(Icons.person) : null,
                ),
              ),
              title: Row(
                        children: [
                          Expanded(
                            child: Text(
                              user['name'] ?? 'Unknown',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Chip(
                                    label: Text(user['role'] == 'admin'
                                        ? 'Admin'
                                        : 'User'),
                                    visualDensity: VisualDensity.compact,
                                    labelPadding: EdgeInsets.zero,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6),
                                    backgroundColor: Theme.of(context)
                                        .colorScheme
                                        .primary
                                        .withValues(alpha: 0.12),
                                    labelStyle: TextStyle(
                                      fontSize: 11,
                                      color:
                                          Theme.of(context).colorScheme.primary,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Chip(
                                    label: Text(isActive ? 'Active' : 'Inactive'),
                                    visualDensity: VisualDensity.compact,
                                    labelPadding: EdgeInsets.zero,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6),
                                    backgroundColor: isActive
                                        ? TeslaTheme.success
                                            .withValues(alpha: 0.14)
                                        : Theme.of(context)
                                            .colorScheme
                                            .onSurfaceVariant
                                            .withValues(alpha: 0.18),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
              subtitle: Text(
                '${user['email']}\n'
                'Class: ${user['class_name'] ?? '--'}  Department: ${user['department'] ?? '--'}\n'
                'Joined: ${user['created_at']}',
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'View Dashboard',
                    icon: const Icon(Icons.analytics_outlined),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => StudentDashboardScreen(
                              email: user['email'] ?? ''),
                        ),
                      );
                    },
                  ),
                  IconButton(
                    tooltip: 'Edit user',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => onEditUser(user),
                  ),
                  IconButton(
                    tooltip: isActive ? 'Deactivate user' : 'Activate user',
                    icon: Icon(isActive
                        ? Icons.person_off_outlined
                        : Icons.person_add_alt_1_outlined),
                    onPressed: () => onToggleUserActive(user),
                  ),
                  IconButton(
                    tooltip: 'Delete user',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => onDeleteUser(user),
                  ),
                ],
              ),
              isThreeLine: true,
            ),
          );
        },
      );
    }
    return Scaffold(
      body: content,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          // Push to RegistrationScreen
          // Wait for result and refresh
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const RegistrationScreen()),
          );
          onRefresh();
        },
        icon: const Icon(Icons.person_add),
        label: const Text('Add User'),
      ),
    );
  }
}

Uint8List? _decodeFaceImage(dynamic rawImage) {
  if (rawImage is! String || rawImage.isEmpty) return null;
  final normalized =
      rawImage.contains(',') ? rawImage.split(',').last : rawImage;
  try {
    return base64Decode(normalized);
  } catch (_) {
    return null;
  }
}

class AdminPanelData {
  final Map<String, dynamic> stats;
  final List<dynamic> attendance;
  final List<dynamic> users;

  const AdminPanelData({
    required this.stats,
    required this.attendance,
    required this.users,
  });
}

class _StatTileData {
  final String label;
  final dynamic value;
  final IconData icon;
  final Color color;

  const _StatTileData(this.label, this.value, this.icon, this.color);
}

class _SettingsTab extends StatefulWidget {
  final String token;

  const _SettingsTab({required this.token});

  @override
  State<_SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<_SettingsTab> {
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = true;
  bool _isSaving = false;
  String? _errorMessage;

  late TextEditingController _latitudeController;
  late TextEditingController _longitudeController;
  late TextEditingController _radiusController;
  late TextEditingController _lateAfterController;
  late TextEditingController _webhookUrlController;
  bool _purgeRawImages = false;
  bool _strictGeofence = false;

  @override
  void initState() {
    super.initState();
    _latitudeController = TextEditingController();
    _longitudeController = TextEditingController();
    _radiusController = TextEditingController();
    _lateAfterController = TextEditingController();
    _webhookUrlController = TextEditingController();
    _fetchSettings();
  }

  @override
  void dispose() {
    _latitudeController.dispose();
    _longitudeController.dispose();
    _radiusController.dispose();
    _lateAfterController.dispose();
    _webhookUrlController.dispose();
    super.dispose();
  }

  Future<void> _fetchSettings() async {
    try {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
      final data = await ApiService.getSettings(widget.token);
      setState(() {
        _latitudeController.text = (data['office_latitude'] ?? '').toString();
        _longitudeController.text = (data['office_longitude'] ?? '').toString();
        _radiusController.text = (data['office_radius'] ?? '').toString();
        _lateAfterController.text = (data['late_after'] ?? '09:15').toString();
        _webhookUrlController.text = (data['webhook_url'] ?? '').toString();
        _purgeRawImages = data['purge_raw_images'] == true;
        _strictGeofence = data['strict_geofence'] == true;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Failed to load settings: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _saveSettings() async {
    if (!_formKey.currentState!.validate()) return;

    try {
      setState(() {
        _isSaving = true;
        _errorMessage = null;
      });

      final payload = {
        'office_latitude': double.tryParse(_latitudeController.text) ?? 22.5726,
        'office_longitude':
            double.tryParse(_longitudeController.text) ?? 88.3639,
        'office_radius': double.tryParse(_radiusController.text) ?? 100.0,
        'late_after': _lateAfterController.text.trim(),
        'webhook_url': _webhookUrlController.text.trim(),
        'purge_raw_images': _purgeRawImages,
        'strict_geofence': _strictGeofence,
      };

      await ApiService.updateSettings(widget.token, payload);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(
              children: [
                Icon(Icons.check_circle_outline, color: Colors.white),
                SizedBox(width: 8),
                Text('Workspace configurations saved successfully!'),
              ],
            ),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Failed to save settings: $e';
      });
    } finally {
      setState(() {
        _isSaving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null && _latitudeController.text.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 64, color: Colors.red),
              const SizedBox(height: 16),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _fetchSettings,
                icon: const Icon(Icons.refresh),
                label: const Text('Try Again'),
              ),
            ],
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_errorMessage != null)
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.withValues(alpha: 0.3)),
                ),
                child: Text(
                  _errorMessage!,
                  style: const TextStyle(color: Colors.red),
                ),
              ),

            // Geofence & Office Location Card
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.location_on,
                            color: Theme.of(context).colorScheme.primary),
                        const SizedBox(width: 8),
                        Text(
                          'Office Geofence Parameters',
                          style:
                              Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _latitudeController,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            decoration: const InputDecoration(
                              labelText: 'Latitude',
                              hintText: 'e.g. 22.5726',
                              prefixIcon: Icon(Icons.map_outlined),
                            ),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Required';
                              }
                              if (double.tryParse(value) == null) {
                                return 'Invalid number';
                              }
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: TextFormField(
                            controller: _longitudeController,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            decoration: const InputDecoration(
                              labelText: 'Longitude',
                              hintText: 'e.g. 88.3639',
                              prefixIcon: Icon(Icons.map_outlined),
                            ),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Required';
                              }
                              if (double.tryParse(value) == null) {
                                return 'Invalid number';
                              }
                              return null;
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _radiusController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Radius (Meters)',
                        hintText: 'e.g. 100.0',
                        prefixIcon: Icon(Icons.radar),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Required';
                        }
                        if (double.tryParse(value) == null) {
                          return 'Invalid number';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      title: const Text('Strict Geofencing'),
                      subtitle: const Text(
                          'Reject check-in if GPS coordinate is invalid or absent'),
                      value: _strictGeofence,
                      activeThumbColor: Theme.of(context).colorScheme.primary,
                      contentPadding: EdgeInsets.zero,
                      onChanged: (val) {
                        setState(() => _strictGeofence = val);
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Compliance & Working Hours Card
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.shield_outlined,
                            color: Theme.of(context).colorScheme.primary),
                        const SizedBox(width: 8),
                        Text(
                          'GDPR & Compliance Settings',
                          style:
                              Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    TextFormField(
                      controller: _lateAfterController,
                      decoration: const InputDecoration(
                        labelText: 'Late Threshold Time (HH:MM)',
                        hintText: 'e.g. 09:15',
                        prefixIcon: Icon(Icons.alarm),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Required';
                        }
                        final parts = value.split(':');
                        if (parts.length != 2) return 'Must be HH:MM format';
                        final h = int.tryParse(parts[0]);
                        final m = int.tryParse(parts[1]);
                        if (h == null ||
                            m == null ||
                            h < 0 ||
                            h > 23 ||
                            m < 0 ||
                            m > 59) {
                          return 'Invalid time';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      title: const Text('GDPR Biometric Compliance'),
                      subtitle: const Text(
                          'Purge raw face photographs immediately after vector embeddings extraction to satisfy biometric regulations'),
                      value: _purgeRawImages,
                      activeThumbColor: Theme.of(context).colorScheme.primary,
                      contentPadding: EdgeInsets.zero,
                      onChanged: (val) {
                        setState(() => _purgeRawImages = val);
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Integrations & Webhooks Card
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.webhook,
                            color: Theme.of(context).colorScheme.primary),
                        const SizedBox(width: 8),
                        Text(
                          'Workspace Integrations',
                          style:
                              Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    TextFormField(
                      controller: _webhookUrlController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Webhook URL (Slack or Discord)',
                        hintText: 'e.g. https://discord.com/api/webhooks/...',
                        prefixIcon: Icon(Icons.link),
                      ),
                      validator: (value) {
                        if (value != null && value.trim().isNotEmpty) {
                          final uri = Uri.tryParse(value.trim());
                          if (uri == null ||
                              !uri.hasScheme ||
                              !uri.hasAuthority) {
                            return 'Invalid URL';
                          }
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Submit Button
            FilledButton.icon(
              onPressed: _isSaving ? null : _saveSettings,
              icon: _isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(_isSaving
                  ? 'Saving Configurations...'
                  : 'Save Configurations'),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrganizationTab extends StatefulWidget {
  final String token;
  const _OrganizationTab({required this.token});

  @override
  State<_OrganizationTab> createState() => _OrganizationTabState();
}

class _OrganizationTabState extends State<_OrganizationTab> {
  List<dynamic> _classes = [];
  List<dynamic> _departments = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final results = await Future.wait([
        ApiService.getClasses(widget.token),
        ApiService.getDepartments(widget.token),
      ]);
      if (mounted) {
        setState(() {
          _classes = results[0];
          _departments = results[1];
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to load organization data: $e')));
      }
    }
  }

  Future<void> _addClass() async {
    final controller = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Add Class'),
        content: TextField(
            controller: controller,
            decoration: const InputDecoration(labelText: 'Class Name')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Add')),
        ],
      ),
    );
    if (result == true && controller.text.trim().isNotEmpty) {
      try {
        await ApiService.createClass(widget.token, controller.text.trim());
        _loadData();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to add class: $e')),
          );
        }
      }
    }
  }

  Future<void> _addDepartment() async {
    final controller = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Add Department'),
        content: TextField(
            controller: controller,
            decoration: const InputDecoration(labelText: 'Department Name')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Add')),
        ],
      ),
    );
    if (result == true && controller.text.trim().isNotEmpty) {
      try {
        await ApiService.createDepartment(widget.token, controller.text.trim());
        _loadData();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to add department: $e')),
          );
        }
      }
    }
  }

  Future<void> _deleteClass(int id) async {
    try {
      await ApiService.deleteClass(widget.token, id);
      _loadData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to delete class: $e')),
        );
      }
    }
  }

  Future<void> _deleteDepartment(int id) async {
    try {
      await ApiService.deleteDepartment(widget.token, id);
      _loadData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to delete department: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            children: [
              ListTile(
                title: const Text('Classes',
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                trailing: IconButton(
                    icon: const Icon(Icons.add), onPressed: _addClass),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: _classes.length,
                  itemBuilder: (_, i) => ListTile(
                    title: Text(_classes[i]['name']),
                    trailing: IconButton(
                        icon: const Icon(Icons.delete),
                        onPressed: () => _deleteClass(_classes[i]['id'])),
                  ),
                ),
              ),
            ],
          ),
        ),
        const VerticalDivider(width: 1),
        Expanded(
          child: Column(
            children: [
              ListTile(
                title: const Text('Departments',
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                trailing: IconButton(
                    icon: const Icon(Icons.add), onPressed: _addDepartment),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: _departments.length,
                  itemBuilder: (_, i) => ListTile(
                    title: Text(_departments[i]['name']),
                    trailing: IconButton(
                        icon: const Icon(Icons.delete),
                        onPressed: () =>
                            _deleteDepartment(_departments[i]['id'])),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DevicesTab extends StatefulWidget {
  final String token;
  const _DevicesTab({required this.token});

  @override
  State<_DevicesTab> createState() => _DevicesTabState();
}

class _DevicesTabState extends State<_DevicesTab> {
  List<dynamic> _devices = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final results = await ApiService.getDevices(widget.token);
      if (mounted) {
        setState(() {
          _devices = results;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to load devices: $e')));
      }
    }
  }

  Future<void> _performAction(String deviceId, String action) async {
    try {
      await ApiService.performDeviceAction(widget.token, deviceId, action);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Action $action sent successfully.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Action failed: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    if (_devices.isEmpty) {
      return const Center(child: Text('No devices registered.'));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _devices.length,
      itemBuilder: (_, i) {
        final dev = _devices[i];
        final isOnline = dev['status'] == 'Online';
        final color = isOnline ? TeslaTheme.success : TeslaTheme.error;
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Theme.of(context)
                  .colorScheme
                  .outlineVariant
                  .withValues(alpha: 0.6),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.camera_alt, color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      dev['name'] ?? 'Device',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'ID: ${dev['device_id']}\n'
                      'Status: ${dev['status']} | '
                      'Battery: ${dev['battery_level']}% | '
                      'Temp: ${dev['temperature']}°C\n'
                      'Last Active: ${dev['last_active']}',
                      style: TextStyle(
                        color:
                            Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                onSelected: (action) => _performAction(dev['device_id'], action),
                itemBuilder: (context) => const [
                  PopupMenuItem(
                      value: 'restart_camera', child: Text('Restart Camera')),
                  PopupMenuItem(value: 'force_sync', child: Text('Force Sync')),
                  PopupMenuItem(value: 'wipe_cache', child: Text('Wipe Cache')),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _LiveCameraTab extends StatefulWidget {
  final String token;
  const _LiveCameraTab({required this.token});

  @override
  State<_LiveCameraTab> createState() => _LiveCameraTabState();
}

class _LiveCameraTabState extends State<_LiveCameraTab> {
  List<dynamic> _alerts = [];
  bool _isDisposed = false;
  int _alertsFingerprint = 0;

  @override
  void initState() {
    super.initState();
    _fetchAlertsLoop();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }

  Future<void> _fetchAlertsLoop() async {
    while (!_isDisposed) {
      try {
        final alerts = await ApiService.getAlerts(widget.token);

        // Lightweight fingerprint to avoid unnecessary rebuilds.
        // Fingerprint includes length + (id,is_read) pairs.
        var fp = alerts.length;
        for (final a in alerts) {
          fp = (fp * 31) ^ ((a['id'] ?? 0) as int);
          fp = (fp * 31) ^ ((a['is_read'] == true) ? 1 : 0);
        }

        if (mounted && fp != _alertsFingerprint) {
          _alertsFingerprint = fp;
          setState(() => _alerts = alerts);
        }
      } catch (_) {}
      await Future.delayed(const Duration(seconds: 3));
    }
  }

  Future<void> _markRead(int id) async {
    try {
      await ApiService.markAlertRead(widget.token, id);
      if (mounted) {
        setState(() {
          _alerts = _alerts.map((a) {
            if (a['id'] == id) a['is_read'] = true;
            return a;
          }).toList();
        });
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Live Feed',
                    style:
                        TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                const SizedBox(height: 16),
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.black,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Image.network(
                      '${ApiService.baseUrl}/admin/live_camera',
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) =>
                          const Center(
                              child: Text('Camera Feed Offline',
                                  style: TextStyle(color: Colors.white))),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const VerticalDivider(width: 1),
        Expanded(
          flex: 1,
          child: Column(
            children: [
              const ListTile(
                title: Text('Recent Alerts',
                    style: TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 18)),
                leading: Icon(Icons.warning, color: TeslaTheme.late),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: _alerts.length,
                  itemBuilder: (context, index) {
                    final alert = _alerts[index];
                    final isRead = alert['is_read'] == true;

                    final scheme = Theme.of(context).colorScheme;
                    return ListTile(
                      tileColor: isRead
                          ? null
                          : TeslaTheme.error.withValues(alpha: 0.1),
                      leading: Icon(Icons.person_off,
                          color: isRead
                              ? scheme.onSurfaceVariant
                              : TeslaTheme.error),
                      title: Text(alert['message']),
                      subtitle: Text(alert['timestamp']),
                      trailing: isRead
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.check),
                              onPressed: () => _markRead(alert['id']),
                              tooltip: 'Mark as resolved',
                            ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
