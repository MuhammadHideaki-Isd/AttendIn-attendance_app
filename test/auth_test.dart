import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:attendance_app/services/attendance_store.dart';
import 'package:attendance_app/services/auth_service.dart';
import 'package:attendance_app/ui/auth/auth_gate.dart';
import 'package:attendance_app/ui/auth/login_screen.dart';
import 'package:attendance_app/ui/navigation_shell.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => AttendanceStore.userId = null);

  testWidgets('aplikasi terkunci sampai masuk, dan terkunci lagi setelah keluar', (
    tester,
  ) async {
    final users = StreamController<String?>();
    addTearDown(users.close);
    await tester.pumpWidget(MaterialApp(home: AuthGate(userIds: users.stream)));

    users.add(null);
    await tester.pump();
    await tester.pump();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(MainNavigationShell), findsNothing);

    users.add('budi');
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(MainNavigationShell), findsOneWidget);
    expect(AttendanceStore.userId, 'budi');

    users.add(null);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(AttendanceStore.userId, isNull);
  });

  testWidgets('login gagal menampilkan pesan dan bisa dicoba lagi', (
    tester,
  ) async {
    var attempts = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(
          onSignIn: (email, password) async {
            attempts++;
            throw SignInFailure(AuthService.messageFor('wrong-password'));
          },
        ),
      ),
    );

    await tester.tap(find.widgetWithText(ElevatedButton, 'Masuk'));
    await tester.pump();
    expect(attempts, 0); // Form kosong tidak dikirim.

    await tester.enterText(find.byType(TextFormField).first, 'budi@contoh.id');
    await tester.enterText(find.byType(TextFormField).last, 'salah');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Masuk'));
    await tester.pumpAndSettle();
    expect(find.text('Email atau password salah.'), findsOneWidget);

    await tester.tap(find.widgetWithText(ElevatedButton, 'Masuk'));
    await tester.pumpAndSettle();
    expect(attempts, 2);
  });

  test('email tak terdaftar dan password salah tidak bisa dibedakan', () {
    expect(
      AuthService.messageFor('user-not-found'),
      AuthService.messageFor('wrong-password'),
    );
  });
}
