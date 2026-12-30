# Lexical metadata contract

Schema version: 1. This contract extends the vocabulary topic taxonomy.

## Optional fields by part of speech

- Nouns: `countability` is required. Allowed values: `countable`, `uncountable`, `context_dependent`, `plural_only`.
- Countable nouns: `pluralForm` is required.
- Verbs: `verbForms` is required and must include `thirdPersonSingular`, `pastSimple`, and `pastParticiple`.
- Non-verbs must not carry `verbForms`.
- Other parts of speech may omit these fields.

## Editorial notes

- Some nouns change meaning with countability. Use `context_dependent` when both count and mass uses are common; explain the distinction in the word's meaning or future sense-level records.
- Irregular verb spellings must be checked individually. For example, `read` has the same spelling in the base, past and participle forms but a different past-tense pronunciation.
- Metadata should not be inferred from a spelling rule when exceptions are common.
- The schema validates presence and shape, not the correctness of every linguistic claim. Expert review remains mandatory before publication.
