import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:face_recognition_app/models/attendance_record.dart';
import 'package:face_recognition_app/models/attendance_stats.dart';
import 'package:face_recognition_app/models/current_user.dart';
import 'package:face_recognition_app/screens/attendance_reports_screen.dart';
import 'package:face_recognition_app/screens/notifications_screen.dart';

void main() {
  group('AttendanceStats', () {
    AttendanceRecord rec(DateTime dt, {String status = 'Present'}) {
      return AttendanceRecord(
        id: '${dt.millisecondsSinceEpoch}',
        userId: 'u1',
        name: 'A',
        email: 'a@b.c',
        dateTime: dt,
        status: status,
      );
    }

    test('fromRecords computes present/late/absent and percentage', () {
      final records = [
        rec(DateTime(2026, 1, 5)), // present
        rec(DateTime(2026, 1, 6), status: 'Late'), // late
        rec(DateTime(2026, 1, 7)), // present
      ];
      final stats = AttendanceStats.fromRecords(records);
      expect(stats.present, 2);
      expect(stats.late, 1);
      expect(stats.presentDays, 3);
      expect(stats.percentage, 100.0);
    });

    test('fromRecords counts shortfall as absent when expectedDays given', () {
      final records = [
        rec(DateTime(2026, 2, 2)), // present
        rec(DateTime(2026, 2, 3)), // present
      ];
      // February 2026 has 20 working days; only 2 present.
      final stats = AttendanceStats.fromRecords(records, expectedDays: 20);
      expect(stats.absent, 18);
      expect(stats.percentage, closeTo(10.0, 0.001));
    });

    test('forMonth only counts records within the month', () {
      final records = [
        rec(DateTime(2026, 3, 2)), // in March
        rec(DateTime(2026, 3, 3)),
        rec(DateTime(2026, 4, 1)), // April, excluded
      ];
      final stats = AttendanceStats.forMonth(records, 2026, 3);
      expect(stats.present, 2);
      expect(stats.late, 0);
    });
  });

  group('AttendanceRecord', () {
    test('isCheckedOut reflects status and check-out time parse', () {
      final checkedOut = AttendanceRecord(
        id: 'id1',
        userId: 'u1',
        name: 'A',
        email: 'a@b.c',
        dateTime: DateTime(2026, 1, 5, 9, 0),
        checkOutStamp: DateTime(2026, 1, 5, 17, 0),
      );
      expect(checkedOut.isCheckedOut, isTrue);
      expect(checkedOut.checkOutTime, '17:00');
      expect(checkedOut.dateStr, '2026-01-05');

      final pending = AttendanceRecord(
        id: 'id2',
        userId: 'u1',
        dateTime: DateTime(2026, 1, 5, 9, 0),
      );
      expect(pending.isCheckedOut, isFalse);
      expect(pending.checkOutTime, '');
    });
  });

  group('CurrentUser role', () {
    test('isAdmin reflects stored role', () {
      const admin = CurrentUser(uid: 'a1', email: 'a@b.c', role: 'admin');
      const user = CurrentUser(uid: 'u1', email: 'u@b.c');
      expect(admin.isAdmin, isTrue);
      expect(user.isAdmin, isFalse);
      expect(user.role, 'user');
    });
  });

  group('AttendanceReportsScreen', () {
    testWidgets('renders its scaffold and title', (WidgetTester tester) async {
      const user = CurrentUser(uid: 'u1', email: 'student@example.com');
      await tester.pumpWidget(
        const MaterialApp(home: AttendanceReportsScreen(user: user)),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('Attendance Reports'), findsOneWidget);
    });
  });

  group('NotificationsScreen', () {
    testWidgets('renders its scaffold and title', (WidgetTester tester) async {
      const user = CurrentUser(uid: 'u1', email: 'student@example.com');
      await tester.pumpWidget(
        const MaterialApp(home: NotificationsScreen(user: user)),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('Notifications'), findsOneWidget);
    });
  });
}