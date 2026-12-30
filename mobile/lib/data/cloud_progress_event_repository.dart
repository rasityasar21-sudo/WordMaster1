import 'package:supabase_flutter/supabase_flutter.dart';

import 'progress_sync_event.dart';

/// User-scoped event transport. The active Supabase session determines ownership.
abstract interface class CloudProgressEventRepository {
  Future<void> uploadEvents(List<ProgressSyncEvent> events);
}

class SupabaseCloudProgressEventRepository
    implements CloudProgressEventRepository {
  SupabaseCloudProgressEventRepository(this._client);

  final SupabaseClient _client;

  String get _userId {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw StateError('Sign in before uploading learning events.');
    }
    return user.id;
  }

  @override
  Future<void> uploadEvents(List<ProgressSyncEvent> events) async {
    if (events.isEmpty) return;
    final userId = _userId;
    final rows = events.map((event) => {
      'user_id': userId,
      'event_id': event.id,
      'device_id': event.deviceId,
      'event_type': event.type,
      'occurred_at': event.occurredAt.toUtc().toIso8601String(),
      'payload': event.payload,
      'schema_version': 1,
    }).toList(growable: false);

    // Event IDs are unique per user. Re-uploading after a network timeout is safe.
    await _client.from('user_progress_events').upsert(
      rows,
      onConflict: 'user_id,event_id',
      ignoreDuplicates: true,
    );
  }
}
