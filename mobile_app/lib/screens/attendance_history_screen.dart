import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/attendance_record.dart';
import '../models/attendance_stats.dart';
import '../models/current_user.dart';
import '../services/attendance_service.dart';
import '../theme/glass_theme.dart';
import '../theme/tesla_theme.dart';

/// Attendance history for the logged-in user, loaded from Firestore.
///
/// Shows a summary of the selected period, a month filter, and a timeline of
/// daily records with status chips and recognition confidence.
class AttendanceHistoryScreen extends StatefulWidget {
  final CurrentUser user;

  const AttendanceHistoryScreen({super.key, required this.user});

  @override
  State<AttendanceHistoryScreen> createState() =>
      _AttendanceHistoryScreenState();
}

class _AttendanceHistoryScreenState extends State<AttendanceHistoryScreen> {
  List<AttendanceRecord>? _records;
  bool _loading = true;
  String? _error;
  int _selectedMonth = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final records = await AttendanceService.history(widget.user);
      if (!mounted) return;
      setState(() {
        _records = records;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceAll('Exception: ', '');
        _loading = false;
      });
    }
  }

  /// Month options with index 0 = "All". Sorted newest first.
  List<({int index, int year, int month, String label})> get _monthOptions {
    final records = _records ?? const <AttendanceRecord>[];
    final seen = <String>{};
    final options = <({int index, int year, int month, String label})>[];
    for (final r in records) {
      final key = '${r.dateTime.year}-${r.dateTime.month}';
      if (seen.add(key)) {
        options.add((
          index: options.length + 1,
          year: r.dateTime.year,
          month: r.dateTime.month,
          label: DateFormat('MMM yyyy').format(r.dateTime),
        ));
      }
    }
    return options;
  }

  List<AttendanceRecord> get _filtered {
    final records = _records ?? const <AttendanceRecord>[];
    if (_selectedMonth == 0) return records;
    final options = _monthOptions;
    final target = options.where((o) => o.index == _selectedMonth).firstOrNull;
    if (target == null) return records;
    return records
        .where((r) =>
            r.dateTime.year == target.year &&
            r.dateTime.month == target.month)
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('Attendance History'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: _load,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: GlassBackground(
        child: SafeArea(child: _buildBody(context)),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_loading) {
      return ListView(
        padding: const EdgeInsets.all(20),
        children: const [
          SkeletonBox(width: double.infinity, height: 96),
          SizedBox(height: 12),
          SkeletonBox(width: double.infinity, height: 96),
          SizedBox(height: 12),
          SkeletonBox(width: double.infinity, height: 96),
        ],
      );
    }

    if (_error != null && _records == null) {
      return TeslaEmptyState(
        icon: Icons.cloud_off_outlined,
        title: 'Could not load history',
        message: _error,
        action: TeslaButton(
          isSecondary: true,
          onPressed: _load,
          child: const Text('Try Again'),
        ),
      );
    }

    final records = _filtered;
    if (records.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(
              height: MediaQuery.of(context).size.height * 0.6,
              child: TeslaEmptyState(
                icon: Icons.history_outlined,
                title: 'No attendance records yet',
                message:
                    'Mark your attendance with a face scan and it will appear here.',
                action: TeslaButton(
                  isSecondary: true,
                  onPressed: _load,
                  child: const Text('Refresh'),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: _SummaryPanel(allRecords: records),
        ),
        _buildMonthFilter(),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _load,
            color: TeslaTheme.primary,
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              itemCount: records.length + 1,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                if (index == records.length) {
                  return const SizedBox(height: 8);
                }
                return _HistoryCard(record: records[index]);
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMonthFilter() {
    final scheme = Theme.of(context).colorScheme;
    final options = _monthOptions;
    if (options.isEmpty) return const SizedBox.shrink();

    // Keep selection valid if the record set changed.
    if (_selectedMonth > options.length) {
      _selectedMonth = 0;
    }

    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: const Text('All'),
              selected: _selectedMonth == 0,
              onSelected: (_) => setState(() => _selectedMonth = 0),
              showCheckmark: false,
              selectedColor: scheme.primary.withValues(alpha: 0.16),
              labelStyle: TextStyle(
                color: _selectedMonth == 0
                    ? scheme.primary
                    : scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ),
          for (final option in options)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(option.label),
                selected: _selectedMonth == option.index,
                onSelected: (_) =>
                    setState(() => _selectedMonth = option.index),
                showCheckmark: false,
                selectedColor: scheme.primary.withValues(alpha: 0.16),
                labelStyle: TextStyle(
                  color: _selectedMonth == option.index
                      ? scheme.primary
                      : scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SummaryPanel extends StatelessWidget {
  final List<AttendanceRecord> allRecords;

  const _SummaryPanel({required this.allRecords});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final config = GlassConfig.of(context);
    final stats = AttendanceStats.fromRecords(allRecords);
    final pct = stats.percentage;

    Widget tile(String value, String label, Color color, IconData icon) {
      return Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
          decoration: BoxDecoration(
            color: config.fill,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: config.border),
          ),
          child: Column(
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(height: 6),
              Text(
                value,
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  height: 1,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Row(
      children: [
        tile('${pct.toStringAsFixed(0)}%', 'Attendance', scheme.primary,
            Icons.percent),
        const SizedBox(width: 8),
        tile('${stats.present}', 'Present', TeslaTheme.success,
            Icons.check_circle_outline),
        const SizedBox(width: 8),
        tile('${stats.late}', 'Late', TeslaTheme.late, Icons.schedule),
        const SizedBox(width: 8),
        tile('${stats.absent}', 'Absent', TeslaTheme.error,
            Icons.cancel_outlined),
      ],
    );
  }
}

class _HistoryCard extends StatelessWidget {
  final AttendanceRecord record;

  const _HistoryCard({required this.record});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = StatusChip.colorFor(record.status);
    final date = DateFormat('EEE, d MMM yyyy').format(record.dateTime);
    final time = DateFormat('hh:mm a').format(record.dateTime);

    return GlassCard(
      blur: false,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  record.isLate ? Icons.schedule : Icons.check_circle_outline,
                  color: accent,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      date,
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      time,
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              StatusChip(status: record.status),
            ],
          ),
          Divider(height: 22, color: scheme.outlineVariant),
          Row(
            children: [
              Expanded(
                child: _Meta(
                  icon: Icons.login,
                  text: 'In ${record.timeStr}',
                  color: TeslaTheme.success,
                ),
              ),
              if (record.isCheckedOut) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: _Meta(
                    icon: Icons.logout,
                    text: 'Out ${record.checkOutTime}',
                    color: const Color(0xFF60A5FA),
                  ),
                ),
              ],
              if (record.confidence > 0) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: _Meta(
                    icon: Icons.verified_user_outlined,
                    text: '${(record.confidence * 100).toStringAsFixed(0)}% match',
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;

  const _Meta({
    required this.icon,
    required this.text,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
          ),
        ),
      ],
    );
  }
}