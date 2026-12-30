import 'package:supabase_flutter/supabase_flutter.dart';

/// Cloud persistence for the signed-in learner's progress snapshot.
///
/// Ownership is always derived from the active Supabase session. Callers
/// cannot supply another user's ID.
abstract interface class CloudProgressRepository {
  Future<Map<String, dynamic>?> loadSnapshot();

  Future<void> saveSnapshot(Map<String, Object?> snapshot);
}

class SupabaseCloudProgressRepository implements CloudProgressRepository {
  SupabaseCloudProgressRepository(this._client);

  final SupabaseClient _client;

  String get _userId {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw StateError('A signed-in user is required for cloud sync.');
    }
    return user.id;
  }

  @override
  Future<Map<String, dynamic>?> loadSnapshot() async {
    final row = await _client
        .from('user_progress_snapshots')
        .select('snapshot')
        .eq('user_id', _userId)
        .maybeSingle();
    final snapshot = row?['snapshot'];
    if (snapshot == null) return null;
    if (snapshot is! Map) {
      throw const FormatException('Invalid cloud progress snapshot.');
    }
    return Map<String, dynamic>.from(snapshot);
  }

  @override
  Future<void> saveSnapshot(Map<String, Object?> snapshot) async {
    await _client.from('user_progress_snapshots').upsert(
      {
        'user_id': _userId,
        'snapshot': snapshot,
        'schema_version': 1,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      onConflict: 'user_id',
    );
  }
}
