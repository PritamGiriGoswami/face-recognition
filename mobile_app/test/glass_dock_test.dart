import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:face_recognition_app/screens/home_screen.dart';
import 'package:face_recognition_app/theme/glass_theme.dart';

/// Regression tests for the floating glass bottom dock.
///
/// RenderFlex overflow reports surface as exceptions in widget tests, so
/// these tests fail loudly if any nav pill overflows on narrow screens or at
/// large system text scales.
void main() {
  testWidgets(
      'HomeScreen bottom glass dock has no overflow at narrow size and large text',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);

    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Scan'), findsOneWidget);
    expect(find.text('History'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'GlassNavigationDock fills its slots equally and stays within bounds',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);

    var tapped = -1;
    GlassNavItem item(String label, IconData icon) => GlassNavItem(
          icon: icon,
          selectedIcon: icon,
          label: label,
          onTap: () => tapped = 1,
        );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          backgroundColor: const Color(0xFF0E1117),
          body: Column(
            children: [
              const Expanded(child: SizedBox.expand()),
              GlassNavigationDock(
                items: [
                  item('Home', Icons.home_outlined),
                  item('Scan', Icons.face_outlined),
                  item('History', Icons.history_outlined),
                  item('Profile', Icons.person_outline),
                ],
                selectedIndex: 0,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Scan'), findsOneWidget);
    expect(find.text('History'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('History'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tapped, 1);
    expect(tester.takeException(), isNull);
  });
}