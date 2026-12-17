import 'dart:async';
import 'dart:convert';
import 'dart:io' show SocketException, File;
import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'face_match_mobile.dart';

import 'package:http/http.dart' as http;
import '../models/attendance.dart';
import '../models/attendance_record.dart';
import 'local_db_service.dart';

class ApiService {
  static const Duration _requestTimeout = Duration(seconds: 5);
  static const String _configuredBaseUrl =
      String.fromEnvironment('API_BASE_URL');
  static String _customBaseUrl = '';

  static String get customBaseUrl => _customBaseUrl;

  static void setCustomBaseUrl(String url) {
    _customBaseUrl = _normalizeBaseUrl(url);
  }

  static String _normalizeBaseUrl(String url) {
    url = url.trim();
    if (url.isNotEmpty) {
      if (!url.startsWith('http://') && !url.startsWith('https://')) {
        url = 'http://$url';
      }
      if (!url.endsWith('/api')) {
        if (url.endsWith('/')) {
          url = '${url}api';
        } else {
          url = '$url/api';
        }
      }
    }
    return url;
  }

  static Future<void> _savePushToken(String email) async {
    try {
      await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null || token.isEmpty) return;

      final users = await FirebaseFirestore.instance
          .collection('users')
          .where('email', isEqualTo: email)
          .limit(1)
          .get();
      for (final doc in users.docs) {
        await doc.reference.update({'fcm_token': token});
        return;
      }
    } catch (_) {
      // Push registration is best-effort and must not block authentication.
    }
  }

  static String get baseUrl {
    if (_customBaseUrl.isNotEmpty) return _customBaseUrl;
    if (_configuredBaseUrl.isNotEmpty) return _configuredBaseUrl;
    return 'https://loose-years-relax.loca.lt/api';
  }

  static Future<http.Response> _send(Future<http.Response> request) async {
    try {
      return await request.timeout(_requestTimeout);
    } on TimeoutException {
      throw Exception(
        _connectionMessage('Server not responding (timeout).'),
      );
    } on http.ClientException catch (e) {
      throw Exception(
        '${_connectionMessage('Cannot connect to backend server.')} ${e.message}',
      );
    } on SocketException catch (e) {
      throw Exception(
        '${_connectionMessage('Cannot reach backend server.')} ${e.message}',
      );
    } catch (e) {
      throw Exception(
        '${_connectionMessage('Cannot connect to backend server.')} $e',
      );
    }
  }

  static String _connectionMessage(String prefix) {
    if (baseUrl.contains('10.0.2.2')) {
      return '$prefix\n\n10.0.2.2 works only on Android emulator.\nOn a real phone:\n1. Find your computer IP (ipconfig on Windows, ifconfig on Mac/Linux)\n2. Tap Server Settings and enter YOUR_IP:8000\n3. Example: 192.168.1.100:8000';
    }
    return '$prefix\nCheck backend URL/IP ($baseUrl) and make sure the server is running.\nRun: python run_backend.py on the server machine.';
  }

  /// Test backend connectivity by calling the health endpoint.
  /// Returns null on success, or an error message string on failure.
  static Future<String?> testConnection() async {
    try {
      final response = await _send(http.get(
        Uri.parse('$baseUrl/health'),
      ));
      if (response.statusCode == 200) {
        return null; // connected
      }
      return 'Server returned status ${response.statusCode}';
    } catch (e) {
      return e.toString().replaceAll('Exception:', '').trim();
    }
  }

  static String _errorMessage(http.Response response, String fallback) {
    try {
      final body = jsonDecode(response.body);
      if (body is Map<String, dynamic> && body['detail'] != null) {
        return body['detail'].toString();
      }
    } catch (_) {
      // Some server errors are plain text/HTML, not JSON.
    }
    return '$fallback (${response.statusCode})';
  }

// ... (in the ApiService class)

  static String _hashPassword(String password) {
    var bytes = utf8.encode(password);
    var digest = sha256.convert(bytes);
    return digest.toString();
  }

  static Future<Map<String, dynamic>> loginUser(
      String email, String password) async {
    // 1) Validate the credentials against the Firebase Authentication account
    //    created during Sign Up. Legacy Firestore-only accounts (no Auth
    //    account) fall back to the Firestore password_hash check in step 2.
    var authVerified = false;
    try {
      if (email.contains('@')) {
        await FirebaseAuth.instance
            .signInWithEmailAndPassword(email: email, password: password);
        authVerified = true;
      }
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'user-not-found':
          authVerified = false;
          break;
        case 'wrong-password':
          throw Exception('Invalid password.');
        case 'invalid-email':
          throw Exception('Invalid email address.');
        case 'network-request-failed':
          throw Exception(
              'Network error. Check your internet connection and try again.');
        case 'too-many-requests':
          throw Exception(
              'Too many requests. Please wait a few minutes and try again.');
        default:
          throw Exception('Sign in failed: ${e.message ?? e.code}');
      }
    }

    // 2) Resolve the profile (role + token) from Firestore, as before.
    try {
      // Query admins collection
      final adminSnapshot = await FirebaseFirestore.instance
          .collection('admins')
          .where('email', isEqualTo: email)
          .get(const GetOptions(source: Source.serverAndCache))
          .timeout(const Duration(seconds: 2));

      if (adminSnapshot.docs.isNotEmpty) {
        final data = adminSnapshot.docs.first.data();
        if (authVerified || data['password_hash'] == _hashPassword(password)) {
          unawaited(_savePushToken(email));
          return {
            'role': 'admin',
            'email': email,
            'token': 'admin_token_${adminSnapshot.docs.first.id}'
          };
        } else {
          throw Exception('Invalid password.');
        }
      }

      // Query users collection for teachers
      final userSnapshot = await FirebaseFirestore.instance
          .collection('users')
          .where('email', isEqualTo: email)
          .get(const GetOptions(source: Source.serverAndCache))
          .timeout(const Duration(seconds: 2));

      if (userSnapshot.docs.isNotEmpty) {
        final data = userSnapshot.docs.first.data();
        if (authVerified || data['password_hash'] == _hashPassword(password)) {
          final role = data['role']?.toString() ?? 'user';
          unawaited(_savePushToken(email));
          return {
            'role': role,
            'email': email,
            'name': data['name'],
            'user_id': userSnapshot.docs.first.id,
          };
        } else {
          throw Exception('Invalid password.');
        }
      }

      throw Exception('User not found.');
    } catch (e) {
      throw Exception('Login failed: $e');
    }
  }

  /// Verifies that the role selected on the login screen matches the
  /// authoritative role stored in Firestore.
  ///
  /// The selected role is a UI convenience only and is NEVER trusted for
  /// authorization. Returns an error message when the selection does not
  /// match the real role, or `null` when it does.
  static String? roleVerificationError(String actualRole, String selectedRole) {
    if (selectedRole == 'admin') {
      if (actualRole != 'admin') {
        return 'This account does not have Admin access.';
      }
      return null;
    }
    if (actualRole == 'admin') {
      return 'This account has Admin access. '
          'Please sign in using the ADMIN option.';
    }
    return null;
  }

  static Future<Map<String, dynamic>> register(
    String name,
    String email,
    String base64Image, {
    String? className,
    String? department,
    String password = '',
  }) async {
    try {
      final embeddings = await extractFaceEmbeddings(base64Image);
      if (embeddings == null) throw Exception('No face detected in the image.');

      // Create the Firebase Authentication account with the user's actual
      // password FIRST, so Sign In and Forgot Password use the same account.
      // If this fails, registration aborts (no partially-created user).
      try {
        await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
      } on FirebaseAuthException catch (e) {
        switch (e.code) {
          case 'email-already-in-use':
            throw Exception(
                'An account with this email already exists. Please sign in instead.');
          case 'weak-password':
            throw Exception('Password should be at least 6 characters.');
          case 'invalid-email':
            throw Exception('Invalid email address.');
          default:
            throw Exception('Account creation failed: ${e.message ?? e.code}');
        }
      }

      final docRef = FirebaseFirestore.instance.collection('users').doc();
      await docRef.set({
        'name': name,
        'email': email,
        'password_hash': _hashPassword(password),
        'role': 'user',
        'class_name': className ?? '',
        'department': department ?? '',
        'embeddings': embeddings,
        'registered_at': FieldValue.serverTimestamp(),
      });
      unawaited(_savePushToken(email));

      return {
        'name': name,
        'id': docRef.id,
        'message': 'Registered successfully in Firebase.'
      };
    } catch (e) {
      throw Exception('Registration failed: $e');
    }
  }

  /// Decodes a base64 image, saves it to a temp file and extracts the face
  /// embedding. Returns `null` when no face could be detected.
  static Future<List<double>?> extractFaceEmbeddings(String base64Image) async {
    final String base64Str =
        base64Image.contains(',') ? base64Image.split(',').last : base64Image;
    final bytes = base64Decode(base64Str);
    final tempDir = await getTemporaryDirectory();
    final file = File('${tempDir.path}/temp_face_scan.jpg');
    await file.writeAsBytes(bytes);
    return FaceMatchService.getEmbeddings(file).timeout(
      const Duration(seconds: 4),
      onTimeout: () => throw Exception('Face match service timed out.'),
    );
  }

  static String _formatDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  static String _formatTime(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:'
      '${d.minute.toString().padLeft(2, '0')}';

  static String _yyyymmdd(DateTime d) => '${d.year.toString().padLeft(4, '0')}'
      '${d.month.toString().padLeft(2, '0')}'
      '${d.day.toString().padLeft(2, '0')}';

  static String _firestoreError(FirebaseException e, String fallback) {
    switch (e.code) {
      case 'permission-denied':
        return 'You do not have permission to access this data.';
      case 'unavailable':
      case 'network-error':
        return 'Firebase is unreachable. Check your internet connection and try again.';
      default:
        return '$fallback (${e.message ?? e.code})';
    }
  }

  /// Matches a live face embedding against all registered faces and marks
  /// attendance in Firestore when a match is found.
  ///
  /// - Duplicate prevention: one attendance record per user per day, enforced
  ///   by a deterministic document id (`{userId}_{yyyyMMdd}`).
  /// - The record stores: userId, name, email, date, time, status,
  ///   recognitionResult and confidence.
  static Future<Map<String, dynamic>> matchFaceAndMarkAttendance(
    List<double> liveEmbeddings, {
    double? latitude,
    double? longitude,
    String? snapshotBase64,
    bool livenessVerified = false,
  }) async {
    try {
      final usersSnapshot = await FirebaseFirestore.instance
          .collection('users')
          .get(const GetOptions(source: Source.serverAndCache))
          .timeout(
            const Duration(seconds: 5),
            onTimeout: () => throw Exception('Database fetch timed out.'),
          );
      if (usersSnapshot.docs.isEmpty) {
        throw Exception('No registered users found in database.');
      }

      double bestScore = 0.0;
      String? bestUserId;
      Map<String, dynamic>? bestUserData;

      for (var doc in usersSnapshot.docs) {
        final data = doc.data();
        if (data['embeddings'] != null) {
          List<double> refEmbeddings = List<double>.from(data['embeddings']);
          double score =
              FaceMatchService.compareFaces(refEmbeddings, liveEmbeddings);
          if (score > bestScore) {
            bestScore = score;
            bestUserId = doc.id;
            bestUserData = data;
          }
        }
      }

      // Threshold for MobileFaceNet is typically around 0.8
      if (bestScore <= 0.8 || bestUserId == null) {
        throw Exception(
            'Face not recognized. Best match score: ${bestScore.toStringAsFixed(2)}');
      }

      final now = DateTime.now();
      final dateStr = _formatDate(now);
      final timeStr = _formatTime(now);
      final docId = '${bestUserId}_${_yyyymmdd(now)}';
      final name = bestUserData?['name']?.toString() ?? 'Unknown';
      final email = bestUserData?['email']?.toString() ?? '';

      final docRef =
          FirebaseFirestore.instance.collection('attendances').doc(docId);
      final existingDoc = await docRef
          .get(const GetOptions(source: Source.serverAndCache))
          .timeout(const Duration(seconds: 5));
      if (existingDoc.exists) {
        final existing =
            AttendanceRecord.fromMap(existingDoc.id, existingDoc.data() ?? {});
        return {
          'alreadyMarked': true,
          'message': 'Attendance already marked today at ${existing.timeStr}.',
          'user': name,
          'user_id': bestUserId,
          'userId': bestUserId,
          'name': name,
          'email': email,
          'confidence': bestScore,
          'date': existing.dateStr,
          'time': existing.timeStr,
          'check_out_time': existing.checkOutTime,
          'status': existing.status,
          'recognitionResult': existing.recognitionResult,
        };
      }

      // Best-effort upload of the face photo used for verification so the
      // attendance record has a cloud verification snapshot.
      String? snapshotUrl;
      if (snapshotBase64 != null && snapshotBase64.isNotEmpty) {
        try {
          snapshotUrl = await _uploadSnapshot(
              snapshotBase64, 'attendance_snapshots/$docId.jpg');
        } catch (_) {
          snapshotUrl = null; // Never block check-in on snapshot failure.
        }
      }

      await docRef.set({
        'userId': bestUserId,
        'user_id': bestUserId, // legacy key used by the admin panel
        'name': name,
        'email': email,
        'date': dateStr,
        'time': timeStr,
        'status': 'Present',
        'recognitionResult': 'Face Matched',
        'confidence': bestScore,
        'timestamp': FieldValue.serverTimestamp(),
        'check_in_timestamp': now.toUtc(),
        'check_in_time': timeStr,
        if (snapshotUrl != null) 'verification_snapshot_url': snapshotUrl,
        if (latitude != null) 'latitude': latitude,
        if (longitude != null) 'longitude': longitude,
        'liveness_verified': livenessVerified,
      });

      // In-app notification so the user's Notifications feed reflects the
      // check-in immediately (never blocks the check-in result).
      unawaited(_createNotification(
        userId: bestUserId,
        title: 'Attendance Marked',
        body: 'Checked in at $timeStr on $dateStr.',
        type: 'checkin',
      ));

      return {
        'alreadyMarked': false,
        'message': 'Check-in successful',
        'user': name,
        'user_id': bestUserId,
        'userId': bestUserId,
        'name': name,
        'email': email,
        'confidence': bestScore,
        'date': dateStr,
        'time': timeStr,
        'status': 'Present',
        'recognitionResult': 'Face Matched',
      };
    } catch (e) {
      throw Exception('Check-in failed: $e');
    }
  }

  /// Marks the user's attendance for today as checked out. The face is matched
  /// first so check-out is tied to the same verified identity as check-in.
  static Future<Map<String, dynamic>> checkOutByFace(
    List<double> liveEmbeddings, {
    String? snapshotBase64,
  }) async {
    try {
      final usersSnapshot = await FirebaseFirestore.instance
          .collection('users')
          .get(const GetOptions(source: Source.serverAndCache))
          .timeout(
            const Duration(seconds: 5),
            onTimeout: () => throw Exception('Database fetch timed out.'),
          );
      if (usersSnapshot.docs.isEmpty) {
        throw Exception('No registered users found in database.');
      }

      double bestScore = 0.0;
      String? bestUserId;
      Map<String, dynamic>? bestUserData;
      for (var doc in usersSnapshot.docs) {
        final data = doc.data();
        if (data['embeddings'] != null) {
          final refEmbeddings = List<double>.from(data['embeddings']);
          final score =
              FaceMatchService.compareFaces(refEmbeddings, liveEmbeddings);
          if (score > bestScore) {
            bestScore = score;
            bestUserId = doc.id;
            bestUserData = data;
          }
        }
      }

      if (bestScore <= 0.8 || bestUserId == null) {
        throw Exception(
            'Face not recognized. Best match score: ${bestScore.toStringAsFixed(2)}');
      }

      final now = DateTime.now();
      final docId = '${bestUserId}_${_yyyymmdd(now)}';
      final docRef =
          FirebaseFirestore.instance.collection('attendances').doc(docId);
      final existingDoc = await docRef
          .get(const GetOptions(source: Source.serverAndCache))
          .timeout(const Duration(seconds: 5));
      if (!existingDoc.exists) {
        throw Exception('No check-in found for today. Please mark attendance '
            'first before checking out.');
      }
      if (existingDoc.data()?['check_out_time'] != null) {
        throw Exception('You have already checked out today.');
      }

      final checkOutTime = _formatTime(now);
      await docRef.update({
        'status': 'Checked Out',
        'check_out_time': checkOutTime,
        'check_out_timestamp': now.toUtc(),
      });

      unawaited(_createNotification(
        userId: bestUserId,
        title: 'Checked Out',
        body: 'Checked out at $checkOutTime.',
        type: 'checkout',
      ));

      return {
        'message': 'Check-out successful at $checkOutTime',
        'name': bestUserData?['name']?.toString() ?? 'Unknown',
        'user_id': bestUserId,
        'userId': bestUserId,
        'date': _formatDate(now),
        'time': checkOutTime,
        'status': 'Checked Out',
        'confidence': bestScore,
      };
    } catch (e) {
      throw Exception('Check-out failed: $e');
    }
  }

  /// Direct check-out by Firestore user id (no face re-match). Used by
  /// convenience flows where identity was already established.
  static Future<Map<String, dynamic>> checkOut(String userId) async {
    try {
      final now = DateTime.now();
      final docId = '${userId}_${_yyyymmdd(now)}';
      final docRef =
          FirebaseFirestore.instance.collection('attendances').doc(docId);
      final existingDoc = await docRef
          .get(const GetOptions(source: Source.serverAndCache))
          .timeout(const Duration(seconds: 5));
      if (!existingDoc.exists) {
        throw Exception('No check-in found for today.');
      }
      if (existingDoc.data()?['check_out_time'] != null) {
        throw Exception('You have already checked out today.');
      }

      final checkOutTime = _formatTime(now);
      await docRef.update({
        'status': 'Checked Out',
        'check_out_time': checkOutTime,
        'check_out_timestamp': now.toUtc(),
      });

      unawaited(_createNotification(
        userId: userId,
        title: 'Checked Out',
        body: 'Checked out at $checkOutTime.',
        type: 'checkout',
      ));

      return {'message': 'Check-out successful at $checkOutTime'};
    } catch (e) {
      throw Exception('Check-out failed: $e');
    }
  }

  /// Uploads a base64-encoded JPG to Firebase Storage under [path] and returns
  /// the download URL. Throws on failure so callers can decide how to handle.
  static Future<String> _uploadSnapshot(String base64Image, String path) async {
    final base64Str =
        base64Image.contains(',') ? base64Image.split(',').last : base64Image;
    final bytes = base64Decode(base64Str);
    final ref = FirebaseStorage.instance.ref().child(path);
    await ref.putData(bytes, SettableMetadata(contentType: 'image/jpeg'));
    return ref.getDownloadURL();
  }

  static Future<Map<String, dynamic>> checkIn(
    String base64Image, {
    double? latitude,
    double? longitude,
    bool livenessVerified = false,
  }) async {
    try {
      final embeddings = await extractFaceEmbeddings(base64Image);
      if (embeddings == null) {
        throw Exception('No face detected in the image.');
      }
      return await matchFaceAndMarkAttendance(embeddings,
          latitude: latitude,
          longitude: longitude,
          snapshotBase64: base64Image,
          livenessVerified: livenessVerified);
    } catch (e) {
      throw Exception('Check-in failed: $e');
    }
  }

  /// Returns today's attendance record for a user, or `null` when the user
  /// has not marked attendance today.
  static Future<AttendanceRecord?> getTodayAttendanceStatus(
      String userId) async {
    try {
      final now = DateTime.now();
      final docId = '${userId}_${_yyyymmdd(now)}';

      final docSnap = await FirebaseFirestore.instance
          .collection('attendances')
          .doc(docId)
          .get(const GetOptions(source: Source.serverAndCache));

      if (docSnap.exists) {
        return AttendanceRecord.fromMap(docSnap.id, docSnap.data() ?? {});
      }

      // Fallback: cover legacy records written with a random document id.
      final recent = await FirebaseFirestore.instance
          .collection('attendances')
          .where('user_id', isEqualTo: userId)
          .limit(20)
          .get(const GetOptions(source: Source.serverAndCache));
      for (final doc in recent.docs) {
        final rec = AttendanceRecord.fromMap(doc.id, doc.data());
        if (rec.dateStr == _formatDate(now)) return rec;
      }
      return null;
    } on FirebaseException catch (e) {
      throw Exception(_firestoreError(e, 'Failed to load today status.'));
    } catch (e) {
      throw Exception('Failed to load today status: $e');
    }
  }

  /// Loads the attendance history for a user from Firestore (most recent
  /// first). Sorted in Dart to avoid requiring a composite Firestore index.
  static Future<List<AttendanceRecord>> getUserAttendanceHistory(
      String userId) async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('attendances')
          .where('user_id', isEqualTo: userId)
          .limit(200)
          .get(const GetOptions(source: Source.serverAndCache));

      final records = snapshot.docs
          .map((doc) => AttendanceRecord.fromMap(doc.id, doc.data()))
          .toList();
      records.sort((a, b) => b.dateTime.compareTo(a.dateTime));
      return records;
    } on FirebaseException catch (e) {
      throw Exception(_firestoreError(e, 'Failed to load attendance history.'));
    } catch (e) {
      throw Exception('Failed to load attendance history: $e');
    }
  }

  // New method that attempts online check‑in and falls back to local storage
  static Future<Map<String, dynamic>> submitAttendanceOffline(
    String userId,
    String base64Image, {
    double? latitude,
    double? longitude,
  }) async {
    try {
      // Try online first
      final result =
          await checkIn(base64Image, latitude: latitude, longitude: longitude);
      // If successful, also store locally as synced for consistency
      final attendance = Attendance(
        userId: userId,
        base64Image: base64Image,
        timestamp: DateTime.now(),
        latitude: latitude,
        longitude: longitude,
        synced: true,
      );
      await LocalDbService().insertAttendance(attendance);
      return result;
    } catch (e) {
      // On any failure, store locally as pending
      final attendance = Attendance(
        userId: userId,
        base64Image: base64Image,
        timestamp: DateTime.now(),
        latitude: latitude,
        longitude: longitude,
        synced: false,
      );
      await LocalDbService().insertAttendance(attendance);
      return {'message': 'Saved offline'};
    }
  }

  /// Submit attendance via QR code (userId from QR) and optional geo-fence.
  static Future<Map<String, dynamic>> submitAttendanceViaQr(
    String userId, {
    double? latitude,
    double? longitude,
  }) async {
    final response = await _send(http.post(
      Uri.parse('$baseUrl/check_in_qr'),
      headers: {
        'Content-Type': 'application/json',
        'Bypass-Tunnel-Reminder': 'true'
      },
      body: jsonEncode({
        'user_id': userId,
        if (latitude != null) 'latitude': latitude,
        if (longitude != null) 'longitude': longitude,
      }),
    ));
    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception(_errorMessage(response, 'QR check-in failed'));
    }
  }

  static Map<String, String> _adminHeaders(String token) => {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };

  static Uri _apiUri(String path, [Map<String, String>? query]) {
    final uri = Uri.parse('$baseUrl$path');
    if (query == null || query.isEmpty) return uri;
    return uri.replace(queryParameters: query);
  }

  static Future<Map<String, dynamic>> adminLogin(
      String email, String password) async {
    final response = await _send(http.post(
      Uri.parse('$baseUrl/admin/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'email': email,
        'password': password,
      }),
    ));
    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception(_errorMessage(response, 'Login failed'));
    }
  }

  static Future<void> adminLogout(String token) async {
    await _send(http.post(
      Uri.parse('$baseUrl/admin/logout'),
      headers: _adminHeaders(token),
    ));
  }

  static Future<Map<String, dynamic>> getAdminStats(
    String token, {
    Map<String, String>? filters,
  }) async {
    try {
      final db = FirebaseFirestore.instance;
      final now = DateTime.now();
      final startOfDay = DateTime(now.year, now.month, now.day);

      final results = await Future.wait([
        db.collection('users').get(),
        db.collection('attendances').get(),
        db
            .collection('attendances')
            .where('timestamp', isGreaterThanOrEqualTo: startOfDay)
            .get(),
      ]).timeout(const Duration(seconds: 15));

      final usersSnap = results[0];
      final attSnap = results[1];
      final todayAttSnap = results[2];

      return {
        'total_users': usersSnap.docs.length,
        'today_present': todayAttSnap.docs.length,
        'today_absent': (usersSnap.docs.length - todayAttSnap.docs.length)
            .clamp(0, 1 << 31)
            .toInt(),
        'late_arrivals': 0,
        'currently_checked_in': todayAttSnap.docs.length,
        'total_attendance_records': attSnap.docs.length,
      };
    } catch (e) {
      throw Exception('Failed to load admin stats: $e');
    }
  }

  static Future<List<dynamic>> getAttendance(
    String token, {
    Map<String, String>? filters,
  }) async {
    try {
      final db = FirebaseFirestore.instance;
      Query<Map<String, dynamic>> query = db.collection('attendances');
      final startDate = filters?['start_date'];
      final endDate = filters?['end_date'];

      if (startDate != null && startDate.isNotEmpty) {
        final start = DateTime.tryParse(startDate);
        if (start != null) {
          query = query.where('timestamp',
              isGreaterThanOrEqualTo: Timestamp.fromDate(start));
        }
      }
      if (endDate != null && endDate.isNotEmpty) {
        final end = DateTime.tryParse(endDate);
        if (end != null) {
          query = query.where(
            'timestamp',
            isLessThanOrEqualTo: Timestamp.fromDate(
                DateTime(end.year, end.month, end.day, 23, 59, 59)),
          );
        }
      }

      final snapshot = await query
          .orderBy('timestamp', descending: true)
          .limit(100)
          .get()
          .timeout(const Duration(seconds: 15));

      final statusFilter = filters?['status_filter'];
      final lateAfter = filters?['late_after'] ?? '09:15';
      final lateAfterParts = lateAfter.split(':');
      final lateAfterMinutes = (int.tryParse(lateAfterParts[0]) ?? 9) * 60 +
          (int.tryParse(lateAfterParts[1]) ?? 15);

      final records = snapshot.docs.map((doc) {
        final data = doc.data();
        final ts = data['timestamp'] as Timestamp?;
        final date = ts != null ? ts.toDate() : DateTime.now();
        final inTime = data['check_in_time']?.toString() ??
            data['time']?.toString() ??
            '--';
        final inParts = inTime.split(':');
        final inMinutes = (int.tryParse(inParts.first.trim()) ?? 0) * 60 +
            (int.tryParse(inParts.length > 1 ? inParts[1].trim() : '0') ?? 0);
        final isLate = inTime != '--' && inMinutes > lateAfterMinutes;
        final outTime = data['check_out_time']?.toString() ?? '--';
        final status = data['status']?.toString() ?? 'Present';
        return {
          'id': doc.id,
          'user_id': data['user_id'] ?? '',
          'name': data['name'] ?? 'Unknown',
          'date':
              '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}',
          'check_in_time': inTime,
          'check_out_time': outTime,
          'status': status,
          'is_late': isLate || status == 'Late',
          'class_name': data['class_name'] ?? '--',
          'department': data['department'] ?? '--',
          'verification_snapshot_url':
              data['verification_snapshot_url']?.toString(),
        };
      }).toList();

      if (statusFilter != null && statusFilter.isNotEmpty) {
        return records.where((r) => r['status'] == statusFilter).toList();
      }
      return records;
    } catch (e) {
      throw Exception('Failed to load attendance: $e');
    }
  }

  static Future<List<dynamic>> getUsers(String token) async {
    try {
      final snapshot =
          await FirebaseFirestore.instance.collection('users').get();
      return snapshot.docs.map((doc) {
        final data = doc.data();
        final registered = data['registered_at'];
        String created = '';
        if (registered is Timestamp) {
          final dt = registered.toDate();
          created = '${dt.year.toString().padLeft(4, '0')}-'
              '${dt.month.toString().padLeft(2, '0')}-'
              '${dt.day.toString().padLeft(2, '0')}';
        }
        return {
          'id': doc.id,
          'name': data['name'] ?? 'Unknown',
          'email': data['email'] ?? '',
          'class_name': data['class_name'] ?? '--',
          'department': data['department'] ?? '--',
          'role': data['role']?.toString() ?? 'user',
          'is_active': data['is_active'] ?? true,
          'face_image_base64': data['face_image_base64'],
          'created_at': created,
        };
      }).toList();
    } catch (e) {
      throw Exception('Failed to load users: $e');
    }
  }

  static Future<Map<String, dynamic>> updateUser(
    String token,
    String userId,
    String name,
    String email, {
    String? className,
    String? department,
    String? role,
    bool? isActive,
  }) async {
    try {
      final body = {
        'name': name,
        'email': email,
        if (className != null) 'class_name': className,
        if (department != null) 'department': department,
        if (role != null) 'role': role,
        if (isActive != null) 'is_active': isActive,
      };
      await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .update(body);
      return {'message': 'User updated successfully'};
    } catch (e) {
      throw Exception('Update failed: $e');
    }
  }

  static Future<Map<String, dynamic>> setUserActive(
      String token, Map<String, dynamic> user, bool isActive) async {
    return updateUser(
      token,
      user['id'],
      user['name'] ?? '',
      user['email'] ?? '',
      className: user['class_name'],
      department: user['department'],
      isActive: isActive,
    );
  }

  static Future<http.Response> downloadAttendanceReport(
    String token,
    String format, {
    Map<String, String>? filters,
  }) {
    return _send(http.get(
      _apiUri('/reports/attendance.$format', filters),
      headers: _adminHeaders(token),
    ));
  }

  static Future<void> deleteUser(String token, String userId) async {
    try {
      await FirebaseFirestore.instance.collection('users').doc(userId).delete();
    } catch (e) {
      throw Exception('Delete failed: $e');
    }
  }

  static Future<Map<String, dynamic>> getSettings(String token) async {
    final response = await _send(http.get(
      Uri.parse('$baseUrl/admin/settings'),
      headers: _adminHeaders(token),
    ));
    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception(_errorMessage(response, 'Failed to load settings'));
    }
  }

  static Future<Map<String, dynamic>> updateSettings(
      String token, Map<String, dynamic> settings) async {
    final response = await _send(http.put(
      Uri.parse('$baseUrl/admin/settings'),
      headers: _adminHeaders(token),
      body: jsonEncode(settings),
    ));
    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception(_errorMessage(response, 'Failed to update settings'));
    }
  }

  static Future<Map<String, dynamic>> getStudentDashboard(String email) async {
    final response = await _send(http.get(
      Uri.parse('$baseUrl/dashboard?email=${Uri.encodeComponent(email)}'),
      headers: {'Content-Type': 'application/json'},
    ));
    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception(_errorMessage(response, 'Failed to load dashboard'));
    }
  }

  static Future<List<dynamic>> getClasses(String token) async {
    final response = await _send(http.get(
      Uri.parse('$baseUrl/classes'),
      headers: _adminHeaders(token),
    ));
    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception(_errorMessage(response, 'Failed to load classes'));
    }
  }

  static Future<Map<String, dynamic>> createClass(
      String token, String name) async {
    final response = await _send(http.post(
      Uri.parse('$baseUrl/classes'),
      headers: _adminHeaders(token),
      body: jsonEncode({'name': name}),
    ));
    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception(_errorMessage(response, 'Failed to create class'));
    }
  }

  static Future<void> deleteClass(String token, int id) async {
    final response = await _send(http.delete(
      Uri.parse('$baseUrl/classes/$id'),
      headers: _adminHeaders(token),
    ));
    if (response.statusCode != 200) {
      throw Exception(_errorMessage(response, 'Failed to delete class'));
    }
  }

  static Future<List<dynamic>> getDepartments(String token) async {
    final response = await _send(http.get(
      Uri.parse('$baseUrl/departments'),
      headers: _adminHeaders(token),
    ));
    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception(_errorMessage(response, 'Failed to load departments'));
    }
  }

  static Future<Map<String, dynamic>> createDepartment(
      String token, String name) async {
    final response = await _send(http.post(
      Uri.parse('$baseUrl/departments'),
      headers: _adminHeaders(token),
      body: jsonEncode({'name': name}),
    ));
    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception(_errorMessage(response, 'Failed to create department'));
    }
  }

  static Future<void> deleteDepartment(String token, int id) async {
    final response = await _send(http.delete(
      Uri.parse('$baseUrl/departments/$id'),
      headers: _adminHeaders(token),
    ));
    if (response.statusCode != 200) {
      throw Exception(_errorMessage(response, 'Failed to delete department'));
    }
  }

  static Future<List<dynamic>> getDevices(String token) async {
    final response = await _send(http.get(
      Uri.parse('$baseUrl/devices'),
      headers: _adminHeaders(token),
    ));
    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception(_errorMessage(response, 'Failed to load devices'));
    }
  }

  static Future<void> performDeviceAction(
      String token, String deviceId, String action) async {
    final response = await _send(http.post(
      Uri.parse('$baseUrl/devices/$deviceId/action'),
      headers: _adminHeaders(token),
      body: jsonEncode({'action': action}),
    ));
    if (response.statusCode != 200) {
      throw Exception(
          _errorMessage(response, 'Failed to perform device action'));
    }
  }

  static Future<List<dynamic>> getAlerts(String token) async {
    final response = await _send(http.get(
      Uri.parse('$baseUrl/admin/alerts'),
      headers: _adminHeaders(token),
    ));
    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception(_errorMessage(response, 'Failed to load alerts'));
    }
  }

  static Future<void> markAlertRead(String token, int alertId) async {
    final response = await _send(http.post(
      Uri.parse('$baseUrl/admin/alerts/$alertId/read'),
      headers: _adminHeaders(token),
    ));
    if (response.statusCode != 200) {
      throw Exception(_errorMessage(response, 'Failed to mark alert as read'));
    }
  }

  // ---------------------------------------------------------------------
  // Roles
  // ---------------------------------------------------------------------

  /// Returns true when [email] belongs to a verified administrator (entry in
  /// the `admins` collection or a `users` document with role == 'admin').
  /// Used as a service-layer authorization gate for admin-only operations.
  static Future<bool> isAdminEmail(String email) async {
    if (email.isEmpty) return false;
    try {
      final adminSnapshot = await FirebaseFirestore.instance
          .collection('admins')
          .where('email', isEqualTo: email)
          .limit(1)
          .get(const GetOptions(source: Source.serverAndCache))
          .timeout(const Duration(seconds: 3));
      if (adminSnapshot.docs.isNotEmpty) return true;

      final userSnapshot = await FirebaseFirestore.instance
          .collection('users')
          .where('email', isEqualTo: email)
          .limit(1)
          .get(const GetOptions(source: Source.serverAndCache))
          .timeout(const Duration(seconds: 3));
      return userSnapshot.docs.isNotEmpty &&
          userSnapshot.docs.first.data()['role'] == 'admin';
    } catch (_) {
      return false;
    }
  }

  // ---------------------------------------------------------------------
  // Notifications (in-app, Firestore-backed)
  // ---------------------------------------------------------------------

  static Future<void> _createNotification({
    String? userId,
    required String title,
    required String body,
    String type = 'info',
  }) async {
    try {
      await FirebaseFirestore.instance.collection('notifications').add({
        'user_id': userId ?? 'all',
        'title': title,
        'body': body,
        'type': type,
        'read': false,
        'created_at': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // Notifications are best-effort and must never break the main flow.
    }
  }

  /// Broadcasts a message to all users (or a single user when [userId] set).
  static Future<void> createNotification({
    String? userId,
    required String title,
    required String body,
    String type = 'info',
  }) =>
      _createNotification(userId: userId, title: title, body: body, type: type);

  /// Loads notifications for a user (personal + broadcasts to everyone).
  static Future<List<Map<String, dynamic>>> getNotifications(
      String? userId) async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('notifications')
          .orderBy('created_at', descending: true)
          .limit(100)
          .get(const GetOptions(source: Source.serverAndCache));
      final all = snapshot.docs.map((doc) {
        final data = doc.data();
        final ts = data['created_at'] as Timestamp?;
        return {
          'id': doc.id,
          'user_id': data['user_id'],
          'title': data['title']?.toString() ?? '',
          'body': data['body']?.toString() ?? '',
          'type': data['type']?.toString() ?? 'info',
          'read': data['read'] == true,
          'created_at': ts ?? Timestamp.now(),
        };
      }).toList();
      // Personal + broadcast (target 'all' or missing target).
      return all
          .where((n) =>
              n['user_id'] == userId ||
              n['user_id'] == 'all' ||
              n['user_id'] == null)
          .toList();
    } on FirebaseException catch (e) {
      throw Exception(_firestoreError(e, 'Failed to load notifications.'));
    } catch (e) {
      throw Exception('Failed to load notifications: $e');
    }
  }

  static Future<void> markNotificationRead(String notificationId) async {
    try {
      await FirebaseFirestore.instance
          .collection('notifications')
          .doc(notificationId)
          .update({'read': true});
    } catch (_) {
      // Best-effort.
    }
  }

  // ---------------------------------------------------------------------
  // CSV export (generated client-side from Firestore data — no backend
  // required, works offline/cloud regardless of tunnel availability)
  // ---------------------------------------------------------------------

  static String buildUserAttendanceCsv(List<AttendanceRecord> records) {
    final buffer = StringBuffer()
      ..writeln('Date,Check-in,Check-out,Status,Confidence,Recognition');
    for (final r in records) {
      final out = r.isCheckedOut ? r.checkOutTime : '--';
      buffer.writeln(
          '${r.dateStr},${r.timeStr},$out,${r.status},${r.confidence.toStringAsFixed(3)},${r.recognitionResult}');
    }
    return buffer.toString();
  }

  static String buildAttendanceCsv(List<dynamic> records) {
    final buffer = StringBuffer()
      ..writeln('Name,Date,Check-in,Check-out,Status,Late,Department');
    for (final r in records) {
      final name = '${r['name'] ?? ''}'.replaceAll(',', ' ');
      buffer.writeln('$name,${r['date']},${r['check_in_time']},'
          '${r['check_out_time'] ?? '--'},${r['status'] ?? 'Present'},'
          '${r['is_late'] == true},${r['department'] ?? '--'}');
    }
    return buffer.toString();
  }
}
