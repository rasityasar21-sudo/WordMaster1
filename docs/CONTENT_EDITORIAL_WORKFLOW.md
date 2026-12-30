# Editorial workflow for WordMaster content

## Roles

The editorial workflow uses three server-assigned roles:
- `content_editor`: can publish a draft only after its latest review is approved.
- `content_reviewer`: can approve or reject a draft version and leave notes.
- `content_admin`: can review and publish.

Role assignments are stored in `wordmaster_user_roles`. There are no client insert/update/delete grants or policies for this table. Assign roles only through a trusted administrative process using the Supabase service role. Never put that key in an app.

## Review and publication sequence

1. A trusted content-management backend creates or updates a draft row in `public_learning_content_packs`.
2. A reviewer checks the exact `content_id` and `version`, then calls `review_learning_content_pack(content_id, version, decision, notes)`.
3. An editor or admin calls `publish_learning_content_pack(content_id, version)`.
4. The database checks the latest review decision, payload metadata, non-empty words, required fields, and uniqueness of word IDs and vocabulary entries before changing status to published.
5. The mobile app can read only published rows under the existing RLS policy.

A new edit must use a new version and receive a new review. Multiple versions are retained; publishing a newer version retires the previously published version. The client therefore sees only the current published version. The database does not permit a rejected latest review to be bypassed by an older approval.

## Migration

Apply `202612300004_content_editorial_workflow.sql` after migrations 001–003. Create the first editor/reviewer/admin role assignments through a trusted server-side process. The SQL migration provides secure review and publish operations; it does not itself create a visual admin panel or a draft-authoring interface.
