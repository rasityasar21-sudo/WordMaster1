# Remote learning content delivery

## Data model

Published packs live in `public.public_learning_content_packs`. Each row has a stable
`content_id`, monotonically increasing integer `version`, language pair, CEFR level,
publication state and a JSONB payload. The payload follows the bundled pack schema:
`contentId`, `status: approved`, `reviewRequiredBeforePublication: false`, and
a non-empty `words` array with unique IDs and complete translations/examples.

## Client behavior

`StudyContentDeliveryService` requests only rows marked `published`. It audits the
payload again before using it. Missing rows, invalid payloads and network/server errors
fall back to the bundled asset identified by the local manifest. Learning therefore
does not depend on network availability.

The service reports whether the returned pack came from `remote` or `bundled`.
The current implementation does not persist remote packs to disk; the bundled asset is
the offline fallback. A future cache can add expiry/version handling without changing
the delivery interface.

## Security and publishing

Apply `202612300003_remote_learning_content.sql` in the Supabase SQL editor. The
table has public read access only for published rows. There are intentionally no
client-side write policies. Never embed a Supabase service-role key in the mobile app.
A trusted admin backend must validate expert approval and publish packs by setting
`status = 'published'` and `published_at`.

Supabase must be configured in the app before the remote source is constructed.
Until then, pass no remote source and the bundled content remains available.
