import 'package:flutter/material.dart';

import '../../services/auth_service.dart';
import '../attendance_design.dart';

class LoginScreen extends StatefulWidget {
  final Future<void> Function(String email, String password) onSignIn;

  const LoginScreen({super.key, required this.onSignIn});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_loading || !_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    String? error;
    try {
      await widget.onSignIn(_email.text.trim(), _password.text);
    } on SignInFailure catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Gagal masuk. Coba lagi.';
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AttendanceColors.page,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AttendanceSpacing.lg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: AutofillGroup(
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('Masuk', style: AttendanceTypography.pageTitle),
                      const SizedBox(height: AttendanceSpacing.xs),
                      const Text(
                        'Pakai akun yang diberikan admin.',
                        style: AttendanceTypography.body,
                      ),
                      const SizedBox(height: AttendanceSpacing.lg),
                      TextFormField(
                        controller: _email,
                        decoration: const InputDecoration(labelText: 'Email'),
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.email],
                        validator: (value) => (value ?? '').contains('@')
                            ? null
                            : 'Isi email yang benar',
                      ),
                      const SizedBox(height: AttendanceSpacing.md),
                      TextFormField(
                        controller: _password,
                        obscureText: _obscure,
                        decoration: InputDecoration(
                          labelText: 'Password',
                          suffixIcon: IconButton(
                            tooltip: _obscure
                                ? 'Tampilkan password'
                                : 'Sembunyikan password',
                            icon: Icon(
                              _obscure
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                            onPressed: () =>
                                setState(() => _obscure = !_obscure),
                          ),
                        ),
                        autofillHints: const [AutofillHints.password],
                        onFieldSubmitted: (_) => _submit(),
                        validator: (value) =>
                            (value ?? '').isEmpty ? 'Isi password' : null,
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: AttendanceSpacing.md),
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            _error!,
                            style: const TextStyle(
                              color: Color(0xFFB3261E),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: AttendanceSpacing.lg),
                      AttendancePrimaryButton(
                        label: 'Masuk',
                        loading: _loading,
                        backgroundColor: AttendanceColors.darkSurface,
                        foregroundColor: Colors.white,
                        onPressed: _submit,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
