# Listening content contract

WordMaster listening packs use a separate schema from vocabulary and grammar packs.

## Pack fields

- `contentId`: stable identifier.
- `status`: must be `approved` before publication.
- `reviewRequiredBeforePublication`: must be `false` after editorial approval.
- `level`: CEFR A1, A2, B1, B2, C1, or C2.
- `exercises`: one or more listening exercises.

## Exercise fields

Each exercise contains a stable `id`, localized `title`, matching CEFR `level`, bundled `audioAsset` path, positive `durationSeconds`, `transcript`, and one or more questions.

## Question fields

Questions have a stable `id`, `prompt`, at least two uniquely identified `options`, a `correctOptionId` that references one of those options, and an `explanation`.

## Quality and publication

`ListeningContentValidator` checks structural integrity and editorial status. It does not certify pronunciation, audio quality, transcript accuracy, copyright ownership, or pedagogical suitability. Those require human review before publication.

The first iteration uses bundled audio asset paths. Remote audio delivery, caching, playback controls, progress events, and background download policy are separate implementation steps. No audio content is approved or shipped by this schema alone.
