# Adaptive Review Scheduler

## Purpose

The scheduler adjusts the next review interval using the learner's self-ratings
(`Again`, `Hard`, `Good`, `Easy`). It is a transparent, deterministic,
FSRS-inspired heuristic; it is **not** the FSRS algorithm and does not claim to
estimate scientifically calibrated memory stability.

## Persisted state

- `intervalDays`: integer interval used by the current review queue.
- `stabilityDays`: floating-point interval signal used as the next scheduling
  baseline.
- `easeFactor`: bounded multiplier retained for difficulty analytics and
  interval adjustment.
- `correctCount` and `againCount`: self-reported review outcomes.

Older records without `stabilityDays` remain valid. Their previous
`intervalDays` value is used as the baseline, so the new field can be
introduced without resetting existing review history.

## Scheduling policy

- `Again`: schedules a short retry after ten minutes and resets the repetition
  count.
- `Hard`: grows the stability signal conservatively.
- `Good`: applies the learner's ease factor.
- `Easy`: applies a larger growth factor.
- A higher historical lapse ratio applies a conservative retention adjustment.
- Intervals are bounded between one and 3,650 days (except the short `Again`
  retry). The persisted stability signal is bounded to the same upper range.

The lapse ratio currently uses the saved aggregate history, not a recency-weighted
or per-card calibrated model. This is intentionally simple and should be
validated against real learning outcomes before tuning.

## Product and measurement safeguards

- Self-ratings are signals, not objective tests of knowledge.
- XP is calculated independently from recall ratings.
- Missing or legacy stability data falls back to the prior interval.
- The scheduler is deterministic for the same state and rating.
- A future migration to a calibrated scheduler must preserve existing review
  timestamps and include explicit state-version handling.

## Validation

Unit tests cover JSON round-tripping, legacy records, rating-dependent interval
changes, lapse adjustment, and maximum interval bounds. CI must pass before a
release is considered validated.
