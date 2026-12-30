# Supabase backend setup

WordMaster uses Supabase for authentication and private cloud data. The app remains usable in local-only mode until a project is configured.

## 1. Create the Supabase project

Create a project in the Supabase dashboard. Keep the project URL and publishable key available for local builds. Never put a service-role key in a mobile app or commit it to Git.

## 2. Apply the database migration

Run both SQL migrations in order in the project's SQL Editor, or apply them with the Supabase CLI:

1. `supabase/migrations/202612300001_initial_user_data.sql`
2. `supabase/migrations/202612300002_progress_events.sql`

The migration creates:
- `user_profiles`: minimal user profile row.
- `user_progress_snapshots`: private progress JSON snapshot (legacy/bootstrap path).
- `user_learning_settings`: private learning preferences.
- `user_progress_events`: append-only, user-scoped event history with unique `(user_id, event_id)` keys.

Row Level Security is enabled on all four tables. Policies scope reads and writes to the authenticated user's own UUID. The app must use the publishable key; authorization is enforced by the user's session and RLS, not by hiding a client key.

## 3. Configure a local build

Pass the project values at build time:

```sh
flutter run \
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co \
  --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY
```

Do not replace the publishable key with a service-role or secret key. Do not commit real project credentials. When the values are absent, WordMaster skips Supabase initialization and continues in local-only mode.

## 4. Current implementation boundary

- Supabase client initialization is conditional and does not block offline/local-only startup.
- `AuthRepository` and `SupabaseAuthRepository` provide sign-up, sign-in, sign-out and auth-state access.
- The home screen exposes an account page when Supabase is configured. It supports email/password sign-up and sign-in, plus sign-out.
- `CloudProgressRepository` reads and writes only the current authenticated user's progress snapshot.
- The account screen offers a manual sync action. The app also retries while active, on sign-in, on resume, and after returning from a lesson.
- Sync first binds this local progress database to the first authenticated account, then uploads local events in batches of up to 100 and downloads recent cloud events into SQLite. Imported event IDs are stored locally, so repeated downloads do not double-count sessions or XP. A different account is blocked from syncing on the same local database to prevent accidental cross-account data disclosure; account switching/local multi-account profiles are not implemented yet.
- Remote word-review states use the newest review timestamp. Learning results and study durations are deduplicated by session ID; activity XP is recomputed using the app's XP policy and completion key. Event payloads preserve the originating device's local calendar day, and streaks are reconciled from the merged completion history to avoid timezone and out-of-order arrival errors. SQLite writes are serialized to prevent concurrent snapshot races. If an existing event ID arrives with a different payload, the merge is rejected instead of silently accepting inconsistent data.
- Event sync requires both SQL migrations to be applied to the configured Supabase project. The first sync downloads the available event history; later syncs use a persisted server-received timestamp with a 24-hour overlap to tolerate clock skew. Local event IDs make overlap processing idempotent.
- Snapshot sync remains a protected bootstrap/conflict path and does not overwrite different snapshots automatically. Events created before event logging was introduced are not reconstructed from cloud snapshots on another device. Account deletion, password reset, email confirmation UX, and deep-link handling remain future work.
- The SQL migration has been committed but has not been applied to a live Supabase project in this repository workflow.

## Security checklist before public release

- Confirm RLS is enabled and test cross-user access is denied.
- Configure email confirmation and password reset redirect URLs.
- Add platform deep-link configuration before enabling email-link or OAuth flows.
- Add explicit Android internet permission to the generated Android manifest.
- Add account deletion and data export flows.
- Never log passwords, access tokens, refresh tokens, or full private progress snapshots.
