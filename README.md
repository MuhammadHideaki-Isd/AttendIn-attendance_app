# AttendIn

Aplikasi absensi Flutter: check in, istirahat, lembur, dan check out dengan bukti kamera dan
lokasi. Data disimpan di perangkat dulu, lalu dikirim ke Firestore saat tersambung.

## Yang bisa dilakukan

- Mendeteksi wajah sebelum absen: ML Kit di Android/iOS, Gemini Vision di web.
- Menolak foto yang berisi lebih dari satu wajah.
- Menjaga urutan sesi: tidak bisa check in dua kali tanpa check out, istirahat sekali per sesi.
- Tetap mencatat saat offline, lalu mengirim ulang catatan yang belum terkirim.
- Mengajukan izin dan melihat riwayat.
- Login per akun. Data tiap akun dipisah, di HP maupun di Firestore.

## Menjalankan

Butuh Flutter dengan Dart 3.12.2 ke atas.

```bash
flutter pub get
flutter test
flutter run -d chrome --dart-define=GEMINI_API_KEY=isi_key_kamu
```

Key juga bisa diisi lewat dialog di dalam aplikasi. Key dari `--dart-define` ikut tertanam di hasil
build, jadi jangan dipakai untuk build web yang dipublikasikan.

### Android dengan Firebase

1. Di Firebase Console, unduh `google-services.json` dan taruh di `android/app/`.
2. Buka **Authentication**, aktifkan **Email/Password**, lalu matikan **Enable create (sign-up)** di
   Settings > User actions supaya orang luar tidak bisa membuat akun.
3. Tambahkan akun karyawan di tab **Users**.
4. Pasang aturan database: `npx firebase-tools deploy --only firestore:rules --project ID_PROJECT`.

Langkah 4 wajib. Tanpa itu, keamanan datanya bergantung pada aturan lama di project Firebase-mu.

Versi web belum punya konfigurasi Firebase. Aplikasi langsung terbuka dalam mode lokal: tanpa login,
dan data hanya tersimpan di browser.

### Tes aturan Firestore

Butuh Node.js dan Java 21 ke atas.

```bash
cd firestore-tests
npm ci
npm test
```

## Struktur

| Lokasi | Isi |
|---|---|
| `lib/services/attendance_store.dart` | penyimpanan, aturan sesi, sinkronisasi |
| `lib/services/gemini_face_verifier.dart` | deteksi wajah untuk web |
| `lib/services/auth_service.dart` | login Firebase |
| `lib/ui/` | layar aplikasi |
| `firestore.rules` | siapa boleh membaca dan menulis apa |
| `test/` | tes aturan absensi, sinkronisasi, dan tampilan |

## Batasan keamanan

- **Mendeteksi wajah, bukan mengenali orang.** Aplikasi tahu ada wajah, tapi tidak tahu wajah siapa.
  Di Android/iOS, foto wajah di layar HP lain juga bisa lolos.
- **Lokasi dan jam absen berasal dari HP**, jadi bisa dipalsukan. Firestore juga mencatat jam server di
  `synced_at` dan menolak jam dari masa depan. Selisih besar antara keduanya bisa berarti offline atau
  jam yang diubah.
- **Nama dan ID karyawan diketik pengguna.** Yang bisa dipercaya adalah `uid`.
- **Data di HP tidak dienkripsi** oleh aplikasi.
- **Di web, foto dikirim ke Google Gemini** untuk dianalisis.
