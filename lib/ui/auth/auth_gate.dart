import 'dart:async';

import 'package:flutter/material.dart';

import '../../services/attendance_store.dart';
import '../../services/auth_service.dart';
import '../navigation_shell.dart';
import 'login_screen.dart';

/// Menentukan layar pertama: login, atau aplikasi untuk pengguna yang masuk.
///
/// [userIds] null berarti Firebase tidak tersedia (misalnya di web). Aplikasi
/// lalu berjalan dalam mode lokal dan tidak mengirim apa pun ke Firestore.
class AuthGate extends StatefulWidget {
  final Stream<String?>? userIds;

  const AuthGate({super.key, this.userIds});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  StreamSubscription<String?>? _subscription;
  late bool _waiting = widget.userIds != null;
  String? _userId;

  @override
  void initState() {
    super.initState();
    AttendanceStore.userId = null;
    _subscription = widget.userIds?.listen(_onUserChanged);
  }

  void _onUserChanged(String? userId) {
    // Diisi sebelum layar dibangun, supaya data yang dibaca milik akun ini.
    AttendanceStore.userId = userId;
    if (userId != null) unawaited(AttendanceStore.syncPendingRecords());
    if (!mounted) return;
    // Layar milik akun lama tidak boleh tertinggal di atas layar login.
    Navigator.of(context).popUntil((route) => route.isFirst);
    setState(() {
      _waiting = false;
      _userId = userId;
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_waiting) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (widget.userIds != null && _userId == null) {
      return const LoginScreen(onSignIn: AuthService.signIn);
    }
    return MainNavigationShell(key: ValueKey(_userId));
  }
}
