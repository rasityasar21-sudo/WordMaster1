# WordMaster — Multilingual Product Decision

Status: accepted product direction for the first release.

## Product decision

WordMaster will be multilingual from its first public release. The application must not assume that the learner's interface language is the same as the language being studied.

## Separate language dimensions

Every learning session and content query must distinguish:

1. **Interface locale** — language used by navigation, buttons, settings, and system messages.
2. **Learning language** — language the learner is studying.
3. **Explanation language** — language used for definitions, grammar explanations, and translations.
4. **Content locale** — locale/variant of the actual learning material where relevant (for example, en-US versus en-GB).

These dimensions must not be collapsed into a single `language` field.

## Initial language catalogue

The first release should be designed to support a broad catalogue, with language availability controlled by published content rather than hard-coded screens.

Proposed initial catalogue candidates:
- English
- German
- Spanish
- French
- Italian
- Portuguese
- Dutch
- Russian
- Japanese
- Korean
- Chinese (Simplified)
- Arabic
- Turkish

This is a proposed launch catalogue, not a claim that complete A1–C2 content exists for every language. A language/level/module combination becomes selectable only when it has sufficient reviewed content.

## Content quality gates

Each content item must carry:
- stable ID
- learning language (BCP 47 language tag where applicable)
- optional regional variant
- CEFR level (A1–C2, or an explicit non-CEFR label where CEFR is not applicable)
- module/type (vocabulary, phrase, grammar, reading, listening, speaking, writing)
- explanation/translation locale
- source and provenance
- review status: draft, in_review, approved, retired
- reviewer identity/reference and review timestamp when approved
- content version

AI-generated material is draft-only until reviewed. The client must never present draft or in-review material as approved learning content.

## Data modelling principles

- Store shared educational content separately from per-user learning progress.
- Use language tags consistently; do not rely on display names as database keys.
- Keep translations as related records, not duplicated copies of the same learning item.
- Support script direction and right-to-left layout for languages such as Arabic.
- Support Unicode and locale-aware sorting/search.
- Do not assume one word maps to exactly one translation.
- Preserve grammatical metadata and examples per language.
- Add audio metadata and licensing/provenance fields before enabling listening/speaking content at scale.

## Release strategy

The architecture supports many languages on day one, but content should be released progressively:
- Show only language/level/module combinations that meet the content-quality threshold.
- Start with a smaller set of thoroughly reviewed content per language.
- Expand coverage based on editorial review capacity.
- Never advertise full A1–C2 coverage unless that coverage has actually been authored and verified.

## First implementation milestone

The Flutter client should:
- load a language catalogue from data, not hard-coded UI conditions;
- allow independent selection of interface locale and learning language;
- persist the selected learning language and explanation locale;
- render Unicode text correctly;
- use locale-aware formatting and search;
- include tests for changing language without losing learner progress.

## Non-goals for the first milestone

- Automatic machine translation of all content at runtime.
- Claiming expert verification before a human review workflow exists.
- Shipping unreviewed AI-generated lessons to learners.
- Building all language courses before the core learning engine is tested.
