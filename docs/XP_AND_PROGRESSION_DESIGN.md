# WordMaster XP and Progression Design

## Product principle

XP rewards completed learning activities, not individual answers or self-ratings.
A learner is not punished for honestly marking a word as difficult. Recall quality
is tracked separately and is used by the spaced-repetition scheduler.

## Initial activity rewards

| Activity | XP |
|---|---:|
| New vocabulary lesson | 20 |
| Vocabulary review session | 15 |
| Grammar lesson | 25 |
| Listening lesson | 20 |
| Speaking practice | 20 |
| Reading lesson | 20 |

These are initial product values and should be tuned using learning and retention
data after a real pilot. They are not claims about equivalent educational value.

## Separate progress dimensions

- XP: completed learning activity volume.
- Level: lifetime XP milestones (to be implemented).
- Recall rate: self-reported recall quality, never an XP multiplier.
- Vocabulary mastery: spaced-repetition state and successful reviews over time.
- Daily goal: time or completed activities against the learner's chosen target.
- Streak: consistency, not a measure of language proficiency.
- Achievements: meaningful milestones, such as completing a unit or maintaining
  a review habit.

## Anti-farming and integrity rules

1. Award XP only after an activity is completed.
2. Do not award XP per answer, tap, retry, or reveal.
3. A repeated activity must not be claimable multiple times for the same completion
   record. Persistent completion IDs and server-side validation are required before
   competitive leaderboards or rewards are launched.
4. Never subtract XP for mistakes or missed days.
5. Do not present XP, streaks, or leaderboard rank as proof of language proficiency.

## Current implementation scope

The vocabulary prototype awards 20 XP once per lesson ID per local calendar day. Answer ratings update spaced-repetition state and the session's recall summary; they do not change XP. Local progress is persisted on-device with SharedPreferences, including total XP, review states, study streaks, and completion keys. Repeating the same lesson on the same day does not award XP again. The home screen displays total XP, the current level, the streak, and the number of due reviews.

The current level thresholds are 0, 100, 250, 500, 900, 1,400, 2,100, and 3,000 XP. Levels are motivational markers and are not CEFR proficiency levels.

Still not implemented: account-based cloud sync, server-side reward validation, daily-goal time tracking, achievements, leaderboards, and production analytics. Local storage is appropriate for this prototype, but it is not tamper-resistant and must not be treated as a trusted source for competitive rewards.
