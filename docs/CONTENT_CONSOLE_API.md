# WordMaster content console API

Migration `202612300005_content_console_api.sql` exposes the minimum browser-safe RPC surface for a separate editorial console.

- Editors/admins can create immutable draft versions through `create_learning_content_pack_draft`.
- Editors, reviewers and admins can list drafts, retrieve a draft payload and inspect its review history.
- Review and publish actions remain in the role-checked RPCs from migration 004.
- Every function checks the authenticated user and database-assigned role. All functions use a fixed empty search path and fully qualified table/function names.
- The browser uses only the Supabase project URL and anon/publishable key. Never place the service-role key in a browser, mobile bundle, repository, or public environment variable.

Draft versions are immutable: create a higher version rather than updating an existing one. This preserves the reviewed payload. A rejected latest review must be followed by a new review decision before publishing.

## Console implementation

The API is ready for a browser console to call. The visual console, Supabase project configuration, trusted role assignment workflow and live database migration are separate setup tasks; this migration does not make them live automatically.
\nA new draft starts with payload metadata `status: draft` and `reviewRequiredBeforePublication: true`. The review RPC updates these fields atomically with the recorded decision: approval sets them to `approved/false`; rejection returns them to `draft/true`. Publishing revalidates both values.\n