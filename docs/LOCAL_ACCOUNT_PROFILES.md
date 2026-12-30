# Local account profiles and safe account switching

## Status

The local profile registry is implemented in `mobile/lib/data/local_profile_registry.dart`. A profile-aware startup factory in `mobile/lib/data/profiled_progress_startup.dart` is now used by `mobile/lib/main.dart`. It reads the legacy database owner, migrates the database and WAL into that owner's isolated profile, and retains unbound legacy/SharedPreferences progress in the guest profile. Startup tests cover unbound legacy data, account-bound legacy data, and the SharedPreferences-only path. Account profiles are bound to their authenticated UUID before sync. Sync now asserts an existing binding and cannot silently claim a guest profile. The migrator refuses to overwrite an unrelated existing profile database and recovers only copies marked as started. Multi-account switching and explicit guest-to-account linking are not yet available in the UI.

## Problem

The current SQLite progress database is bound to the first authenticated Supabase user. This is intentionally conservative: a second account cannot upload or download against the first account's local progress. Removing that guard without isolating local data would risk cross-account disclosure.

## Decision

Use one local progress database per local profile, rather than changing the owner of a shared database in place.

Each local profile has:
- A random, non-secret local profile ID generated on-device.
- An optional Supabase user UUID association.
- Its own progress snapshot, event outbox, imported event IDs, and cloud sync cursor.
- A display label derived from the authenticated email only for UI; never use email as a database key.

The installation ID remains device-scoped. Profile ID and Supabase user ID are separate identifiers and must not be interchangeable.

## Account lifecycle

1. **Guest start:** create or reuse a guest profile. All learning works offline.
2. **Sign in from guest:** show a clear confirmation before associating guest progress with the authenticated account. Do not silently upload guest data.
3. **Existing account on this device:** reopen that account's existing local profile; do not merge it with the currently active profile.
4. **New account on this device:** create a fresh profile with an empty progress snapshot. Keep the guest profile intact.
5. **Sign out:** switch to an explicit guest profile or a signed-out landing state. Never relabel the old account's database as guest data.
6. **Switch account:** require an explicit user action and switch profile context before any sync can run.
7. **Delete local profile:** require confirmation and explain whether unsynced records will be permanently removed. Do not delete cloud data as a side effect.
8. **Account deletion:** implement separately through a server-authorized flow; local deletion alone is not account deletion.

## Storage and synchronization invariants

- Every SQLite repository instance is opened for exactly one local profile.
- Every cloud sync call derives its user UUID from the current Supabase session; the caller cannot supply an arbitrary user UUID.
- Before sync, the profile's associated user UUID must equal the current authenticated user UUID.
- A profile may be associated with at most one Supabase user.
- An account may have one local profile per installation; cloud event IDs remain unique per user.
- Profile switching must close the previous repository and cancel/await in-flight sync before opening the next profile.
- Never copy one profile's outbox, cloud cursor, or imported event IDs into another profile.
- Guest-to-account linking is an explicit one-time association, not a blind snapshot overwrite. Existing cloud and guest events need a deterministic conflict/deduplication policy before enabling this flow.

## Implementation sequence

1. Complete profile-aware startup and account-safe legacy migration. (Implemented; CI verification pending.)
2. Add explicit UI for guest-to-account linking with informed consent and a deterministic event merge policy.
3. Add account switching and sign-out destination UI.
4. Add sync cancellation/serialization across profile changes.
5. Test two accounts and a guest profile on the same installation, including offline events and interrupted uploads.
6. Only then enable multi-account switching in the UI.

## Release gates

- No profile can read another profile's local snapshot or outbox.
- Switching accounts never uploads the previous profile's pending events under the new account.
- Guest progress is never discarded or uploaded without informed user confirmation.
- Account switching during an active sync cannot change the identity used by that sync.
- Migration tests prove existing users retain their current progress.
