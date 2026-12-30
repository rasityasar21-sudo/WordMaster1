# WordMaster Flutter Migration Plan

## 1. Current repository baseline

The current `main` branch is a native Android project built with Kotlin and Jetpack Compose, not a Flutter project.

Verified files:
- `app/src/main/java/com/example/wordmaster/MainActivity.kt`: the current Compose application and its UI/state logic.
- `app/src/main/assets/dictionary.json`: the local English–Turkish vocabulary dataset.
- `app/src/test/java/com/example/wordmaster/LearningEngineTest.kt`: tests for a spaced-repetition engine.
- `.github/workflows/build-apk.yml`: GitHub Actions workflow for building a debug APK.

The Turkish README documents 107 dictionary entries, local device persistence, and no cloud account/sync or real subscription billing. It also explicitly says the project has not yet been built or tested in the documented environment.

Important verification issue:
- The current repository tree contains the test file, but does not contain definitions for `WordProgress` or `WordMasterLearningEngine`. The test source therefore appears incomplete relative to the tracked source tree. A build/test run is required before relying on those tests.

## 2. Migration safety

- Keep `main` unchanged during the migration.
- Use the existing `flutter-migration` branch for Flutter work.
- Preserve the Kotlin implementation and original dictionary as a reference until the Flutter implementation has equivalent, verified behaviour.
- Do not delete or overwrite the existing Android app during the first migration stages.
- Do not add API keys, service-role keys, signing credentials, or other secrets to the repository.

## 3. Target stack

- Flutter / Dart for Android and iOS client applications.
- Riverpod for application state and dependency injection.
- GoRouter for navigation.
- Supabase Auth and PostgreSQL for accounts and synchronized learning data.
- RevenueCat for subscription entitlement management, integrated only after the core learning experience is stable.
- GitHub Actions for automated analysis, tests, and Android build artifacts.

## 4. Proposed modular structure

```text
lib/
  app/
    app.dart
    router/
    theme/
  core/
    errors/
    services/
    utils/
    widgets/
  features/
    authentication/
    onboarding/
    home/
    languages/
    vocabulary/
    grammar/
    lessons/
    practice/
    progress/
    subscription/
  shared/
    models/
    widgets/
assets/
  data/
  images/
  icons/
test/
  unit/
  widget/
  integration/
```

Feature modules should be introduced when needed; avoid creating empty abstractions or adding packages without a concrete use.

## 5. Initial data model

Vocabulary content should be language-neutral rather than hard-coded to English–Turkish. Each approved entry should support:
- stable identifier
- source language and target language
- headword and optional pronunciation
- part of speech
- definition/translation
- CEFR level
- example sentence and its translation
- content status (draft, reviewed, approved)
- content version and reviewer metadata

Learner progress should be stored separately from shared vocabulary content. Review scheduling must be deterministic and covered by unit tests before cloud synchronization is introduced.

## 6. Delivery sequence

1. Inspect and validate the existing Kotlin project and dictionary data.
2. Establish Flutter project metadata, formatting, linting, and CI on `flutter-migration`.
3. Build the app shell, theme, and navigation.
4. Port the vocabulary dataset and implement search/filter/detail screens.
5. Port the learning/review engine with unit tests.
6. Add local persistence and verify upgrade-safe behaviour.
7. Add Supabase authentication and cloud sync.
8. Add grammar and other learning modules.
9. Add subscription entitlements and purchase-flow testing.
10. Validate Android release builds; prepare iOS builds through a macOS/Xcode environment.

## 7. Acceptance criteria for the first Flutter milestone

- Flutter project passes `flutter analyze`.
- Unit tests pass.
- App launches on Android.
- Vocabulary data loads without network access.
- Search and CEFR filters work.
- Existing 107 entries are preserved and their count is verified from the JSON file.
- No changes are made to `main` until the migration branch has been reviewed.
