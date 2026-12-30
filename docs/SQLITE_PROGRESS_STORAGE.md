# Transactional local progress storage

The Flutter app now uses SQLite as its primary progress store.

## Data model
- `progress_snapshot`: one versioned JSON snapshot for the current learner.
- `progress_events`: append-only event outbox with a nullable `uploaded_at` marker.
- `app_metadata`: installation identifier persisted in the same database.

Every repository mutation writes the resulting progress snapshot and its event
inside one SQLite transaction. If the transaction fails, the in-memory working
repository is restored to the previous snapshot and the operation reports failure.

Pending events can be read in insertion order and marked uploaded without deleting
their audit records. This is groundwork only: Supabase upload, server acknowledgments,
retry/backoff, and multi-device conflict resolution are not connected yet.

## Legacy migration
At startup, the app reads the existing SharedPreferences progress snapshot. SQLite
imports it only when no SQLite snapshot exists, so later launches do not overwrite
newer SQLite progress with stale legacy data. Settings remain in SharedPreferences.

The previous SharedPreferences event outbox is retained in code for compatibility
but is no longer the active progress event store. Historical outbox entries are not
automatically imported by this migration.

## Verification
SQLite repository tests cover persistence after reopening the database, event queue
acknowledgment, and idempotent learning-session recording. CI must pass before this
change is considered validated.