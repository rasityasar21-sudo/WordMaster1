# Speaking Audio Recording: Privacy and Implementation Contract

## Status

Design contract only. The current Speaking screen does **not** record audio, request microphone access, upload recordings, or score pronunciation. Do not describe it as a recorder until the acceptance criteria below are implemented and tested.

## Product decision

The first recording release is optional and local-only. A learner can complete Speaking practice without granting microphone access or creating a recording. No cloud transcription, AI pronunciation scoring, analytics upload, or third-party speech service is part of this release.

## User flow

1. Explain in plain language what will be recorded, where it will be stored, and how to delete it.
2. Request microphone permission only after the learner explicitly taps **Record**.
3. Show an unmistakable recording state and elapsed time while recording.
4. Provide explicit **Stop**, **Play**, **Record again**, and **Delete** actions.
5. Never begin recording automatically when a prompt opens, when the app resumes, or after a permission dialog.
6. If permission is denied or unavailable, explain how to continue without recording. Do not block the lesson.
7. Stop and finalize the recording on app backgrounding, route exit, interruption, or disposal. Never silently continue in the background.

## Storage and data boundaries

- Store audio only in the app-private documents/support directory; never in public media folders.
- Use opaque generated identifiers for filenames. Do not include a learner's name, email, prompt answer, or other personal information in paths.
- Keep a small local metadata record: generated recording ID, prompt ID, creation time, duration, and file format.
- Do not put audio bytes, file paths, transcripts, or voice-derived attributes into progress events, Supabase rows, logs, crash reports, or analytics.
- Do not upload recordings or request network permissions for this feature.
- Delete the audio file and its metadata when the learner chooses Delete. Handle missing files safely and make deletion idempotent.
- Explain that uninstalling the app may remove local recordings. Do not promise backup or recovery.
- Apply a configurable storage limit and provide a clear storage-full message; never delete a learner's recording without notice.

## Permission and platform requirements

- Android: declare only the required microphone permission and provide a concise permission rationale in the UI.
- iOS: provide a clear microphone usage description in the app's permission metadata.
- Ask for permission at the point of use, handle denied/permanently denied states, and offer a no-recording path.
- Avoid broad storage permissions. App-private storage should be sufficient.
- Do not add platform permission declarations until the corresponding recorder implementation and platform scaffold are present.

## Engineering boundaries

- Put recording behind a small interface so UI tests can use a fake recorder.
- Model recorder states explicitly: idle, requestingPermission, recording, finalizing, ready, playing, and error.
- Prevent concurrent recording/playback and prevent double-start/double-stop races.
- Use try/finally to release recorder/player resources on every exit path.
- Keep file operations separate from widgets and inject the storage service for tests.
- Never claim automatic pronunciation assessment. Recording and assessment are separate features and require separate consent, validation, and product decisions.

## Release acceptance checklist

- [ ] No permission prompt before the learner taps Record.
- [ ] Lesson remains fully usable when permission is denied.
- [ ] Start/stop creates one valid, playable local file.
- [ ] Backgrounding, navigation, and interruptions stop recording safely.
- [ ] Playback and re-recording work without creating duplicate orphan files.
- [ ] Delete removes both the file and metadata; repeated deletion is safe.
- [ ] No audio data or local path appears in logs, analytics, sync events, or backend requests.
- [ ] Tests cover permission denial, storage failure, interruption, disposal, and repeated actions.
- [ ] Android and iOS permission descriptions are present and reviewed.
- [ ] UI clearly states that recordings stay on this device and are not sent to a server.

## Deferred

Cloud transcription, AI pronunciation scoring, teacher sharing, and cross-device audio sync are explicitly deferred. Each requires a separate privacy review, explicit opt-in, retention/deletion rules, and an independently approved service/billing decision.
