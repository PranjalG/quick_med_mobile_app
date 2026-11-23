import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Whether a profile change reached Supabase, and if not, why.
enum ProfileSyncStatus {
  /// Everything is on the server.
  synced,

  /// The phone could not reach Supabase (no internet, DNS, timeout).
  offline,

  /// Supabase was reached but rejected the change because the database is not
  /// fully set up (missing column or missing permission — migrations 011/013).
  serverSetupIncomplete,

  /// Any other server error.
  failed,
}

class UserProfile {
  final String id;
  final String name;
  final String phone;
  final String email;
  final String kotaArea;
  final String addressDetail;
  final double? addressLatitude;
  final double? addressLongitude;

  UserProfile({
    required this.id,
    required this.name,
    required this.phone,
    required this.email,
    required this.kotaArea,
    required this.addressDetail,
    this.addressLatitude,
    this.addressLongitude,
  });

  bool get hasDeliveryCoordinates {
    final lat = addressLatitude;
    final lng = addressLongitude;
    if (lat == null || lng == null) return false;
    if (lat.abs() > 90 || lng.abs() > 180) return false;
    return true;
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      email: json['email'] as String? ?? '',
      kotaArea: json['kota_area'] as String? ?? '',
      addressDetail: json['address_detail'] as String? ?? '',
      addressLatitude: _readDouble(json['address_latitude']),
      addressLongitude: _readDouble(json['address_longitude']),
    );
  }

  static double? _readDouble(Object? value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'phone': phone,
      'email': email,
      'kota_area': kotaArea,
      'address_detail': addressDetail,
      'address_latitude': addressLatitude,
      'address_longitude': addressLongitude,
    };
  }

  UserProfile copyWith({
    String? id,
    String? name,
    String? phone,
    String? email,
    String? kotaArea,
    String? addressDetail,
    double? addressLatitude,
    double? addressLongitude,
    bool clearCoordinates = false,
  }) {
    return UserProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      kotaArea: kotaArea ?? this.kotaArea,
      addressDetail: addressDetail ?? this.addressDetail,
      addressLatitude:
          clearCoordinates ? null : (addressLatitude ?? this.addressLatitude),
      addressLongitude:
          clearCoordinates ? null : (addressLongitude ?? this.addressLongitude),
    );
  }
}

class ProfileService {
  final SupabaseClient _client = Supabase.instance.client;

  /// Columns added by migration 011. Older databases do not have them.
  static const List<String> _coordinateColumns = [
    'address_latitude',
    'address_longitude',
  ];

  String _fileName(String userId) => 'quick_med_profile_$userId.json';

  /// App-private storage that Android does not clear on its own. The old
  /// location (the temp/code_cache folder) can be wiped by the OS at any time,
  /// which made the app forget the profile and re-run setup.
  Future<File> _getLocalFile(String userId) async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/${_fileName(userId)}');
  }

  File _legacyLocalFile(String userId) =>
      File('${Directory.systemTemp.path}/${_fileName(userId)}');

  /// Local-cache key marking edits that have not fully reached Supabase yet.
  static const String _pendingSyncKey = '_pending_sync';

  /// Uploads a profile edit that is saved on the phone but not yet on the
  /// server. Returns [ProfileSyncStatus.synced] when nothing is pending.
  Future<ProfileSyncStatus> syncPending(String userId) async {
    final local = await _readLocal(userId);
    if (local == null || !local.pendingSync) return ProfileSyncStatus.synced;

    final status = await _upsertRemote(local.profile);
    if (status == ProfileSyncStatus.synced) await _saveLocal(local.profile);
    return status;
  }

  Future<UserProfile?> fetchProfile(String userId) async {
    final local = await _readLocal(userId);

    // An edit that never fully reached the server must not be overwritten by
    // the older server row. Retry the upload; until it fully succeeds, keep
    // showing the phone's copy.
    if (local != null && local.pendingSync) {
      final status = await syncPending(userId);
      if (status != ProfileSyncStatus.synced) return local.profile;
    }

    try {
      final response = await _client
          .from('profiles')
          .select()
          .eq('id', userId)
          .maybeSingle();

      if (response != null) {
        final profile = UserProfile.fromJson(response);
        await _saveLocal(profile);
        return profile;
      }
    } catch (e) {
      debugPrint('Supabase fetchProfile failed, attempting local fallback: $e');
    }

    return local?.profile;
  }

  /// Saves on the phone first, then to Supabase.
  ///
  /// Anything other than [ProfileSyncStatus.synced] means the profile is kept
  /// on the phone and retried later ([syncPending]), but server features such
  /// as placing an order cannot see the change yet.
  Future<ProfileSyncStatus> saveProfile(UserProfile profile) async {
    await _saveLocal(profile, pendingSync: true);
    final status = await _upsertRemote(profile);
    if (status == ProfileSyncStatus.synced) await _saveLocal(profile);
    return status;
  }

  Future<ProfileSyncStatus> _upsertRemote(UserProfile profile) async {
    final json = profile.toJson();
    try {
      await _client.from('profiles').upsert(json);
      debugPrint('Profile successfully saved to Supabase');
      return ProfileSyncStatus.synced;
    } on PostgrestException catch (e) {
      // A database without migration 011 rejects the whole row because of the
      // map-pin columns. Save everything else (name, area, street) so the
      // server still knows setup is done; the pin stays pending on the phone.
      final missingPinColumn = e.code == 'PGRST204' &&
          _coordinateColumns.any((c) => e.message.contains(c));
      if (missingPinColumn) {
        debugPrint(
          'profiles is missing the map-pin columns — apply '
          'supabase/migrations/013_firebase_anon_access.sql. '
          'Saving the rest of the profile without them.',
        );
        try {
          await _client.from('profiles').upsert(
                {...json}
                  ..removeWhere((k, _) => _coordinateColumns.contains(k)),
              );
        } catch (retry) {
          debugPrint(
              'Supabase saveProfile retry failed, kept on device: $retry');
          return _classify(retry);
        }
        return ProfileSyncStatus.serverSetupIncomplete;
      }
      debugPrint(
        'Supabase saveProfile failed, kept on device: '
        '${e.code} ${e.message}',
      );
      return _classify(e);
    } catch (e) {
      debugPrint('Supabase saveProfile failed, kept on device: $e');
      return _classify(e);
    }
  }

  ProfileSyncStatus _classify(Object error) {
    if (error is PostgrestException) {
      final code = error.code ?? '';
      // PGRST204: unknown column. 42501: permission / RLS. 42703: undefined
      // column. All mean the database is behind the app's migrations.
      if (code == 'PGRST204' || code == '42501' || code == '42703') {
        return ProfileSyncStatus.serverSetupIncomplete;
      }
      return ProfileSyncStatus.failed;
    }
    // No HTTP response at all: DNS failure, no connection, timeout. Supabase
    // wraps socket errors in http's ClientException, which this package does
    // not depend on directly, so match it by its text as well.
    final text = error.toString();
    if (error is SocketException ||
        error is TimeoutException ||
        error is HandshakeException ||
        text.contains('SocketException') ||
        text.contains('ClientException') ||
        text.contains('Failed host lookup')) {
      return ProfileSyncStatus.offline;
    }
    return ProfileSyncStatus.failed;
  }

  Future<({UserProfile profile, bool pendingSync})?> _readLocal(
    String userId,
  ) async {
    try {
      var file = await _getLocalFile(userId);
      if (!await file.exists()) {
        // Pick up a profile cached at the old temp-folder location.
        final legacy = _legacyLocalFile(userId);
        if (!await legacy.exists()) return null;
        file = legacy;
      }
      final content = await file.readAsString();
      final json = jsonDecode(content) as Map<String, dynamic>;
      return (
        profile: UserProfile.fromJson(json),
        pendingSync: json[_pendingSyncKey] == true,
      );
    } catch (e) {
      debugPrint('Failed to read local profile: $e');
    }
    return null;
  }

  Future<void> _saveLocal(
    UserProfile profile, {
    bool pendingSync = false,
  }) async {
    try {
      final file = await _getLocalFile(profile.id);
      await file.writeAsString(
        jsonEncode({...profile.toJson(), _pendingSyncKey: pendingSync}),
      );
      debugPrint('Profile successfully saved to local file: ${file.path}');
    } catch (e) {
      debugPrint('Failed to write local profile: $e');
    }
  }
}
