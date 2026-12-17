import 'package:flutter_test/flutter_test.dart';
import 'package:face_recognition_app/services/api_service.dart';

void main() {
  group('ApiService.roleVerificationError', () {
    test('user selected + user account => allowed', () {
      expect(ApiService.roleVerificationError('user', 'user'), isNull);
    });

    test('admin selected + admin account => allowed', () {
      expect(ApiService.roleVerificationError('admin', 'admin'), isNull);
    });

    test('admin selected + normal user account => access denied', () {
      final error = ApiService.roleVerificationError('user', 'admin');
      expect(error, isNotNull);
      expect(error, contains('does not have Admin access'));
    });

    test('user selected + admin account => role mismatch / deny routing', () {
      final error = ApiService.roleVerificationError('admin', 'user');
      expect(error, isNotNull);
      expect(error, contains('Admin access'));
    });

    test('non-admin (legacy) role + user selection => allowed as user', () {
      expect(ApiService.roleVerificationError('student', 'user'), isNull);
    });
  });
}