import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:face_recognition_app/screens/attendance_screen.dart';
import 'package:face_recognition_app/screens/camera_screen.dart';

void main() {
  testWidgets('Start AI Scan navigates to CameraScreen',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: AttendanceScreen()),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Confirm we are on Mark Attendance.
    expect(find.text('Mark Attendance'), findsOneWidget);
    expect(find.text('Start AI Scan'), findsOneWidget);

    // Ensure button is not disabled (isLoading false).
    final gesture = find.byType(GestureDetector);
    expect(gesture, findsWidgets);

    await tester.ensureVisible(find.text('Start AI Scan'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('Start AI Scan'), warnIfMissed: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 1));

    // Did we navigate?
    final cameraInTree = find.byType(CameraScreen);
    // ignore: avoid_print
    print('CameraScreen found: ${cameraInTree.evaluate().length}');
    // ignore: avoid_print
    print(
        'Widgets in tree: ${tester.allWidgets.map((w) => w.runtimeType).toSet()}');

    expect(cameraInTree, findsOneWidget,
        reason: 'Tapping Start AI Scan must push CameraScreen');
  });
}
