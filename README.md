# AttendIn

Aplikasi absensi Flutter: check in, istirahat, lembur, dan check out dengan bukti kamera dan
lokasi. Data disimpan di perangkat dulu, lalu dikirim ke Firestore saat tersambung.

## Yang bisa dilakukan

- Mendeteksi wajah sebelum absen: ML Kit di Android/iOS, Gemini Vision di web.
- Menolak foto yang berisi lebih dari satu wajah.
- Menjaga urutan sesi: tidak bisa check in dua kali tanpa check out, istirahat sekali per sesi.
- Tetap mencatat saat offline, lalu mengirim ulang catatan yang belum terkirim.
- Mengajukan izin dan melihat riwayat.

## Menjalankan

Butuh Flutter dengan Dart 3.12.2 ke atas.

```bash
flutter pub get
flutter test
flutter run -d chrome --dart-define=GEMINI_API_KEY=isi_key_kamu
```

Key juga bisa diisi lewat dialog di dalam aplikasi. Key dari `--dart-define` ikut tertanam di hasil
build, jadi jangan dipakai untuk build web yang dipublikasikan.

Untuk Android, unduh `google-services.json` dari Firebase Console dan taruh di `android/app/`.
Versi web belum punya konfigurasi Firebase, jadi datanya hanya tersimpan di browser.

## Struktur

| Lokasi | Isi |
|---|---|
| `lib/services/attendance_store.dart` | penyimpanan, aturan sesi, sinkronisasi |
| `lib/services/gemini_face_verifier.dart` | deteksi wajah untuk web |
| `lib/ui/` | layar aplikasi |
| `test/` | tes aturan absensi, sinkronisasi, dan tampilan |

## Batasan keamanan

- **Mendeteksi wajah, bukan mengenali orang.** Aplikasi tahu ada wajah, tapi tidak tahu wajah siapa.
  Di Android/iOS, foto wajah di layar HP lain juga bisa lolos.
- **Belum ada login.** Pengguna bisa mengetik ID karyawan siapa pun, dan riwayat disaring di aplikasi
  saja. Pembatasan yang sebenarnya butuh Firebase Auth dan Firestore Security Rules.
- **Waktu dan lokasi berasal dari perangkat**, jadi bisa dipalsukan. Waktu server lebih bisa dipercaya.
- **Di web, foto dikirim ke Google Gemini** untuk dianalisis.
