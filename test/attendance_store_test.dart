import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:attendance_app/services/attendance_store.dart';

AttendanceRecord record(String id, String type, int hour) => AttendanceRecord(
  id: id,
  title: type,
  status: 'Completed',
  type: type,
  createdAt: DateTime(2026, 11, 5, hour),
  location: 'Jakarta',
  note: '',
);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AttendanceStore.userId = null;
  });

  group('aturan sesi', () {
    Future<AttendanceAddResult> add(String id, String type, int hour) =>
        AttendanceStore.addWithResult(record(id, type, hour));

    test('check in kedua ditolak selama sesi masih terbuka', () async {
      expect(await add('a', 'check_in', 8), AttendanceAddResult.saved);
      expect(await add('b', 'check_in', 9), AttendanceAddResult.checkOutRequired);
    });

    test('check out butuh check in, dan hanya sekali per sesi', () async {
      expect(await add('a', 'check_out', 8), AttendanceAddResult.requiresCheckIn);
      expect(await add('b', 'check_in', 9), AttendanceAddResult.saved);
      expect(await add('c', 'check_out', 17), AttendanceAddResult.saved);
      expect(await add('d', 'check_out', 18), AttendanceAddResult.requiresCheckIn);
    });

    test('istirahat hanya sekali per sesi', () async {
      expect(await add('a', 'break', 8), AttendanceAddResult.requiresCheckIn);
      await add('b', 'check_in', 9);
      expect(await add('c', 'break', 12), AttendanceAddResult.saved);
      expect(await add('d', 'break', 13), AttendanceAddResult.duplicate);
    });
  });

  test('delete hanya menghapus catatan yang dipilih', () async {
    await AttendanceStore.save([
      record('a', 'check_in', 8),
      record('b', 'check_out', 17),
    ]);
    await AttendanceStore.delete('a');
    expect((await AttendanceStore.load()).map((r) => r.id), ['b']);
  });

  test('catatan tanpa pemindaian tidak dianggap terverifikasi', () {
    final json = record('a', 'leave', 8).toJson();
    expect(json['biometricConfidence'], isNull);
    expect(json['verificationBadge'], isNull);

    final loaded = AttendanceRecord.fromJson({
      'createdAt': DateTime(2026, 11, 5).toIso8601String(),
    });
    expect(loaded.biometricConfidence, isNull);
    expect(loaded.verificationBadge, isNull);
  });

  test('catatan rusak dilewati, yang sehat tetap terbaca', () async {
    await AttendanceStore.save([record('a', 'check_in', 8)]);
    final prefs = await SharedPreferences.getInstance();
    const key = 'attendance_records_v1';
    await prefs.setStringList(key, ['not-json', ...prefs.getStringList(key)!]);

    expect((await AttendanceStore.load()).map((r) => r.id), ['a']);
  });

  group('sinkronisasi', () {
    test('absensi yang masuk saat upload berjalan tidak hilang', () async {
      await AttendanceStore.add(record('a', 'check_in', 8));

      await AttendanceStore.syncPendingWith((id, _) async {
        await AttendanceStore.add(record('b', 'check_out', 17));
      });

      final sent = <String>[];
      await AttendanceStore.syncPendingWith((id, _) async => sent.add(id));
      expect(sent, ['b']);
    });

    test('upload yang gagal dicoba lagi', () async {
      await AttendanceStore.add(record('a', 'check_in', 8));
      await AttendanceStore.syncPendingWith((_, _) => throw Exception('offline'));

      final sent = <String>[];
      await AttendanceStore.syncPendingWith((id, _) async => sent.add(id));
      expect(sent, ['a']);
    });

    test('dokumen dikirim atas nama akun yang masuk', () async {
      AttendanceStore.userId = 'budi';
      await AttendanceStore.add(record('a', 'check_in', 8));

      await AttendanceStore.syncPendingWith((id, data) async {
        expect(id, 'budi_a');
        expect(data['uid'], 'budi');
      });
    });

    test('akun lain di HP yang sama tidak melihat atau mengirim data itu', () async {
      AttendanceStore.userId = 'budi';
      await AttendanceStore.add(record('a', 'check_in', 8));

      AttendanceStore.userId = 'dewi';
      expect(await AttendanceStore.load(), isEmpty);
      await AttendanceStore.syncPendingWith(
        (id, _) async => fail('$id milik budi'),
      );

      AttendanceStore.userId = 'budi';
      expect(await AttendanceStore.load(), hasLength(1));
    });
  });
}
