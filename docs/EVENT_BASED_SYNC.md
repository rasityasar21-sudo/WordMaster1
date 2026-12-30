# Event-based progress synchronization

## Event contract

ProgressSyncEvent is an immutable record with a globally unique ID, installation ID,
event type, UTC timestamp, and small JSON payload. UUIDs are recommended for IDs.
Never include passwords, access tokens, email addresses, or unnecessary personal data.

## Merge contract

- Same ID and same canonical content: deduplicate and keep one event.
- Same ID with different content: stop and report an ID collision.
- Different IDs: union and sort by UTC timestamp, then ID.
- The merger never modifies local or cloud snapshots.

## Current limitation

This is only the event model and deterministic merge primitive. Learning screens still
update the aggregate LearnerProgress snapshot directly; they do not yet emit this event
stream. The event ledger must be integrated into repository operations before it can
become the source of truth for cloud sync.

Do not calculate XP, streaks, or daily analytics by adding aggregate snapshots.
Rebuild those values from deduplicated events with explicit policy rules.