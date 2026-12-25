import 'package:firebase_auth/firebase_auth.dart';

/// Pesan gagal login yang aman ditampilkan ke pengguna.
class SignInFailure implements Exception {
  final String message;

  const SignInFailure(this.message);
}

/// Pembungkus tipis Firebase Auth. Akun dibuat admin di Firebase Console,
/// jadi aplikasi ini sengaja tidak punya pendaftaran.
abstract final class AuthService {
  /// UID pengguna yang sedang masuk, atau null setelah keluar.
  static Stream<String?> get userIds =>
      FirebaseAuth.instance.authStateChanges().map((user) => user?.uid);

  static Future<void> signIn(String email, String password) async {
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw SignInFailure(messageFor(e.code));
    }
  }

  static Future<void> signOut() => FirebaseAuth.instance.signOut();

  /// Email salah dan password salah sengaja memberi pesan yang sama, supaya
  /// orang luar tidak bisa menebak email mana yang terdaftar.
  static String messageFor(String code) => switch (code) {
    'network-request-failed' => 'Tidak ada koneksi internet.',
    'too-many-requests' => 'Terlalu banyak percobaan. Coba lagi nanti.',
    'user-disabled' => 'Akun ini dinonaktifkan. Hubungi admin.',
    'operation-not-allowed' =>
      'Login email belum diaktifkan di Firebase Console.',
    _ => 'Email atau password salah.',
  };
}
