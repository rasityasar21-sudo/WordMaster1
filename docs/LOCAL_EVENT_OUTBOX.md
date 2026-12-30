# Local progress event outbox

The app now wraps its normal progress repository with an event-recording decorator.
Successful repository operations append compact, non-secret event payloads to a
SharedPreferences outbox. An installation identifier is generated once and reused
for subsequent launches.

Recorded operations:
- word review state saved
- study duration recorded
- learning result recorded
- activity completion with XP reward

Events are currently stored on-device only. They are not yet uploaded to Supabase,
and local progress plus the outbox are not one atomic database transaction. A process
failure between those writes can leave a progress change without its corresponding
event. Before enabling cloud sync, move both into a transactional local database
(for example SQLite/Drift) and add an outbox reconciliation check.

Event payloads intentionally exclude account credentials and contact information.