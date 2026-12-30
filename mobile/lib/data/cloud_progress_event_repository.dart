import 'package:supabase_flutter/supabase_flutter.dart';

import 'progress_sync_event.dart';

/// User-scoped event transport. The active Supabase session determines ownership.
abstract interface class CloudProgressEventRepository {
  String get currentUserId;

  Future<void> uploadEvents(List<ProgressSyncEvent> events);

  Future<List<ProgressSyncEvent>> loadEvents({DateTime? receivedAfter});
}

class SupabaseCloudProgressEventRepository
    implements CloudProgressEventRepository {
  SupabaseCloudProgressEventRepository(this._client);

  final SupabaseClient _client;

  @override
  String get currentUserId {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw StateError('Sign in before uploading learning events.');
    }
    return user.id;
  }

  @override
  Future<List<ProgressSyncEvent>> loadEvents({DateTime? receivedAfter}) async {
    const pageSize = 500;
    final all = <ProgressSyncEvent>[];
    var offset = 0;
    while (true) {
      var query = _client
          .from('user_progress_events')
          .select('event_id, device_id, event_type, occurred_at, received_at, payload')
          .eq('user_id', currentUserId);
      if (receivedAfter != null) {
        query = query.gte(
          'received_at',
          receivedAfter.toUtc().toIso8601String(),
        );
      }
      final rows = await query
          .order('received_at')
          .order('event_id')
          .range(offset, offset + pageSize - 1);
      for (final row in rows) {
        final payload = row['payload'];
        if (payload is! Map) {
          throw const FormatException('Cloud event payload must be an object.');
        }
        all.add(ProgressSyncEvent(
          id: row['event_id'] as String,
          deviceId: row['device_id'] as String,
          type: row['event_type'] as String,
          occurredAt: DateTime.parse(row['occurred_at'] as String).toUtc(),
          payload: Map<String, Object?>.from(payload),
        ));
      }
      if (rows.length < pageSize) break;
      offset += pageSize;
    }
    return List.unmodifiable(all);
  }

  @override
  Future<void> uploadEvents(List<ProgressSyncEvent> events) async {
    if (events.isEmpty) return;
    final userId = currentUserId;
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
