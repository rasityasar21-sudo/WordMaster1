# WordMaster Progress Architecture

## Reference principles

This implementation follows Flutter's recommended separation between UI and data access. Screens request progress through a repository contract; storage and reward rules live outside widgets.

## Data flow

1. A vocabulary answer is converted into a WordReviewState by the learning engine.
2. The session saves that review state through ProgressRepository.
3. Completing the final card records an activity completion.
4. The repository checks an idempotency key composed of activity type, lesson ID, and local calendar date.
5. If the key is new, the XP policy awards points and the study streak is updated. If the key already exists, no additional XP is awarded.
6. The complete progress snapshot is persisted locally and the UI reads it back for the dashboard.

## Persisted fields

- Total XP
- Current and longest study streak
- Last study date
- Per-word spaced-repetition state
- Activity completion keys

## Current limitations

- SharedPreferences is local device storage, not cloud sync or tamper-resistant storage.
- The daily streak is based on a completed learning activity, not elapsed study minutes.
- The onboarding daily-minute target is not yet connected to a timer.
- Activity completion keys currently remain in the local snapshot; a production service should compact/archive them and validate rewards on the server.
- No achievements, public leaderboards, account sync, or production analytics have been shipped.
- The repository contract and in-memory implementation allow unit tests to exercise reward and streak rules without platform storage.

## Engineering acceptance criteria

- Repeating one activity ID on the same local date awards zero additional XP.
- A different activity can be completed on the same date without increasing the streak twice.
- A consecutive calendar date increments the streak once.
- A missed calendar date resets the current streak to one on the next study day.
- Review state is loaded before a study session starts and saved after each answer.
- XP is awarded only after the last item in the activity is completed.

## Current Flutter module boundaries

- `lib/main.dart`: application bootstrap, onboarding flow, and learning-home orchestration.
- `lib/models/study_content.dart`: immutable language and vocabulary data models.
- `lib/data/study_content_repository.dart`: bundled catalogue and starter-content loading.
- `lib/features/learning/presentation/vocabulary_session_screen.dart`: vocabulary session UI, answer handling, and session completion presentation.
- `lib/shared/widgets/choice_card.dart`: reusable selection card.
- `lib/shared/widgets/result_metric.dart`: reusable session-result metric.
- `lib/learning_engine.dart`: review scheduling and learner-level calculations.
- `lib/progress_repository.dart`: progress contract, reward idempotency, streaks, and local persistence.

The vocabulary session screen is exported from `main.dart` temporarily to preserve existing test and caller imports while the feature structure is being migrated. New code should import the feature file directly.

## Grammar learning module

- Grammar lesson content is stored as a versioned JSON asset and loaded through `GrammarContentRepository`.
- `GrammarLesson` and `GrammarQuestion` validate the question option range before a lesson is presented.
- The A1 Present Simple lesson includes a concise Turkish explanation, translated examples, four multiple-choice questions, and answer-specific feedback.
- A completed grammar lesson awards XP through the same `ProgressRepository` contract as vocabulary activities. The activity ID prevents duplicate daily rewards.
- Current scope is one prototype A1 lesson. The lesson is not a complete CEFR grammar syllabus and should receive expert review before public release.

## Learner settings

- `UserLearningSettings` stores the selected learning-language code, CEFR level, and daily target in a versioned local preference key.
- `UserSettingsRepository` separates preference persistence from onboarding UI and has both SharedPreferences and in-memory implementations.
- Onboarding restores saved choices on launch and saves validated selections before entering the learning home.
- Invalid or unreadable stored settings fall back to the onboarding defaults instead of blocking startup.
- The daily target is currently persisted as a preference; actual elapsed study-time measurement and daily-goal completion are not implemented yet.

## Daily study-time tracking

- Vocabulary and grammar sessions use a shared `StudySessionClock` based on a monotonic stopwatch.
- The clock pauses when the app leaves the resumed lifecycle state, so background time is not counted as study time.
- Completed sessions record active elapsed seconds against the device's local calendar date through `ProgressRepository.recordStudyDuration`.
- Session IDs make duration writes idempotent if a completion flow retries after a storage or XP error.
- Daily totals are stored in `LearnerProgress` and shown against the learner's saved daily-minute target on the home screen.
- The current implementation records time when a session reaches its completion flow. Abandoned sessions are not yet flushed to storage.
- This is active screen time, not proof of attention; it should be presented as an estimate rather than a precise measure of learning.

## Daily learning analytics

- `DailyLearningStats` stores local-calendar-day aggregates for vocabulary reviews and grammar question outcomes.
- Vocabulary sessions record the number of reviewed words and the learner's self-reported recall ratings; this is not an objective vocabulary mastery score.
- Grammar sessions record answered questions and correct answers. Accuracy is calculated from these aggregates.
- Session identifiers make analytics writes idempotent when a completion flow retries.
- The home dashboard displays today's vocabulary and grammar metrics plus a seven-day study-time chart.
- Analytics are stored locally with learner progress. Cross-device synchronization, account-level analytics, export, and historical filtering are not implemented yet.
- The seven-day chart shows tracked active study time; it should not be interpreted as a measure of attention or learning quality.
