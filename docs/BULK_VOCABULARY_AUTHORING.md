# Fast vocabulary authoring

Use the bulk generator to create a reviewable draft of 10–100 vocabulary entries in one request instead of manually editing individual JSON objects.

```sh
export OPENAI_API_KEY="your-server-side-key"
deno run --allow-env=OPENAI_API_KEY,OPENAI_MODEL --allow-net scripts/generate_vocab_pack.ts A2 100 > a2-draft.json
```

Optional: set `OPENAI_MODEL` to an available model. The generator checks the requested count, duplicate headwords, required fields, supported categories, noun countability and verb forms. It writes JSON to stdout; redirect it to a draft file and review every translation, example and CEFR assignment before importing it into the app. Generated content is not automatically published and must pass the repository content audit and editorial review.

Never place the API key in Flutter, source control, or a committed environment file. This tool is for trusted local content-authoring work, not for end-user requests.
