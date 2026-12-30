import 'guest_progress_merge_preview.dart';
import 'sqlite_progress_repository.dart';

/// Explicit, account-scoped guest-to-account transfer.
/// Constructing a preview never changes either profile. The caller must only
/// call [confirmAndImport] after an affirmative user action.
class GuestProgressMergeService {
  const GuestProgressMergeService({
    required SqliteProgressRepository guestRepository,
    required SqliteProgressRepository accountRepository,
    required String accountUserId,
  })  : _guest = guestRepository,
        _account = accountRepository,
        _accountUserId = accountUserId;

  final SqliteProgressRepository _guest;
  final SqliteProgressRepository _account;
  final String _accountUserId;

  Future<GuestProgressMergePreview> preview() async {
    await _guest.assertUnboundGuestProfile();
    await _account.assertBoundToAccount(_accountUserId);
    final guestEvents = await _guest.loadAllEvents();
    final accountEvents = await _account.loadAllEvents();
    return GuestProgressMergePreview.create(
      guestEvents: guestEvents,
      accountEvents: accountEvents,
    );
  }

  /// Imports the latest guest event history after the UI has obtained consent.
  /// Account snapshot and imported event IDs are committed in one SQLite
  /// transaction. Imported events remain pending so they sync under this
  /// account, not under the guest identity. Guest data is retained unchanged.
  Future<int> confirmAndImport({required bool userConfirmed}) async {
    if (!userConfirmed) {
      throw StateError('Guest progress import requires explicit confirmation.');
    }
    await _guest.assertUnboundGuestProfile();
    await _account.assertBoundToAccount(_accountUserId);
    // This check prevents writing into an unclaimed or differently owned
    // account database.
    final accountEvents = await _account.loadAllEvents();
    final guestEvents = await _guest.loadAllEvents();
    final preview = GuestProgressMergePreview.create(
      guestEvents: guestEvents,
      accountEvents: accountEvents,
    );
    if (!preview.canMerge) {
      throw StateError(
        'Guest progress cannot be merged because event IDs or event types conflict.',
      );
    }
    return _account.mergeRemoteEvents(
      guestEvents,
      markAsUploaded: false,
    );
  }
}
