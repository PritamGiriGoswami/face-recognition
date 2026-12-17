import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:jwt_decode/jwt_decode.dart'; // you might need to add this dep
import 'dart:convert';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();

  // Sign in with email & password
  Future<UserCredential> signIn(String email, String password) async {
    final cred = await _auth.signInWithEmailAndPassword(
        email: email, password: password);
    await _storeJwt(cred.user?.uid);
    return cred;
  }

  // Sign up
  Future<UserCredential> signUp(String email, String password) async {
    final cred = await _auth.createUserWithEmailAndPassword(
        email: email, password: password);
    // Create user doc with role (default: student)
    await _db.collection('users').doc(cred.user?.uid).set({
      'email': email,
      'role': 'student',
    });
    await _storeJwt(cred.user?.uid);
    return cred;
  }

  // Sign out
  Future<void> signOut() async {
    await _auth.signOut();
    await _secureStorage.delete(key: 'jwt');
  }

  // Retrieve JWT from backend (placeholder)
  Future<void> _storeJwt(String? uid) async {
    if (uid == null) return;
    // In a real app you would call your backend to get a signed JWT.
    // Here we just create a dummy token payload for illustration.
    final dummyPayload = {
      'sub': uid,
      'role': await _getUserRole(uid),
      'exp':
          DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/
              1000,
    };
    // Encode payload as base64 (not a real signature). This is just for demo.
    // base64Url and Utf8Encoder are from dart:convert
    final token =
        '${base64Url.encode(utf8.encode('header'))}.${base64Url.encode(utf8.encode(dummyPayload.toString()))}.signature';

    await _secureStorage.write(key: 'jwt', value: token);
  }

  Future<String> _getUserRole(String uid) async {
    final snap = await _db.collection('users').doc(uid).get();
    return snap.data()?['role'] ?? 'student';
  }

  /// Sends a password reset email and returns null on success, or a
  /// user-friendly error message string on failure.
  ///
  /// Notes:
  /// - Firebase intentionally does NOT throw for unknown emails (user
  ///   enumeration protection), so "no exception" never guarantees the email
  ///   was actually delivered — the UI must say so honestly.
  /// - A thrown [FirebaseAuthException] therefore always means a real
  ///   failure: invalid email, too many requests, network issue, or the
  ///   Email/Password provider being disabled.
  Future<String?> sendPasswordReset(String email) async {
    final trimmed = email.trim();
    if (trimmed.isEmpty) {
      return 'Please enter your email address.';
    }
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(trimmed)) {
      return 'Please enter a valid email address.';
    }
    try {
      await _auth.sendPasswordResetEmail(email: trimmed);
      return null;
    } on FirebaseAuthException catch (e) {
      return _passwordResetError(e.code, e.message);
    } catch (_) {
      return 'Password reset failed. Please try again later.';
    }
  }

  static String _passwordResetError(String code, String? message) {
    switch (code) {
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'user-not-found':
        return 'No account found with this email address. Please sign up first.';
      case 'too-many-requests':
        return 'Too many requests. Please wait a few minutes and try again.';
      case 'network-request-failed':
        return 'Network error. Check your internet connection and try again.';
      case 'operation-not-allowed':
        return 'Password reset is not enabled for this app. Please contact the administrator.';
      default:
        return (message == null || message.isEmpty)
            ? 'Password reset failed. Please try again later.'
            : message;
    }
  }

  // Get stored JWT
  Future<String?> getJwt() async => await _secureStorage.read(key: 'jwt');

  // Decode JWT (no verification)
  Map<String, dynamic>? decodeJwt(String token) {
    try {
      return Jwt.parseJwt(token);
    } catch (_) {
      return null;
    }
  }
}
