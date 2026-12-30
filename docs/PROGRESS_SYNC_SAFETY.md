# Progress sync safety

The first sync coordinator is intentionally non-destructive.

## Current behavior

- If the cloud has no snapshot, upload the local progress snapshot.
- If local and cloud snapshots are equivalent JSON data, report that they are in sync.
- If both snapshots exist and differ, report a conflict and leave both copies untouched.

## Why conflicts are not auto-merged yet

Progress contains cumulative counters, daily aggregates, review schedules, XP rewards,
and idempotency keys. Adding aggregate counters from two devices can double-count the
same activity; choosing the latest whole snapshot can erase valid work on the other
device. The current implementation therefore refuses to overwrite either copy.

## Next requirements

1. Store per-activity events with globally unique IDs, rather than relying only on
   daily aggregate snapshots.
2. Add server-side revision checks / compare-and-swap writes.
3. Implement deterministic merge rules for event IDs, review states, streaks, and
   daily statistics.
4. Add an explicit conflict screen and tests for offline edits on two devices.
5. Run integration tests against a disposable Supabase project before enabling
   automatic background sync.

This coordinator is not yet wired into app startup or session completion. It is a
tested service boundary, not a claim that multi-device sync is live.
