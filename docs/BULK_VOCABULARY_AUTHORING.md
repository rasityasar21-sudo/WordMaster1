# Fast vocabulary authoring

Use the bulk generator to create a reviewable draft of 10–100 vocabulary entries in one request instead of manually editing individual JSON objects.

```sh
export OPENAI_API_KEY="your-server-side-key"
deno run --allow-env=OPENAI_API_KEY,OPENAI_MODEL --allow-net --allow-read=mobile/assets/data/content/en_tr_a1_starter.json scripts/generate_vocab_pack.ts A2 100 mobile/assets/data/content/en_tr_a1_starter.json > a2-draft.json
```

The output already follows the app's content-pack structure: `contentId`, language codes, CEFR level, draft status, publication-review flag and word entries with stable IDs. It can be reviewed as a complete pack; it is not a loose list that needs every word copied by hand.

Optional: set `OPENAI_MODEL` to an available model. The optional third argument is an existing content-pack JSON file. When supplied, the generator includes its headwords in the prompt and rejects cross-pack duplicates after generation. The generator checks the requested count, duplicate headwords, required fields, supported categories, noun countability, countable-noun plural forms and verb forms. It fails rather than silently accepting an incomplete batch.

## Editorial gate

1. Review every translation, example, part of speech and CEFR assignment.
2. Run the repository content audit and fix all reported issues.
3. Check for overlap with existing packs and resolve duplicates intentionally.
4. Only then add the reviewed JSON to the content manifest and app assets. Keep `status` as `prototype_draft` until the editorial approval process is complete.

Generated content is not automatically published. A syntactically valid AI response is not proof of linguistic accuracy or CEFR suitability.

Never place the API key in Flutter, source control, or a committed environment file. This tool is for trusted local content-authoring work, not for end-user requests.
