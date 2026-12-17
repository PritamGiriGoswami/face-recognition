import 'package:cloud_firestore/cloud_firestore.dart';

/// Represents a single attendance document stored in Firestore's
/// `attendances` collection for the logged-in user.
///
/// Supports the check-in / check-out lifecycle:
/// - check-in writes [dateTime], [timeStr], status "Present" and an optional
///   [verificationSnapshotUrl] of the face photo used to verify the check-in.
/// - check-out writes [checkOutTime] and flips [status] to "Checked Out".
class AttendanceRecord {
  final String id;
  final String userId;
  final String? name;
  final String? email;
  final DateTime dateTime;
  final String status;
  final String recognitionResult;
  final double confidence;
  final double? latitude;
  final double? longitude;
  final DateTime? checkOutStamp;
  final String? verificationSnapshotUrl;

  const AttendanceRecord({
    required this.id,
    required this.userId,
    this.name,
    this.email,
    required this.dateTime,
    this.status = 'Present',
    this.recognitionResult = 'Face Matched',
    this.confidence = 0,
    this.latitude,
    this.longitude,
    this.checkOutStamp,
    this.verificationSnapshotUrl,
  });

  String get dateStr =>
      '${dateTime.year.toString().padLeft(4, '0')}-'
      '${dateTime.month.toString().padLeft(2, '0')}-'
      '${dateTime.day.toString().padLeft(2, '0')}';

  String get timeStr =>
      '${dateTime.hour.toString().padLeft(2, '0')}:'
      '${dateTime.minute.toString().padLeft(2, '0')}';

  String get checkOutTime {
    final stamp = checkOutStamp;
    if (stamp == null) return '';
    return '${stamp.hour.toString().padLeft(2, '0')}:'
        '${stamp.minute.toString().padLeft(2, '0')}';
  }

  /// True once the user checked out for the day.
  bool get isCheckedOut =>
      status == 'Checked Out' || checkOutStamp != null;

  /// Considered "Late" when the record is marked as Late in Firestore.
  bool get isLate =>
      status == 'Late' || status == 'Late - Checked Out';

  /// Whether the record falls inside the given month.
  bool isInMonth(int year, int month) =>
      dateTime.year == year && dateTime.month == month;

  factory AttendanceRecord.fromMap(String id, Map<String, dynamic> data) {
    final raw = data['timestamp'] ?? data['check_in_timestamp'];
    DateTime dt = DateTime.now();
    if (raw is Timestamp) {
      dt = raw.toDate();
    } else if (raw is DateTime) {
      dt = raw;
    } else if (raw is String) {
      dt = DateTime.tryParse(raw) ?? DateTime.now();
    }

    final checkOutRaw = data['check_out_timestamp'];
    DateTime? checkOutStamp;
    if (checkOutRaw is Timestamp) {
      checkOutStamp = checkOutRaw.toDate();
    } else if (checkOutRaw is DateTime) {
      checkOutStamp = checkOutRaw;
    } else if (checkOutRaw is String) {
      checkOutStamp = DateTime.tryParse(checkOutRaw);
    }

    return AttendanceRecord(
      id: id,
      userId: (data['userId'] ?? data['user_id'] ?? '').toString(),
      name: data['name']?.toString(),
      email: data['email']?.toString(),
      dateTime: dt,
      status: data['status']?.toString() ?? 'Present',
      recognitionResult:
          data['recognitionResult']?.toString() ?? 'Face Matched',
      confidence: (data['confidence'] as num?)?.toDouble() ?? 0,
      latitude: (data['latitude'] as num?)?.toDouble(),
      longitude: (data['longitude'] as num?)?.toDouble(),
      checkOutStamp: checkOutStamp,
      verificationSnapshotUrl: data['verification_snapshot_url']?.toString(),
    );
  }
}