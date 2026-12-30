# Local account profiles and safe account switching

## Status

The local profile registry foundation is implemented in `mobile/lib/data/local_profile_registry.dart` with tests in `mobile/test/local_profile_registry_test.dart`. It can create/reopen guest profiles, create/reopen account profiles, list and activate profiles, and derive opaque per-profile database filenames. Registry mutations are serialized; a partial unique index enforces one guest profile, and authenticated user IDs are unique. A non-destructive migrator is implemented in `mobile/lib/data/legacy_progress_database_migrator.dart`, with coverage in `mobile/test/legacy_progress_database_migrator_test.dart`. It can read the old `sync_account_id` in read-only mode, copy the legacy database and its WAL sidecar, preserve the source, write a completion marker, and recover interrupted copies. It is intentionally not wired into app startup yet: the next step is to build and test the profile-aware startup factory so the legacy database is always copied into the matching account profile (or guest profile when unbound), never into the wrong user's profile. Multi-account switching is not available in the UI.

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

1. Identify the legacy database's account binding, then run the tested non-destructive migration into the matching profile; unbound legacy data goes to guest only after explicit ownership rules are applied.
2. Add a profile-aware database factory and repository lifecycle tests.
3. Add account-to-profile association and mismatch tests.
4. Add explicit UI for guest linking, account switching, and sign-out destination.
5. Add sync cancellation/serialization across profile changes.
6. Test two accounts and a guest profile on the same installation, including offline events and interrupted uploads.
7. Only then enable multi-account switching in the UI.

## Release gates

- No profile can read another profile's local snapshot or outbox.
- Switching accounts never uploads the previous profile's pending events under the new account.
- Guest progress is never discarded or uploaded without informed user confirmation.
- Account switching during an active sync cannot change the identity used by that sync.
- Migration tests prove existing users retain their current progress.
