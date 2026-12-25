import 'dart:convert';
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AttendanceAddResult {
  saved,
  duplicate,
  requiresCheckIn,
  alreadyCheckedOut,
  checkOutRequired,
}

/// User profile model supporting international enterprise standard
class UserProfile {
  final String name;
  final String employeeId;
  final String role;
  final String department;
  final String photoBase64; // Optional profile photo base64

  const UserProfile({
    required this.name,
    required this.employeeId,
    required this.role,
    required this.department,
    required this.photoBase64,
  });

  /// Dipakai sebelum pengguna mengisi profilnya sendiri.
  static const empty = UserProfile(
    name: 'Guest',
    employeeId: '',
    role: '',
    department: '',
    photoBase64: '',
  );

  UserProfile copyWith({
    String? name,
    String? employeeId,
    String? role,
    String? department,
    String? photoBase64,
  }) {
    return UserProfile(
      name: name ?? this.name,
      employeeId: employeeId ?? this.employeeId,
      role: role ?? this.role,
      department: department ?? this.department,
      photoBase64: photoBase64 ?? this.photoBase64,
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'employeeId': employeeId,
    'role': role,
    'department': department,
    'photoBase64': photoBase64,
  };

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      name: json['name']?.toString() ?? empty.name,
      employeeId: json['employeeId']?.toString() ?? '',
      role: json['role']?.toString() ?? '',
      department: json['department']?.toString() ?? '',
      photoBase64: json['photoBase64']?.toString() ?? '',
    );
  }
}

/// Attendance record model.
///
/// [biometricConfidence] dan [verificationBadge] sengaja nullable: isinya hanya
/// ada kalau pemindai benar-benar menghasilkan nilai itu. Jangan diberi default,
/// karena catatan izin pun akan ikut terlihat "terverifikasi".
class AttendanceRecord {
  final String id;
  final String title;
  final String status;
  final String type;
  final DateTime createdAt;
  final String location;
  final String? requestedDate;
  final double? latitude;
  final double? longitude;
  final String note;
  final double? biometricConfidence;
  final String? verificationBadge;

  const AttendanceRecord({
    required this.id,
    required this.title,
    required this.status,
    required this.type,
    required this.createdAt,
    required this.location,
    required this.note,
    this.requestedDate,
    this.latitude,
    this.longitude,
    this.biometricConfidence,
    this.verificationBadge,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'status': status,
    'type': type,
    'createdAt': createdAt.toIso8601String(),
    'location': location,
    'requestedDate': requestedDate,
    'latitude': latitude,
    'longitude': longitude,
    'note': note,
    'biometricConfidence': biometricConfidence,
    'verificationBadge': verificationBadge,
  };

  factory AttendanceRecord.fromJson(Map<String, dynamic> json) {
    final createdAtRaw = json['createdAt'];
    if (createdAtRaw is! String) {
      throw const FormatException('Record is missing its timestamp.');
    }
    final createdAt = DateTime.tryParse(createdAtRaw);
    if (createdAt == null) {
      throw const FormatException('Record timestamp is invalid.');
    }
    return AttendanceRecord(
      id: json['id']?.toString() ?? DateTime.now().microsecondsSinceEpoch.toString(),
      title: json['title']?.toString() ?? 'Attendance',
      status: json['status']?.toString() ?? 'On time',
      type: json['type']?.toString() ?? 'check_in',
      createdAt: createdAt,
      location: json['location']?.toString() ?? 'Location unavailable',
      requestedDate: json['requestedDate']?.toString(),
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      note: json['note']?.toString() ?? '',
      biometricConfidence: (json['biometricConfidence'] as num?)?.toDouble(),
      verificationBadge: json['verificationBadge']?.toString(),
    );
  }
}

/// Robust Enterprise Attendance & Profile Store with SharedPreferences persistence,
/// atomic reads, fallback data safety, and validation guards.
class AttendanceStore {
  /// UID akun yang sedang masuk, diisi oleh AuthGate. Null = mode lokal.
  ///
  /// Data di perangkat dipisah per akun. Tanpa itu, orang kedua yang memakai HP
  /// yang sama akan melihat dan mengirim absensi orang pertama atas namanya.
  static String? userId;

  static String _scoped(String key) => userId == null ? key : '${key}_$userId';
  static String get _key => _scoped('attendance_records_v1');
  static String get _profileKey => _scoped('user_profile_v1');
  static String get _pendingSyncKey =>
      _scoped('attendance_pending_cloud_sync_v1');

  /// Load user profile with safe defaults and robust exception handling
  static Future<UserProfile> loadProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_profileKey);
    if (raw == null || raw.isEmpty) {
      return UserProfile.empty;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return UserProfile.fromJson(decoded);
      }
      return UserProfile.empty;
    } catch (_) {
      return UserProfile.empty;
    }
  }

  /// Save or update profile
  static Future<void> saveProfile(UserProfile profile) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_profileKey, jsonEncode(profile.toJson()));
  }

  /// Load attendance records
  static Future<List<AttendanceRecord>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_key) ?? <String>[];

    final records = <AttendanceRecord>[];
    for (var index = 0; index < raw.length; index++) {
      try {
        final decoded = jsonDecode(raw[index]);
        if (decoded is! Map<String, dynamic>) continue;
        records.add(AttendanceRecord.fromJson(decoded));
      } catch (_) {}
    }

    records.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return records;
  }

  /// Save attendance records with atomic write
  static Future<void> save(List<AttendanceRecord> records) async {
    final prefs = await SharedPreferences.getInstance();
    final payload = records.map((entry) => jsonEncode(entry.toJson())).toList(growable: false);
    await prefs.setStringList(_key, payload);
  }

  static bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  /// Append new attendance record
  static Future<void> add(AttendanceRecord record) async {
    final records = await load();
    records.insert(0, record);
    await _saveAndQueueSync(records, record);
  }

  static Future<void> _saveAndQueueSync(
    List<AttendanceRecord> records,
    AttendanceRecord newRecord,
  ) async {
    await save(records);
    try {
      final prefs = await SharedPreferences.getInstance();
      final pendingIds = prefs.getStringList(_pendingSyncKey) ?? <String>[];
      if (!pendingIds.contains(newRecord.id)) {
        pendingIds.add(newRecord.id);
        await prefs.setStringList(_pendingSyncKey, pendingIds);
      }
      unawaited(syncPendingRecords());
    } catch (_) {
      // The locally saved record remains available if queuing the cloud sync fails.
    }
  }

  /// Retries local attendance writes that have not reached Firestore yet.
  /// Local storage remains the source of truth when Firebase is unavailable.
  static Future<void> syncPendingRecords() async {
    try {
      if (Firebase.apps.isEmpty || userId == null) return;
      await syncPendingWith(
        (id, data) => FirebaseFirestore.instance
            .collection('attendance')
            .doc(id)
            .set({
              ...data,
              // Jam server, karena jam HP bisa diubah pengguna.
              'synced_at': FieldValue.serverTimestamp(),
            }, SetOptions(merge: true)),
      );
    } catch (_) {
      // Keep pending ids for the next startup or attendance action.
    }
  }

  /// Inti sinkronisasi, dipisah dari Firestore supaya bisa dites.
  @visibleForTesting
  static Future<void> syncPendingWith(
    Future<void> Function(String id, Map<String, dynamic> data) upload,
  ) async {
    final uid = userId;
    final pendingKey = _pendingSyncKey;
    final prefs = await SharedPreferences.getInstance();
    final pendingIds = [...?prefs.getStringList(pendingKey)];
    if (pendingIds.isEmpty) return;

    final recordsById = {for (final record in await load()) record.id: record};
    final profile = await loadProfile();
    if (userId != uid) return; // Akun berganti saat data sedang dibaca.

    final settledIds = <String>{};
    for (final id in pendingIds) {
      final record = recordsById[id];
      if (record != null) {
        try {
          await upload(cloudId(id, uid), cloudData(record, profile, uid));
        } catch (_) {
          continue; // Tetap di antrean, dicoba lagi nanti.
        }
      }
      settledIds.add(id);
    }

    // Baca ulang antreannya: absensi baru bisa masuk selama upload berjalan,
    // dan menulis daftar lama akan membuat absensi itu tidak pernah terkirim.
    final latestIds = prefs.getStringList(pendingKey) ?? <String>[];
    await prefs.setStringList(
      pendingKey,
      latestIds.where((id) => !settledIds.contains(id)).toList(),
    );
  }

  /// ID dokumen Firestore. Diawali UID supaya dua akun tidak mungkin bentrok.
  static String cloudId(String recordId, String? uid) =>
      uid == null ? recordId : '${uid}_$recordId';

  /// Bentuk dokumen yang disimpan di koleksi `attendance`.
  @visibleForTesting
  static Map<String, dynamic> cloudData(
    AttendanceRecord record,
    UserProfile profile,
    String? uid,
  ) {
    final isPermission = record.type == 'leave';
    return {
      'uid': uid,
      'name': profile.name,
      'employee_id': profile.employeeId,
      'address': isPermission ? '-' : record.location,
      'description': isPermission
          ? (record.note.isEmpty ? record.title : record.note)
          : record.status,
      'datetime': isPermission && record.requestedDate != null
          ? '${record.requestedDate} - ${record.requestedDate}'
          : DateFormat('dd MMM yyyy, HH:mm').format(record.createdAt),
      'type': isPermission ? 'permission' : 'attendance',
      'created_at': Timestamp.fromDate(record.createdAt),
      if (record.latitude != null) 'latitude': record.latitude,
      if (record.longitude != null) 'longitude': record.longitude,
    };
  }

  /// Enterprise guard logic to enforce daily attendance integrity.
  ///
  /// Status hari ini diperiksa kronologis per SESI:
  ///   sesi baru dibuka oleh Check In dan ditutup oleh Check Out.
  ///  - Check In  : hanya boleh jika TIDAK ada sesi terbuka (harus Check Out
  ///                dulu sebelum Check In lagi).
  ///  - Check Out : hanya boleh jika ada sesi terbuka (sudah Check In).
  ///  - Break / Overtime : maksimal 1x per sesi terbuka.
  static Future<AttendanceAddResult> addWithResult(AttendanceRecord record) async {
    final records = await load();
    final todayRecords =
        records.where((existing) => _isSameDay(existing.createdAt, record.createdAt)).toList();

    // Rekonstruksi keadaan sesi secara kronologis
    final events = todayRecords.map((r) {
      return MapEntry(r.createdAt.millisecondsSinceEpoch, r.type);
    }).toList()
      ..sort((a, b) => a.key.compareTo(b.key));

    bool sessionOpen = false;
    bool breakUsed = false;
    bool overtimeUsed = false;

    for (final event in events) {
      switch (event.value) {
        case 'check_in':
          sessionOpen = true;
          breakUsed = false;
          overtimeUsed = false;
        case 'check_out':
          sessionOpen = false;
          breakUsed = false;
          overtimeUsed = false;
        case 'break':
          if (sessionOpen) breakUsed = true;
        case 'overtime':
          if (sessionOpen) overtimeUsed = true;
      }
    }

    switch (record.type) {
      case 'check_in':
        if (sessionOpen) return AttendanceAddResult.checkOutRequired;
      case 'check_out':
        if (!sessionOpen) {
          return AttendanceAddResult.requiresCheckIn;
        }
      case 'break':
        if (!sessionOpen) return AttendanceAddResult.requiresCheckIn;
        if (breakUsed) return AttendanceAddResult.duplicate;
      case 'overtime':
        if (!sessionOpen) return AttendanceAddResult.requiresCheckIn;
        if (overtimeUsed) return AttendanceAddResult.duplicate;
    }

    records.insert(0, record);
    await _saveAndQueueSync(records, record);
    return AttendanceAddResult.saved;
  }

  /// Delete a record by ID
  static Future<void> delete(String id) async {
    final records = await load();
    records.removeWhere((record) => record.id == id);
    await save(records);
  }

  /// Reset all stored data (Development & Admin testing)
  static Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
    await prefs.remove(_profileKey);
    await prefs.remove(_pendingSyncKey);
  }
}
