import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:attendance_app/main.dart';
import 'package:attendance_app/services/attendance_store.dart';
import 'package:attendance_app/ui/attendance_history/attendance_history_screen.dart';
import 'package:attendance_app/ui/absent/absent_screen.dart';
import 'package:attendance_app/ui/attend/attend_screen.dart';
import 'package:attendance_app/ui/home_screen.dart';

Future<void> pumpFrame(WidgetTester tester) async {
  // The screens use endless animations (pulse rings, live clocks), so
  // pumpAndSettle never resolves — pump a few frames instead.
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('app opens directly to the home workspace', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const AttendanceApp());
    await pumpFrame(tester);

    expect(find.text('Recent activity'), findsOneWidget);
  });

  testWidgets('home screen renders key sections', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    await pumpFrame(tester);

    expect(find.text('Recent activity'), findsOneWidget);
    // Sekali di ringkasan hari ini, sekali di tombol aksi.
    expect(find.text('CHECK IN'), findsNWidgets(2));
    expect(find.text('CHECK OUT'), findsNWidgets(2));
  });

  testWidgets('history screen renders records', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: AttendanceHistoryScreen()),
    );
    await pumpFrame(tester);

    expect(find.byType(AttendanceHistoryScreen), findsOneWidget);
  });

  testWidgets('leave screen renders request form', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: AbsentScreen()));
    await pumpFrame(tester);

    expect(find.text('Request Absence'), findsOneWidget);
  });

  testWidgets('failed GPS is never shown as a verified location', (
    WidgetTester tester,
  ) async {
    const gps = MethodChannel('flutter.baseflow.com/geolocator');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      gps,
      (_) => throw PlatformException(code: 'GPS_FAILED'),
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(gps, null),
    );

    await tester.pumpWidget(const MaterialApp(home: AttendScreen()));
    await pumpFrame(tester);

    expect(find.textContaining('Verified Corporate Office'), findsNothing);
    expect(find.textContaining('Location unavailable'), findsOneWidget);
  });

  test('user profile round-trips through persistence', () async {
    const profile = UserProfile(
      name: 'Prinz Tsabio',
      employeeId: '8152',
      role: 'Lead Mobile Architect',
      department: 'Engineering',
      photoBase64: '',
    );

    await AttendanceStore.saveProfile(profile);
    final loaded = await AttendanceStore.loadProfile();

    expect(loaded.name, 'Prinz Tsabio');
    expect(loaded.employeeId, '8152');
  });
}
