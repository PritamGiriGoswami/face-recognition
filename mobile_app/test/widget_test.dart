// Basic smoke test for the app's login screen.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';
import 'package:face_recognition_app/main.dart';

void main() {
  testWidgets('Smoke test for FaceRecognitionApp login screen',
      (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const FaceRecognitionApp());
    await tester.pump();

    // Verify that the login screen has loaded with role selection.
    expect(
      find.text('Sign In'),
      findsWidgets,
    );
    expect(
      find.text('Enter your credentials to access your account.'),
      findsOneWidget,
    );

    // Role selection defaults to User, and both options are visible.
    expect(find.text('User'), findsOneWidget);
    expect(find.text('Admin'), findsOneWidget);

    // Switching to the Admin option changes the heading/wording.
    await tester.tap(find.text('Admin'));
    await tester.pump();
    expect(find.text('Admin Sign In'), findsWidgets);
  });
}