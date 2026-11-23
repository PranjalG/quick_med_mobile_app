import 'package:flutter/foundation.dart';
import 'package:quick_med/services/profile_service.dart';

/// User-facing text for a profile save that did not fully reach Supabase.
/// Returns null for [ProfileSyncStatus.synced].
String? profileSyncProblem(ProfileSyncStatus status) => switch (status) {
      ProfileSyncStatus.synced => null,
      ProfileSyncStatus.offline =>
        'Saved on this phone. No internet right now — it will sync '
            'automatically when you\'re back online.',
      ProfileSyncStatus.serverSetupIncomplete => kDebugMode
          ? 'Saved on this phone. The server rejected it because the database '
              'is not fully set up — run Supabase migration 013.'
          : 'Saved on this phone. We couldn\'t update your account yet; '
              'we\'ll retry automatically.',
      ProfileSyncStatus.failed =>
        'Saved on this phone. Syncing failed; we\'ll retry automatically.',
    };
