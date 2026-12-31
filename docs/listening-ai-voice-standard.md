# WordMaster AI Listening Voice Standard

## Purpose

This document defines provider-neutral voice direction for listening lessons. The app consumes bundled audio files; it does not call a paid speech API at runtime.

## Voice metadata

Each exercise may include an optional `voice` object:

```json
{
  "voice": {
    "accent": "en-US",
    "speechRate": "slow",
    "speakers": [
      {
        "id": "barista",
        "label": "Barista",
        "voiceId": "en_us_warm_01"
      },
      {
        "id": "customer",
        "label": "Customer",
        "voiceId": "en_us_clear_02"
      }
    ]
  }
}
```

Supported accents: `en-US`, `en-GB`, `en-INTL`.

Supported speech rates: `slow`, `normal`, `fast`.

Speaker IDs must be unique within an exercise. Every speaker profile requires a non-empty `id`, learner-facing `label`, and provider-neutral `voiceId`. The identifier is a content-production reference, not a vendor API key.

Older packs without voice metadata remain valid and default to American English at normal speed.

## Editorial direction by CEFR level

- A1–A2: clear, learner-friendly delivery; primarily American English at slow or normal speed. Introduce British English in selected, clearly labelled lessons.
- B1–B2: natural conversational rhythm, varied speakers, and a balanced mix of American and British English.
- C1–C2: natural speed and a broader range of English varieties, including international speakers where appropriate.

Do not change accents randomly within a single exercise. If an exercise uses multiple speakers, keep each speaker's voice identity consistent throughout the recording.

## Audio production and acceptance

1. Generate each speaker line with the selected voice profile, then assemble the dialogue in the authored order.
2. Listen to the complete export; do not approve from a transcript or synthetic preview alone.
3. Check pronunciation, stress, intonation, pauses, speaker consistency, clipping, silence, and background noise.
4. Confirm the spoken audio exactly matches the approved transcript, including contractions and names.
5. Confirm the exercise duration matches the exported file and that the file plays on supported target devices.
6. Obtain editorial approval before changing the content pack status to `approved` and setting `reviewRequiredBeforePublication` to `false`.

## Bundled asset conventions

- Store English audio under `mobile/assets/audio/en/<level>/`.
- Use descriptive, stable names such as `a1_coffee_shop_01.mp3`.
- Keep the JSON `audioAsset` path identical to the Flutter asset path.
- Prefer MP3 for broad playback compatibility; keep files reasonably sized for offline use.
- Never commit provider credentials, private API keys, or personal voice data.

## Current limitation

Voice metadata and validation are implemented in the app. This standard does not claim that audio has already been generated. Real audio packs must be produced, listened to, reviewed, bundled, and tested before Listening is exposed as available content.
