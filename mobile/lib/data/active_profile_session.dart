import 'local_profile_registry.dart';
import 'sqlite_progress_repository.dart';

/// Coordinates profile changes and operations that must not overlap them.
///
/// Cloud sync is executed through [runExclusive], so a profile switch waits
/// for any active sync to finish before closing the old database.
class ActiveProfileSession {
  ActiveProfileSession({
    required LocalProfileRegistry registry,
    required LocalLearningProfile activeProfile,
    required SqliteProgressRepository progressRepository,
  })  : _registry = registry,
        _activeProfile = activeProfile,
        _progressRepository = progressRepository;

  final LocalProfileRegistry _registry;
  LocalLearningProfile _activeProfile;
  SqliteProgressRepository _progressRepository;
  Future<void> _operationQueue = Future<void>.value();
  bool _closed = false;

  LocalProfileRegistry get registry => _registry;
  LocalLearningProfile get activeProfile => _activeProfile;
  SqliteProgressRepository get progressRepository => _progressRepository;

  Future<T> _serialize<T>(Future<T> Function() operation) {
    if (_closed) return Future<T>.error(StateError('Profile session is closed.'));
    final result = _operationQueue.then((_) => operation());
    _operationQueue = result.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return result;
  }

  /// Runs an operation against the current database without allowing a
  /// profile switch to close it before the operation completes.
  Future<T> runExclusive<T>(
    Future<T> Function(SqliteProgressRepository repository) operation,
  ) =>
      _serialize(() => operation(_progressRepository));

  /// Switches to the signed-in account profile, or back to the guest profile
  /// after sign-out. Existing profile data is never merged or relabelled.
  Future<SqliteProgressRepository> switchToUser({
    required String? authUserId,
    required String accountDisplayName,
  }) =>
      _serialize(() async {
        final nextProfile = authUserId == null
            ? await _registry.openOrCreateGuest()
            : await _registry.openOrCreateAccount(
                authUserId: authUserId,
                displayName: accountDisplayName,
              );
        if (nextProfile.id == _activeProfile.id) return _progressRepository;

        final nextRepository = await SqliteProgressRepository.open(
          databasePath: _registry.progressDatabasePathFor(nextProfile),
        );
        try {
          if (!nextProfile.isGuest) {
            await nextRepository.bindToAccount(nextProfile.authUserId!);
          }
        } catch (_) {
          await nextRepository.close();
          rethrow;
        }

        final previousRepository = _progressRepository;
        _activeProfile = nextProfile;
        _progressRepository = nextRepository;
        await previousRepository.close();
        return nextRepository;
      });

  Future<void> close() async {
    if (_closed) return;
    await _serialize(() async {
      await _progressRepository.close();
      await _registry.close();
      _closed = true;
    });
  }
}
