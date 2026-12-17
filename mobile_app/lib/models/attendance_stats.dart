import 'attendance_record.dart';

/// Aggregated attendance statistics computed from a set of [AttendanceRecord]s
/// (used for the attendance-percentage and monthly attendance features).
class AttendanceStats {
  final int total;
  final int present;
  final int late;
  final int absent;

  const AttendanceStats({
    required this.total,
    required this.present,
    required this.late,
    required this.absent,
  });

  /// Present + late days are both considered "present" for percentage
  /// calculation (the student was physically present, late or not).
  int get presentDays => present + late;

  double get percentage =>
      total == 0 ? 0 : (presentDays / total * 100);

  /// Builds stats over [records]. When [expectedDays] is provided (e.g. the
  /// number of working days in a month) the difference is counted as absent.
  static AttendanceStats fromRecords(
    List<AttendanceRecord> records, {
    int? expectedDays,
    List<DateTime>? skewDates,
  }) {
    final present = records.where((r) => !r.isLate).length;
    final late = records.where((r) => r.isLate).length;
    final total = expectedDays ?? records.length;
    final actual = present + late;
    final absent =
        (expectedDays != null) ? (expectedDays - actual).clamp(0, expectedDays) : 0;
    return AttendanceStats(
      total: total,
      present: present,
      late: late,
      absent: absent,
    );
  }

  /// Stats for a single month (year + month). `skewDates` marks the dates that
  /// look like a user forgot to record attendance for that month — computed by
  /// the caller when a real calendar roster is not available.
  factory AttendanceStats.forMonth(
    List<AttendanceRecord> records,
    int year,
    int month,
  ) {
    final inMonth = records.where((r) => r.isInMonth(year, month)).toList();
    final present = inMonth.where((r) => !r.isLate).length;
    final late = inMonth.where((r) => r.isLate).length;
    return AttendanceStats(
      total: inMonth.length,
      present: present,
      late: late,
      absent: 0,
    );
  }
}