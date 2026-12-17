import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/attendance_record.dart';
import '../models/attendance_stats.dart';
import '../models/current_user.dart';
import 'api_service.dart';

/// Face-recognition attendance operations for the signed-in user.
///
/// Every method here re-uses the existing [ApiService] + [FaceMatchService] +
/// Firestore pipeline, and acts as the single source of truth for how a
/// logged-in user marks attendance and views their records.
class AttendanceService {
  /// Resolves the currently signed-in user's Firestore profile.
  ///
  /// Security: returns `null` when there is no authenticated session, so the
  /// attendance screens can block anonymous access.
  static Future<CurrentUser?> currentUser() async {
    if (Firebase.apps.isEmpty) return null;

    final auth = FirebaseAuth.instance;
    final authUser = auth.currentUser;
    final prefs = await SharedPreferences.getInstance();
    final prefEmail = prefs.getString('user_email');

    String? email = authUser?.email;
    if (email == null || email.isEmpty) email = prefEmail?.trim();
    if (email == null || email.isEmpty) return null;

    final db = FirebaseFirestore.instance;
    try {
      final byEmail = await db
          .collection('users')
          .where('email', isEqualTo: email)
          .limit(1)
          .get(const GetOptions(source: Source.serverAndCache))
          .timeout(const Duration(seconds: 4));
      if (byEmail.docs.isNotEmpty) {
        final doc = byEmail.docs.first;
        final data = doc.data();
        return CurrentUser(
          uid: doc.id,
          email: email,
          name: data['name']?.toString() ?? '',
          role: data['role']?.toString() ?? 'user',
        );
      }
    } catch (_) {
      // Fall through to uid-based lookup below.
    }

    if (authUser != null) {
      try {
        final doc = await db
            .collection('users')
            .doc(authUser.uid)
            .get(const GetOptions(source: Source.serverAndCache));
        if (doc.exists) {
          final data = doc.data() ?? {};
          return CurrentUser(
            uid: authUser.uid,
            email: email,
            name: data['name']?.toString() ?? '',
            role: data['role']?.toString() ?? 'user',
          );
        }
      } catch (_) {
        // Best-effort; fall back to uid + email below.
      }
      return CurrentUser(uid: authUser.uid, email: email);
    }

    return null;
  }

  /// Extracts face embeddings from a captured (base64) image.
  /// Returns `null` when no face could be detected.
  static Future<List<double>?> extractFaceEmbeddings(String base64Image) =>
      ApiService.extractFaceEmbeddings(base64Image);

  /// Matches the live face and (on success) automatically marks attendance in
  /// Firestore. Duplicate attendance for the same user on the same day is
  /// prevented inside this call. The [snapshotBase64] photo is uploaded to
  /// Firebase Storage as the attendance verification snapshot (best-effort).
  static Future<Map<String, dynamic>> markAttendance(
          List<double> liveEmbeddings, {String? snapshotBase64}) =>
      ApiService.matchFaceAndMarkAttendance(liveEmbeddings,
          snapshotBase64: snapshotBase64);

  /// Matches the live face and checks the user out for today.
  static Future<Map<String, dynamic>> checkOutByFace(
          List<double> liveEmbeddings) =>
      ApiService.checkOutByFace(liveEmbeddings);

  /// Direct check-out for the signed-in user (no re-match).
  static Future<Map<String, dynamic>> checkOut(CurrentUser user) =>
      ApiService.checkOut(user.uid);

  /// The user's attendance status for today (record or `null`).
  static Future<AttendanceRecord?> todayStatus(CurrentUser user) =>
      ApiService.getTodayAttendanceStatus(user.uid);

  /// Full attendance history for the user (most recent first).
  static Future<List<AttendanceRecord>> history(CurrentUser user) =>
      ApiService.getUserAttendanceHistory(user.uid);

  /// History filtered to a single month.
  static Future<List<AttendanceRecord>> monthlyRecords(
          CurrentUser user, int year, int month) async {
    final all = await history(user);
    return all.where((r) => r.isInMonth(year, month)).toList();
  }

  /// Aggregated stats over the user's whole history.
  static Future<AttendanceStats> overallStats(CurrentUser user) async {
    final all = await history(user);
    return AttendanceStats.fromRecords(all);
  }

  /// Aggregated stats for one month.
  static Future<AttendanceStats> monthlyStats(
      CurrentUser user, int year, int month) async {
    final all = await history(user);
    return AttendanceStats.forMonth(all, year, month);
  }
}