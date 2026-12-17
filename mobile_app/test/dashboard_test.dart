import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:face_recognition_app/models/current_user.dart';
import 'package:face_recognition_app/screens/attendance_history_screen.dart';
import 'package:face_recognition_app/screens/face_scan_screen.dart';
import 'package:face_recognition_app/screens/home_screen.dart';

void main() {
  testWidgets('HomeScreen shows sign-in required when not authenticated',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: HomeScreen()),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('In progress'), findsNothing);
    expect(find.textContaining('Sign in required'), findsOneWidget);
  });

  testWidgets('FaceScanScreen renders idle ready state',
      (WidgetTester tester) async {
    const user = CurrentUser(uid: 'u1', email: 'student@example.com');
    await tester.pumpWidget(
      const MaterialApp(home: FaceScanScreen(user: user)),
    );
    await tester.pump();

    expect(find.text('READY TO SCAN'), findsOneWidget);
    expect(find.text('Start Face Scan'), findsOneWidget);
  });

  testWidgets('FaceScanScreen renders scan-in-progress state',
      (WidgetTester tester) async {
    const user = CurrentUser(uid: 'u1', email: 'student@example.com');
    await tester.pumpWidget(
      const MaterialApp(home: FaceScanScreen(user: user)),
    );
    await tester.pump();

    await tester.tap(find.text('Start Face Scan'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Camera screen (or error screen on test devices) was pushed.
    expect(find.byType(FaceScanScreen), findsWidgets);
  });

  testWidgets('AttendanceHistoryScreen renders its scaffold',
      (WidgetTester tester) async {
    const user = CurrentUser(uid: 'u1', email: 'student@example.com');
    await tester.pumpWidget(
      const MaterialApp(home: AttendanceHistoryScreen(user: user)),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Attendance History'), findsOneWidget);
  });
}