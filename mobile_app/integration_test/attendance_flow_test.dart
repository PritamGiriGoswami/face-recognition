import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:face_recognition_app/screens/attendance_screen.dart';
import 'package:face_recognition_app/screens/camera_screen.dart';

Future<void> pumpWait(WidgetTester tester, Duration d) async {
  await tester.runAsync(() => Future<void>.delayed(d));
  await tester.pump();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Start AI Scan full flow on device', (WidgetTester tester) async {
    try {
      await Firebase.initializeApp();
    } catch (e) {
      // ignore: avoid_print
      print('Firebase init failed (test): $e');
    }
    await tester.pumpWidget(
      const MaterialApp(home: AttendanceScreen()),
    );
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Start AI Scan'), findsOneWidget);
    await tester.ensureVisible(find.text('Start AI Scan'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Start AI Scan'), warnIfMissed: false);
    await tester.pump(const Duration(seconds: 1));
    // ignore: avoid_print
    print('T+1s  CameraScreen=${find.byType(CameraScreen).evaluate().length}');

    var lastCamera = 0;
    for (var step = 0; step < 30; step++) {
      await pumpWait(tester, const Duration(seconds: 1));
      final cam = find.byType(CameraScreen).evaluate().length;
      if (cam > 0) lastCamera = step + 1;
      String liveness = '';
      for (final s in ['Prepare', 'Blink', 'Smile', 'Analyzing', 'Biometrics']) {
        if (find.textContaining(s).evaluate().isNotEmpty) {
          liveness = s;
          break;
        }
      }
      final attendanceMsg = find.textContaining('Verifying').evaluate().length +
          find.textContaining('Success').evaluate().length +
          find.textContaining('Error').evaluate().length +
          find.textContaining('failed').evaluate().length;
      if (step % 3 == 2 || cam == 0 || lastCamera == step + 1) {
        // ignore: avoid_print
        print('T+${step + 1}s cam=$cam lastCamSec=$lastCamera '
            'liveness="$liveness" attendanceMsgs=$attendanceMsg '
            'camLoader=${find.byType(CircularProgressIndicator).evaluate().length}');
      }
      if (cam == 0 && lastCamera > 0) {
        // ignore: avoid_print
        print('Pop back happened at step ${step + 1}. Camera was open from 0.');
        final texts = find.byType(Text).evaluate()
            .map((e) => (e.widget as Text).data)
            .whereType<String>()
            .toList();
        // ignore: avoid_print
        print('Back on attendance. Texts: $texts');
        break;
      }
    }
  });
}