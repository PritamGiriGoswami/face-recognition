import 'dart:io' show File;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';

import '../models/attendance_record.dart';
import '../models/attendance_stats.dart';
import '../models/current_user.dart';
import '../services/api_service.dart';
import '../services/attendance_service.dart';
import '../theme/glass_theme.dart';
import '../theme/tesla_theme.dart';

/// User-facing Reports + Monthly Attendance screen.
///
/// Combines three of the advanced attendance features:
/// - Attendance Reports (summary, range-based stats, CSV export from
///   Firestore data).
/// - Monthly Attendance (calendar grid per day: present / late / absent).
/// - Attendance Percentage (this month + overall).
class AttendanceReportsScreen extends StatefulWidget {
  final CurrentUser user;

  const AttendanceReportsScreen({super.key, required this.user});

  @override
  State<AttendanceReportsScreen> createState() =>
      _AttendanceReportsScreenState();
}

class _AttendanceReportsScreenState extends State<AttendanceReportsScreen> {
  int _tab = 0;
  late int _displayYear;
  late int _displayMonth;
  List<AttendanceRecord>? _records;
  bool _loading = true;
  String? _error;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _displayYear = now.year;
    _displayMonth = now.month;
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

  void _shiftMonth(int delta) {
    final current = DateTime(_displayYear, _displayMonth + delta, 1);
    setState(() {
      _displayYear = current.year;
      _displayMonth = current.month;
    });
  }

  Future<void> _exportCsv() async {
    final records = _records;
    if (records == null || records.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No attendance data to export.')),
      );
      return;
    }
    setState(() => _exporting = true);
    try {
      final csv = ApiService.buildUserAttendanceCsv(records);
      final directory = await getApplicationDocumentsDirectory();
      final month = _displayMonth.toString().padLeft(2, '0');
      final file = File(
          '${directory.path}/my_attendance_$_displayYear$month'
          '_${DateTime.now().millisecondsSinceEpoch}.csv');
      await file.writeAsString(csv);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('CSV report saved: ${file.path}')),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Export failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('Attendance Reports',
            style: TextStyle(fontSize: 18)),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Export CSV',
            onPressed: _exporting ? null : _exportCsv,
            icon: _exporting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.download_outlined),
          ),
        ],
      ),
      body: GlassBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
                child: SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(
                        value: 0,
                        icon: Icon(Icons.summarize_outlined),
                        label: Text('Reports')),
                    ButtonSegment(
                        value: 1,
                        icon: Icon(Icons.calendar_month_outlined),
                        label: Text('Monthly')),
                  ],
                  selected: {_tab},
                  onSelectionChanged: (values) =>
                      setState(() => _tab = values.first),
                ),
              ),
              Expanded(
                child: _loading
                    ? ListView(
                        padding: const EdgeInsets.all(16),
                        children: const [
                          SkeletonBox(width: double.infinity, height: 110),
                          SizedBox(height: 12),
                          SkeletonBox(width: double.infinity, height: 110),
                          SizedBox(height: 20),
                          SkeletonBox(width: 180, height: 16),
                          SizedBox(height: 12),
                          SkeletonBox(width: double.infinity, height: 74),
                          SizedBox(height: 12),
                          SkeletonBox(width: double.infinity, height: 74),
                        ],
                      )
                    : _error != null && _records == null
                        ? _buildError()
                        : _tab == 0
                            ? _buildReportsTab()
                            : _buildMonthlyTab(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildError() {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHigh,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.cloud_off_outlined,
                  size: 44, color: TeslaTheme.error),
            ),
            const SizedBox(height: 18),
            Text(
              'Could not load your attendance data.',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: scheme.onSurface, fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(
              _error ?? '',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: scheme.onSurfaceVariant, fontSize: 13),
            ),
            const SizedBox(height: 20),
            TeslaButton(
              isSecondary: true,
              onPressed: _load,
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------
  // Reports tab
  // ---------------------------------------------------------------------

  Widget _buildReportsTab() {
    final scheme = Theme.of(context).colorScheme;
    final records = _records ?? const <AttendanceRecord>[];
    final now = DateTime.now();
    final overall = AttendanceStats.fromRecords(records);
    final monthStats = AttendanceStats.forMonth(records, now.year, now.month);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _SummaryCard(title: 'This Month', stats: monthStats),
        const SizedBox(height: 12),
        _SummaryCard(title: 'Overall', stats: overall, showTotal: true),
        const SizedBox(height: 24),
        const SectionHeader(title: 'Recent Records'),
        const SizedBox(height: 12),
        if (records.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text('No attendance records yet.',
                style: TextStyle(color: scheme.onSurfaceVariant)),
          )
        else
          ...records.take(20).map((r) => _RecentRecordTile(record: r)),
      ],
    );
  }

  // ---------------------------------------------------------------------
  // Monthly tab
  // ---------------------------------------------------------------------

  Widget _buildMonthlyTab() {
    final scheme = Theme.of(context).colorScheme;
    final records = _records ?? const <AttendanceRecord>[];
    final allMonth = AttendanceStats.forMonth(
        records, _displayYear, _displayMonth);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                onPressed: () => _shiftMonth(-1),
                icon: const Icon(Icons.chevron_left),
              ),
              Column(
                children: [
                  Text(
                    DateFormat('MMMM yyyy').format(
                        DateTime(_displayYear, _displayMonth, 1)),
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${allMonth.presentDays} present  •  ${_estimatedAbsent()} absent  •  ${allMonth.presentDays + _estimatedAbsent() == 0 ? 0 : (allMonth.presentDays / (allMonth.presentDays + _estimatedAbsent()) * 100).toStringAsFixed(0)}%',
                    style: TextStyle(
                        color: scheme.primary, fontSize: 12),
                  ),
                ],
              ),
              IconButton(
                onPressed: () => _shiftMonth(1),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
        ),
        Expanded(child: _buildCalendar(records)),
      ],
    );
  }

  int _estimatedAbsent() {
    final now = DateTime.now();
    int absent = 0;
    final daysInMonth = DateTime(_displayYear, _displayMonth + 1, 0).day;
    for (var day = 1; day <= daysInMonth; day++) {
      final date = DateTime(_displayYear, _displayMonth, day);
      if (date.isAfter(DateTime(now.year, now.month, now.day))) continue;
      final wd = date.weekday;
      if (wd == DateTime.saturday || wd == DateTime.sunday) continue;
      final hasRecord = (_records ?? const <AttendanceRecord>[])
          .any((r) => r.isInMonth(_displayYear, _displayMonth) &&
              r.dateTime.day == day);
      if (!hasRecord) absent++;
    }
    return absent;
  }

  Widget _buildCalendar(List<AttendanceRecord> records) {
    final monthRecords = records
        .where((r) => r.isInMonth(_displayYear, _displayMonth))
        .toList();
    final daysInMonth = DateTime(_displayYear, _displayMonth + 1, 0).day;
    final firstWeekday =
        DateTime(_displayYear, _displayMonth, 1).weekday; // Mon=1

    final cells = <Widget>[];
    for (var i = 1; i < firstWeekday; i++) {
      cells.add(const SizedBox.shrink());
    }
    for (var day = 1; day <= daysInMonth; day++) {
      cells.add(_buildDayCell(day, monthRecords));
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: ['M', 'T', 'W', 'T', 'F', 'S', 'S']
                .map((d) => Expanded(
                      child: Center(
                        child: Text(d,
                            style: TextStyle(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                                fontWeight: FontWeight.w600)),
                      ),
                    ))
                .toList(),
          ),
          const SizedBox(height: 8),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: cells,
          ),
          const SizedBox(height: 20),
          _buildLegend(),
        ],
      ),
    );
  }

  Widget _buildDayCell(int day, List<AttendanceRecord> monthRecords) {
    final scheme = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final visitingFuture = DateTime(_displayYear, _displayMonth, day)
        .isAfter(DateTime(now.year, now.month, now.day));
    AttendanceRecord? rec;
    for (final r in monthRecords) {
      if (r.dateTime.day == day) {
        rec = r;
        break;
      }
    }

    Color background;
    Color foreground = scheme.onSurface;
    IconData? icon;
    if (rec != null) {
      background = rec.isLate
          ? TeslaTheme.late.withValues(alpha: 0.16)
          : TeslaTheme.success.withValues(alpha: 0.16);
      foreground = rec.isLate ? TeslaTheme.late : TeslaTheme.successOn;
      icon = rec.isCheckedOut ? Icons.logout : Icons.check;
    } else if (visitingFuture) {
      background = scheme.surfaceContainerHigh.withValues(alpha: 0.5);
      foreground = scheme.onSurfaceVariant;
    } else if (_isWorkday(day)) {
      background = scheme.error.withValues(alpha: 0.10);
      foreground = scheme.error;
    } else {
      background = scheme.surfaceContainerHigh.withValues(alpha: 0.5);
      foreground = scheme.onSurfaceVariant;
    }

    return Padding(
      padding: const EdgeInsets.all(3),
      child: GestureDetector(
        onTap: rec == null ? null : () => _showDayDetail(day, rec!),
        child: Container(
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('$day',
                  style: TextStyle(
                      color: foreground,
                      fontSize: 13,
                      fontWeight: FontWeight.w600)),
              if (icon != null) Icon(icon, size: 12, color: foreground),
            ],
          ),
        ),
      ),
    );
  }

  bool _isWorkday(int day) {
    final wd = DateTime(_displayYear, _displayMonth, day).weekday;
    return wd != DateTime.saturday && wd != DateTime.sunday;
  }

  void _showDayDetail(int day, AttendanceRecord rec) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(rec.dateStr),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _detailLine('Check-in', rec.timeStr),
            _detailLine('Check-out',
                rec.isCheckedOut ? rec.checkOutTime : '--'),
            _detailLine('Status', rec.status),
            _detailLine('Confidence',
                '${(rec.confidence * 100).toStringAsFixed(0)}%'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _detailLine(String label, String value) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: TextStyle(
                  color: scheme.onSurfaceVariant, fontSize: 13)),
          Text(value,
              style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 14,
                  fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }

  Widget _buildLegend() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _legendItem(TeslaTheme.success, 'Present'),
        const SizedBox(width: 12),
        _legendItem(TeslaTheme.late, 'Late'),
        const SizedBox(width: 12),
        _legendItem(TeslaTheme.error, 'Absent'),
      ],
    );
  }

  Widget _legendItem(Color color, String label) {
    return Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.6),
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 4),
        Text(label,
            style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 12)),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final String title;
  final AttendanceStats stats;
  final bool showTotal;

  const _SummaryCard({
    required this.title,
    required this.stats,
    this.showTotal = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final config = GlassConfig.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: config.fill,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: config.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _stat(context, 'Attendance',
                    '${stats.percentage.toStringAsFixed(1)}%',
                    scheme.primary, Icons.percent),
              ),
              Expanded(
                child: _stat(context, 'Present', '${stats.present}',
                    TeslaTheme.success, Icons.check_circle_outline),
              ),
              Expanded(
                child: _stat(context, 'Late', '${stats.late}', TeslaTheme.late,
                    Icons.schedule),
              ),
              Expanded(
                child: _stat(context, 'Absent', '${stats.absent}', TeslaTheme.error,
                    Icons.cancel_outlined),
              ),
              if (showTotal)
                Expanded(
                  child: _stat(context, 'Total', '${stats.total}',
                      scheme.onSurfaceVariant, Icons.calendar_today_outlined),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _stat(
    BuildContext context, String label, String value, Color color, IconData icon) {
  final scheme = Theme.of(context).colorScheme;
  return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(height: 6),
        Text(value,
            style: TextStyle(
                color: color, fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 2),
        Text(label,
            style: TextStyle(
                color: scheme.onSurfaceVariant, fontSize: 11)),
      ],
    );
  }
}

/// A single recent attendance entry shown in the Reports tab.
class _RecentRecordTile extends StatelessWidget {
  final AttendanceRecord record;

  const _RecentRecordTile({required this.record});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final config = GlassConfig.of(context);
    final accent = StatusChip.colorFor(record.status);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: config.fill,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: config.border),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(
                record.isCheckedOut ? Icons.logout : Icons.login,
                color: accent,
                size: 20,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    record.dateStr,
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'In ${record.timeStr}'
                    '${record.isCheckedOut ? '  •  Out ${record.checkOutTime}' : ''}'
                    '${record.isLate ? '  •  Late' : ''}',
                    style: TextStyle(
                        color: scheme.onSurfaceVariant, fontSize: 13),
                  ),
                ],
              ),
            ),
            StatusChip(status: record.status),
          ],
        ),
      ),
    );
  }
}