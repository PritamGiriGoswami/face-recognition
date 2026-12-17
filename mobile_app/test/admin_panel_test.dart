import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:face_recognition_app/screens/admin_panel_screen.dart';
import 'package:face_recognition_app/theme/tesla_theme.dart';

/// Regression test for the "blank admin dashboard".
///
/// The panel previously failed to COMPILE because the injectable loader seam
/// referenced a public `AdminPanelData` type while the actual data class was
/// still private (`_AdminPanelData`) — so the whole screen failed to build and
/// rendered a blank body at runtime. This test renders the panel through the
/// same seam with realistic data and asserts the dashboard actually paints its
/// stats, attendance and users tiles.
void main() {
  Future<AdminPanelData> realisticData(
    String token,
    String email,
    Map<String, String> filters,
  ) async {
    final now = DateTime.now();
    final today = '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
    return AdminPanelData(
      stats: {
        'total_users': 12,
        'today_present': 10,
        'today_absent': 2,
        'late_arrivals': 1,
        'currently_checked_in': 4,
        'total_attendance_records': 87,
      },
      attendance: [
        {
          'id': 'att_1',
          'name': 'Priya Sharma',
          'date': today,
          'check_in_time': '08:52',
          'check_out_time': '17:03',
          'status': 'Present',
          'is_late': false,
          'class_name': 'BSc CS',
          'department': 'CSE',
        },
        {
          'id': 'att_2',
          'name': 'Ravi Kumar',
          'date': today,
          'check_in_time': '09:41',
          'check_out_time': null,
          'status': 'Late',
          'is_late': true,
          'class_name': 'BSc CS',
          'department': 'CSE',
        },
      ],
      users: [
        {
          'id': 'user_1',
          'name': 'Priya Sharma',
          'email': 'priya@example.com',
          'class_name': 'BSc CS',
          'department': 'CSE',
          'role': 'user',
          'is_active': true,
        },
        {
          'id': 'user_2',
          'name': 'Ravi Kumar',
          'email': 'ravi@example.com',
          'class_name': 'BSc CS',
          'department': 'CSE',
          'role': 'admin',
          'is_active': false,
        },
      ],
    );
  }

  testWidgets('admin panel renders dashboard stats, attendance and users',
      (tester) async {
    // Realistic phone surface (1080x2400 @ 3.0 DPR => 360x800 logical).
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await HttpOverrides.runZoned(
      () async {
        await tester.pumpWidget(
          MaterialApp(
            theme: TeslaTheme.dark().copyWith(
              snackBarTheme: const SnackBarThemeData(
                behavior: SnackBarBehavior.fixed,
              ),
            ),
            home: AdminPanelScreen(
              token: 'admin_token_unit_test',
              email: 'admin@example.com',
              panelDataLoader: realisticData,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Admin Panel'), findsOneWidget);
        expect(find.text('12'), findsOneWidget, reason: 'total users tile');
        expect(find.text('10'), findsOneWidget, reason: 'today present tile');
        expect(find.text('2'), findsOneWidget, reason: 'today absent tile');

        // The attendance tab only paints once we switch to it.
        await tester.tap(find.byIcon(Icons.event_available_rounded));
        await tester.pumpAndSettle();
        expect(find.text('Priya Sharma'), findsOneWidget);
        expect(find.text('Ravi Kumar'), findsOneWidget);
        expect(find.text('8:52'), findsNothing,
            reason: 'check-in times are padded');

        // Users tab renders both users and their active status chips.
        await tester.tap(find.byIcon(Icons.people_alt_rounded));
        await tester.pumpAndSettle();
        expect(find.text('Ravi Kumar'), findsWidgets);
        expect(find.text('Active'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 4));
      },
      createHttpClient: (context) => _StubHttpClient(),
    );
  });
}

String _bodyFor(Uri url) {
  if (url.path.endsWith('/settings')) return '{}';
  if (url.path.endsWith('/live_camera')) return '';
  return '[]';
}

class _StubHttpClient implements HttpClient {
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async =>
      _StubHttpRequest(url);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      super.noSuchMethod(invocation);
}

class _StubHttpRequest implements HttpClientRequest {
  _StubHttpRequest(this.requestUrl);

  final Uri requestUrl;

  @override
  Uri get url => requestUrl;

  @override
  HttpHeaders get headers => _StubHttpHeaders();

  @override
  int get contentLength => 0;

  @override
  set contentLength(int value) {}

  @override
  set followRedirects(bool value) {}

  @override
  set maxRedirects(int value) {}

  @override
  set persistentConnection(bool value) {}

  @override
  Future<void> addStream(Stream<List<int>> stream) => stream.drain<void>();

  @override
  Future<HttpClientResponse> close() async =>
      _StubHttpResponse(_bodyFor(requestUrl));

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      super.noSuchMethod(invocation);
}

class _StubHttpHeaders implements HttpHeaders {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      super.noSuchMethod(invocation);
}

class _StubHttpResponse implements HttpClientResponse {
  _StubHttpResponse(String body) : _bytes = utf8.encode(body);

  final List<int> _bytes;

  @override
  int get statusCode => 200;

  @override
  int get contentLength => _bytes.length;

  @override
  HttpHeaders get headers => _StubHttpHeaders();

  @override
  String get reasonPhrase => 'OK';

  @override
  bool get isRedirect => false;

  @override
  bool get persistentConnection => true;

  @override
  Stream<List<int>> get stream => Stream<List<int>>.value(_bytes);

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) =>
      Stream<List<int>>.value(_bytes).listen(
        onData,
        onError: onError,
        onDone: onDone,
        cancelOnError: cancelOnError,
      );

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      super.noSuchMethod(invocation);
}
