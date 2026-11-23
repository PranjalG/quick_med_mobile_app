import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:quick_med/services/auth_service.dart';
import 'package:quick_med/services/supabase_auth_bridge.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PrescriptionException implements Exception {
  final String message;
  const PrescriptionException(this.message);

  @override
  String toString() => message;
}

class Prescription {
  final String id;
  final String orderId;
  final String storagePath;
  final String status; // pending_review | approved | rejected
  final String? reviewNotes;

  const Prescription({
    required this.id,
    required this.orderId,
    required this.storagePath,
    required this.status,
    this.reviewNotes,
  });

  factory Prescription.fromJson(Map<String, dynamic> json) => Prescription(
        id: json['id'] as String? ?? '',
        orderId: json['order_id'] as String? ?? '',
        storagePath: json['storage_path'] as String? ?? '',
        status: json['status'] as String? ?? 'pending_review',
        reviewNotes: json['review_notes'] as String?,
      );

  bool get isPending => status == 'pending_review';
  bool get isApproved => status == 'approved';
  bool get isRejected => status == 'rejected';
}

/// Uploads prescription images and tracks their review state.
///
/// Images live in the private `prescriptions` bucket under `{uid}/...`, which
/// is what the storage policies key on. They are never publicly readable —
/// display always goes through a short-lived signed URL.
class PrescriptionService {
  PrescriptionService({SupabaseClient? client, ImagePicker? picker})
      : _client = client ?? Supabase.instance.client,
        _picker = picker ?? ImagePicker();

  final SupabaseClient _client;
  final ImagePicker _picker;

  static const String bucket = 'prescriptions';

  /// Prompts for an image. Returns null if the user backs out.
  Future<XFile?> pick({required bool fromCamera}) {
    return _picker.pickImage(
      source: fromCamera ? ImageSource.camera : ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 2000,
    );
  }

  Future<void> _ensureSupabaseSession() async {
    try {
      await SupabaseAuthBridge.syncSessionFromFirebase(forceRefresh: true);
    } on SupabaseSessionException catch (error) {
      throw PrescriptionException(error.message);
    }
  }

  String? _resolveUserId() => AuthService.currentUserId;

  static String _mimeForExtension(String ext) {
    switch (ext) {
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'jpg':
      case 'jpeg':
      default:
        return 'image/jpeg';
    }
  }

  /// Uploads [file] for [orderId] and records it for doctor review.
  Future<Prescription> upload({
    required XFile file,
    String? orderId,
  }) async {
    await _ensureSupabaseSession();

    final subject = _resolveUserId();
    if (subject == null) {
      throw const PrescriptionException(
        'You need to be signed in to upload a prescription.',
      );
    }

    final ext = file.name.split('.').last.toLowerCase();
    final safeExt =
        (ext == 'png' || ext == 'jpg' || ext == 'jpeg' || ext == 'webp')
            ? ext
            : 'jpg';
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final path = '$subject/${orderId ?? 'standalone'}-$stamp.$safeExt';
    final mime = _mimeForExtension(safeExt);

    try {
      await _client.storage.from(bucket).upload(
            path,
            File(file.path),
            fileOptions: FileOptions(
              contentType: mime,
              upsert: false,
            ),
          );
    } on StorageException catch (error) {
      debugPrint(
        'prescription upload failed: ${error.statusCode} ${error.message}',
      );
      throw PrescriptionException(_friendlyStorage(error));
    }

    try {
      final row = await _client
          .from('prescriptions')
          .insert({
            'user_id': subject,
            if (orderId != null) 'order_id': orderId,
            'storage_path': path,
          })
          .select()
          .single();
      return Prescription.fromJson(row);
    } on PostgrestException catch (error) {
      debugPrint(
        'prescription row insert failed: ${error.code} ${error.message}',
      );
      await _removeOrphan(path);
      throw PrescriptionException(_friendlyPostgrest(error));
    } catch (error) {
      debugPrint('prescription row insert failed: $error');
      await _removeOrphan(path);
      throw const PrescriptionException(
        'Could not save the prescription. Check your connection and try again.',
      );
    }
  }

  /// Deletes an image whose `prescriptions` row could not be created, so the
  /// bucket does not fill up with files nothing points to. Best effort.
  Future<void> _removeOrphan(String path) async {
    try {
      await _client.storage.from(bucket).remove([path]);
    } catch (error) {
      debugPrint('could not remove orphaned prescription image $path: $error');
    }
  }

  static const String _setupHint =
      'run supabase/migrations/013_firebase_anon_access.sql in the Supabase '
      'SQL Editor';

  String _friendlyStorage(StorageException error) {
    final code = error.statusCode ?? '';
    final message = error.message.toLowerCase();
    if (message.contains('mime') || message.contains('mimetype')) {
      return 'That image type is not supported. Use JPG, PNG or WebP.';
    }
    if (message.contains('size') || code == '413') {
      return 'That image is larger than 10 MB. Choose a smaller photo.';
    }
    // Storage reports both a missing bucket and an RLS denial as "not found"
    // to callers who cannot see the bucket, so treat them together.
    if (code == '403' ||
        code == '404' ||
        message.contains('row-level security') ||
        message.contains('bucket') ||
        message.contains('unauthorized')) {
      return kDebugMode
          ? 'Upload blocked by Supabase Storage — make sure migration 007 '
              '(bucket) is applied, then $_setupHint.'
          : 'We couldn\'t upload your prescription right now. Please try again '
              'later.';
    }
    return 'Could not upload the prescription. Check your connection and try '
        'again.';
  }

  String _friendlyPostgrest(PostgrestException error) {
    return switch (error.code) {
      '42501' => kDebugMode
          ? 'Saving the prescription was blocked (permission). $_setupHint.'
          : 'We couldn\'t save your prescription right now. Please try again.',
      '23503' =>
        'Your profile isn\'t on our server yet. Open Profile, pull down to '
            'refresh, then try again.',
      _ => 'The image uploaded but could not be saved. Please try again.',
    };
  }

  /// Short-lived signed URL for viewing a private prescription image.
  Future<String> signedUrl(String storagePath,
      {Duration validFor = const Duration(minutes: 10)}) {
    return _client.storage
        .from(bucket)
        .createSignedUrl(storagePath, validFor.inSeconds);
  }

  Future<Prescription?> forOrder(String orderId) async {
    final row = await _client
        .from('prescriptions')
        .select()
        .eq('order_id', orderId)
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle();
    return row == null ? null : Prescription.fromJson(row);
  }

  Future<bool> isStaff(String uid) async {
    try {
      final row = await _client
          .from('profiles')
          .select('role')
          .eq('id', uid)
          .maybeSingle();
      final role = row?['role'] as String?;
      return role == 'doctor' || role == 'admin';
    } catch (_) {
      return false;
    }
  }

  Future<List<PendingReview>> fetchQueue({int limit = 50}) async {
    final List<dynamic> rows = await _client
        .from('prescriptions')
        .select(
          'id, order_id, storage_path, status, created_at, user_id, '
          'orders(total_amount, status, '
          'order_items(quantity, medicines(name, prescription_required)))',
        )
        .eq('status', 'pending_review')
        .order('created_at', ascending: true)
        .limit(limit);

    return rows
        .map((r) => PendingReview.fromJson(r as Map<String, dynamic>))
        .toList();
  }

  Future<void> review({
    required String prescriptionId,
    required bool approve,
    String? notes,
  }) async {
    try {
      await _client.rpc('review_prescription', params: {
        'prescription_id': prescriptionId,
        'approve': approve,
        'notes': notes,
      });
    } on PostgrestException catch (error) {
      throw PrescriptionException(switch (error.code) {
        '42501' => 'Only doctors can review prescriptions.',
        '23505' => 'This prescription has already been reviewed.',
        '23503' => 'That prescription no longer exists.',
        'PGRST202' =>
          'Review is unavailable — run supabase/migrations/009_review_prescription.sql.',
        _ => error.message,
      });
    }
  }
}

/// One row of the doctor review queue.
class PendingReview {
  final String id;
  final String orderId;
  final String storagePath;
  final DateTime? createdAt;
  final double orderTotal;
  final List<String> itemNames;

  const PendingReview({
    required this.id,
    required this.orderId,
    required this.storagePath,
    this.createdAt,
    this.orderTotal = 0,
    this.itemNames = const [],
  });

  factory PendingReview.fromJson(Map<String, dynamic> json) {
    final order = json['orders'];
    final items = order is Map<String, dynamic>
        ? (order['order_items'] as List<dynamic>? ?? const [])
        : const [];

    return PendingReview(
      id: json['id'] as String? ?? '',
      orderId: json['order_id'] as String? ?? '',
      storagePath: json['storage_path'] as String? ?? '',
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? ''),
      orderTotal: order is Map<String, dynamic>
          ? (order['total_amount'] as num?)?.toDouble() ?? 0
          : 0,
      itemNames: items.map((e) {
        final m = (e as Map<String, dynamic>)['medicines'];
        final qty = (e['quantity'] as num?)?.toInt() ?? 1;
        final name = m is Map<String, dynamic>
            ? (m['name'] as String? ?? 'Unknown')
            : 'Unknown';
        return qty > 1 ? '$name x$qty' : name;
      }).toList(),
    );
  }

  String get reference => orderId.isEmpty
      ? '#${id.substring(0, 8).toUpperCase()}'
      : '#${orderId.substring(0, 8).toUpperCase()}';
}
