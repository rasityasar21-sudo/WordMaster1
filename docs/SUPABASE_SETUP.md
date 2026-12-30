# Supabase backend setup

WordMaster uses Supabase for authentication and private cloud data. The app remains usable in local-only mode until a project is configured.

## 1. Create the Supabase project

Create a project in the Supabase dashboard. Keep the project URL and publishable key available for local builds. Never put a service-role key in a mobile app or commit it to Git.

## 2. Apply the database migration

Run the SQL in `supabase/migrations/202612300001_initial_user_data.sql` in the project's SQL Editor, or apply it with the Supabase CLI.

The migration creates:
- `user_profiles`: minimal user profile row.
- `user_progress_snapshots`: private progress JSON snapshot.
- `user_learning_settings`: private learning preferences.

Row Level Security is enabled on all three tables. Policies scope reads and writes to the authenticated user's own UUID. The app must use the publishable key; authorization is enforced by the user's session and RLS, not by hiding a client key.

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
- Cloud persistence is not yet automatically connected to the local progress repository. Conflict resolution, background sync, password reset, email confirmation UX, and deep-link handling remain future work.
- The SQL migration has been committed but has not been applied to a live Supabase project in this repository workflow.

## Security checklist before public release

- Confirm RLS is enabled and test cross-user access is denied.
- Configure email confirmation and password reset redirect URLs.
- Add platform deep-link configuration before enabling email-link or OAuth flows.
- Add explicit Android internet permission to the generated Android manifest.
- Add account deletion and data export flows.
- Never log passwords, access tokens, refresh tokens, or full private progress snapshots.
